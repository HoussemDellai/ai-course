output "subscription_id" {
  value = var.subscription_id
}

output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "ai_gateway_name" {
  value = azapi_resource.gateway.name
}

output "api_key_name" {
  value = azapi_resource.api_key.name
}

output "ai_gateway_url" {
  value = local.gateway_url
}

output "openai_base_url" {
  description = "OpenAI-compatible route (GPT)."
  value       = "${local.gateway_url}/default/models/openai"
}

output "anthropic_base_url" {
  description = "Anthropic Messages route (Claude)."
  value       = "${local.gateway_url}/default/models/anthropic"
}

output "model_aliases" {
  value = keys(local.models)
}

output "api_key_command" {
  description = "Prints the API key (kept out of Terraform state)."
  value       = "az aigateway api-key list-secrets -g ${azurerm_resource_group.rg.name} --gateway-name ${azapi_resource.gateway.name} -n ${azapi_resource.api_key.name} --query primaryKey -o tsv"
}

output "dashboard_portal_url" {
  value = "https://portal.azure.com/#@${data.azurerm_client_config.current.tenant_id}/resource${azapi_resource.gateway.id}/overview"
}

output "ai_gateway_console" {
  value = "https://ai.gateway.azure.com"
}
