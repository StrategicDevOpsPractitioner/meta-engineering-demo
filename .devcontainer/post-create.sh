#!/usr/bin/env bash
# Runs once when the Codespace (or dev container) is created.
# Installs the tools the dev container features don't cover, then warms the caches.
set -euo pipefail

ACTIONLINT_VERSION="1.7.12"
SHELLCHECK_VERSION="0.12.0" # Pinned so every codespace reports the same findings

echo "==> Installing jq"
sudo apt-get update -qq
sudo apt-get install -y -qq jq xz-utils > /dev/null

echo "==> Installing ShellCheck ${SHELLCHECK_VERSION}"
curl -fsSL "https://github.com/koalaman/shellcheck/releases/download/v${SHELLCHECK_VERSION}/shellcheck-v${SHELLCHECK_VERSION}.linux.x86_64.tar.xz" \
  | sudo tar -xJ -C /usr/local/bin --strip-components=1 "shellcheck-v${SHELLCHECK_VERSION}/shellcheck"

echo "==> Installing actionlint ${ACTIONLINT_VERSION}"
curl -fsSL "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_linux_amd64.tar.gz" \
  | sudo tar -xz -C /usr/local/bin actionlint

echo "==> Downloading the TFLint AWS ruleset"
# Codespaces provides GITHUB_TOKEN, which avoids GitHub API rate limits here.
(cd terraform && tflint --init --config=../.tflint.hcl)

echo "==> Downloading Go modules for the smoke tests"
(cd tests/Go && go mod download)

echo
echo "Tool versions:"
terraform version | sed -n 1p
tflint --version | sed -n 1p
echo "checkov $(checkov --version)"
actionlint -version | sed -n 1p
shellcheck --version | sed -n 2p
go version
aws --version
gh --version | sed -n 1p
echo
echo "All set. Run scripts/local-checks.sh to check everything works."
