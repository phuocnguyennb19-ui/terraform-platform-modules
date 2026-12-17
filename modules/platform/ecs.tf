################################################################################
# ECS: cluster, task definitions and services
################################################################################

variable "ecs" {
  description = "ECS (Fargate) cluster. name: null gives <prefix>-ecs."
  type = object({
    enabled             = bool
    name                = optional(string)
    container_insights  = string
    fargate_weight      = number
    fargate_spot_weight = number
    fargate_base        = number
  })
}

variable "ecs_services" {
  description = "Fargate services keyed by short name: task definition, service and optional ALB exposure in one block."
  type = map(object({
    image                             = string
    container_port                    = number
    cpu                               = number
    memory                            = number
    cpu_architecture                  = string
    command                           = list(string)
    environment                       = map(string)
    secrets                           = map(string)
    health_check_command              = list(string)
    readonly_root_filesystem          = bool
    writable_paths                    = list(string)
    user                              = string
    enable_execute_command            = bool
    task_role_policy_arns             = map(string)
    desired_count                     = number
    min_capacity                      = number
    max_capacity                      = number
    health_check_grace_period_seconds = number
    security_group_keys               = list(string)
    allowed_security_group_keys       = list(string)
    expose_via_alb                    = bool
    alb_path_patterns                 = list(string)
    alb_host_headers                  = list(string)
    alb_priority                      = number
    deregistration_delay              = number
    health_check_path                 = string
    health_check_matcher              = string
    health_check_interval             = number
    health_check_timeout              = number
    healthy_threshold                 = number
    unhealthy_threshold               = number
  }))
}

locals {
  ecs_cluster_arn  = one(concat(module.ecs[*].cluster_arn, data.aws_ecs_cluster.infra[*].arn))
  ecs_cluster_name = one(concat(module.ecs[*].cluster_name, data.aws_ecs_cluster.infra[*].cluster_name))

  # ECS services published through the ALB: one target group and one listener rule each.
  exposed_services     = { for k, s in var.ecs_services : k => s if s.expose_via_alb }
  exposed_service_keys = sort(keys(local.exposed_services))

  ecs_target_groups = {
    for k, s in local.exposed_services : "ecs-${k}" => {
      name     = local.target_group_names[k]
      protocol = "HTTP"
      # Only a default: ECS registers each task with its own container port. Constant, because a change
      # would replace the target group, which AWS refuses while a rule uses it.
      port                 = 80
      target_type          = "ip"
      create_attachment    = false
      deregistration_delay = s.deregistration_delay
      health_check = {
        enabled             = true
        path                = s.health_check_path
        matcher             = s.health_check_matcher
        interval            = s.health_check_interval
        timeout             = s.health_check_timeout
        healthy_threshold   = s.healthy_threshold
        unhealthy_threshold = s.unhealthy_threshold
      }
    }
  }

  ecs_listener_rules = {
    for k, s in local.exposed_services : "ecs-${k}" => {
      priority = coalesce(s.alb_priority, 100 + 10 * index(local.exposed_service_keys, k))
      actions  = [{ forward = { target_group_key = "ecs-${k}" } }]
      conditions = concat(
        [{ path_pattern = { values = s.alb_path_patterns } }],
        s.alb_host_headers == null ? [] : [{ host_header = { values = s.alb_host_headers } }],
      )
    }
  }
}

module "ecs" {
  source = "../ecs"
  count  = var.ecs.enabled ? 1 : 0

  name                  = coalesce(var.ecs.name, "${local.prefix}-ecs")
  container_insights    = var.ecs.container_insights
  fargate_weight        = var.ecs.fargate_weight
  fargate_spot_weight   = var.ecs.fargate_spot_weight
  fargate_base          = var.ecs.fargate_base
  log_retention_in_days = var.global.log_retention_days
  kms_key_arn           = local.kms_key_arn

  tags = local.tags
}

module "ecs_task_definition" {
  source   = "../ecs-task-definition"
  for_each = var.ecs_services

  name                     = "${local.prefix}-${each.key}-task"
  task_exec_role_name      = "${local.prefix}-${each.key}-exec-role"
  task_role_name           = "${local.prefix}-${each.key}-task-role"
  container_name           = each.key
  image                    = each.value.image
  container_port           = each.value.container_port
  cpu                      = each.value.cpu
  memory                   = each.value.memory
  cpu_architecture         = each.value.cpu_architecture
  command                  = each.value.command
  environment              = each.value.environment
  secrets                  = each.value.secrets
  health_check_command     = each.value.health_check_command
  readonly_root_filesystem = each.value.readonly_root_filesystem
  writable_paths           = each.value.writable_paths
  user                     = each.value.user
  enable_execute_command   = each.value.enable_execute_command
  task_role_policy_arns    = each.value.task_role_policy_arns
  log_retention_in_days    = var.global.log_retention_days
  kms_key_arn              = local.kms_key_arn
  secrets_kms_key_arns     = local.kms_enabled ? [local.kms_key_arn] : []
  permissions_boundary     = var.global.permissions_boundary_arn

  tags = local.tags
}

module "ecs_service" {
  source   = "../ecs-service"
  for_each = var.ecs_services

  name                = "${local.prefix}-${each.key}-ecs"
  security_group_name = "${local.prefix}-${each.key}-ecs-sg"
  cluster_arn         = local.ecs_cluster_arn
  task_definition_arn = module.ecs_task_definition[each.key].task_definition_arn
  container_name      = module.ecs_task_definition[each.key].container_name
  container_port      = module.ecs_task_definition[each.key].container_port

  vpc_id                     = local.vpc_id
  vpc_cidr_block             = local.vpc_cidr_block
  subnet_ids                 = local.private_subnet_ids
  security_group_ids         = [for k in each.value.security_group_keys : local.security_group_ids[k]]
  allowed_security_group_ids = [for k in each.value.allowed_security_group_keys : local.security_group_ids[k]]

  # On the shared ALB the ARN is read from the rule, not the target group: ECS rejects a target group
  # that no listener forwards to yet.
  load_balancer = each.value.expose_via_alb && (var.alb.enabled || local.use_shared_alb) ? {
    target_group_arn  = var.alb.enabled ? module.alb[0].target_groups["ecs-${each.key}"].arn : aws_lb_listener_rule.shared[each.key].action[0].target_group_arn
    security_group_id = var.alb.enabled ? module.alb[0].security_group_id : one(data.aws_lb.infra[0].security_groups)
  } : null

  desired_count                     = each.value.desired_count
  min_capacity                      = each.value.min_capacity
  max_capacity                      = each.value.max_capacity
  health_check_grace_period_seconds = each.value.health_check_grace_period_seconds
  enable_execute_command            = each.value.enable_execute_command

  tags = local.tags
}
