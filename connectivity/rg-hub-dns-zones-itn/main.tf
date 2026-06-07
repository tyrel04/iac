# Questo layer crea tutte le Private DNS Zone per i servizi Azure PaaS
# e le collega alla hub VNet. E' il pezzo che completa il DNS Resolver:
# il resolver sa dove girare le query, le zone sanno come rispondere.
#
# Come funziona il flusso completo:
#   1. Una VM in una spoke cerca "miostorage.blob.core.windows.net"
#   2. La query arriva al DNS Resolver inbound (hub)
#   3. Il resolver cerca nella zona "privatelink.blob.core.windows.net" (qui)
#   4. Trova il record A del private endpoint e restituisce l'IP privato
#   5. La VM si connette direttamente al private endpoint senza passare da internet
#
# Il modulo pattern AVM crea automaticamente le zone per tutti i servizi
# Azure PaaS (100+ zone) e le collega alla hub VNet in un'unica operazione.
# Questo e' il pattern standard Microsoft CAF/ALZ per la connectivity hub.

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

# Leggiamo il VNet ID dal layer network per collegare le zone alla hub VNet.
# Tutte le spoke che fanno peering con l'hub erediteranno automaticamente
# la visibilita' sulle zone tramite il peering stesso.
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

# Il resource group delle DNS zone e' separato da quello del DNS Resolver
# per una gestione indipendente. Le zone sono risorse globali (non regionali)
# ma il resource group ha comunque bisogno di una location.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# Il modulo pattern crea tutte le zone privatelink standard per i servizi Azure:
# Storage (blob, file, queue, table, dfs), Key Vault, ACR, SQL, Cosmos DB,
# Service Bus, App Service, Azure ML, Redis, OpenAI, e molte altre.
# Ogni zona viene automaticamente collegata alla hub VNet tramite un VNet link,
# in modo che il DNS Resolver possa risolverle per tutte le spoke.
module "dns_zones" {
  source  = "Azure/avm-ptn-network-private-link-private-dns-zones/azurerm"
  version = "~> 0.23"

  location         = var.location
  parent_id        = module.resource_group.resource_id
  tags             = local.global_tags
  enable_telemetry = false

  # Colleghiamo tutte le zone alla hub VNet. Quando una spoke fa peering
  # con l'hub, le query DNS vengono automaticamente risolte tramite
  # queste zone senza bisogno di VNet link aggiuntivi per ogni spoke.
  virtual_network_link_default_virtual_networks = {
    hub = {
      virtual_network_resource_id = data.terraform_remote_state.network.outputs.vnet_id
    }
  }
}
