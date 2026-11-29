#!/usr/bin/env bash
# Package one ABI's adb (run in the build job, right after verify-elf.sh).
#
#   package.sh <arm64-v8a|x86_64>
#
# Inputs:  $OUT_DIR/dist/<abi>/{adb,BUILD-INFO.txt} and $OUT_DIR/licenses/
# Outputs: $OUT_DIR/package/<abi>/
#   adb                stripped executable
#   adb-<abi>.zip      adb + BUILD-INFO.txt + licenses/ (texts from the AOSP checkouts)
#   SHA256SUMS         checksums of adb and adb-<abi>.zip
#   BUILD-INFO.txt
#   source-info.env    AOSP tag, adb commit and tool versions, read by the release job
#   RELEASE-NOTES.md
. "$(dirname "$0")/lib/common.sh"

abi="${1:?usage: package.sh <arm64-v8a|x86_64>}"
: "${AOSP_TAG:?AOSP_TAG is not set}"
: "${ADB_COMMIT:?ADB_COMMIT is not set}"
src="$OUT_DIR/dist/$abi"
licenses="$OUT_DIR/licenses"
out="$OUT_DIR/package/$abi"
[ -f "$src/adb" ] || die "missing $src/adb"
[ -f "$src/BUILD-INFO.txt" ] || die "missing $src/BUILD-INFO.txt (run write-build-info.sh)"
[ -d "$licenses" ] || die "missing $licenses (run collect-licenses.sh)"

rm -rf "$out"
mkdir -p "$out/zip"
install -m 0755 "$src/adb" "$out/zip/adb"
cp "$src/BUILD-INFO.txt" "$out/zip/BUILD-INFO.txt"
cp -r "$licenses" "$out/zip/licenses"
(cd "$out/zip" && zip -q -r -X "../adb-$abi.zip" adb BUILD-INFO.txt licenses)
rm -rf "$out/zip"

install -m 0755 "$src/adb" "$out/adb"
cp "$src/BUILD-INFO.txt" "$out/BUILD-INFO.txt"
(cd "$out" && sha256sum adb "adb-$abi.zip" >SHA256SUMS)

platform_tools_version="$(sed -n 's/^Pkg.Revision=//p' "$AOSP_DIR/development/sdk/plat_tools_source.prop_template")"
[ -n "$platform_tools_version" ] || die "cannot read PLATFORM_TOOLS_VERSION"

cat >"$out/source-info.env" <<EOF
AOSP_TAG=$AOSP_TAG
ADB_COMMIT=$ADB_COMMIT
PLATFORM_TOOLS_VERSION=$platform_tools_version
NDK_VERSION=$NDK_VERSION
NDK_REVISION=$NDK_REVISION
ANDROID_API=$ANDROID_API
ABI=$abi
EOF

adb_repo="$AOSP_BASE_URL/platform/packages/modules/adb"
{
  echo "Standalone \`adb\` $platform_tools_version for $abi Android devices (Android 11+, API $ANDROID_API),"
  echo "built by GitHub Actions only from official AOSP sources and the official Android NDK."
  echo
  echo "| | |"
  echo "|---|---|"
  echo "| platform-tools version | $platform_tools_version |"
  echo "| AOSP tag | [$AOSP_TAG]($adb_repo/+/refs/tags/$AOSP_TAG) |"
  echo "| adb commit | [\`${ADB_COMMIT:0:12}\`]($adb_repo/+/$ADB_COMMIT) |"
  echo "| Android NDK | $NDK_VERSION ($NDK_REVISION), \`c++_static\`, \`android-$ANDROID_API\` |"
  echo
  echo "- \`adb\`: the stripped executable."
  echo "- \`adb-$abi.zip\`: \`adb\`, \`BUILD-INFO.txt\` and \`licenses/\` (copied from the AOSP checkouts)."
  echo "- \`SHA256SUMS\`: checksums of the two files above."
  echo
  echo "Not included, because their dependencies are outside the AOSP allowlist: mDNS discovery and"
  echo "\`adb install --fastdeploy\`. \`adb pair HOST:PORT\` and \`adb connect HOST:PORT\` work."
  echo
  echo "SHA256SUMS:"
  echo
  echo '```'
  cat "$out/SHA256SUMS"
  echo '```'
} >"$out/RELEASE-NOTES.md"

ls -l "$out"
cat "$out/SHA256SUMS"
