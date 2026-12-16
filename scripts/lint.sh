#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

if command -v tflint >/dev/null 2>&1; then
  lint_bin="$(command -v tflint)"
elif [[ -x "$repo_root/.tools/bin/tflint" ]]; then
  lint_bin="$repo_root/.tools/bin/tflint"
else
  echo "Install TFLint $(cat .tflint-version), then rerun this command." >&2
  exit 1
fi

expected_version="$(cat .tflint-version)"
actual_version="$("$lint_bin" --version)"
if [[ "$actual_version" != "TFLint version ${expected_version}"* ]]; then
  echo "Expected TFLint ${expected_version}; found ${actual_version}." >&2
  exit 1
fi

# Keep downloaded plugins local and ignored; no user-level configuration needed.
export TFLINT_PLUGIN_DIR="$repo_root/.tools/tflint-plugins"
config="$repo_root/.tflint.hcl"
"$lint_bin" --init --config="$config"

for environment in dev stage prod; do
  echo "Linting root configuration with ${environment}.tfvars"
  "$lint_bin" --chdir=terrafform --config="$config" --format=compact \
    --var-file="envs/${environment}.tfvars"
done

for module in terrafform/modules/*; do
  [[ -d "$module" ]] || continue
  echo "Linting ${module}"
  lint_flags=()
  # Only ECS remains a scaffold. Network and root use all recommended rules.
  if [[ "$module" == "terrafform/modules/ecs-service" ]]; then
    lint_flags+=(--disable-rule=terraform_unused_declarations)
  fi
  "$lint_bin" --chdir="$module" --config="$config" --format=compact "${lint_flags[@]}"
done
