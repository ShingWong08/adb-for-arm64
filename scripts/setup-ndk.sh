#!/usr/bin/env bash
# Download the pinned Android NDK from dl.google.com (skipped if already present) and
# verify it against the SHA-1 published in Google's SDK repository manifest.
. "$(dirname "$0")/lib/common.sh"

if [ -x "$NDK_BIN/clang" ]; then
  log "NDK already present at $ANDROID_NDK_HOME"
else
  tmp="$(mktemp -d)"
  download "$GOOGLE_REPO_URL/$NDK_ZIP" "$tmp/$NDK_ZIP"
  verify_sha1 "$tmp/$NDK_ZIP" "$NDK_SHA1"
  mkdir -p "$TOOLS_DIR"
  unzip -q "$tmp/$NDK_ZIP" -d "$TOOLS_DIR"
  rm -rf "$tmp"
fi

revision="$(sed -n 's/^Pkg.Revision *= *//p' "$ANDROID_NDK_HOME/source.properties")"
[ "$revision" = "$NDK_REVISION" ] || die "unexpected NDK revision $revision (want $NDK_REVISION)"
log "NDK $NDK_VERSION ($revision): $ANDROID_NDK_HOME"
set_env ANDROID_NDK_HOME "$ANDROID_NDK_HOME"
