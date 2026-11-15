variable "prefix" {
  description = "Prefix for all resources in this project"
  type        = string
  default     = "400"
}

variable "location" {
  description = "Azure region where all resources will be deployed"
  type        = string
  default     = "swedencentral"
}

variable "subscription_id" {
  description = "Azure Subscription ID. When null, falls back to the ARM_SUBSCRIPTION_ID environment variable."
  type        = string
  default     = null
}

variable "app_service_sku_name" {
  description = "SKU name for the App Service Plan hosting the MCP server (e.g., P0v3, B1). Legacy B1 stamps in some regions like swedencentral can hit capacity limits."
  type        = string
  default     = "P0v3"
}