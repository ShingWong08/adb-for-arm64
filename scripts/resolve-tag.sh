#!/usr/bin/env bash
# Pick the AOSP release tag to build.
#
#   resolve-tag.sh            newest android-X.Y.Z_rN tag present in every repo of config/repos.txt
#   resolve-tag.sh <tag>      use <tag> (still checked against every repo)
#
# Prints AOSP_TAG / ADB_COMMIT (the peeled commit of the tag in packages/modules/adb) and
# exports them as step outputs aosp_tag / adb_commit.
. "$(dirname "$0")/lib/common.sh"

requested="${1:-}"
adb_url="$AOSP_BASE_URL/platform/packages/modules/adb"
require_allowed_url "$adb_url"

tag_in_all_repos() {
  local tag="$1" dir project rest
  while read -r dir project rest; do
    if ! git ls-remote --exit-code "$AOSP_BASE_URL/$project" "refs/tags/$tag" >/dev/null 2>&1; then
      log "$tag is missing from $project"
      return 1
    fi
  done < <(read_repos)
}

if [ -n "$requested" ]; then
  [[ "$requested" =~ ^android-[0-9]+\.[0-9]+\.[0-9]+_r[0-9]+$ ]] || die "not a release tag: $requested"
  candidates="$requested"
else
  candidates="$(git ls-remote --tags "$adb_url" 'refs/tags/android-*' |
    awk '{print $2}' |
    sed -n 's#^refs/tags/\(android-[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*_r[0-9][0-9]*\)$#\1#p' |
    sort -V -r | head -n 5)"
fi
[ -n "$candidates" ] || die "no android-X.Y.Z_rN tags found in $adb_url"

tag=""
for t in $candidates; do
  if tag_in_all_repos "$t"; then tag="$t"; break; fi
done
[ -n "$tag" ] || die "none of the candidate tags exist in every repository: $candidates"

# Annotated tags list the tagged commit as "<tag>^{}".
commit="$(git ls-remote "$adb_url" "refs/tags/$tag^{}" | awk '{print $1}')"
[ -n "$commit" ] || commit="$(git ls-remote "$adb_url" "refs/tags/$tag" | awk '{print $1}')"
[ -n "$commit" ] || die "cannot resolve the adb commit for $tag"

echo "AOSP_TAG=$tag"
echo "ADB_COMMIT=$commit"
set_output aosp_tag "$tag"
set_output adb_commit "$commit"
