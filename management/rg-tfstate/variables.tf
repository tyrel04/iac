# Tutte le variabili di questa layer sono raccolte qui.
# I valori di default coprono il caso standard: ambiente di produzione
# in Italy North. Per cambiare environment o region e' sufficiente
# sovrascrivere i valori nel file terraform.tfvars.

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

variable "resource_group_name" {
  description = "Nome del resource group che contiene lo storage account del backend"
  type        = string
  default     = "rg-tfstate"
}

# La subscription ID e' marcata come sensitive per evitare che venga
# stampata nei log di Terraform durante plan e apply.
variable "azure_subscription_id" {
  description = "ID della subscription Azure dove verranno create le risorse"
  type        = string
  sensitive   = true
}
