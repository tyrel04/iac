output "resource_group_name" {
  description = "Nome del resource group delle Private DNS Zone"
  value       = module.resource_group.name
}

# L'output dell'intero modulo e' disponibile per chi volesse recuperare
# l'ID di una zona specifica, ad esempio per aggiungerla manualmente
# a un VNet link aggiuntivo o per un record A custom.
# Esempio di utilizzo: module.dns_zones.private_dns_zones["blob"].id
output "private_dns_zone_resource_ids" {
  description = "Mappa di tutte le Private DNS Zone create, indicizzate per nome servizio, con il loro resource ID"
  value       = module.dns_zones.private_dns_zone_resource_ids
}
