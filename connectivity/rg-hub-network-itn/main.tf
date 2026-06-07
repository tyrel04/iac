# Questo e' il layer fondamentale della connectivity. Crea il resource group
# e la hub virtual network con tutte le subnet. Tutti gli altri layer
# (firewall, gateway, bastion, dns resolver) leggono gli output di questo
# layer tramite terraform_remote_state per sapere dove attaccarsi.
# Questo layer va sempre deployato per primo.

# I tag vengono costruiti unendo quelli di default con eventuali tag
# aggiuntivi passati dall'esterno tramite la variabile global_tags.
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

# Il resource group contiene solo la virtual network e le subnet.
# Tenerlo separato dai resource group dei servizi (firewall, gateway, bastion)
# permette di gestire RBAC e ciclo di vita in modo indipendente.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# La hub virtual network usa lo spazio 10.0.0.0/22 (1024 indirizzi).
# Il layout delle subnet e' progettato per lasciare spazio ai servizi
# che verranno aggiunti in futuro senza dover rifare il piano di indirizzamento.
#
# Layout completo (attive e future):
#   AzureFirewallSubnet           10.0.0.0/26    (.0  - .63 )  64 IP  [attiva]
#   AzureBastionSubnet            10.0.0.64/26   (.64 - .127)  64 IP  [attiva]
#   AzureFirewallManagementSubnet 10.0.0.128/26  (.128- .191)  64 IP  [futuro, forced tunneling]
#   GatewaySubnet                 10.0.0.192/27  (.192- .223)  32 IP  [attiva]
#   snet-dns-inbound              10.0.1.0/28    (16 IP)              [attiva]
#   snet-dns-outbound             10.0.1.16/28   (16 IP)              [attiva]
#   Libero                        10.0.1.32/27 in poi
module "vnet" {
  source  = "Azure/avm-res-network-virtualnetwork/azurerm"
  version = "~> 0.8"

  name          = var.vnet_name
  location      = var.location
  parent_id     = module.resource_group.resource_id
  address_space = var.vnet_address_space
  tags          = local.global_tags

  subnets = {
    # AzureFirewallSubnet deve chiamarsi esattamente cosi, Azure la riconosce per nome.
    # Il /26 e' il minimo richiesto da Microsoft per Azure Firewall.
    AzureFirewallSubnet = {
      name             = "AzureFirewallSubnet"
      address_prefixes = ["10.0.0.0/26"]
    }

    # AzureBastionSubnet deve chiamarsi esattamente cosi, Azure la riconosce per nome.
    # Il /26 e' il minimo richiesto da Microsoft per Azure Bastion.
    AzureBastionSubnet = {
      name             = "AzureBastionSubnet"
      address_prefixes = ["10.0.0.64/26"]
    }

    # GatewaySubnet deve chiamarsi esattamente cosi, Azure la riconosce per nome.
    # Il /27 e' il minimo raccomandato da Microsoft per lasciare spazio
    # a future configurazioni active-active del gateway.
    GatewaySubnet = {
      name             = "GatewaySubnet"
      address_prefixes = ["10.0.0.192/27"]
    }

    # Le subnet del Private DNS Resolver devono essere delegate al servizio
    # Microsoft.Network/dnsResolvers. Non possono contenere altre risorse.
    # Una subnet separata per inbound (risoluzione da on-prem verso Azure)
    # e una per outbound (risoluzione da Azure verso on-prem o DNS custom).
    snet-dns-inbound = {
      name             = "snet-dns-inbound"
      address_prefixes = ["10.0.1.0/28"]
      delegations = [{
        name = "Microsoft.Network.dnsResolvers"
        service_delegation = {
          name = "Microsoft.Network/dnsResolvers"
        }
      }]
    }

    snet-dns-outbound = {
      name             = "snet-dns-outbound"
      address_prefixes = ["10.0.1.16/28"]
      delegations = [{
        name = "Microsoft.Network.dnsResolvers"
        service_delegation = {
          name = "Microsoft.Network/dnsResolvers"
        }
      }]
    }

    # AzureFirewallManagementSubnet serve solo se si abilita il forced tunneling
    # sul firewall, per separare il traffico di gestione da quello utente.
    # AzureFirewallManagementSubnet = {
    #   name             = "AzureFirewallManagementSubnet"
    #   address_prefixes = ["10.0.0.128/26"]
    # }
  }
}
