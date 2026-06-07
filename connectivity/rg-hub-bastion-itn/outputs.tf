output "resource_group_name" {
  description = "Nome del resource group di Bastion"
  value       = module.resource_group.name
}

output "bastion_id" {
  description = "Resource ID dell'host Azure Bastion"
  value       = module.bastion.resource_id
}

# L'IP pubblico di Bastion e' utile da esporre per eventuale whitelisting
# o per documentazione della configurazione di rete.
output "bastion_public_ip" {
  description = "Indirizzo IP pubblico di Azure Bastion"
  value       = module.bastion.resource.ip_configuration[0].public_ip_address_id
}
