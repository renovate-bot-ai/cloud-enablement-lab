#!/usr/bin/env bash
# Discover Terraform project roots that changed relative to the base branch.
#
# Cloud Build invokes this with the base branch as $1. Keeping the shell
# logic in a file avoids Cloud Build interpreting shell variables as
# substitution templates.
set -euo pipefail

BASE_BRANCH="${1:-main}"
cd /workspace
: > changed_dirs.txt

BASE=""
if [ -d .git ]; then
  git config --global --add safe.directory /workspace
  if git fetch --depth=200 origin "$BASE_BRANCH" >/dev/null 2>&1; then
    BASE=$(git merge-base HEAD "origin/$BASE_BRANCH" 2>/dev/null || true)
  fi
fi

if [ -n "$BASE" ]; then
  echo "Diffing project roots against $BASE"
  git diff --name-only "$BASE"...HEAD -- projects \
    | xargs -r -n1 dirname | sort -u \
    | while read -r d; do
        if [ -f "$d/versions.tf" ]; then echo "$d"; fi
      done \
    | tee changed_dirs.txt || true
else
  echo "No git history available - discovering all project roots"
  find projects -name versions.tf -not -path '*/.terraform/*' -printf '%h\n' \
    | sort -u | tee changed_dirs.txt || true
fi

echo "Discovered roots:"
cat changed_dirs.txt
