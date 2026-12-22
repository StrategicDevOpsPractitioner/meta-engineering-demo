#!/usr/bin/env bash
# IDP utility: refresh the short-lived credentials the smoke tests use.
#
# SOURCE this script (do not execute it), so the refreshed values reach the
# commands that run after it in the same step:
#
#   source scripts/idp-refresh-vault-token.sh
#
# What it refreshes:
#   1. AWS: always. Asks GitHub for a fresh OIDC token and swaps it for new AWS
#      credentials for AWS_ROLE_ARN (needs `id-token: write` on the job).
#   2. Vault: only when VAULT_ADDR and VAULT_ROLE are set. Logs in to Vault's
#      JWT auth method with the same GitHub OIDC token and exports VAULT_TOKEN.
#
# Required environment:
#   AWS_ROLE_ARN   Role to re-assume (the workflow passes the staging deployer role)
#   AWS_REGION     Region for STS
# Optional environment:
#   VAULT_ADDR     e.g. https://vault.example.com
#   VAULT_ROLE     Vault JWT auth role bound to this repository
#   VAULT_AUTH_PATH  JWT auth mount path (default: jwt)

_idp_fail() {
  echo "::error::$*" >&2
  return 1
}

_idp_oidc_token() {
  # $1 = audience
  if [ -z "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ] || [ -z "${ACTIONS_ID_TOKEN_REQUEST_TOKEN:-}" ]; then
    _idp_fail "No GitHub OIDC token available. Give the job 'permissions: id-token: write'."
    return 1
  fi
  curl --fail --silent --show-error --max-time 30 \
    -H "Authorization: bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
    "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=$1" | jq -r '.value'
}

_idp_refresh_aws() {
  [ -n "${AWS_ROLE_ARN:-}" ] || { _idp_fail "AWS_ROLE_ARN is not set."; return 1; }
  local jwt creds
  jwt=$(_idp_oidc_token "sts.amazonaws.com") || return 1
  creds=$(aws sts assume-role-with-web-identity \
    --role-arn "$AWS_ROLE_ARN" \
    --role-session-name "smoke-test-refresh-${GITHUB_RUN_ID:-local}" \
    --web-identity-token "$jwt" \
    --duration-seconds 3600 \
    --output json) || { _idp_fail "Could not re-assume ${AWS_ROLE_ARN}."; return 1; }

  AWS_ACCESS_KEY_ID=$(jq -r '.Credentials.AccessKeyId' <<<"$creds")
  AWS_SECRET_ACCESS_KEY=$(jq -r '.Credentials.SecretAccessKey' <<<"$creds")
  AWS_SESSION_TOKEN=$(jq -r '.Credentials.SessionToken' <<<"$creds")
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
  echo "::add-mask::${AWS_SECRET_ACCESS_KEY}"
  echo "::add-mask::${AWS_SESSION_TOKEN}"
  echo "AWS credentials refreshed for ${AWS_ROLE_ARN}."
}

_idp_refresh_vault() {
  if [ -z "${VAULT_ADDR:-}" ] || [ -z "${VAULT_ROLE:-}" ]; then
    echo "VAULT_ADDR or VAULT_ROLE not set; skipping the Vault token refresh."
    return 0
  fi
  local jwt body
  jwt=$(_idp_oidc_token "${VAULT_ADDR}") || return 1
  body=$(jq -n --arg role "$VAULT_ROLE" --arg jwt "$jwt" '{role: $role, jwt: $jwt}')
  VAULT_TOKEN=$(curl --fail --silent --show-error --max-time 30 \
    --data "$body" \
    "${VAULT_ADDR%/}/v1/auth/${VAULT_AUTH_PATH:-jwt}/login" | jq -r '.auth.client_token') \
    || { _idp_fail "Vault login failed."; return 1; }
  if [ -z "$VAULT_TOKEN" ] || [ "$VAULT_TOKEN" = "null" ]; then
    _idp_fail "Vault returned no token."
    return 1
  fi
  export VAULT_TOKEN
  echo "::add-mask::${VAULT_TOKEN}"
  echo "Vault token refreshed."
}

_idp_refresh_aws && _idp_refresh_vault
