output "identity" {
  description = "Project, owner, region and AWS account from the values file."
  value       = module.values.identity
}

output "context" {
  description = "Naming prefix, region code and standard tags."
  value       = module.platform.context
}

output "kms_key_arn" {
  description = "Shared KMS key ARN."
  value       = module.platform.kms_key_arn
}

output "vpc" {
  description = "VPC ID, CIDR and subnet IDs."
  value       = module.platform.vpc
}

output "security_group_ids" {
  description = "Security group IDs by key."
  value       = module.platform.security_group_ids
}

output "alb" {
  description = "Load balancer DNS name, zone and security group."
  value       = module.platform.alb
}

output "ec2_instance_ids" {
  description = "EC2 instance IDs by key."
  value       = module.platform.ec2_instance_ids
}

output "ecs_cluster_name" {
  description = "ECS cluster the services run in: the stack's own, or the one of the infra stack."
  value       = module.platform.ecs_cluster_name
}

output "ecs_services" {
  description = "ECS service names and task definition ARNs by key."
  value       = module.platform.ecs_services
}

output "eks" {
  description = "EKS cluster name, endpoint and OIDC provider."
  value       = module.platform.eks
}

output "lambda_function_arns" {
  description = "Lambda function ARNs by key."
  value       = module.platform.lambda_function_arns
}

output "rds" {
  description = "RDS endpoints and master secret ARNs by key."
  value       = module.platform.rds
}

output "s3_bucket_names" {
  description = "S3 bucket names by key."
  value       = module.platform.s3_bucket_names
}

output "ecr_repository_urls" {
  description = "ECR repository URLs by key."
  value       = module.platform.ecr_repository_urls
}

output "iam_role_arns" {
  description = "IAM role ARNs by key."
  value       = module.platform.iam_role_arns
}

output "ci_projects" {
  description = "CI roles and permissions boundary of every application by project."
  value       = module.platform.ci_projects
}

output "log_group_names" {
  description = "Shared CloudWatch log group names by key."
  value       = module.platform.log_group_names
}
