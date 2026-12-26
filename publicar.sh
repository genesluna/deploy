#!/usr/bin/env bash
# Abre o túnel até o Nomad, troca a identidade do workflow por um acesso curto e publica o job.
set -euo pipefail
job=$1
umask 077
pasta=$(mktemp -d)
fechar() { ssh -S "$pasta/tunel" -O exit deploy 2>/dev/null || true; rm -rf "$pasta"; }
trap fechar EXIT

printf '%s\n' "$DEPLOY_CHAVE_SSH" > "$pasta/chave"
printf '%s\n' "$DEPLOY_SERVIDOR" > "$pasta/known_hosts"
servidor=$(awk '!/^#/ && NF { print $1; exit }' "$pasta/known_hosts")
[ -n "${GITHUB_ACTIONS:-}" ] && echo "::add-mask::$servidor"

ssh -f -N -M -S "$pasta/tunel" -i "$pasta/chave" -L 127.0.0.1:14646:127.0.0.1:4646 \
  -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=20 -o ExitOnForwardFailure=yes -o ServerAliveInterval=15 \
  -o StrictHostKeyChecking=yes -o UserKnownHostsFile="$pasta/known_hosts" "deploy@$servidor"
export NOMAD_ADDR=http://127.0.0.1:14646

# O GitHub assina de qual repositório e branch este workflow veio.
if [ -z "${IDENTIDADE:-}" ]; then
  : "${ACTIONS_ID_TOKEN_REQUEST_URL:?o workflow precisa de "permissions: id-token: write"}"
  IDENTIDADE=$(curl -fsS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" \
    "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=my-infra" | jq -r .value)
fi
resposta=$(jq -n --arg t "$IDENTIDADE" '{AuthMethodName: "github", LoginToken: $t}' \
  | curl -sS -X POST --data-binary @- "$NOMAD_ADDR/v1/acl/login")
NOMAD_TOKEN=$(jq -r '.SecretID // empty' <<<"$resposta" 2>/dev/null || true)
[ -n "$NOMAD_TOKEN" ] || { echo "O servidor recusou este repositório ou branch: $resposta" >&2; exit 1; }
[ -n "${GITHUB_ACTIONS:-}" ] && echo "::add-mask::$NOMAD_TOKEN"
export NOMAD_TOKEN

nomad job run "$job"
