# Questo layer deploya il VPN Gateway e la connessione Site-to-Site
# verso la rete on-premises. Come il layer firewall, legge la GatewaySubnet
# dallo state del layer network tramite terraform_remote_state.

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

# Leggiamo gli output del layer network dallo state remoto per ottenere
# l'ID della GatewaySubnet senza dover hardcodare nulla.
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

# Il resource group del gateway e' separato da quello della VNet
# e del firewall per permettere gestione indipendente del ciclo di vita.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# Il VPN gateway e' il componente Azure che termina il tunnel IPSec.
# Usiamo SKU VpnGw1 con throughput fino a 650 Mbps.
# La GatewaySubnet viene passata dall'esterno (remote_state) invece di
# lasciarla creare al modulo, cosi i due layer non vanno in conflitto.
# La modalita' active-active e' disabilitata: un'istanza e' sufficiente per questa demo.
module "vpn_gateway" {
  source  = "Azure/avm-ptn-vnetgateway/azurerm"
  version = "~> 0.10"

  name      = var.vpn_gateway_name
  location  = var.location
  parent_id = module.resource_group.resource_id
  tags      = local.global_tags

  type     = "Vpn"
  vpn_type = "RouteBased"
  sku      = var.vpn_gateway_sku

  vpn_active_active_enabled = false

  subnet_creation_enabled           = false
  virtual_network_gateway_subnet_id = data.terraform_remote_state.network.outputs.gateway_subnet_id

  ip_configurations = {
    default = {
      name = "vnetGatewayConfig"
      public_ip = {
        name = "pip-${var.vpn_gateway_name}"
      }
    }
  }
}

# Il local network gateway non e' una risorsa fisica ma un oggetto Azure
# che rappresenta il dispositivo on-premises. Usiamo un FQDN invece
# di un IP fisso cosi la connessione funziona anche con IP dinamico
# aggiornato tramite un servizio DDNS sul router.
# Usiamo il resource nativo azurerm perche il modulo AVM non espone
# ancora il parametro gateway_fqdn.
resource "azurerm_local_network_gateway" "onprem" {
  name                = var.local_network_gateway_name
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = local.global_tags

  gateway_fqdn  = var.onprem_gateway_fqdn
  address_space = var.onprem_address_space
}

# La connection e' il tunnel IPSec tra il VPN gateway Azure e il router on-premises.
# Usiamo IKEv2 perche e' il protocollo piu moderno e sicuro.
# La shared key deve essere identica a quella configurata sul router.
module "vpn_connection" {
  source  = "Azure/avm-res-network-connection/azurerm"
  version = "~> 0.2"

  name                = var.vpn_connection_name
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = local.global_tags

  type                                = "IPsec"
  connection_protocol                 = "IKEv2"
  virtual_network_gateway_resource_id = module.vpn_gateway.resource_id
  local_network_gateway_resource_id   = azurerm_local_network_gateway.onprem.id

  shared_key = var.vpn_shared_key
}
