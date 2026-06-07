# Il blocco backend e' intenzionalmente vuoto: tutti i parametri
# vengono passati al momento dell'init tramite il file state.config.
# Questo approccio evita di hardcodare subscription ID e nomi
# direttamente nel codice sorgente.
# Comando per inizializzare: terraform init -backend-config="state.config"
terraform {
  backend "azurerm" {}
}
