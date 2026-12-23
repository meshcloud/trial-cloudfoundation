#!/usr/bin/env bash
# Loads credentials from Vault into env vars.
# Requires a Vault port-forward to localhost:8200.
vaultSecret=$(vault kv get -format=json -address="http://localhost:8200" concourse/meshstack-dev/trial-cloudfoundation)
vaultEnv=$(jq -r '.data.data | to_entries[] | "\(.key)='\''\(.value)'\''"' <<<"${vaultSecret}")
set -a
eval "${vaultEnv}"
set +a
unset vaultSecret vaultEnv
