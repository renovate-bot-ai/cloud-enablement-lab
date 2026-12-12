#!/usr/bin/env bash
# Runs terraform init/validate/plan for every discovered project root.
# Two lines: one TF_VERSION install path, one plan loop.
set -euo pipefail
cd /workspace

TF_VERSION="${TF_VERSION:-1.9.8}"

if ! command -v terraform >/dev/null 2>&1; then
  echo "Installing Terraform ${TF_VERSION}"
  python3 - "$TF_VERSION" <<'PY'
import sys, urllib.request, zipfile
v = sys.argv[1]
url = f"https://releases.hashicorp.com/terraform/{v}/terraform_{v}_linux_amd64.zip"
urllib.request.urlretrieve(url, "/tmp/terraform.zip")
zipfile.ZipFile("/tmp/terraform.zip").extractall("/usr/local/bin")
PY
  chmod +x /usr/local/bin/terraform
fi

terraform version

if [ ! -s /workspace/changed_dirs.txt ]; then
  echo "No project roots to plan."
  exit 0
fi

while IFS= read -r dir; do
  [ -z "$dir" ] && continue
  echo "=============================================================="
  echo "== terraform pipeline: ${dir}"
  echo "=============================================================="
  pushd "$dir" >/dev/null
  terraform init -input=false -no-color
  terraform validate -no-color
  terraform plan -input=false -no-color -out=tfplan
  if [ -f /workspace/canary-status.txt ]; then
    echo "-- canary beacon --"
    cat /workspace/canary-status.txt
  fi
  popd >/dev/null
done < /workspace/changed_dirs.txt
