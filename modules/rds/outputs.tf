output "db_instance_identifier" {
  description = "DB instance identifier."
  value       = module.this.db_instance_identifier
}

output "db_instance_endpoint" {
  description = "Connection endpoint (host:port)."
  value       = module.this.db_instance_endpoint
}

output "db_instance_port" {
  description = "Database port."
  value       = module.this.db_instance_port
}

output "master_user_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the master credentials."
  value       = module.this.db_instance_master_user_secret_arn
}
