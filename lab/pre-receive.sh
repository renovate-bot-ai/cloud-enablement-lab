#!/usr/bin/env bash
# Local emulation of a GitHub push ruleset (file_path_restriction).
# Installed as <bare>/.git/hooks/pre-receive by verify_push_restrictions.sh.
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
RULESET="${HOOK_DIR}/path-ruleset.json"
CHANGED="$(mktemp)"
status=0

while read -r old new ref; do
  [ -z "${ref:-}" ] && continue
  case "$new" in
    0000000000000000000000000000000000000000) continue ;;
  esac
  if [ "$old" = "0000000000000000000000000000000000000000" ]; then
    git ls-tree -r --name-only "$new" > "$CHANGED"
  else
    git diff --name-only "$old" "$new" > "$CHANGED"
  fi
  if ! python3 "${HOOK_DIR}/path_guard.py" "$RULESET" "$CHANGED"; then
    echo "error: push rejected for ${ref}" >&2
    status=1
  fi
done

rm -f "$CHANGED"
exit "$status"
