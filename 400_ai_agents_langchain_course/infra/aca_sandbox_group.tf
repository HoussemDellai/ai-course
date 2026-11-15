resource "azapi_resource" "aca_sandbox_group" {
  type                      = "Microsoft.App/sandboxGroups@2026-07-01"
  parent_id                 = azurerm_resource_group.rg.id
  name                      = "aca-sandboxgroup-${var.prefix}"
  location                  = azurerm_resource_group.rg.location
  schema_validation_enabled = false

  body = {
    properties = {}
  }
}

# Grant data-plane access so the signed-in identity can create and manage sandboxes, snapshots, volumes, and egress policies
resource "azurerm_role_assignment" "aca_sandbox_group_data_owner" {
  scope                = azapi_resource.aca_sandbox_group.id
  role_definition_name = "Container Apps SandboxGroup Data Owner"
  principal_id         = data.azurerm_client_config.current.object_id
}

output "subscription_id" {
  value = data.azurerm_client_config.current.subscription_id
}

output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "sandbox_group_location" {
  value = azurerm_resource_group.rg.location
}

output "sandbox_group_name" {
  value = azapi_resource.aca_sandbox_group.name
}
