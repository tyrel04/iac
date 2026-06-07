# Questo file crea lo storage account usato come backend remoto per
# tutti i layer Terraform di questo progetto. E' il primo layer da
# eseguire perche tutti gli altri dipendono dallo state che produce.

# Leggiamo l'identita che sta eseguendo Terraform in modo da poterle
# assegnare i permessi corretti sullo storage account senza hardcodare
# nessun object ID. Funziona sia in locale con un account Azure AD
# che in pipeline con un service principal OIDC.
data "azurerm_client_config" "current" {}

# Il resource group contiene solo lo storage account del backend.
# Tenerlo separato dagli altri resource group ci permette di distruggerli
# senza rischiare di perdere gli state file degli altri layer.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.2.2"

  name             = var.resource_group_name
  location         = var.location
  tags             = local.global_tags
  enable_telemetry = false
}

# Lo storage account e' configurato per usare solo l'autenticazione
# tramite Entra ID, senza shared key. Questo e' il default del modulo
# Azure Verified e rispetta le best practice di sicurezza Microsoft.
# La rete e' aperta (public_network_access_enabled = true) perche
# Terraform deve poterci accedere dalla macchina locale durante lo sviluppo.
# In un ambiente piu protetto si potrebbe restringere agli IP degli agenti CI/CD.
module "storage_account" {
  source  = "Azure/avm-res-storage-storageaccount/azurerm"
  version = "0.6.7"

  name                = "btechtfbackend001"
  resource_group_name = module.resource_group.name
  location            = var.location

  account_tier             = "Standard"
  account_replication_type = "LRS"
  account_kind             = "StorageV2"

  shared_access_key_enabled     = false
  public_network_access_enabled = true

  # Il container tfstate e' dove Terraform scrivera i file di stato.
  # L'accesso e' privato, nessuno puo leggerlo senza autenticazione.
  containers = {
    tfstate = {
      name                  = "tfstate"
      container_access_type = "private"
    }
  }

  # Assegniamo il ruolo Storage Blob Data Contributor all'identita
  # che esegue Terraform cosi puo leggere e scrivere gli state file
  # senza aver bisogno della shared key.
  role_assignments = {
    current_user = {
      role_definition_id_or_name       = "Storage Blob Data Contributor"
      principal_id                     = data.azurerm_client_config.current.object_id
      skip_service_principal_aad_check = false
    }
  }

  network_rules = {
    default_action = "Allow"
  }
}
