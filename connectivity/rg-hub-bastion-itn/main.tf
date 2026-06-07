# Questo layer deploya Azure Bastion Standard nella hub virtual network.
# Bastion permette di connettersi in RDP e SSH alle VM Azure direttamente
# dal browser, senza esporre le VM con IP pubblici.
# Dipende dal layer rg-hub-network-itn per l'ID della AzureBastionSubnet.

locals {
  global_tags = merge(
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = "Azure-IaC"
      Scope       = "Connectivity"
    },
    var.global_tags
  )
}

# Leggiamo gli output del layer network per ottenere l'ID della AzureBastionSubnet.
data "terraform_remote_state" "network" {
  backend = "azurerm"
  config = {
    subscription_id      = var.azure_subscription_id
    resource_group_name  = "rg-tfstate"
    storage_account_name = "btechtfbackend001"
    container_name       = "tfstate"
    key                  = "connectivity/rg-hub-network-itn/terraform.tfstate"
    use_azuread_auth     = true
  }
}

# Il resource group del bastion e' separato per permettere al team di sicurezza
# di gestirlo in modo indipendente dalla rete e dagli altri servizi.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# Azure Bastion Standard con availability zones abilitate.
# Lo SKU Standard aggiunge funzionalita' rispetto al Basic:
# copia-incolla file, IP connect, tunneling nativo, scaling automatico.
# Il modulo crea automaticamente l'indirizzo IP pubblico Standard necessario.
module "bastion" {
  source  = "Azure/avm-res-network-bastionhost/azurerm"
  version = "~> 0.9"

  name      = var.bastion_name
  location  = var.location
  parent_id = module.resource_group.resource_id
  tags      = local.global_tags

  sku   = "Standard"
  zones = ["1", "2", "3"]

  # La subnet deve chiamarsi AzureBastionSubnet e viene letta dallo state
  # del layer network. Il modulo crea il public IP automaticamente.
  ip_configuration = {
    subnet_id       = data.terraform_remote_state.network.outputs.bastion_subnet_id
    create_public_ip = true
    public_ip_name  = "pip-${var.bastion_name}"
  }
}
