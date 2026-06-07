output "resource_group_name" {
  description = "Nome del resource group del DNS Resolver"
  value       = module.resource_group.name
}

output "dns_resolver_id" {
  description = "Resource ID del Private DNS Resolver"
  value       = module.dns_resolver.resource_id
}

# L'IP dell'endpoint inbound e' il valore da configurare sul router on-premises
# come DNS server per permettere la risoluzione dei nomi Azure privati.
output "dns_inbound_endpoint_ip" {
  description = "IP dell'endpoint inbound, da configurare come DNS server on-premises"
  value       = module.dns_resolver.inbound_endpoints["inbound"].ip_configurations[0].private_ip_address
}
