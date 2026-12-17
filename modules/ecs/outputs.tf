output "cluster_arn" {
  description = "ECS cluster ARN."
  value       = module.this.cluster_arn
}

output "cluster_name" {
  description = "ECS cluster name."
  value       = module.this.cluster_name
}
