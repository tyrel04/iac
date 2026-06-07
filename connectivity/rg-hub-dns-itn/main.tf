# Questo layer deploya il Private DNS Resolver nella hub virtual network.
# Il DNS Resolver ha due endpoint:
# - Inbound: permette alle reti on-premises di risolvere i nomi DNS privati di Azure
#   (es. record nelle Private DNS Zone come *.privatelink.blob.core.windows.net)
# - Outbound: permette alle risorse Azure di risolvere nomi DNS on-premises
#   tramite regole di forwarding verso i DNS server aziendali
#
# Dipende dal layer rg-hub-network-itn per il VNet ID e i nomi delle subnet.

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

# Leggiamo gli output del layer network per ottenere il VNet ID
# e i nomi delle subnet dedicate al DNS Resolver.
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

# Il resource group del DNS Resolver e' separato per una gestione
# indipendente del ciclo di vita rispetto alla rete e agli altri servizi.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# Il Private DNS Resolver e' collegato alla hub VNet e usa subnet delegate.
# Il modulo usa subnet_name invece di subnet_id: costruisce internamente
# il resource ID della subnet combinando il VNet ID con il nome della subnet.
# Per questo e' fondamentale che i nomi delle subnet nel modulo VNet
# corrispondano esattamente a quelli passati qui.
module "dns_resolver" {
  source  = "Azure/avm-res-network-dnsresolver/azurerm"
  version = "~> 0.8"

  name                       = var.dns_resolver_name
  location                   = var.location
  resource_group_name        = module.resource_group.name
  tags                       = local.global_tags
  virtual_network_resource_id = data.terraform_remote_state.network.outputs.vnet_id

  # L'endpoint inbound riceve le query DNS provenienti dalla rete on-premises
  # e le risolve usando i DNS privati di Azure (Private DNS Zones).
  inbound_endpoints = {
    inbound = {
      name        = "dns-inbound"
      subnet_name = data.terraform_remote_state.network.outputs.dns_inbound_subnet_name
    }
  }

  # L'endpoint outbound inoltra le query DNS da Azure verso i DNS server
  # on-premises secondo le regole di forwarding configurate nel ruleset.
  # Il ruleset e' vuoto per ora: aggiungere le regole per i domini aziendali.
  outbound_endpoints = {
    outbound = {
      name        = "dns-outbound"
      subnet_name = data.terraform_remote_state.network.outputs.dns_outbound_subnet_name
      forwarding_ruleset = {
        default = {
          name = "frs-hub-itn"
          # Aggiungere qui le regole per i domini on-premises, ad esempio:
          # rules = {
          #   azienda = {
          #     domain_name = "corp.azienda.local."
          #     destination_ip_addresses = { "dns1" = { ip_address = "192.168.1.10", port = 53 } }
          #   }
          # }
          rules = {}
        }
      }
    }
  }
}
