resource "azapi_resource" "deployment" {
  for_each = local.models

  type      = "Microsoft.CognitiveServices/accounts/deployments@2025-10-01-preview"
  name      = each.value.deployment_name
  parent_id = azapi_resource.foundry.id

  body = {
    sku = {
      name     = each.value.sku_name
      capacity = each.value.capacity
    }
    properties = merge(
      {
        model = {
          format  = each.value.format
          name    = each.value.model_name
          version = each.value.model_version
        }
      },
      each.value.format == "Anthropic" ? { modelProviderData = var.anthropic_provider_data } : {}
    )
  }

  response_export_values    = ["properties.model"]
  schema_validation_enabled = false
}
