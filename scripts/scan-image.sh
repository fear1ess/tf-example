#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: bash scripts/scan-image.sh IMAGE [REPORT.json]" >&2
  exit 2
fi

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

if command -v trivy >/dev/null 2>&1; then
  trivy_bin="$(command -v trivy)"
elif [[ -x "$repo_root/.tools/bin/trivy" ]]; then
  trivy_bin="$repo_root/.tools/bin/trivy"
else
  echo "Install Trivy $(cat .trivy-version) before scanning." >&2
  exit 1
fi

expected_version="$(cat .trivy-version)"
actual_version="$("$trivy_bin" --version)"
if [[ "$actual_version" != "Version: ${expected_version}"* ]]; then
  echo "Expected Trivy ${expected_version}; found ${actual_version}." >&2
  exit 1
fi

report="${2:-.tools/reports/trivy.json}"
mkdir -p -- "$(dirname -- "$report")"

# Scan the already-built local image. No remote image fallback, ignored CVEs,
# skipped DB updates, or ignore-unfixed bypass. Errors and HIGH/CRITICAL fail.
"$trivy_bin" image --image-src docker --scanners vuln \
  --severity HIGH,CRITICAL --ignore-unfixed=false --ignorefile /dev/null \
  --exit-code 1 --timeout 10m --format json --output "$report" "$1"
echo "Trivy vulnerability gate passed; report: $report"
