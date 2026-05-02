variable "azure_subscription_id" {
  description = "ID of Azure subscription"
  type        = string
  sensitive   = true
}

variable "location" {
  description = "Location of the resources"
  type        = string
  default     = "italynorth"
}

variable "environment" {
  description = "Environment of the resources"
  type        = string
  default     = "dev"
}

variable "global_tags" {
  description = "Additional tags to merge with the default ones"
  type        = map(string)
  default     = {}
}
