#!/usr/bin/env bash
# Reproduces the push-file-restrictions split locally:
#   * a change under projects/ is accepted
#   * a change under tactical/ is rejected
#
# This is an emulation of GitHub's file_path_restriction rule. GitHub
# refuses to create push rules on user-owned repositories (see
# rulesets/README.md), so the native control cannot be applied here.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

BARE="$WORK/lab.git"
git clone --bare "$ROOT" "$BARE" >/dev/null 2>&1

cp "$ROOT/lab/pre-receive.sh" "$BARE/hooks/pre-receive"
cp "$ROOT/lab/path_guard.py" "$BARE/hooks/path_guard.py"
cp "$ROOT/rulesets/push-file-restrictions.json" "$BARE/hooks/path-ruleset.json"
chmod +x "$BARE/hooks/pre-receive"

git clone "$BARE" "$WORK/wc" >/dev/null 2>&1
cd "$WORK/wc"
git config user.email "lab@example.invalid"
git config user.name "lab"
git checkout -q -b feature/test

echo "# probe" >> projects/poc/main.tf
git commit -qam "touch projects/poc"
if git push -q origin feature/test 2>"$WORK/projects.err"; then
  echo "PASS  projects/** push accepted (unrestricted path)"
else
  echo "FAIL  projects/** push was blocked"
  cat "$WORK/projects.err"
  exit 1
fi

echo "# probe" >> tactical/global_terraform_pipeline.yaml
git commit -qam "touch tactical"
if git push -q origin feature/test 2>"$WORK/tactical.err"; then
  echo "FAIL  tactical/ push was accepted (restricted path)"
  exit 1
else
  echo "PASS  tactical/ push rejected (restricted path)"
  sed 's/^/      /' "$WORK/tactical.err"
fi
