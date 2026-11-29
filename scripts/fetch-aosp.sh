#!/usr/bin/env bash
# Shallow-clone every repository in config/repos.txt at one AOSP tag into $AOSP_DIR.
# Existing checkouts of the same tag (e.g. restored from actions/cache) are reset to a
# pristine state instead of being cloned again, so patches can be re-applied safely.
#
#   fetch-aosp.sh <tag>
. "$(dirname "$0")/lib/common.sh"

tag="${1:?usage: fetch-aosp.sh <android-X.Y.Z_rN>}"
mkdir -p "$AOSP_DIR"

fetch_one() {
  local dir="$1" project="$2"
  shift 2
  local sparse=("$@")
  local dest="$AOSP_DIR/$dir" url="$AOSP_BASE_URL/$project" marker="$AOSP_DIR/.$dir.tag"
  require_allowed_url "$url"

  if [ -d "$dest/.git" ] && [ "$(cat "$marker" 2>/dev/null)" = "$tag" ]; then
    git -C "$dest" reset -q --hard HEAD
    git -C "$dest" clean -q -fdx
    log "$dir: reused cached checkout of $tag"
    return 0
  fi

  rm -rf "$dest" "$marker"
  local attempt
  for attempt in 1 2 3; do
    if [ "${#sparse[@]}" -gt 0 ]; then
      git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" \
        --filter=blob:none --sparse "$url" "$dest" &&
        git -C "$dest" sparse-checkout set --no-cone "${sparse[@]}" && break
    else
      git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" "$url" "$dest" && break
    fi
    warn "$dir: clone attempt $attempt failed"
    rm -rf "$dest"
    sleep $((attempt * 15))
  done
  [ -d "$dest/.git" ] || { echo "$dir" >>"$AOSP_DIR/.failed"; return 1; }
  echo "$tag" >"$marker"
  log "$dir: cloned $project @ $tag"
}

rm -f "$AOSP_DIR/.failed"
pids=()
while read -r dir project sparse; do
  # shellcheck disable=SC2086  # sparse paths are whitespace separated on purpose
  fetch_one "$dir" "$project" $sparse &
  pids+=("$!")
done < <(read_repos)
for pid in "${pids[@]}"; do wait "$pid" || true; done
[ ! -s "$AOSP_DIR/.failed" ] || die "failed to fetch: $(tr '\n' ' ' <"$AOSP_DIR/.failed")"

# Record exactly what was checked out.
manifest="$AOSP_DIR/manifest.txt"
{
  echo "# AOSP tag: $tag"
  while read -r dir project _; do
    printf '%-15s %-36s %s\n' "$dir" "$project" "$(git -C "$AOSP_DIR/$dir" rev-parse HEAD)"
  done < <(read_repos)
} >"$manifest"
cat "$manifest"
