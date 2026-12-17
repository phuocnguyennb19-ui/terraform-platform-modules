output "vpc" {
  description = "VPC ID, CIDR and subnet IDs."
  value       = module.infra.vpc
}

output "alb" {
  description = "Load balancer DNS name, zone and security group."
  value       = module.infra.alb
}

output "ci_projects" {
  description = "Per application: AWS_ROLE_ARN of its CI environments, and the value of global.permissions_boundary_arn."
  value       = module.infra.ci_projects
}

output "ecs_cluster_name" {
  description = "Cluster the applications run in."
  value       = module.infra.ecs_cluster_name
}
