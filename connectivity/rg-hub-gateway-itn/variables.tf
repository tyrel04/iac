variable "location" {
  description = "Regione Azure dove verranno create le risorse"
  type        = string
  default     = "italynorth"
}

variable "environment" {
  description = "Nome dell'ambiente, usato nei tag"
  type        = string
  default     = "prd"
}

variable "global_tags" {
  description = "Tag aggiuntivi da aggiungere a tutte le risorse"
  type        = map(string)
  default     = {}
}

variable "azure_subscription_id" {
  description = "ID della subscription Azure"
  type        = string
  sensitive   = true
}

variable "resource_group_name" {
  description = "Nome del resource group che contiene il VPN gateway"
  type        = string
  default     = "rg-hub-gateway-itn"
}

variable "vpn_gateway_name" {
  description = "Nome del VPN virtual network gateway"
  type        = string
  default     = "vgw-hub-itn"
}

variable "vpn_gateway_sku" {
  description = "SKU del VPN gateway, determina il throughput massimo supportato"
  type        = string
  default     = "VpnGw1"
}

variable "local_network_gateway_name" {
  description = "Nome del local network gateway che rappresenta il router on-premises"
  type        = string
  default     = "lgw-onprem"
}

# Il FQDN viene aggiornato automaticamente dal servizio DDNS sul router
# quando l'IP pubblico cambia. Azure lo risolve ogni volta che negozia il tunnel.
variable "onprem_gateway_fqdn" {
  description = "FQDN del router on-premises, aggiornato dal servizio DDNS"
  type        = string
  default     = "router.esempio.ddns.net"
}

variable "onprem_address_space" {
  description = "Lista delle subnet on-premises raggiungibili attraverso il tunnel VPN"
  type        = list(string)
  default     = ["192.168.1.0/24"]
}

variable "vpn_connection_name" {
  description = "Nome della connessione VPN tra il gateway e il router on-premises"
  type        = string
  default     = "cn-hub-to-onprem"
}

# La shared key non ha un valore di default perche non deve mai finire
# nel codice sorgente. Va passata tramite terraform.tfvars o variabile d'ambiente.
variable "vpn_shared_key" {
  description = "Pre-shared key per la connessione IPSec, deve corrispondere a quella del router"
  type        = string
  sensitive   = true
}
