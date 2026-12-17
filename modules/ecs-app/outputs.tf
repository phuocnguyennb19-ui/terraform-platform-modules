output "name" {
  description = "Service name: <prefix>-<service.name>-ecs."
  value       = local.name

  precondition {
    condition     = length(local.unknown_task_security_groups) == 0
    error_message = "network.task_security_groups: ${join(", ", local.unknown_task_security_groups)} not in the network's security groups (${join(", ", keys(var.network.security_group_ids))})."
  }
}

output "url" {
  description = "Entry point of the service (the ALB DNS name)."
  value       = "${local.alb.certificate_arn == null ? "http" : "https"}://${module.alb.dns_name}"
}

output "alb" {
  description = "ALB ARN, DNS name, hosted zone and security group."
  value = {
    arn               = module.alb.arn
    dns_name          = module.alb.dns_name
    zone_id           = module.alb.zone_id
    security_group_id = module.alb.security_group_id
  }
}

output "cluster" {
  description = "ECS cluster name and ARN."
  value       = { name = module.ecs.cluster_name, arn = module.ecs.cluster_arn }
}

output "task_definition" {
  description = "Task definition ARN, containers and the log group the FireLens router writes to."
  value = {
    arn                     = module.task.task_definition_arn
    ingress_container       = module.task.container_name
    containers              = concat(keys(local.containers), local.log_router == null ? [] : ["log-router"])
    firelens_log_group_name = module.task.firelens_log_group_name
    task_role_arn           = module.task.task_role_arn
    task_exec_role_arn      = module.task.task_exec_role_arn
  }
}

output "kms_key_arn" {
  description = "KMS key of the service's logs and ephemeral storage."
  value       = module.kms.key_arn
}

output "ecr_repository_urls" {
  description = "ECR repository URL per docker/<repo>/ image: push <url>:<tag>, then reference ecr/<repo>:<tag> in values.yml."
  value       = { for k, m in module.ecr : k => m.repository_url }
}

output "images" {
  description = "Image each container runs, after resolving ecr/<repo>:<tag>."
  value       = local.images
}
