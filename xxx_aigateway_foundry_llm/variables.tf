variable "subscription_id" {
  type    = string
  default = "09c0b1c7-d15c-479f-aca3-6d0f53d89e81"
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

