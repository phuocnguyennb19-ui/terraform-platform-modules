################################################################################
# EC2 instances
################################################################################

variable "ec2_instances" {
  description = "EC2 instances keyed by short name, placed in private subnets."
  type = map(object({
    instance_type               = string
    ami_id                      = string
    subnet_index                = number
    security_group_keys         = list(string)
    associate_public_ip_address = bool
    root_volume_size            = number
    user_data                   = string
    iam_role_policies           = map(string)
    expose_via_alb              = bool
    target_port                 = number
    alb_path_patterns           = list(string)
    alb_host_headers            = list(string)
    alb_priority                = number
    deregistration_delay        = number
    health_check_path           = string
    health_check_matcher        = string
    health_check_interval       = number
    health_check_timeout        = number
    healthy_threshold           = number
    unhealthy_threshold         = number
  }))
}

locals {
  # EC2 instances published through the ALB: one target group, attachment and listener rule each.
  # Default priorities start at 500 so they never collide with the ECS rules (100+).
  exposed_instances     = { for k, i in var.ec2_instances : k => i if i.expose_via_alb }
  exposed_instance_keys = sort(keys(local.exposed_instances))

  ec2_target_groups = {
    for k, i in local.exposed_instances : "ec2-${k}" => {
      name                 = local.target_group_names[k]
      protocol             = "HTTP"
      port                 = i.target_port
      target_type          = "instance"
      create_attachment    = false
      deregistration_delay = i.deregistration_delay
      health_check = {
        enabled             = true
        path                = i.health_check_path
        matcher             = i.health_check_matcher
        interval            = i.health_check_interval
        timeout             = i.health_check_timeout
        healthy_threshold   = i.healthy_threshold
        unhealthy_threshold = i.unhealthy_threshold
      }
    }
  }

  ec2_listener_rules = {
    for k, i in local.exposed_instances : "ec2-${k}" => {
      priority = coalesce(i.alb_priority, 500 + 10 * index(local.exposed_instance_keys, k))
      actions  = [{ forward = { target_group_key = "ec2-${k}" } }]
      conditions = concat(
        [{ path_pattern = { values = i.alb_path_patterns } }],
        i.alb_host_headers == null ? [] : [{ host_header = { values = i.alb_host_headers } }],
      )
    }
  }
}

module "ec2" {
  source   = "../ec2"
  for_each = var.ec2_instances

  name          = "${local.prefix}-${each.key}-ec2"
  instance_type = each.value.instance_type
  ami_id        = each.value.ami_id
  subnet_id     = local.private_subnet_ids[each.value.subnet_index]
  security_group_ids = concat(
    [for k in each.value.security_group_keys : local.security_group_ids[k]],
    each.value.expose_via_alb && var.alb.enabled ? [module.ec2_alb_security_group[each.key].security_group_id] : [],
  )
  associate_public_ip_address = each.value.associate_public_ip_address
  root_volume_size            = each.value.root_volume_size
  kms_key_arn                 = local.kms_key_arn
  iam_role_policies           = each.value.iam_role_policies
  permissions_boundary        = var.global.permissions_boundary_arn
  user_data                   = each.value.user_data
  disable_api_termination     = var.global.deletion_protection

  tags = local.tags
}

# EC2 instances published through the ALB get their own SG: target port open to the ALB SG only.
module "ec2_alb_security_group" {
  source   = "../security-group"
  for_each = var.alb.enabled ? local.exposed_instances : {}

  name        = "${local.prefix}-${each.key}-ec2-sg"
  description = "ALB to EC2 instance ${local.prefix}-${each.key}"
  vpc_id      = local.vpc_id
  ingress_rules = {
    alb = {
      description                  = "Target port from the ALB"
      from_port                    = each.value.target_port
      to_port                      = each.value.target_port
      ip_protocol                  = "tcp"
      cidr_ipv4                    = null
      cidr_ipv6                    = null
      prefix_list_id               = null
      referenced_security_group_id = module.alb[0].security_group_id
    }
  }
  egress_rules = {}

  # Guardrail, not a tunable: this SG only admits the ALB.
  allow_all_egress     = false
  allow_public_ingress = false

  tags = local.tags
}

# Attachments stay outside the ALB module: instance IDs are known only after apply and must not
# decide the shape of the ALB module inputs.
resource "aws_lb_target_group_attachment" "ec2" {
  for_each = var.alb.enabled ? local.exposed_instances : {}

  target_group_arn = module.alb[0].target_groups["ec2-${each.key}"].arn
  target_id        = module.ec2[each.key].instance_id
  port             = each.value.target_port
}
