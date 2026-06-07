# Questo layer deploya Azure Firewall Standard nella hub virtual network.
# Dipende dal layer rg-hub-network-itn per ottenere l'ID della subnet
# e il nome del resource group della VNet. Le due risorse vivono in
# resource group separati: la VNet in rg-hub-network-itn, il firewall qui.
# In Azure e' perfettamente valido che un firewall sia in un RG diverso
# dalla subnet a cui e' collegato.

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

# Leggiamo gli output del layer network dallo state remoto.
# In questo modo il layer firewall non ha dipendenze hardcoded
# verso il layer network: se la subnet cambia, basta rifare l'apply
# del layer network e poi di questo.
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

# Il resource group del firewall e' separato da quello della VNet
# per permettere di gestire RBAC e ciclo di vita in modo indipendente.
# Il team di sicurezza puo avere accesso solo a questo RG senza toccare la rete.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# La Firewall Policy e' il contenitore delle regole del firewall.
# Tenerla come risorsa separata dal firewall permette di condividere
# la stessa policy tra piu firewall in futuro (es. multi-region).
# SKU Standard e' sufficiente per la maggior parte degli scenari enterprise.
module "firewall_policy" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm"
  version = "~> 0.3"

  name                = var.firewall_policy_name
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = local.global_tags

  firewall_policy_sku = "Standard"

  # Il DNS proxy e' abilitato per permettere al firewall di intercettare
  # le query DNS e applicare le regole FQDN nelle network rule collection.
  firewall_policy_dns = {
    proxy_enabled = true
  }

  # Threat Intelligence in modalita' Alert registra il traffico verso IP
  # e FQDN malevoli noti senza bloccarlo. Si puo' portare a Deny
  # una volta verificato che non ci siano falsi positivi.
  firewall_policy_threat_intelligence_mode = "Alert"
}

# L'indirizzo IP pubblico del firewall deve essere Standard SKU
# per supportare le availability zones.
# Non usiamo il modulo AVM per il public IP perche non esiste ancora
# un modulo AVM dedicato: usiamo il resource nativo azurerm.
resource "azurerm_public_ip" "firewall" {
  name                = "pip-${var.firewall_name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = ["1", "2", "3"]
  tags                = local.global_tags
}

# Azure Firewall Standard deployato nella AzureFirewallSubnet della hub VNet.
# La subnet viene letta dallo state del layer network tramite remote_state,
# cosi non c'e' nessun valore hardcoded che potrebbe diventare obsoleto.
# Le availability zones garantiscono alta disponibilita' all'interno della region.
module "firewall" {
  source  = "Azure/avm-res-network-azurefirewall/azurerm"
  version = "~> 0.4"

  name                = var.firewall_name
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = local.global_tags

  firewall_sku_name = "AZFW_VNet"
  firewall_sku_tier = "Standard"
  firewall_zones    = ["1", "2", "3"]

  # Colleghiamo il firewall alla policy creata sopra.
  firewall_policy_id = module.firewall_policy.resource_id

  # ip_configurations definisce come il firewall si collega alla subnet e all'IP pubblico.
  # Solo una delle configurazioni puo avere subnet_id (quella principale).
  ip_configurations = {
    default = {
      name                 = "azureFirewallIpConfig"
      subnet_id            = data.terraform_remote_state.network.outputs.firewall_subnet_id
      public_ip_address_id = azurerm_public_ip.firewall.id
    }
  }
}
