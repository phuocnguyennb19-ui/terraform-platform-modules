output "context" {
  description = "Naming prefix, region code and standard tags."
  value = {
    name_prefix  = local.prefix
    region_short = local.context.region_short
    tags         = local.tags
  }

  precondition {
    condition     = var.vpc.enabled || var.infra.enabled || !local.needs_vpc
    error_message = "A component that needs a VPC is enabled (alb, ecs, eks, ec2, rds, security_groups or in-VPC lambda) while vpc.enabled and infra.enabled are false."
  }

  precondition {
    condition     = length(var.rds_instances) == 0 || var.infra.enabled || coalesce(var.vpc.create_database_subnets, false)
    error_message = "rds_instances need vpc.create_database_subnets = true (the DB subnet group lives there)."
  }

  precondition {
    condition     = !(var.infra.enabled && var.vpc.enabled)
    error_message = "infra.enabled = true uses the VPC of the infra stack: leave the vpc section out."
  }

  precondition {
    condition     = !var.infra.enabled || var.infra.project != var.project
    error_message = "infra.project must differ from project: both stacks would create resources with the same names."
  }

  precondition {
    condition     = var.environment != "production" || length(var.rds_instances) == 0 || var.global.deletion_protection
    error_message = "rds_instances in production need global.deletion_protection = true."
  }

  # Catches mistakes only. The limit is the permissions boundary that the CI deploy role enforces (ci.tf).
  precondition {
    condition     = length(local.admin_policies) == 0
    error_message = "Administrator policies are not allowed on workload roles: ${join(", ", local.admin_policies)}."
  }
}

output "kms_key_arn" {
  description = "Shared KMS key ARN."
  value       = local.kms_key_arn
}

output "vpc" {
  description = "VPC ID, CIDR and subnet IDs."
  value = var.vpc.enabled ? {
    id                 = local.vpc_id
    cidr_block         = local.vpc_cidr_block
    public_subnet_ids  = local.public_subnet_ids
    private_subnet_ids = local.private_subnet_ids
    intra_subnet_ids   = local.intra_subnet_ids
    nat_public_ips     = module.vpc[0].nat_public_ips
  } : null
}

output "security_group_ids" {
  description = "Security group IDs by key."
  value       = local.security_group_ids
}

output "alb" {
  description = "Load balancer DNS name, zone and security group."
  value = var.alb.enabled ? {
    arn               = module.alb[0].arn
    dns_name          = module.alb[0].dns_name
    zone_id           = module.alb[0].zone_id
    security_group_id = module.alb[0].security_group_id
  } : null

  precondition {
    condition     = !var.waf.enabled || (var.alb.enabled && var.alb.web_acl_arn == null)
    error_message = "waf.enabled needs alb.enabled, and replaces alb.web_acl_arn: set only one of them."
  }
}

output "ec2_instance_ids" {
  description = "EC2 instance IDs by key."
  value       = { for k, m in module.ec2 : k => m.instance_id }

  precondition {
    condition     = var.alb.enabled || length(local.exposed_instances) == 0
    error_message = "EC2 instances with expose_via_alb = true need alb.enabled = true."
  }
}

output "ecs_cluster_name" {
  description = "ECS cluster the services run in: the stack's own, or the one of the infra stack."
  value       = local.ecs_cluster_name

  precondition {
    condition     = var.ecs.enabled || var.infra.enabled || length(var.ecs_services) == 0
    error_message = "ecs_services are defined while ecs.enabled and infra.enabled are false."
  }

  precondition {
    condition     = var.alb.enabled || var.infra.enabled || length(local.exposed_services) == 0
    error_message = "ECS services with expose_via_alb = true need alb.enabled = true or infra.enabled = true."
  }
}

output "ecs_services" {
  description = "ECS service names and task definition ARNs by key."
  value = {
    for k, s in module.ecs_service : k => {
      name                = s.name
      task_definition_arn = module.ecs_task_definition[k].task_definition_arn
    }
  }
}

output "eks" {
  description = "EKS cluster name, endpoint and OIDC provider."
  value = var.eks.enabled ? {
    cluster_name      = module.eks[0].cluster_name
    cluster_endpoint  = module.eks[0].cluster_endpoint
    oidc_provider_arn = module.eks[0].oidc_provider_arn
  } : null
}

output "lambda_function_arns" {
  description = "Lambda function ARNs by key."
  value       = { for k, m in module.lambda : k => m.function_arn }
}

output "rds" {
  description = "RDS endpoints and master secret ARNs by key."
  value = {
    for k, m in module.rds : k => {
      endpoint               = m.db_instance_endpoint
      master_user_secret_arn = m.master_user_secret_arn
    }
  }
}

output "s3_bucket_names" {
  description = "S3 bucket names by key."
  value       = { for k, m in module.s3 : k => m.bucket_id }
}

output "ecr_repository_urls" {
  description = "ECR repository URLs by key."
  value       = { for k, m in module.ecr : k => m.repository_url }
}

output "iam_role_arns" {
  description = "IAM role ARNs by key."
  value       = { for k, m in module.iam : k => m.role_arn }
}

output "ci_projects" {
  description = "CI roles and permissions boundary of every application by project."
  value       = { for k, m in module.ci_project : k => m.arns }

  precondition {
    condition     = !contains(keys(var.ci_projects), var.project)
    error_message = "ci_projects must not contain ${var.project}: its pipeline could then change the shared infrastructure."
  }

  precondition {
    condition     = length(var.ci_projects) == 0 || (var.ci.enabled && local.kms_enabled)
    error_message = "ci_projects need ci.enabled = true and kms.enabled = true."
  }
}

output "log_group_names" {
  description = "Shared CloudWatch log group names by key."
  value       = try(module.cloudwatch[0].log_group_names, {})
}
