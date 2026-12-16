#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

terraform fmt -check -recursive

# Initialize local modules and providers without a state backend or AWS calls.
# First local run creates the provider lock file. CI requires that exact lock.
init_flags=(-backend=false -input=false)
if [[ "${CI:-false}" == "true" ]]; then
  if [[ ! -f terrafform/.terraform.lock.hcl ]]; then
    echo "Missing provider lock file. Run checks locally and commit it first." >&2
    exit 1
  fi
  init_flags+=(-lockfile=readonly)
fi

terraform -chdir=terrafform init "${init_flags[@]}"
terraform -chdir=terrafform validate
terraform -chdir=terrafform test
bash scripts/lint.sh
echo "Terraform validation, mocked network tests, and TFLint passed. No real AWS plan or apply was run."
