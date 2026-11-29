#!/usr/bin/env bash
# Install Google's Android SDK Command-line Tools from dl.google.com, then use Google's
# sdkmanager to install platform-tools, the emulator and the smoke-test system image.
. "$(dirname "$0")/lib/common.sh"

sdk="${ANDROID_SDK_DIR:-$TOOLS_DIR/android-sdk}"
sdkmanager="$sdk/cmdline-tools/latest/bin/sdkmanager"

# sdkmanager needs a modern JDK; prefer the runner's JDK 21 or 17 when available.
for jdk in "${JAVA_HOME_21_X64:-}" "${JAVA_HOME_17_X64:-}"; do
  if [ -n "$jdk" ] && [ -x "$jdk/bin/java" ]; then export JAVA_HOME="$jdk"; break; fi
done

if [ ! -x "$sdkmanager" ]; then
  tmp="$(mktemp -d)"
  download "$GOOGLE_REPO_URL/$CMDLINE_TOOLS_ZIP" "$tmp/$CMDLINE_TOOLS_ZIP"
  verify_sha1 "$tmp/$CMDLINE_TOOLS_ZIP" "$CMDLINE_TOOLS_SHA1"
  unzip -q "$tmp/$CMDLINE_TOOLS_ZIP" -d "$tmp"
  mkdir -p "$sdk/cmdline-tools"
  rm -rf "$sdk/cmdline-tools/latest"
  mv "$tmp/cmdline-tools" "$sdk/cmdline-tools/latest"
  rm -rf "$tmp"
fi

export ANDROID_HOME="$sdk" ANDROID_SDK_ROOT="$sdk"
"$sdkmanager" --licenses < <(yes) >/dev/null
"$sdkmanager" --install platform-tools emulator "$EMULATOR_IMAGE"
"$sdkmanager" --list_installed

set_env ANDROID_HOME "$sdk"
set_env ANDROID_SDK_ROOT "$sdk"
[ -z "${JAVA_HOME:-}" ] || set_env JAVA_HOME "$JAVA_HOME"
add_path "$sdk/platform-tools"
add_path "$sdk/emulator"
add_path "$sdk/cmdline-tools/latest/bin"
