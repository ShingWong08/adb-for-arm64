#!/usr/bin/env bash
# Boot a headless Google emulator and run scripts/device-self-test.sh on it.
#
#   smoke-test-emulator.sh <x86_64 adb> [arm64-v8a adb]
#
# The x86_64 build must pass. The arm64-v8a build is also tried through the emulator's
# ARM translation when available; a failure there is reported as a warning only.
# Needs ANDROID_HOME from scripts/setup-android-sdk.sh and /dev/kvm.
. "$(dirname "$0")/lib/common.sh"

x86_adb="${1:?usage: smoke-test-emulator.sh <x86_64 adb> [arm64-v8a adb]}"
arm_adb="${2:-}"
[ -x "$ANDROID_HOME/emulator/emulator" ] || die "no emulator in $ANDROID_HOME (run scripts/setup-android-sdk.sh first)"
host_adb="$ANDROID_HOME/platform-tools/adb"
emulator="$ANDROID_HOME/emulator/emulator"
avdmanager="$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager"
serial=emulator-5554
log_dir="$OUT_DIR/logs"
mkdir -p "$log_dir"
avd=adb-official-smoke
dev_tmp=/data/local/tmp

hadb() { "$host_adb" -s "$serial" "$@"; }

cleanup() {
  hadb logcat -d >"$log_dir/logcat.txt" 2>/dev/null || true
  hadb emu kill >/dev/null 2>&1 || true
  sleep 3
  [ -z "${emu_pid:-}" ] || kill "$emu_pid" 2>/dev/null || true
}
trap cleanup EXIT

# Start the host server first: it creates ~/.android/adbkey, which the emulator
# authorizes on boot. The adb under test reuses that key on the device.
"$host_adb" start-server
[ -f "$HOME/.android/adbkey" ] || die "host adb did not create ~/.android/adbkey"

echo no | "$avdmanager" create avd --force -n "$avd" -k "$EMULATOR_IMAGE"

"$emulator" -avd "$avd" -no-window -no-audio -no-boot-anim -no-snapshot \
  -gpu swiftshader_indirect -camera-back none -camera-front none \
  -memory 3072 -port 5554 >"$log_dir/emulator.log" 2>&1 &
emu_pid=$!

log "waiting for $serial"
timeout 600 "$host_adb" -s "$serial" wait-for-device || die "emulator did not come up (see emulator.log)"
deadline=$((SECONDS + 600))
until [ "$(hadb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
  [ $SECONDS -lt $deadline ] || die "emulator did not finish booting"
  sleep 5
done
log "booted: Android $(hadb shell getprop ro.build.version.release | tr -d '\r'), $(hadb shell getprop ro.product.cpu.abilist | tr -d '\r')"

# Make the guest's adbd listen on TCP 5555 so the on-device adb can connect to 127.0.0.1:5555.
hadb tcpip 5555
sleep 5
timeout 120 "$host_adb" -s "$serial" wait-for-device
deadline=$((SECONDS + 120))
until hadb shell true >/dev/null 2>&1; do
  [ $SECONDS -lt $deadline ] || die "adbd did not come back after 'adb tcpip 5555'"
  sleep 2
done

hadb shell mkdir -p "$dev_tmp/.android"
hadb push "$HOME/.android/adbkey" "$dev_tmp/.android/adbkey"
hadb push "$HOME/.android/adbkey.pub" "$dev_tmp/.android/adbkey.pub"
hadb push "$REPO_ROOT/scripts/device-self-test.sh" "$dev_tmp/device-self-test.sh"

hadb push "$x86_adb" "$dev_tmp/adb-x86_64"
hadb shell chmod 755 "$dev_tmp/adb-x86_64"
log "self-debug test: x86_64"
if ! hadb shell sh "$dev_tmp/device-self-test.sh" "$dev_tmp/adb-x86_64" x86_64; then
  die "on-device self-debug test failed for x86_64"
fi
step_summary "- x86_64 adb: on-device self-debug test passed (connect 127.0.0.1:5555, shell, push/pull)"

# adbd gives `adb shell` a TMPDIR, but a process started by an app (or a minimal terminal)
# may not have one. Run the same test without it to catch hard-coded path assumptions.
log "self-debug test: x86_64 with TMPDIR unset"
if ! hadb shell "unset TMPDIR; sh $dev_tmp/device-self-test.sh $dev_tmp/adb-x86_64 x86_64-no-tmpdir"; then
  die "on-device self-debug test failed for x86_64 when TMPDIR is unset"
fi
step_summary "- x86_64 adb: same test passed with TMPDIR unset"

if [ -n "$arm_adb" ]; then
  hadb push "$arm_adb" "$dev_tmp/adb-arm64"
  hadb shell chmod 755 "$dev_tmp/adb-arm64"
  log "self-debug test: arm64-v8a (via ARM translation, best effort)"
  if hadb shell sh "$dev_tmp/device-self-test.sh" "$dev_tmp/adb-arm64" arm64; then
    step_summary "- arm64-v8a adb: on-device self-debug test passed under ARM translation"
  else
    warn "arm64-v8a adb could not be exercised on the x86_64 emulator (ARM translation unavailable or failed)"
    step_summary "- arm64-v8a adb: not verified on the emulator (ARM translation unavailable or failed)"
  fi
fi

log "smoke test passed"
