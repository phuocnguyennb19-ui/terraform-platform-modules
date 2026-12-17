output "key_arn" {
  description = "ARN of the KMS key."
  value       = module.this.key_arn
}

output "key_id" {
  description = "ID of the KMS key."
  value       = module.this.key_id
}

output "alias_arn" {
  description = "ARN of the key alias."
  value       = module.this.aliases[var.name].arn
}
