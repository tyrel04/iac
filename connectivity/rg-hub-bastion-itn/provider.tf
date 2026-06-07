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

provider "azurerm" {
  subscription_id     = var.azure_subscription_id
  storage_use_azuread = true
  features {}
}

provider "azapi" {
  subscription_id = var.azure_subscription_id
}
