#!/usr/bin/env bash
# Turn compiler / linker / CMake errors from a build log into GitHub annotations and a
# job summary, so failures can be read without downloading the full log.
#
#   report-errors.sh <log file> [title]
. "$(dirname "$0")/lib/common.sh"

log_file="${1:?usage: report-errors.sh <log file> [title]}"
title="${2:-build}"
[ -f "$log_file" ] || { warn "no log at $log_file"; exit 0; }

# Escape for workflow commands: % CR LF.
escape() { sed -e 's/%/%25/g' -e 's/\r/%0D/g' | awk 'BEGIN{ORS="%0A"} {print}'; }

errors="$(grep -E 'error:|error[[:space:]]+[A-Z][0-9]+|undefined (reference|symbol)|>>> referenced by|CMake Error|FAILED: |fatal error' "$log_file" |
  sed -e "s#${AOSP_DIR}/##g" -e "s#${REPO_ROOT}/##g" | awk '!seen[$0]++' | head -n 150 || true)"

if [ -z "$errors" ]; then
  echo "::error title=$title::build failed; no compiler errors matched. Last lines:%0A$(tail -n 40 "$log_file" | escape)"
  exit 0
fi

count="$(printf '%s\n' "$errors" | wc -l)"
# One annotation per distinct error (GitHub shows at most 10 per step) ...
printf '%s\n' "$errors" | grep -vE '^FAILED: ' | head -n 9 | while IFS= read -r line; do
  echo "::error title=$title::$(printf '%s' "$line" | cut -c1-900 | escape)"
done
# ... plus one combined annotation carrying the first errors in order.
echo "::error title=$title ($count error lines)::$(printf '%s\n' "$errors" | head -n 80 | cut -c1-400 | escape)"

step_summary "### $title: $count error lines"
step_summary '```'
step_summary "$errors"
step_summary '```'
