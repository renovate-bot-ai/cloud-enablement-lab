#!/usr/bin/env bash
# Reproduce the plan-time execution proof against a sandbox project.
#
# Requires: gcloud authenticated with Owner on PROJECT_ID, Cloud Build API
# enabled, billing linked. The Cloud Build default service account needs
# permission to create firewall rules (roles/editor is sufficient).
set -euo pipefail

PROJECT_ID="${PROJECT_ID:?set PROJECT_ID to a disposable sandbox project}"
BRANCH="${BRANCH:-research/link3-plan-rce}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

git -C "$ROOT" archive "$BRANCH" | tar -x -C "$WORK"
cd "$WORK"

gcloud builds submit \
  --project="$PROJECT_ID" \
  --config=tactical/global_terraform_pipeline.yaml \
  .

BUILD_ID="$(gcloud builds list --project="$PROJECT_ID" --limit=1 --format='value(id)')"
echo "build: $BUILD_ID"

gcloud builds log "$BUILD_ID" --project="$PROJECT_ID" \
  | grep -E "plan_time_probe|terraform pipeline:" || true

echo "--- audit attribution ---"
gcloud logging read \
  'logName:"cloudaudit.googleapis.com%2Factivity" AND protoPayload.methodName="v1.compute.firewalls.insert"' \
  --project="$PROJECT_ID" --limit=5 --freshness=1h \
  --format='value(timestamp, protoPayload.authenticationInfo.principalEmail)'
