#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 3 ]]; then
  echo "Usage: $0 <environment> <subscription-id> <display-name>" >&2
  exit 2
fi

ENVIRONMENT="$1"
DEVELOPER_SUBSCRIPTION_ID="$2"
DISPLAY_NAME="$3"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${REPO_ROOT}/infra/terraform"
TFVARS="environments/${ENVIRONMENT}.tfvars"

if [[ ! -f "${TF_DIR}/${TFVARS}" ]]; then
  echo "Terraform variables file not found: ${TF_DIR}/${TFVARS}" >&2
  exit 1
fi

RESOURCE_GROUP="$(terraform -chdir="${TF_DIR}" output -raw resource_group_name)"
APIM_NAME="$(terraform -chdir="${TF_DIR}" output -json coding_gateway_base_url | sed -E 's#^"https://([^.]+).*#\1#')"
PRODUCT_ID="$(terraform -chdir="${TF_DIR}" output -raw developer_assistant_product_id)"

az apim subscription create \
  --resource-group "${RESOURCE_GROUP}" \
  --service-name "${APIM_NAME}" \
  --subscription-id "${DEVELOPER_SUBSCRIPTION_ID}" \
  --display-name "${DISPLAY_NAME}" \
  --scope "/products/${PRODUCT_ID}" \
  --state active \
  --output none

echo "Created APIM subscription ${DEVELOPER_SUBSCRIPTION_ID}."
echo "Retrieve its key through the approved secret-delivery process; do not send it in chat or email."
