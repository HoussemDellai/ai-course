# Foundry models through Azure AI Gateway

Terraform provisions Microsoft Foundry model deployments and publishes them through a standalone **Azure AI Gateway**. Applications use one gateway API key; the gateway authenticates to Foundry with its system-assigned managed identity rather than a backend API key.

![Architecture: applications call Azure AI Gateway, which routes to Claude and GPT in Microsoft Foundry using managed identity](images/architecture.svg)

## Architecture

The resource group contains an `AIServices` Foundry account, Claude Opus 5.5 and GPT Astra 6.2 deployments, and an AI Gateway (`Microsoft.ApiManagement/aigateways`). The gateway's service-provided `default` workspace contains a Foundry model provider, two backend model registrations and two callable aliases. An API key named `llm-app` grants callers runtime access.

Requests arrive over public HTTPS. The gateway validates the caller's key, resolves the requested alias, and forwards the request to Foundry using a managed-identity token for `https://cognitiveservices.azure.com/`. Its identity has **Foundry User** (role ID `53ca6127-db72-4b80-b1b0-d745d6d5456d`) on the Foundry account. Foundry local/key authentication is disabled. The response returns through the gateway.

The diagram's application and dashboard are clients, not additional Terraform resources. No dedicated Application Insights, Log Analytics, private endpoints or gateway governance policies are configured.

## Terraform files

| File             | Responsibility                                                                         |
| ---------------- | -------------------------------------------------------------------------------------- |
| `providers.tf` | Terraform/provider requirements, provider configuration and current Azure principal    |
| `rg.tf`        | Resource group, unique naming suffix and shared locals                                 |
| `foundry.tf`   | Foundry account and its managed identity                                               |
| `llm.tf`       | Explicit Claude (AzAPI) and GPT (AzureRM) deployments with literal model settings         |
| `aigateway.tf` | Gateway, Foundry access assignment, model provider, registrations, aliases and API key |
| `outputs.tf`   | Runtime URLs, aliases, key retrieval command and dashboard links                       |
| `variables.tf` | Subscription, region, API key name and Anthropic provider metadata                     |

All `.tf` files form one root module. Each Foundry model, gateway model registration and alias has its own resource, without `for_each` or model lookup locals. GPT uses `azurerm_cognitive_deployment`; Claude retains `azapi_resource` because AzureRM does not expose the required `modelProviderData` property.

## Configuration

Defaults target subscription `09c0b1c7-d15c-479f-aca3-6d0f53d89e81`, resource group `rg-aigateway-foundry-llm`, and region `swedencentral`.

| Model           | Foundry model ID / version         | Deployment name     | Gateway alias       | SKU / capacity       |
| --------------- | ---------------------------------- | ------------------- | ------------------- | -------------------- |
| Claude Opus 5.5 | `claude-opus-5-5` / `2`        | `claude-opus-5-5` | `claude-opus-5-5` | GlobalStandard / 50  |
| GPT Astra 6.2   | `gpt-6.2-astra` / `2026-11-17` | `gpt-6.2-astra`   | `gpt-6-2-astra`   | GlobalStandard / 100 |

These are deployment capacity units, not request token limits. Claude capacity was reduced to fit the available subscription quota. Model availability, quota and commercial access depend on region and subscription; inference and service usage can incur charges.

Edit deployment names, model versions, SKUs and capacities directly in `llm.tf`. Gateway aliases and supported endpoints are literal values in `aigateway.tf`; registrations reference the deployment resources directly. The previous `models` variable and model lookup locals have been removed, so remove any `models` overrides from local `.tfvars` files or `TF_VAR_models`. Shared naming and URL locals remain unchanged.

**Before a new deployment**, replace the placeholder `anthropic_provider_data` (`technology`, `Contoso`, `FR`) with accurate organization details. Do not submit fictitious metadata. Use a local `.tfvars` file, kept out of version control, or `TF_VAR_anthropic_provider_data`. The `2025-10-01-preview` deployments API accepts the required Anthropic metadata. The gateway uses management API `2026-11-01`.

## Existing deployment state migration

If your state contains the previous `azapi_resource.deployment` instances, migrate it **before applying this configuration**. Securely back up the state first; it contains the gateway API key.

Claude's address change to `azapi_resource.claude_opus_5_5` and the gateway registration/alias address changes are handled automatically by `moved` blocks. GPT changes provider/resource type, so record its existing Azure deployment resource ID, remove only its old state binding, and import that same deployment:

```powershell
# Record the id attribute before removing the old state binding.
terraform state show 'azapi_resource.deployment[\"gpt-6-2-astra\"]'
terraform state rm 'azapi_resource.deployment[\"gpt-6-2-astra\"]'
terraform import azurerm_cognitive_deployment.gpt_6_2_astra '<existing-GPT-deployment-resource-ID>'
terraform plan -out=tfplan
```

The escaped quotes above are for Terraform's Windows PowerShell command-line parsing. State removal does not delete the Azure deployment. If import fails, resolve the error and retry import before any apply. Review the plan and stop if either deployment would be destroyed or replaced. Fresh deployments do not need these migration commands.

## Deploy

