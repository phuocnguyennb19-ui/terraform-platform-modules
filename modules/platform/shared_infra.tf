################################################################################
# Shared infrastructure: an application with an infra section runs in the VPC, ECS cluster and ALB
# that the stack <infra.project> (infra/<env>/) created for the same environment. They are looked
# up by name, read-only, and only what the application uses: a missing one fails the plan.
################################################################################

variable "infra" {
  description = "Shared infrastructure the application runs in: project of the infra stack, and the port of the ALB listener that takes the application's rules. The names are needed only if the infra stack does not use <env>-<project>-vpc|alb|ecs|kms."
  type = object({
    enabled           = bool
    project           = string
    alb_listener_port = number
    vpc_name          = optional(string)
    alb_name          = optional(string)
    ecs_cluster_name  = optional(string)
    kms_name          = optional(string)
  })

  validation {
    condition     = !var.infra.enabled || try(length(var.infra.project) > 0, false)
    error_message = "infra.project is required: the project of the stack that owns the VPC and the cluster."
  }

  validation {
    condition     = !var.infra.enabled || try(contains([80, 443], var.infra.alb_listener_port), false)
    error_message = "infra.alb_listener_port must be 443 (ALB with a certificate) or 80 (internal ALB without one)."
  }
}

locals {
  infra_prefix = var.infra.enabled ? "${var.environment_short}-${var.infra.project}" : ""
  infra_names = {
    vpc = coalesce(var.infra.vpc_name, "${local.infra_prefix}-vpc")
    alb = coalesce(var.infra.alb_name, "${local.infra_prefix}-alb")
    ecs = coalesce(var.infra.ecs_cluster_name, "${local.infra_prefix}-ecs")
    kms = coalesce(var.infra.kms_name, "${local.infra_prefix}-kms")
  }

  # A component the application enables itself wins over the shared one.
  use_shared_ecs = var.infra.enabled && !var.ecs.enabled && length(var.ecs_services) > 0
  use_shared_alb = var.infra.enabled && !var.alb.enabled && length(local.exposed_services) > 0
  use_shared_kms = var.infra.enabled && !var.kms.enabled

  # Services that share a host with another service of this application. The rule with the lowest
  # priority wins, so AWS must not be the one to number them.
  shares_host = {
    for k, s in local.exposed_services : k => length(setintersection(
      toset(coalesce(s.alb_host_headers, [])),
      toset(flatten([for o, t in local.exposed_services : coalesce(t.alb_host_headers, []) if o != k])),
    )) > 0
  }

  shared_subnet_ids = { for tier, s in data.aws_subnets.infra : tier => sort(s.ids) }
}

# The Environment tag must match too: a wrong naming.environment_short cannot reach another environment.
data "aws_vpc" "infra" {
  count = var.infra.enabled ? 1 : 0

  tags = {
    Name        = local.infra_names.vpc
    Environment = var.environment
  }
}

data "aws_subnets" "infra" {
  for_each = var.infra.enabled ? toset(["public", "private", "intra"]) : toset([])

  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.infra[0].id]
  }
  filter {
    name   = "tag:Tier"
    values = [each.key]
  }
}

data "aws_db_subnet_group" "infra" {
  count = var.infra.enabled && length(var.rds_instances) > 0 ? 1 : 0

  name = "${trimsuffix(local.infra_names.vpc, "-vpc")}-database-subnet-group"
}

# The infra key encrypts what the application creates, unless the application has its own kms section.
data "aws_kms_alias" "infra" {
  count = local.use_shared_kms ? 1 : 0

  name = "alias/${local.infra_names.kms}"
}

data "aws_ecs_cluster" "infra" {
  count = local.use_shared_ecs ? 1 : 0

  cluster_name = local.infra_names.ecs
}

data "aws_lb" "infra" {
  count = local.use_shared_alb ? 1 : 0

  name = local.infra_names.alb
}

data "aws_lb_listener" "infra" {
  count = local.use_shared_alb ? 1 : 0

  load_balancer_arn = data.aws_lb.infra[0].arn
  port              = var.infra.alb_listener_port

  lifecycle {
    postcondition {
      condition     = self.protocol == "HTTPS" || (data.aws_lb.infra[0].internal && !anytrue([for a in self.default_action : a.type == "redirect"]))
      error_message = "infra.alb_listener_port: port ${var.infra.alb_listener_port} of ${local.infra_names.alb} is plain HTTP on a public ALB, or only redirects to HTTPS. Use 443."
    }
  }
}

# On the shared ALB the application owns only its target groups and listener rules.
resource "aws_lb_target_group" "shared" {
  for_each = local.use_shared_alb ? local.exposed_services : {}

  name                 = local.ecs_target_groups["ecs-${each.key}"].name
  vpc_id               = local.vpc_id
  protocol             = "HTTP"
  port                 = local.ecs_target_groups["ecs-${each.key}"].port
  target_type          = "ip"
  deregistration_delay = each.value.deregistration_delay

  health_check {
    path                = each.value.health_check_path
    matcher             = each.value.health_check_matcher
    interval            = each.value.health_check_interval
    timeout             = each.value.health_check_timeout
    healthy_threshold   = each.value.healthy_threshold
    unhealthy_threshold = each.value.unhealthy_threshold
  }

  tags = local.tags
}

resource "aws_lb_listener_rule" "shared" {
  for_each = local.use_shared_alb ? local.exposed_services : {}

  listener_arn = data.aws_lb_listener.infra[0].arn
  # Null: AWS takes the next free priority. Applications do not know each other's numbers.
  priority = each.value.alb_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.shared[each.key].arn
  }

  condition {
    path_pattern {
      values = each.value.alb_path_patterns
    }
  }

  condition {
    host_header {
      values = coalesce(each.value.alb_host_headers, [])
    }
  }

  tags = local.tags

  lifecycle {
    # Every application shares this listener: a rule without a host would take the others' traffic.
    precondition {
      condition     = length(coalesce(each.value.alb_host_headers, [])) > 0
      error_message = "ecs_services.${each.key}: alb_host_headers is required on the shared ALB."
    }
    precondition {
      condition     = !anytrue([for h in coalesce(each.value.alb_host_headers, []) : strcontains(h, "*") || strcontains(h, "?")])
      error_message = "ecs_services.${each.key}: no wildcards in alb_host_headers on the shared ALB, they match the hosts of other applications."
    }
    precondition {
      condition     = each.value.alb_priority != null || !local.shares_host[each.key]
      error_message = "ecs_services.${each.key}: another service of this application uses the same host. Set alb_priority on both, the lowest for the most specific path."
    }
  }
}
