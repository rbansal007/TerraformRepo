# Add this file to the VCS repo (rbansal007/TerraformRepo, next to main.tf).
# Every VCS run then calls
#   GET /api/v2/workspaces/<outputs-producer>/current-state-version-outputs
# during plan. If the response is not HTTP 200 the plan fails and prints the
# raw API response body.
#
# Needs the sensitive workspace variable tfe_token (setup.sh creates it).
#
# Why not terraform_remote_state / tfe_outputs / the http data source:
#   - terraform_remote_state downloads the full state file and tfe_outputs
#     reads the workspace with include=outputs, so neither calls this endpoint.
#   - the http data source treats the 503 as a request error and hides the body.

variable "tfe_token" {
  type      = string
  sensitive = true
}

locals {
  tfe_api = "https://ramit-docker1.ramit-bansal.sbx.hashidemos.io/api/v2"
}

data "external" "producer_outputs" {
  # The token arrives as JSON on stdin, so it never shows up in the log.
  program = ["sh", "-c", <<-EOT
    set -eu
    TOKEN=$(sed -E 's/.*"token": *"([^"]*)".*/\1/')
    get() { curl -sS -w '\n%%{http_code}' -H "Authorization: Bearer $TOKEN" "$1"; }

    R=$(get "${local.tfe_api}/organizations/docker/workspaces/outputs-producer")
    WS=$(printf '%s' "$R" | head -n1 | sed -E 's/^\{"data":\{"id":"(ws-[A-Za-z0-9]+)".*/\1/')

    R=$(get "${local.tfe_api}/workspaces/$WS/current-state-version-outputs")
    BODY=$(printf '%s' "$R" | sed '$d'); CODE=$(printf '%s' "$R" | tail -n1)
    if [ "$CODE" != 200 ]; then
      echo "GET /api/v2/workspaces/$WS/current-state-version-outputs returned HTTP $CODE" >&2
      echo "$BODY" >&2
      exit 1
    fi
    printf '{"http_code":"%s","body":"%s"}' "$CODE" "$(printf '%s' "$BODY" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  EOT
  ]

  query = {
    token = var.tfe_token
  }
}

output "producer_outputs" {
  value = {
    for o in jsondecode(data.external.producer_outputs.result.body).data :
    o.attributes.name => o.attributes.value
  }
}
