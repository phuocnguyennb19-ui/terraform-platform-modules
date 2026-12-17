output "security_group_id" {
  description = "Security group ID."
  value       = module.this.id

  precondition {
    condition     = var.allow_public_ingress || length(local.public_ingress_keys) == 0
    error_message = "Security group ${var.name}: rules ${join(", ", local.public_ingress_keys)} open ingress to the internet; set allow_public_ingress = true if that is intended."
  }
}

output "security_group_arn" {
  description = "Security group ARN."
  value       = module.this.arn
}
