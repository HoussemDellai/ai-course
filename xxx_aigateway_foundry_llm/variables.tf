variable "subscription_id" {
  type    = string
  default = "09c0b1c7-d15c-479f-aca3-6d0f53d89e81"
}

variable "resource_group_name" {
  type    = string
  default = "rg-aigateway-foundry-llm"
}

variable "location" {
  type    = string
  default = "swedencentral"
}

variable "api_key_name" {
  type    = string
  default = "llm-app"
}

variable "anthropic_provider_data" {
  description = "Required by Foundry for Anthropic model deployments."
  type = object({
    industry         = string
    organizationName = string
    countryCode      = string
  })
  default = {
    industry         = "technology"
    organizationName = "Contoso"
    countryCode      = "FR"
  }
}

variable "models" {
  description = "Foundry deployments to publish. The alias is the value callers send in the model field."
  type = list(object({
    alias               = string
    deployment_name     = string
    format              = string
    model_name          = string
    model_version       = string
    sku_name            = string
    capacity            = number
    supported_endpoints = list(string)
  }))
  default = [
    {
      alias               = "claude-opus-5-5"
      deployment_name     = "claude-opus-5-5"
      format              = "Anthropic"
      model_name          = "claude-opus-5-5"
      model_version       = "2"
      sku_name            = "GlobalStandard"
      capacity            = 50
      supported_endpoints = ["/anthropic/v1/messages"]
    },
    {
      alias               = "gpt-6-2-astra"
      deployment_name     = "gpt-6.2-astra"
      format              = "OpenAI"
      model_name          = "gpt-6.2-astra"
      model_version       = "2026-11-17"
      sku_name            = "GlobalStandard"
      capacity            = 100
      supported_endpoints = ["/openai/v1/chat/completions", "/openai/v1/responses"]
    }
  ]
}
