#!/usr/bin/env bash
# Run every check that does not need AWS, GitHub or an API key.
# Usage: scripts/local-checks.sh   (from the repository root)
#
# Needs on your PATH: actionlint, shellcheck, terraform (1.10+), tflint, checkov, go, jq.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1
failures=0

check_mcp_json() {
  local f
  for f in .github/mcp/*.json; do
    jq empty "$f" || return 1
  done
}

run() {
  local name="$1"; shift
  echo "==> ${name}"
  if "$@"; then
    echo "    PASS"
  else
    echo "    FAIL"
    failures=$((failures + 1))
  fi
}

run "actionlint (workflows)"         actionlint .github/workflows/*.yml
run "shellcheck (scripts)"           shellcheck -x scripts/*.sh
run "JSON (MCP configs)"             check_mcp_json
run "terraform fmt"                  terraform fmt -check -recursive terraform/ bootstrap/
run "terraform validate (network)"   bash -c 'terraform -chdir=terraform init -backend=false -input=false >/dev/null && terraform -chdir=terraform validate'
run "terraform validate (bootstrap)" bash -c 'terraform -chdir=bootstrap/aws init -backend=false -input=false >/dev/null && terraform -chdir=bootstrap/aws validate'
run "tflint (network)"               bash -c 'cd terraform && tflint --init --config=../.tflint.hcl >/dev/null && tflint --config=../.tflint.hcl'
run "checkov (network)"              checkov -d terraform/ --config-file .checkov.yaml
run "checkov (bootstrap)"            checkov -d bootstrap/aws --config-file .checkov.yaml
run "go vet + compile (smoke tests)" bash -c 'cd tests/Go && go vet ./... && go test -c -o /dev/null .'

echo
if [ "$failures" -eq 0 ]; then
  echo "All local checks passed."
else
  echo "${failures} check(s) failed."
  exit 1
fi
