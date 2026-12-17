output "cluster_name" {
  description = "EKS cluster name."
  value       = module.this.cluster_name
}

output "cluster_arn" {
  description = "EKS cluster ARN."
  value       = module.this.cluster_arn

  precondition {
    condition     = var.create_kms_key || var.kms_key_arn != null
    error_message = "create_kms_key = false requires kms_key_arn."
  }
}

output "cluster_endpoint" {
  description = "API server endpoint."
  value       = module.this.cluster_endpoint

  precondition {
    condition     = !var.endpoint_public_access || length(var.endpoint_public_access_cidrs) > 0
    error_message = "endpoint_public_access = true requires endpoint_public_access_cidrs (admin networks)."
  }
}

output "cluster_certificate_authority_data" {
  description = "Base64 CA data for kubeconfig."
  value       = module.this.cluster_certificate_authority_data
}

output "oidc_provider_arn" {
  description = "IRSA OIDC provider ARN."
  value       = module.this.oidc_provider_arn
}

output "node_security_group_id" {
  description = "Shared node security group ID."
  value       = module.this.node_security_group_id
}

output "cluster_security_group_id" {
  description = "Cluster security group ID."
  value       = module.this.cluster_security_group_id
}
