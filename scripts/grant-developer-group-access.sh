#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <environment> <entra-group-object-id>" >&2
  exit 2
fi

ENVIRONMENT="$1"
GROUP_OBJECT_ID="$2"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${REPO_ROOT}/infra/terraform"
TFVARS="environments/${ENVIRONMENT}.tfvars"

if [[ ! -f "${TF_DIR}/${TFVARS}" ]]; then
  echo "Terraform variables file not found: ${TF_DIR}/${TFVARS}" >&2
  exit 1
fi

PROJECT_ID="$(terraform -chdir="${TF_DIR}" output -raw foundry_project_id)"
ROLE_ID="/subscriptions/$(az account show --query id -o tsv)/providers/Microsoft.Authorization/roleDefinitions/eed3b665-ab3a-47b6-8f48-c9382fb1dad6"

az role assignment create \
  --assignee-object-id "${GROUP_OBJECT_ID}" \
  --assignee-principal-type Group \
  --role "${ROLE_ID}" \
  --scope "${PROJECT_ID}" \
  --output none

echo "Granted the developer group permission to invoke the Hosted Agent."
