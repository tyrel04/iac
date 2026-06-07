# Gli output di questo layer sono critici perche tutti gli altri layer
# della connectivity li leggono tramite terraform_remote_state.
# Ogni volta che si aggiunge una nuova subnet va aggiunto il relativo output.

output "resource_group_name" {
  description = "Nome del resource group della hub network"
  value       = module.resource_group.name
}

output "resource_group_id" {
  description = "Resource ID del resource group della hub network"
  value       = module.resource_group.resource_id
}

output "vnet_id" {
  description = "Resource ID della hub virtual network"
  value       = module.vnet.resource_id
}

output "vnet_name" {
  description = "Nome della hub virtual network, usato dal DNS Resolver per trovare le subnet per nome"
  value       = module.vnet.name
}

output "firewall_subnet_id" {
  description = "Resource ID della AzureFirewallSubnet"
  value       = module.vnet.subnets["AzureFirewallSubnet"].resource_id
}

output "gateway_subnet_id" {
  description = "Resource ID della GatewaySubnet"
  value       = module.vnet.subnets["GatewaySubnet"].resource_id
}

output "bastion_subnet_id" {
  description = "Resource ID della AzureBastionSubnet"
  value       = module.vnet.subnets["AzureBastionSubnet"].resource_id
}

# Il DNS Resolver usa subnet_name invece di subnet_id, quindi esportiamo
# i nomi delle subnet cosi il layer dns non deve hardcodarli.
output "dns_inbound_subnet_name" {
  description = "Nome della subnet inbound del Private DNS Resolver"
  value       = module.vnet.subnets["snet-dns-inbound"].name
}

output "dns_outbound_subnet_name" {
  description = "Nome della subnet outbound del Private DNS Resolver"
  value       = module.vnet.subnets["snet-dns-outbound"].name
}
