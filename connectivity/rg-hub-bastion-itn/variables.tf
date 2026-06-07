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
  description = "Nome del resource group che contiene Azure Bastion"
  type        = string
  default     = "rg-hub-bastion-itn"
}

variable "bastion_name" {
  description = "Nome dell'host Azure Bastion"
  type        = string
  default     = "bas-hub-itn"
}
