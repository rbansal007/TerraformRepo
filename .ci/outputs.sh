#!/bin/sh
# Reads the current outputs of the upstream workspace from the TFE API.
# Uses the run's own token (TF_TOKEN_<host>) and address (ATLAS_ADDRESS),
# which TFE sets in every remote run. On any non-200 response it prints
# only the API response body.
set -eu
WORKSPACE=outputs-producer
ORG=${TFC_WORKSPACE_SLUG%%/*}
TOKEN=$(env | sed -n 's/^TF_TOKEN_[^=]*=//p' | head -n1)
API=${ATLAS_ADDRESS%/}/api/v2

get() {
  R=$(curl -sS -w '\n%{http_code}' -H "Authorization: Bearer $TOKEN" "$1")
  BODY=$(printf '%s' "$R" | sed '$d')
  CODE=$(printf '%s' "$R" | tail -n1)
  if [ "$CODE" != 200 ]; then
    printf '%s\n' "$BODY" >&2
    exit 1
  fi
}

get "$API/organizations/$ORG/workspaces/$WORKSPACE"
WS=$(printf '%s' "$BODY" | sed -E 's/^\{"data":\{"id":"(ws-[A-Za-z0-9]+)".*/\1/')

get "$API/workspaces/$WS/current-state-version-outputs"
printf '{"body":"%s"}' "$(printf '%s' "$BODY" | sed 's/\\/\\\\/g; s/"/\\"/g')"
