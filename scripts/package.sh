#!/usr/bin/env bash
# Assemble release assets from the CI artifacts.
#
#   package.sh <artifacts dir> <output dir>
#
# Expects <artifacts dir>/adb-<abi>/{adb,BUILD-INFO.txt} for each ABI and
# <artifacts dir>/licenses/. Produces, in <output dir>:
#   adb-<release tag>-<abi>.zip   adb + BUILD-INFO.txt + licenses/ + SHA256SUMS
#   adb-<abi>                     the bare binary
#   SHA256SUMS                    checksums of everything above
#   RELEASE-NOTES.md
. "$(dirname "$0")/lib/common.sh"

in="${1:?usage: package.sh <artifacts dir> <output dir>}"
out="${2:?usage: package.sh <artifacts dir> <output dir>}"
: "${RELEASE_TAG:?RELEASE_TAG is not set}"
[ -d "$in/licenses" ] || die "missing $in/licenses"

rm -rf "$out"
mkdir -p "$out/stage"

for abi in arm64-v8a x86_64; do
  src="$in/adb-$abi"
  [ -f "$src/adb" ] || die "missing $src/adb"
  stage="$out/stage/$abi"
  mkdir -p "$stage"
  install -m 0755 "$src/adb" "$stage/adb"
  cp "$src/BUILD-INFO.txt" "$stage/BUILD-INFO.txt"
  cp -r "$in/licenses" "$stage/licenses"
  (cd "$stage" && sha256sum adb >SHA256SUMS)
  (cd "$stage" && zip -q -r -X "../../adb-$RELEASE_TAG-$abi.zip" .)
  install -m 0755 "$src/adb" "$out/adb-$abi"
done
rm -rf "$out/stage"

(cd "$out" && sha256sum adb-* >SHA256SUMS)

{
  echo "Standalone \`adb\` for Android, built by GitHub Actions from **${AOSP_TAG:-?}** using only"
  echo "official AOSP sources (android.googlesource.com) and the official Android NDK $NDK_VERSION."
  echo
  echo "- \`adb-arm64-v8a\`: for ARM64 Android devices (Android 11+, API $ANDROID_API)."
  echo "- \`adb-x86_64\`: x86_64 build of the same sources, used by the emulator smoke test."
  echo "- The zip files also contain \`BUILD-INFO.txt\` and the license texts from the AOSP checkouts."
  echo
  echo "Not included: mDNS discovery and \`adb install --fastdeploy\` (their dependencies are"
  echo "outside the AOSP allowlist). \`adb pair HOST:PORT\` and \`adb connect HOST:PORT\` work."
  echo
  echo '```'
  cat "$out/SHA256SUMS"
  echo '```'
} >"$out/RELEASE-NOTES.md"

ls -l "$out"
