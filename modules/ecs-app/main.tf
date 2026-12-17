# One ECS Fargate service behind an ALB, in a network built by modules/network:
# ALB (public subnets) -> ingress container -> sidecars on 127.0.0.1, logs through a FireLens router.
module "values" {
  source = "../ecs-app-values"

  values = var.values
}

module "common" {
  source = "../common"

  project             = module.values.identity.project
  environment         = module.values.identity.environment
  environment_short   = local.sections.naming.environment_short
  region              = module.values.identity.region
  owner               = module.values.identity.owner
  cost_center         = local.global.cost_center
  repository          = local.global.repository
  data_classification = local.global.data_classification
  tags                = local.global.tags
}

# Encrypts the log groups (containers, FireLens, ECS Exec) and the Fargate ephemeral storage.
module "kms" {
  source = "../kms"

  name                            = "${local.name}-kms"
  description                     = "ECS service ${local.name}: logs and Fargate ephemeral storage"
  deletion_window_in_days         = local.kms.deletion_window_in_days
  rotation_period_in_days         = local.kms.rotation_period_in_days
  key_administrators              = local.kms.key_administrators
  allow_cloudwatch_logs           = true
  allow_fargate_ephemeral_storage = true
  multi_region                    = local.kms.multi_region

  tags = local.tags
}

# One private repository per docker/<repo>/ image the values reference (ecr/<repo>:<tag>): IMMUTABLE
# tags, scan on push, KMS, lifecycle. CI pushes; the task execution role pulls (same account).
module "ecr" {
  source   = "../ecr"
  for_each = local.ecr_repositories

  name                   = "${local.name}-${each.key}-ecr"
  kms_key_arn            = module.kms.key_arn
  force_delete           = local.sections.ecr.force_delete
  untagged_expiry_days   = local.sections.ecr.untagged_expiry_days
  keep_tagged_images     = local.sections.ecr.keep_tagged_images
  read_write_access_arns = local.sections.ecr.read_write_access_arns

  tags = local.tags
}

module "ecs" {
  source = "../ecs"

  name                  = "${local.prefix}-${local.cluster.name}-ecs"
  container_insights    = local.cluster.container_insights
  fargate_weight        = local.cluster.fargate_weight
  fargate_spot_weight   = local.cluster.fargate_spot_weight
  fargate_base          = local.cluster.fargate_base
  log_retention_in_days = local.global.log_retention_days
  kms_key_arn           = module.kms.key_arn

  tags = local.tags
}

module "alb" {
  source = "../alb"

  name                = local.alb_name
  security_group_name = "${local.alb_name}-sg"
  vpc_id              = var.network.vpc_id
  subnet_ids          = local.alb.internal ? var.network.private_subnet_ids : var.network.public_subnet_ids
  internal            = local.alb.internal
  ingress_cidr_blocks = local.alb.ingress_cidr_blocks
  certificate_arn     = local.alb.certificate_arn
  ssl_policy          = local.alb.ssl_policy
  idle_timeout        = local.alb.idle_timeout
  deletion_protection = local.alb.deletion_protection
  enable_access_logs  = local.alb.access_logs_bucket != null
  access_logs_bucket  = local.alb.access_logs_bucket
  associate_web_acl   = local.alb.web_acl_arn != null
  web_acl_arn         = local.alb.web_acl_arn

  create_default_listeners = true
  target_groups = {
    service = {
      name                 = "${trimsuffix(substr(local.name, 0, 29), "-")}-tg"
      protocol             = "HTTP"
      port                 = local.ingress.container_port
      target_type          = "ip"
      create_attachment    = false
      deregistration_delay = local.alb.deregistration_delay
      health_check = {
        enabled             = true
        path                = local.alb.health_check.path
        matcher             = local.alb.health_check.matcher
        interval            = local.alb.health_check.interval
        timeout             = local.alb.health_check.timeout
        healthy_threshold   = local.alb.health_check.healthy_threshold
        unhealthy_threshold = local.alb.health_check.unhealthy_threshold
      }
    }
  }
  listener_rules = {
    service = {
      priority   = 100
      actions    = [{ forward = { target_group_key = "service" } }]
      conditions = [{ path_pattern = { values = local.alb.path_patterns } }]
    }
  }

  tags = local.tags
}

module "task" {
  source = "../ecs-task-definition"

  name                     = "${local.name}-task"
  task_exec_role_name      = "${local.name}-exec-role"
  task_role_name           = "${local.name}-task-role"
  container_name           = local.ingress_key
  image                    = local.images[local.ingress_key]
  container_port           = local.ingress.container_port
  cpu                      = local.service.cpu
  memory                   = local.service.memory
  cpu_architecture         = local.service.cpu_architecture
  command                  = local.ingress.command
  environment              = local.ingress.environment
  secrets                  = local.ingress.secrets
  health_check_command     = local.ingress.health_check_command
  readonly_root_filesystem = local.ingress.readonly_root_filesystem
  writable_paths           = local.ingress.writable_paths
  user                     = local.ingress.user
  depends_on_containers    = local.ingress.depends_on
  sidecars                 = local.sidecars
  log_router               = local.log_router == null ? null : merge(local.log_router, { image = local.images["log-router"] })
  enable_execute_command   = local.service.enable_execute_command
  task_role_policy_arns    = local.service.task_role_policy_arns
  log_retention_in_days    = local.global.log_retention_days
  kms_key_arn              = module.kms.key_arn
  permissions_boundary     = local.global.permissions_boundary_arn

  tags = local.tags
}

module "service" {
  source = "../ecs-service"

  name                = "${local.name}-ecs"
  security_group_name = "${local.name}-ecs-sg"
  cluster_arn         = module.ecs.cluster_arn
  task_definition_arn = module.task.task_definition_arn
  container_name      = module.task.container_name
  container_port      = module.task.container_port

  vpc_id             = var.network.vpc_id
  vpc_cidr_block     = var.network.vpc_cidr_block
  subnet_ids         = var.network.private_subnet_ids
  security_group_ids = local.task_security_group_ids

  load_balancer = {
    target_group_arn  = module.alb.target_groups["service"].arn
    security_group_id = module.alb.security_group_id
  }

  desired_count                     = local.service.desired_count
  min_capacity                      = local.service.min_capacity
  max_capacity                      = local.service.max_capacity
  health_check_grace_period_seconds = local.service.health_check_grace_period_seconds
  enable_execute_command            = local.service.enable_execute_command

  tags = local.tags
}
