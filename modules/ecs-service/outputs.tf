output "name" {
  description = "Service name."
  value       = module.this.name
}

output "id" {
  description = "Service ARN."
  value       = module.this.id
}

output "security_group_id" {
  description = "Security group of the service tasks."
  value       = module.this.security_group_id
}
