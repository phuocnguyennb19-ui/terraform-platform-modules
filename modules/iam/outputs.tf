output "role_name" {
  description = "IAM role name."
  value       = module.this.name
}

output "role_arn" {
  description = "IAM role ARN."
  value       = module.this.arn

  precondition {
    condition     = length(local.trust_policy_permissions) > 0 || length(var.github_oidc_subjects) > 0
    error_message = "IAM role ${var.name} has no trusted principal; set trusted_services, trusted_role_arns, github_oidc_subjects or trust_policy_permissions."
  }
}

output "instance_profile_arn" {
  description = "Instance profile ARN (null unless create_instance_profile)."
  value       = module.this.instance_profile_arn
}
