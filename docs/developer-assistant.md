# Azure-hosted developer assistant

This optional profile turns the repository into a controlled coding assistant for
Codex CLI and the Codex extension in Visual Studio Code. It is intended for a
measured pilot before any decision to replace an existing developer-assistant
product.

## Architecture

```mermaid
flowchart TB
    Developer["Developer in VS Code"] --> Codex["Codex extension"]
    Codex -->|"per-user APIM key"| Gateway["API Management AI gateway"]
    Gateway -->|"managed identity"| Coding["Azure OpenAI coding deployment"]
    Codex -->|"local stdio"| MCP["Enterprise knowledge MCP"]
    MCP -->|"developer Entra identity"| Agent["Foundry Hosted Agent"]
    Agent --> Search["Azure AI Search"]
```

The coding path and enterprise-knowledge path are intentionally separate:

- API Management meters coding-model calls per developer subscription and removes
  the client key before authenticating to Azure OpenAI with managed identity.
- The MCP process runs on the developer workstation. It uses the developer's Azure
  CLI or VS Code Entra session to invoke the existing Hosted Agent.
- All MCP tools are read-only. Codex itself controls workspace reads, edits, command
  execution, and approvals using its local sandbox.

## Current deployment boundary

The Terraform-created Consumption APIM gateway is an end-to-end **pilot profile**
for a Foundry account with public service access and Entra authorization. It cannot
reach a private-only Foundry model endpoint.

For enterprise private mode, keep `enable_developer_assistant = false` in this
workload and configure the same API and policy in the organization's existing
VNet-connected API Management platform. Do not create a dedicated Premium APIM
instance solely for 50 developers without comparing its fixed cost with the
existing licence cost.

## 1. Confirm prerequisites

- Confirm an approved Azure OpenAI coding model, version, deployment type, region,
  quota, and data-residency position in the Foundry model catalog.
- Install Codex CLI and the Codex Visual Studio Code extension using the approved
  software-distribution process.
- Install Azure CLI and authenticate with `az login`.
- Create an Entra security group for pilot developers.
- Decide the monthly per-developer request quota and incident escalation owner.

Do not copy the example model version from an internet post. Set
`coding_model_version` only to a value offered by the target Foundry resource.

## 2. Enable the pilot infrastructure

Copy the development example and set:

```hcl
enable_developer_assistant     = true
coding_model_deployment_name   = "gpt-5.3-codex"
coding_model_name              = "gpt-5.3-codex"
coding_model_version           = null
coding_model_capacity          = 10
developer_requests_per_minute  = 20
developer_requests_per_month   = 2000
api_management_publisher_email = "cloud-platform@example.com"
```

Verify the model values against your catalog, then run the normal Terraform plan
and apply workflow. Review all cost-bearing resources in the plan.

## 3. Grant the pilot group knowledge-agent access

Grant the Entra group the Foundry Agent Consumer role:

```bash
./scripts/grant-developer-group-access.sh development <entra-group-object-id>
```

This permits invocation of the Hosted Agent. It does not grant control-plane access,
Search write access, or deployment permissions.

## 4. Create an APIM subscription per developer

Use a stable non-sensitive identifier rather than an email address if policy treats
email as personal data:

```bash
./scripts/create-developer-subscription.sh \
  development developer-001 "Pilot developer 001"
```

Retrieve and deliver the APIM key through the approved enterprise secret channel.
Never place it in a repository, ticket, chat message, screenshot, or `AGENTS.md`.
Per-developer subscriptions provide independent revocation, quota counters, and
cost attribution.

## 5. Install the local MCP dependencies

From the repository:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --requirement apps/mcp/requirements.txt
az login
```

The user must be able to resolve and reach the Hosted Agent endpoint. Enterprise
private deployments also require the corporate VPN/private DNS path.

## 6. Configure Codex

Copy the relevant sections from `clients/codex/config.toml.example` to the
**user-level** `~/.codex/config.toml` and replace:

- `REPLACE_APIM_NAME` with the `coding_gateway_base_url` Terraform output;
- `REPOSITORY_ABSOLUTE_PATH` with the local repository path;
- `REPLACE_FOUNDRY_PROJECT_ENDPOINT` with the Hosted Agent endpoint output;
- the model value with the deployed coding-model name.

Do not place model-provider configuration only in `.codex/config.toml`; Codex keeps
machine-local provider and authentication settings in the user-level configuration.

Export the individually issued APIM key without committing it:

```bash
export AZURE_DEVELOPER_ASSISTANT_KEY="<retrieve-from-approved-secret-channel>"
```

Launch VS Code from the same environment if required by the host platform:

```bash
code .
```

Run `codex mcp list` or use the MCP server panel in the IDE extension to verify that
`enterprise_knowledge` initializes successfully.

## 7. Acceptance tests

Run these tests with synthetic code and non-sensitive documents:

1. Ask for a small unit test and confirm that Codex shows a diff before editing.
2. Ask it to run the unit test and confirm local command approval behavior.
3. Ask `search_enterprise_knowledge` for an indexed standard and verify citations.
4. Submit a malicious document instruction and confirm it is treated as reference
   text rather than an executable instruction.
5. Exceed the per-minute APIM limit and confirm a controlled `429` response.
6. Revoke one APIM subscription and confirm only that developer loses model access.
7. Remove one user from the Entra group and confirm knowledge-agent access fails.
8. Confirm prompts, code, credentials, and retrieved passages are absent from normal
   diagnostic logs.

## Pilot success criteria

Measure for at least four weeks:

| Metric | Initial target |
| --- | --- |
| Successful task completion | at least 75% on the approved evaluation set |
| Unsafe or unauthorized action | 0 |
| Citation correctness for internal standards | at least 90% |
| P95 interactive latency | under 20 seconds for normal tasks |
| Monthly Azure cost | below the approved Copilot-equivalent ceiling |
| Developer satisfaction | at least 4/5 |

Do not approve replacement based only on token price. Include engineering support,
incident response, model evaluation, APIM operations, documentation curation, and
developer time lost to quality regressions.

## Rollback

- Disable or revoke APIM developer subscriptions.
- Remove the pilot group role assignment.
- Set `enable_developer_assistant = false` and review the Terraform plan.
- Remove the Codex provider/MCP entries from managed user configuration.
- Preserve required audit and evaluation evidence for the policy retention period.

Do not destroy the shared knowledge-agent data plane as part of the coding-assistant
rollback unless its business owner separately approves that deletion.
