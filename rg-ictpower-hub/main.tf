locals {
  global_tags = merge(
    {
      Environment = var.environment  
      ManagedBy   = "Terraform"
      Project     = "Azure-IaC"
    },
    var.global_tags 
  )
}

# Modulo AVM per il resource group
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name     = "rg-ictpower-hub"
  location = var.location
  tags     = local.global_tags

  enable_telemetry = false
}
