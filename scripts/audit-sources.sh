#!/usr/bin/env bash
# Enforce the source policy on this repository's own build files:
#   * URLs may only point at android.googlesource.com or dl.google.com/android/repository
#   * GitHub Actions may only use first-party actions/* actions
#   * no third-party packaging recipes and no distro-packaged target libraries
. "$(dirname "$0")/lib/common.sh"

cd "$REPO_ROOT"
scan=(scripts cmake compat config patches .github)
fail=0

# 1. URLs
while IFS= read -r url; do
  case "$url" in
    https://android.googlesource.com/* | https://android.googlesource.com) ;;
    https://dl.google.com/android/repository/* | https://dl.google.com/android/repository) ;;
    *) echo "::error::non-allowlisted URL: $url"; fail=1 ;;
  esac
done < <(grep -rhoE 'https?://[^][[:space:]"'\''<>()`]+' "${scan[@]}" | sed 's/[.,;:]*$//' | sort -u)

# 2. Actions
while IFS= read -r use; do
  case "$use" in
    actions/*) ;;
    *) echo "::error::third-party GitHub Action: $use"; fail=1 ;;
  esac
done < <(grep -rhoE '^[[:space:]-]*uses:[[:space:]]*[^[:space:]#]+' .github | sed 's/.*uses:[[:space:]]*//' | sort -u)

# 3. Forbidden recipe sources / host-packaged target libraries (this file is excluded,
#    since it has to spell the patterns out).
forbidden='nmeum|termux-packages|reactivecircus|vcpkg|conan|libprotobuf-dev|protobuf-compiler|libusb-1\.0-0-dev|libssl-dev|libbrotli-dev|liblz4-dev|libzstd-dev|libfmt-dev|libabsl-dev|FetchContent_Declare|ExternalProject_Add'
if grep -rnE "$forbidden" "${scan[@]}" --exclude=audit-sources.sh; then
  echo "::error::forbidden source or package reference found (see above)"
  fail=1
fi

[ "$fail" -eq 0 ] || die "source policy audit failed"
log "source policy audit passed"
