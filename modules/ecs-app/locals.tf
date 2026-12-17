locals {
  # Schema, merging and every offline check live in ../ecs-app-values; only checks that need the
  # network outputs stay here.
  sections    = module.values.sections
  network_cfg = local.sections.network
  global      = local.sections.global
  kms         = local.sections.kms
  cluster     = local.sections.cluster
  alb         = local.sections.alb
  service     = local.sections.service

  prefix = module.common.name_prefix
  name   = "${local.prefix}-${local.service.name}"
  # ALB names: 32 characters at most.
  alb_name = "${trimsuffix(substr(local.name, 0, 28), "-")}-alb"
  tags     = module.common.tags

  containers  = module.values.containers
  ingress_key = module.values.ingress_container
  ingress     = local.containers[local.ingress_key]
  log_router  = module.values.log_router

  # ecr/<repo>:<tag> -> <repository_url>:<tag> of this service's repository (<name>/<repo>).
  ecr_repositories = toset([for m in values(module.values.ecr_images) : m.repository])
  images = {
    for k, img in module.values.image_refs : k =>
    contains(keys(module.values.ecr_images), k) ? "${module.ecr[module.values.ecr_images[k].repository].repository_url}:${module.values.ecr_images[k].tag}" : img
  }

  sidecars = {
    for k, c in local.containers : k => {
      image                    = local.images[k]
      container_port           = c.container_port
      memory_reservation       = c.memory_reservation
      command                  = c.command
      environment              = c.environment
      secrets                  = c.secrets
      essential                = c.essential
      user                     = c.user
      readonly_root_filesystem = c.readonly_root_filesystem
      writable_paths           = c.writable_paths
      health_check_command     = c.health_check_command
      depends_on               = c.depends_on
    } if k != local.ingress_key
  }

  # Network security groups the tasks join (e.g. app: database access, interface endpoints).
  unknown_task_security_groups = [for k in local.network_cfg.task_security_groups : k if !contains(keys(var.network.security_group_ids), k)]
  task_security_group_ids      = [for k in local.network_cfg.task_security_groups : var.network.security_group_ids[k] if contains(keys(var.network.security_group_ids), k)]
}
