#!/usr/bin/env bash
# Copy license/notice files out of the AOSP checkouts (and nowhere else) for every
# repository whose code is linked into adb.
#
#   collect-licenses.sh [output dir]      default: $OUT_DIR/licenses
. "$(dirname "$0")/lib/common.sh"

dest="${1:-$OUT_DIR/licenses}"
rm -rf "$dest"
mkdir -p "$dest"

# Directories (relative to each checkout) whose code we compile. Only their own top-level
# license files are collected, so unrelated sub-projects of system/core are left out.
license_dirs() {
  case "$1" in
    core) echo "libcutils libcrypto_utils diagnose_usb ." ;;
    logging) echo "liblog ." ;;
    protobuf) echo ". third_party/utf8_range" ;;
    *) echo "." ;;
  esac
}

{
  echo "License texts copied verbatim from the AOSP source checkouts used for this build."
  echo
} >"$dest/README.txt"

while read -r dir project _; do
  # development/ only provides the PLATFORM_TOOLS_VERSION string; no code is linked.
  [ "$dir" = development ] && continue
  count=0
  for sub in $(license_dirs "$dir"); do
    src="$AOSP_DIR/$dir/$sub"
    [ -d "$src" ] || continue
    while IFS= read -r -d '' f; do
      rel="${f#"$AOSP_DIR/"}"
      mkdir -p "$dest/$(dirname "$rel")"
      cp -L "$f" "$dest/$rel"
      count=$((count + 1))
    done < <(find "$src" -maxdepth 1 \( -type f -o -type l \) \
      \( -name 'NOTICE*' -o -name 'LICENSE*' -o -name 'COPYING*' -o -name 'MODULE_LICENSE_*' \) -print0)
  done
  [ "$count" -gt 0 ] || die "no license file found in aosp/$dir"
  commit="$(git -C "$AOSP_DIR/$dir" rev-parse HEAD)"
  echo "$dir: $AOSP_BASE_URL/$project @ $commit ($count file(s))" >>"$dest/README.txt"
done < <(read_repos)

find "$dest" -type f | sort
