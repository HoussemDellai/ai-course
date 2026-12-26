# AzureRM does not expose the modelProviderData required by Anthropic.
resource "azapi_resource" "claude_opus_5_5" {
  type      = "Microsoft.CognitiveServices/accounts/deployments@2025-10-01-preview"
  name      = "claude-opus-5-5"
  parent_id = azapi_resource.foundry.id

  body = {
    sku = {
      name     = "GlobalStandard"
      capacity = 50
    }
    properties = {
      model = {
        format  = "Anthropic"
        name    = "claude-opus-5-5"
        version = "2"
      },
      modelProviderData = var.anthropic_provider_data
    }
  }

  response_export_values    = ["properties.model"]
  schema_validation_enabled = false
}

resource "azurerm_cognitive_deployment" "gpt_6_2_astra" {
  name                 = "gpt-6.2-astra"
  cognitive_account_id = azapi_resource.foundry.id

  model {
    format  = "OpenAI"
    name    = "gpt-6.2-astra"
    version = "2026-11-17"
  }

  sku {
    name     = "GlobalStandard"
    capacity = 100
  }
}

moved {
  from = azapi_resource.deployment["claude-opus-5-5"]
  to   = azapi_resource.claude_opus_5_5
}
