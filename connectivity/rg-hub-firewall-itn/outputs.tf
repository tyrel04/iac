output "resource_group_name" {
  description = "Nome del resource group del firewall"
  value       = module.resource_group.name
}

output "firewall_id" {
  description = "Resource ID dell'Azure Firewall"
  value       = module.firewall.resource_id
}

# L'IP privato del firewall e' importante perche va usato come next hop
# nelle User Defined Route delle spoke VNet per forzare il traffico
# attraverso il firewall (pattern hub-spoke con forced tunneling delle route).
output "firewall_private_ip" {
  description = "Indirizzo IP privato dell'Azure Firewall, usato come next hop nelle UDR"
  value       = module.firewall.resource.ip_configuration[0].private_ip_address
}

output "firewall_public_ip" {
  description = "Indirizzo IP pubblico dell'Azure Firewall"
  value       = azurerm_public_ip.firewall.ip_address
}

output "firewall_policy_id" {
  description = "Resource ID della firewall policy"
  value       = module.firewall_policy.resource_id
}
