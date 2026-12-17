################################################################################
# ALB: target groups and rules of the published services come from ecs.tf and ec2.tf
################################################################################

variable "alb" {
  description = "Application load balancer. name: its security group becomes <name>-sg; null gives <prefix>-alb. access_logs_bucket: a key of s3_buckets, or the name of an existing bucket."
  type = object({
    enabled                  = bool
    name                     = optional(string)
    internal                 = bool
    certificate_arn          = string
    ingress_cidr_blocks      = list(string)
    ssl_policy               = string
    create_default_listeners = bool
    idle_timeout             = number
    access_logs_bucket       = string
    web_acl_arn              = string
  })
}

variable "alb_listeners" {
  description = "Extra/overriding ALB listeners (terraform-aws-modules/alb shape)."
  type        = any
}

variable "alb_target_groups" {
  description = "ALB target groups (terraform-aws-modules/alb shape)."
  type        = any
}

locals {
  # At most 32 characters. A longer name is cut and gets a hash, so two long keys never end up equal.
  target_group_names = {
    for k in distinct(concat(keys(var.ecs_services), keys(var.ec2_instances))) : k => (
      length("${local.prefix}-${k}") <= 29 ? "${local.prefix}-${k}-tg" :
      "${trimsuffix(substr("${local.prefix}-${k}", 0, 23), "-")}-${substr(sha1("${local.prefix}-${k}"), 0, 5)}-tg"
    )
  }

  alb_ingress_cidr_blocks = (
    !var.alb.enabled ? [] :
    var.alb.ingress_cidr_blocks != null ? var.alb.ingress_cidr_blocks :
    var.alb.internal ? compact([local.vpc_cidr_block]) : ["0.0.0.0/0"]
  )
}

module "alb" {
  source = "../alb"
  count  = var.alb.enabled ? 1 : 0

  name                = coalesce(var.alb.name, "${local.prefix}-alb")
  security_group_name = "${coalesce(var.alb.name, "${local.prefix}-alb")}-sg"
  vpc_id              = local.vpc_id
  subnet_ids          = var.alb.internal ? local.private_subnet_ids : local.public_subnet_ids
  internal            = var.alb.internal
  ingress_cidr_blocks = local.alb_ingress_cidr_blocks
  certificate_arn     = var.alb.certificate_arn
  ssl_policy          = var.alb.ssl_policy
  idle_timeout        = var.alb.idle_timeout
  listeners           = var.alb_listeners
  listener_rules      = merge(local.ecs_listener_rules, local.ec2_listener_rules)
  target_groups       = merge(local.ecs_target_groups, local.ec2_target_groups, var.alb_target_groups)
  deletion_protection = var.global.deletion_protection

  create_default_listeners = var.alb.create_default_listeners
  enable_access_logs       = var.alb.access_logs_bucket != null
  access_logs_bucket       = try(module.s3[var.alb.access_logs_bucket].bucket_id, var.alb.access_logs_bucket)
  associate_web_acl        = var.waf.enabled || var.alb.web_acl_arn != null
  web_acl_arn              = var.waf.enabled ? module.waf[0].arn : var.alb.web_acl_arn

  tags = local.tags
}
