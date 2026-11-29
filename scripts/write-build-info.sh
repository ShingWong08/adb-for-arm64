#!/usr/bin/env bash
# Write BUILD-INFO.txt for one ABI's adb next to the binary.
#
#   write-build-info.sh <arm64-v8a|x86_64>
. "$(dirname "$0")/lib/common.sh"

abi="${1:?usage: write-build-info.sh <abi>}"
dist_dir="$OUT_DIR/dist/$abi"
bin="$dist_dir/adb"
[ -f "$bin" ] || die "missing $bin"

prop="$AOSP_DIR/development/sdk/plat_tools_source.prop_template"
platform_tools_version="$(sed -n 's/^Pkg.Revision=//p' "$prop")"
needed="$("$NDK_BIN/llvm-readelf" -d "$bin" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p' | tr '\n' ' ')"

{
  echo "adb for Android ($abi), built only from official AOSP sources"
  echo
  echo "AOSP tag:               ${AOSP_TAG:-unknown}"
  echo "adb commit:             ${ADB_COMMIT:-unknown}"
  echo "PLATFORM_TOOLS_VERSION: $platform_tools_version"
  echo "Android NDK:            $NDK_VERSION ($NDK_REVISION), ANDROID_PLATFORM=android-$ANDROID_API, STL=c++_static"
  echo "Built (UTC):            $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  if [ -n "${GITHUB_RUN_ID:-}" ]; then
    echo "CI run:                 ${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}"
    echo "Build recipe commit:    ${GITHUB_SHA:-unknown}"
  fi
  echo "SHA-256:                $(sha256sum "$bin" | cut -d' ' -f1)"
  echo "Dynamic dependencies:   $needed"
  echo
  echo "Not included (their dependencies are outside the AOSP allowlist):"
  echo "  - mDNS service discovery (external/openscreen, Rust libadbmdns)"
  echo "  - adb install --fastdeploy (frameworks/base libandroidfw, Java deploy agent)"
  echo
  echo "AOSP checkouts:"
  grep -v '^#' "$AOSP_DIR/manifest.txt" | sed 's/^/  /'
} >"$dist_dir/BUILD-INFO.txt"
cat "$dist_dir/BUILD-INFO.txt"
