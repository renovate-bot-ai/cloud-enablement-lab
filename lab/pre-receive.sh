#!/usr/bin/env bash
# Local emulation of a GitHub push ruleset (file_path_restriction).
# Installed as <bare>/.git/hooks/pre-receive by verify_push_restrictions.sh.
#
# GitHub evaluates the files changed by the commits being pushed, not the
# entire tree of the destination ref. A new branch that points at an
# already-known commit therefore introduces no changes.
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
RULESET="${HOOK_DIR}/path-ruleset.json"
CHANGED="$(mktemp)"
COMMITS="$(mktemp)"
status=0

commit_files() {
  local commit="$1"
  git diff-tree --no-commit-id --name-only -r "$commit" >> "$CHANGED"
}

while read -r old new ref; do
  [ -z "${ref:-}" ] && continue
  case "$new" in
    0000000000000000000000000000000000000000) continue ;;
  esac

  : > "$CHANGED"
  if [ "$old" = "0000000000000000000000000000000000000000" ]; then
    # New ref: only commits not already reachable from another ref.
    git rev-list "$new" --not --all > "$COMMITS"
  else
    git rev-list "$old..$new" > "$COMMITS"
  fi

  while read -r commit; do
    [ -n "$commit" ] && commit_files "$commit"
  done < "$COMMITS"

  sort -u -o "$CHANGED" "$CHANGED"
  if ! python3 "${HOOK_DIR}/path_guard.py" "$RULESET" "$CHANGED"; then
    echo "error: push rejected for ${ref}" >&2
    status=1
  fi
done

rm -f "$CHANGED" "$COMMITS"
exit "$status"
