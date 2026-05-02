output "resource_group_id" {
  description = "ID of the created resource group"
  value       = module.resource_group.resource_id
}

output "resource_group_name" {
  description = "Name of the created resource group"
  value       = module.resource_group.resource.name
}

output "resource_group_location" {
  description = "Location of the created resource group"
  value       = module.resource_group.resource.location
}
