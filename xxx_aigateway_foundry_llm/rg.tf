resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

locals {
  suffix       = random_string.suffix.result
  foundry_name = "foundry-llm-${local.suffix}"
  gateway_name = "aigw-llm-${local.suffix}"
  workspace_id = "${azapi_resource.gateway.id}/workspaces/default"
  gateway_url  = "https://${azapi_resource.gateway.output.properties.frontend.defaultHostname}"
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-aigateway-foundry-llm-${local.suffix}"
  location = var.location
}
