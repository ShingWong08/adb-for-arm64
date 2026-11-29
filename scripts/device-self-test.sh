#!/system/bin/sh
# Runs INSIDE the emulator (as the shell user) and exercises on-device self-debugging:
# the adb under test starts its own server, connects to the device's adbd over TCP on
# 127.0.0.1:5555, then runs a shell command and a push round trip through it.
#
#   sh device-self-test.sh <path to adb> [label]
#
# HOME points at the directory holding .android/adbkey (pushed by the host script).
# TMPDIR is deliberately left as the shell provides it, to catch path assumptions.

ADB="$1"
LABEL="${2:-adb}"
PORT=5038
TARGET=127.0.0.1:5555
WORK=/data/local/tmp/self-test-$LABEL

say() { echo "[$LABEL] $*"; }
fail() {
  say "FAIL: $*"
  for f in "${TMPDIR:-/tmp}/adb.$(id -u).log" /data/local/tmp/adb.$(id -u).log; do
    [ -f "$f" ] && { say "---- $f"; tail -n 40 "$f"; }
  done
  "$ADB" -P $PORT kill-server >/dev/null 2>&1
  exit 1
}

export HOME=/data/local/tmp
cd /data/local/tmp || exit 1
rm -rf "$WORK" && mkdir -p "$WORK" || fail "cannot create $WORK"

say "uid=$(id -u) HOME=$HOME TMPDIR=${TMPDIR:-<unset>} sdk=$(getprop ro.build.version.sdk)"

"$ADB" version || fail "adb version"
"$ADB" -P $PORT kill-server >/dev/null 2>&1
"$ADB" -P $PORT start-server || fail "start-server"

out="$("$ADB" -P $PORT connect $TARGET 2>&1)"
say "connect: $out"
case "$out" in
  *"connected to"*) ;;
  *) fail "connect $TARGET" ;;
esac

state=""
i=0
while [ $i -lt 30 ]; do
  state="$("$ADB" -P $PORT -s $TARGET get-state 2>&1)"
  [ "$state" = device ] && break
  sleep 1
  i=$((i + 1))
done
"$ADB" -P $PORT devices -l
[ "$state" = device ] || fail "device state is '$state'"

reply="$("$ADB" -P $PORT -s $TARGET shell echo self-debug-ok | tr -d '\r')"
say "shell: $reply"
[ "$reply" = self-debug-ok ] || fail "shell echo"

head -c 1048576 /dev/urandom >"$WORK/src.bin" || fail "cannot create test file"
"$ADB" -P $PORT -s $TARGET push "$WORK/src.bin" "$WORK/pushed.bin" || fail "push"
cmp "$WORK/src.bin" "$WORK/pushed.bin" || fail "pushed file differs"
"$ADB" -P $PORT -s $TARGET pull "$WORK/pushed.bin" "$WORK/pulled.bin" || fail "pull"
cmp "$WORK/src.bin" "$WORK/pulled.bin" || fail "pulled file differs"
say "push/pull: 1 MiB round trip OK"

"$ADB" -P $PORT kill-server || fail "kill-server"
rm -rf "$WORK"
say "PASS"
