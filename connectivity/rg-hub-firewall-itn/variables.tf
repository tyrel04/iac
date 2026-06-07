variable "location" {
  description = "Regione Azure dove verranno create le risorse"
  type        = string
  default     = "italynorth"
}

variable "environment" {
  description = "Nome dell'ambiente, usato nei tag"
  type        = string
  default     = "prd"
}

variable "global_tags" {
  description = "Tag aggiuntivi da aggiungere a tutte le risorse"
  type        = map(string)
  default     = {}
}

variable "azure_subscription_id" {
  description = "ID della subscription Azure"
  type        = string
  sensitive   = true
}

variable "resource_group_name" {
  description = "Nome del resource group che contiene il firewall"
  type        = string
  default     = "rg-hub-firewall-itn"
}

variable "firewall_policy_name" {
  description = "Nome della firewall policy"
  type        = string
  default     = "afw-policy-hub-itn"
}

variable "firewall_name" {
  description = "Nome dell'Azure Firewall"
  type        = string
  default     = "afw-hub-itn"
}
