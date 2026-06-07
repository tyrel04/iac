output "resource_group_name" {
  description = "Nome del resource group del gateway"
  value       = module.resource_group.name
}

output "vpn_gateway_id" {
  description = "Resource ID del VPN virtual network gateway"
  value       = module.vpn_gateway.resource_id
}

# L'IP pubblico del gateway e' il valore da inserire nella configurazione
# del router on-premises come indirizzo del peer remoto Azure.
output "vpn_gateway_public_ip" {
  description = "Indirizzo IP pubblico del VPN gateway, da configurare sul router on-premises"
  value       = module.vpn_gateway.public_ip_addresses
}

output "local_network_gateway_id" {
  description = "Resource ID del local network gateway"
  value       = azurerm_local_network_gateway.onprem.id
}

output "vpn_connection_id" {
  description = "Resource ID della connessione VPN"
  value       = module.vpn_connection.resource_id
}
