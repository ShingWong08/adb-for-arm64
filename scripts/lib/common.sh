# Shared helpers for the scripts in scripts/. Source it, don't run it:
#   . "$(dirname "$0")/lib/common.sh"
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../config/versions.env
. "$REPO_ROOT/config/versions.env"

AOSP_DIR="${AOSP_DIR:-$REPO_ROOT/aosp}"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/out}"
DIST_DIR="${DIST_DIR:-$REPO_ROOT/dist}"
TOOLS_DIR="${TOOLS_DIR:-$REPO_ROOT/.tools}"

# Always use our own pinned copies downloaded from dl.google.com. GitHub's runner images
# preinstall an NDK and SDK and export ANDROID_NDK_HOME / ANDROID_HOME etc. pointing at
# them, so inherited values are overridden here, never reused.
ANDROID_NDK_HOME="$TOOLS_DIR/android-ndk-$NDK_VERSION"
ANDROID_SDK_DIR="$TOOLS_DIR/android-sdk"
export ANDROID_NDK_HOME
export ANDROID_NDK_ROOT="$ANDROID_NDK_HOME"
export ANDROID_HOME="$ANDROID_SDK_DIR"
export ANDROID_SDK_ROOT="$ANDROID_SDK_DIR"
unset ANDROID_NDK ANDROID_NDK_LATEST_HOME
NDK_BIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"

log() { printf '==> %s\n' "$*" >&2; }
warn() { printf '::warning::%s\n' "$*" >&2; }
die() { printf '::error::%s\n' "$*" >&2; exit 1; }

# Everything this project downloads must come from one of these two places.
require_allowed_url() {
  case "$1" in
    "$AOSP_BASE_URL"/*) ;;
    "$GOOGLE_REPO_URL"/*) ;;
    *) die "refusing to fetch from a non-allowlisted URL: $1" ;;
  esac
}

# download <url> <output file>
download() {
  require_allowed_url "$1"
  log "download $1"
  curl -fL --retry 5 --retry-delay 10 --retry-all-errors -sS -o "$2" "$1"
}

# verify_sha1 <file> <expected sha1>
verify_sha1() {
  local actual
  actual="$(sha1sum "$1" | cut -d' ' -f1)"
  [ "$actual" = "$2" ] || die "SHA-1 mismatch for $1: expected $2, got $actual"
}

# Prints "dir project [sparse paths...]" for every repository in config/repos.txt.
read_repos() {
  sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$REPO_ROOT/config/repos.txt"
}

# set_output <name> <value>: GitHub Actions step output (no-op outside Actions).
set_output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"; fi
}

# set_env <name> <value>: export to later GitHub Actions steps (no-op outside Actions).
set_env() {
  if [ -n "${GITHUB_ENV:-}" ]; then printf '%s=%s\n' "$1" "$2" >>"$GITHUB_ENV"; fi
}

add_path() {
  if [ -n "${GITHUB_PATH:-}" ]; then printf '%s\n' "$1" >>"$GITHUB_PATH"; fi
}

step_summary() {
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then printf '%s\n' "$*" >>"$GITHUB_STEP_SUMMARY"; fi
}
