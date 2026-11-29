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

resource "azapi_resource" "model" {
  for_each = local.models

  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders/models@2026-11-01"
  name      = each.key
  parent_id = azapi_resource.provider.id

  body = {
    properties = {
      displayName        = each.key
      supportedEndpoints = each.value.supported_endpoints
      deployment = {
        resourceId   = azapi_resource.deployment[each.key].id
        modelName    = azapi_resource.deployment[each.key].output.properties.model.name
        modelVersion = azapi_resource.deployment[each.key].output.properties.model.version
      }
    }
  }

  schema_validation_enabled = false
}

resource "azapi_resource" "alias" {
  for_each = local.models

  type      = "Microsoft.ApiManagement/aigateways/workspaces/aliases@2026-11-01"
  name      = each.key
  parent_id = local.workspace_id

  body = {
    properties = {
      aliasName     = each.key
      backendModels = [{ resourceId = azapi_resource.model[each.key].id }]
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
  depends_on                = [azapi_resource.alias]
}
