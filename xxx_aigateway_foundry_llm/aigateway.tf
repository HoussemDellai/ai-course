resource "azapi_resource" "gateway" {
  type      = "Microsoft.ApiManagement/aigateways@2026-11-01"
  name      = local.gateway_name
  parent_id = azurerm_resource_group.rg.id
  location  = azurerm_resource_group.rg.location

  identity {
    type = "SystemAssigned"
  }

  body = {
    properties = {}
  }

  response_export_values    = ["identity.principalId", "properties.frontend.defaultHostname"]
  schema_validation_enabled = false
}

resource "azurerm_role_assignment" "gateway_foundry_user" {
  scope              = azapi_resource.foundry.id
  role_definition_id = "/subscriptions/${var.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/53ca6127-db72-4b80-b1b0-d745d6d5456d"
  principal_id       = azapi_resource.gateway.output.identity.principalId
  principal_type     = "ServicePrincipal"
}

resource "azapi_resource" "provider" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders@2026-11-01"
  name      = local.foundry_name
  parent_id = local.workspace_id

  body = {
    properties = {
      modelProviderType = "Foundry"
      displayName       = local.foundry_name
      foundry = {
        endpoint    = { url = "${trimsuffix(azapi_resource.foundry.output.properties.endpoint, "/")}/" }
        resourceIds = [azapi_resource.foundry.id]
      }
      authentication = {
        managedIdentity = { resource = "https://cognitiveservices.azure.com/" }
      }
    }
  }

  schema_validation_enabled = false
  depends_on                = [azurerm_role_assignment.gateway_foundry_user]
}

resource "azapi_resource" "claude_opus_5_5_model" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders/models@2026-11-01"
  name      = "claude-opus-5-5"
  parent_id = azapi_resource.provider.id

  body = {
    properties = {
      displayName        = "claude-opus-5-5"
      supportedEndpoints = ["/anthropic/v1/messages"]
      deployment = {
        resourceId   = azapi_resource.claude_opus_5_5.id
        modelName    = azapi_resource.claude_opus_5_5.output.properties.model.name
        modelVersion = azapi_resource.claude_opus_5_5.output.properties.model.version
      }
    }
  }

  schema_validation_enabled = false
}

resource "azapi_resource" "gpt_6_2_astra_model" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders/models@2026-11-01"
  name      = "gpt-6-2-astra"
  parent_id = azapi_resource.provider.id

  body = {
    properties = {
      displayName        = "gpt-6-2-astra"
      supportedEndpoints = ["/openai/v1/chat/completions", "/openai/v1/responses"]
      deployment = {
        resourceId   = azurerm_cognitive_deployment.gpt_6_2_astra.id
        modelName    = azurerm_cognitive_deployment.gpt_6_2_astra.model[0].name
        modelVersion = azurerm_cognitive_deployment.gpt_6_2_astra.model[0].version
      }
    }
  }

  schema_validation_enabled = false
}

resource "azapi_resource" "claude_opus_5_5_alias" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/aliases@2026-11-01"
  name      = "claude-opus-5-5"
  parent_id = local.workspace_id

  body = {
    properties = {
      aliasName     = "claude-opus-5-5"
      backendModels = [{ resourceId = azapi_resource.claude_opus_5_5_model.id }]
    }
  }

  schema_validation_enabled = false
}

resource "azapi_resource" "gpt_6_2_astra_alias" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/aliases@2026-11-01"
  name      = "gpt-6-2-astra"
  parent_id = local.workspace_id

  body = {
    properties = {
      aliasName     = "gpt-6-2-astra"
      backendModels = [{ resourceId = azapi_resource.gpt_6_2_astra_model.id }]
    }
  }

  schema_validation_enabled = false
}

resource "azapi_resource" "api_key" {
  type      = "Microsoft.ApiManagement/aigateways/apiKeys@2026-11-01"
  name      = var.api_key_name
  parent_id = azapi_resource.gateway.id

  body = {
    properties = {
      displayName = var.api_key_name
    }
  }

  schema_validation_enabled = false
  depends_on                = [azapi_resource.claude_opus_5_5_alias, azapi_resource.gpt_6_2_astra_alias]
}

data "azapi_resource_action" "api_key_secrets" {
  type                             = "Microsoft.ApiManagement/aigateways/apiKeys@2026-11-01"
  resource_id                      = azapi_resource.api_key.id
  action                           = "listSecrets"
  method                           = "POST"
  sensitive_response_export_values = ["primaryKey"]
}

moved {
  from = azapi_resource.model["claude-opus-5-5"]
  to   = azapi_resource.claude_opus_5_5_model
}

moved {
  from = azapi_resource.model["gpt-6-2-astra"]
  to   = azapi_resource.gpt_6_2_astra_model
}

moved {
  from = azapi_resource.alias["claude-opus-5-5"]
  to   = azapi_resource.claude_opus_5_5_alias
}

moved {
  from = azapi_resource.alias["gpt-6-2-astra"]
  to   = azapi_resource.gpt_6_2_astra_alias
}
