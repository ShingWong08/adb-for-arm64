#!/usr/bin/env bash
# Apply patches/<checkout dir>/*.patch to the matching AOSP checkout, in file name order.
# fetch-aosp.sh leaves every checkout pristine, so this is safe to run on cached trees.
. "$(dirname "$0")/lib/common.sh"

shopt -s nullglob
applied=0
for patch_dir in "$REPO_ROOT"/patches/*/; do
  repo="$(basename "$patch_dir")"
  target="$AOSP_DIR/$repo"
  [ -d "$target/.git" ] || die "patches/$repo exists but $target is not a checkout"
  for patch in "$patch_dir"*.patch; do
    log "apply ${patch#"$REPO_ROOT"/} -> aosp/$repo"
    git -C "$target" apply --check "$patch" || die "patch does not apply: $patch"
    git -C "$target" apply "$patch"
    applied=$((applied + 1))
  done
done
log "$applied patch(es) applied"
