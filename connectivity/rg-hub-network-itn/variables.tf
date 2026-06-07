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
  description = "Nome del resource group che contiene la hub virtual network"
  type        = string
  default     = "rg-hub-network-itn"
}

variable "vnet_name" {
  description = "Nome della hub virtual network"
  type        = string
  default     = "vnet-hub-itn"
}

variable "vnet_address_space" {
  description = "Spazio di indirizzi della hub virtual network"
  type        = list(string)
  default     = ["10.0.0.0/22"]
}
