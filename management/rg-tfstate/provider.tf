# Dichiariamo i provider necessari con versioni pinnate per evitare
# che aggiornamenti automatici rompano il codice esistente.
# Il modulo Azure Verified per lo storage usa internamente azapi,
# quindi va dichiarato anche se non lo usiamo direttamente.
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~>4.71.0"
    }
    azapi = {
      source  = "azure/azapi"
      version = "~> 2.0"
    }
  }
  required_version = ">= 1.5"
}

# storage_use_azuread = true e' obbligatorio perche il modulo AVM dello
# storage account disabilita la shared key. Senza questa impostazione
# il provider azurerm proverebbe ad autenticarsi con la chiave e fallirebbe.
provider "azurerm" {
  subscription_id     = var.azure_subscription_id
  storage_use_azuread = true
  features {}
}

provider "azapi" {
  subscription_id = var.azure_subscription_id
}
