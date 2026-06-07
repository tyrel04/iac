# Il blocco backend e' intenzionalmente vuoto: tutti i parametri
# vengono passati al momento dell'init tramite il file state.config.
# Comando per inizializzare: terraform init -backend-config="state.config"
terraform {
  backend "azurerm" {}
}