Prerequisites: [Terraform 1.5 or later](https://developer.hashicorp.com/terraform/install), [Azure CLI 2.75 or later](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli), and the [AI Gateway CLI extension](https://learn.microsoft.com/en-us/azure/ai-gateway/get-started-cli#install-the-extension) must already be installed. You also need access to the target subscription, model quota/availability, and permission to create resources and role assignments. Register `Microsoft.CognitiveServices` and `Microsoft.ApiManagement` if necessary.

Install the AI Gateway CLI extension with Microsoft's installer (it is not currently in the standard extension index):

```powershell
# Review the installer linked in the documentation before execution.
irm https://aka.ms/aigateway-cli-install-ps | iex
az aigateway version
az login
```

From this directory:

```powershell
terraform init
terraform plan -out=tfplan
terraform apply tfplan
terraform output
```

Serial operations avoid concurrent updates to the Foundry account. For the already-deployed environment, keep the existing local Terraform state; starting from a fresh state is not a way to manage those existing resources. Import them or securely migrate the state before using another checkout. State and saved plans are ignored by Git; use a secured remote backend for shared operations.

## Connect to the models

Read the actual hostname from `terraform output -raw ai_gateway_url`. Use `openai_base_url` or `anthropic_base_url` rather than guessing the generated hostname.

Retrieve the runtime key from the sensitive Terraform output:

```powershell
$key = terraform output -raw api_key
```

The key is generated by the service and **stored in Terraform state**. The output is marked sensitive, but `-raw`, `-json`, state files and saved plans can expose its value. Restrict access to state and plans and use an encrypted remote backend for shared operations. After rotating the key, run `terraform apply -refresh-only` to refresh the stored output. `terraform output -raw api_key_command` provides an alternative command for reading the current key directly from Azure.

GPT uses the OpenAI-compatible route:

```powershell
$body = @{
  model = "gpt-6-2-astra"
  messages = @(@{ role = "user"; content = "Say hello." })
} | ConvertTo-Json -Depth 5
Invoke-RestMethod `
  -Uri "$(terraform output -raw openai_base_url)/v1/chat/completions" `
  -Method Post -Headers @{ Authorization = "Bearer $key" } `
  -ContentType "application/json" -Body $body
```

Claude uses the Anthropic Messages route:

```powershell
$body = @{
  model = "claude-opus-5-5"
  max_tokens = 100
  messages = @(@{ role = "user"; content = "Say hello." })
} | ConvertTo-Json -Depth 5
Invoke-RestMethod `
  -Uri "$(terraform output -raw anthropic_base_url)/v1/messages" `
  -Method Post `
  -Headers @{ Authorization = "Bearer $key"; "anthropic-version" = "2023-06-01" } `
  -ContentType "application/json" -Body $body
Remove-Variable key
```

The gateway accepts `Authorization: Bearer <gateway-key>` on both routes. Do not assume the Anthropic SDK's default `x-api-key` header works for gateway authentication; configure the gateway-supported header. GPT also registers `/openai/v1/responses`; backend support for an operation is still required.

## Live model test notebook

Azure CLI, Terraform and the AI Gateway CLI extension must already be installed (links above), and Azure CLI must be authenticated. From this directory, create a Python virtual environment and register it as a notebook kernel:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install ipykernel
.\.venv\Scripts\python.exe -m ipykernel install --user --name aigateway-foundry-llm --display-name "Python (AI Gateway Foundry)"
```

On macOS or Linux, use `.venv/bin/python` instead of `.\.venv\Scripts\python.exe` in the last two commands.

Open `test_model.ipynb` in a notebook editor such as VS Code or Jupyter, select **Python (AI Gateway Foundry)** as its kernel, and run it from this directory. Run the notebook's install cell to install the [OpenAI SDK](https://github.com/openai/openai-python) and [Anthropic SDK](https://github.com/anthropics/anthropic-sdk-python) into that environment.

The notebook reads gateway URLs and the sensitive API key from Terraform outputs. For an existing deployment, run `terraform apply -refresh-only` after adding the new output. It queries Astra 6.2 using `OpenAI.responses.create`, and queries Claude Opus 5.5 using the native Anthropic Messages SDK. Both responses are checked. Both calls incur inference charges. The key is stored in Terraform state, is not printed by the notebook, and should not be saved in notebook outputs. Restart the kernel after use.

## Dashboard access

Open [AI Gateway console](https://ai.gateway.azure.com) and sign in with an Azure identity that has access to the subscription/gateway. Select `rg-aigateway-foundry-llm` and the deployed gateway. The runtime API key is not a dashboard sign-in credential.

`terraform output -raw dashboard_portal_url` gives the Azure portal resource link. `terraform output -raw ai_gateway_console` gives the console URL. The configuration does not grant extra human-user access; Azure RBAC for your signed-in identity controls dashboard access.

## Cleanup

Run `terraform plan -destroy` to review removal, then `terraform destroy` using the same state and variables. This deletes the resource group and all resources managed by this module, including both model deployments and the gateway key.

## References and diagram icons

- [AI Gateway documentation](https://ai.gateway.azure.com/docs)
- [CLI installation and quickstart](https://learn.microsoft.com/en-us/azure/ai-gateway/get-started-cli)
- [Terraform gateway labs](https://azure.github.io/aigateway/labs/02-first-model-call/)
- [Official Azure architecture icons and usage terms](https://learn.microsoft.com/en-us/azure/architecture/icons/)

The diagram embeds unmodified Microsoft Azure SVG icons from the official V25 pack: AI Gateway, Microsoft Foundry, Foundry Models, Managed Identities and Resource Groups. Microsoft permits their use in architectural diagrams, training materials and documentation; all other rights remain with Microsoft.
