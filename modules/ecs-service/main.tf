# Service only: the parent "service" submodule with create_task_definition = false runs the
# task definition built by modules/ecs-task-definition.
module "this" {
  source  = "terraform-aws-modules/ecs/aws//modules/service"
  version = "7.8.0"

  name        = var.name
  cluster_arn = var.cluster_arn

  create_task_definition = false
  task_definition_arn    = var.task_definition_arn

  # No launch type: the cluster default capacity provider strategy (FARGATE/FARGATE_SPOT) applies.
  launch_type      = null
  subnet_ids       = var.subnet_ids
  assign_public_ip = false

  create_security_group          = true
  vpc_id                         = var.vpc_id
  security_group_name            = coalesce(var.security_group_name, "${var.name}-ecs")
  security_group_use_name_prefix = false
  security_group_ids             = var.security_group_ids
  security_group_ingress_rules   = local.ingress_rules
  security_group_egress_rules = {
    https = {
      description = "HTTPS to AWS APIs, ECR and external services"
      from_port   = 443
      to_port     = 443
      ip_protocol = "tcp"
      cidr_ipv4   = "0.0.0.0/0"
    }
    vpc = {
      description = "Any port inside the VPC (databases, internal services)"
      ip_protocol = "-1"
      cidr_ipv4   = var.vpc_cidr_block
    }
  }

  load_balancer                     = local.load_balancers
  health_check_grace_period_seconds = local.has_load_balancer ? var.health_check_grace_period_seconds : null

  desired_count              = var.desired_count
  enable_autoscaling         = true
  autoscaling_min_capacity   = var.min_capacity
  autoscaling_max_capacity   = var.max_capacity
  deployment_circuit_breaker = { enable = true, rollback = true }

  enable_execute_command  = var.enable_execute_command
  enable_ecs_managed_tags = true
  propagate_tags          = "SERVICE"
  # The apply fails when the new tasks do not start, instead of reporting success.
  wait_for_steady_state = true

  tags = var.tags
}

# A service that the circuit breaker rolled back is steady too, but runs the previous revision.
data "aws_ecs_service" "deployed" {
  service_name = var.name
  cluster_arn  = var.cluster_arn

  lifecycle {
    postcondition {
      condition     = self.task_definition == var.task_definition_arn
      error_message = "${var.name} runs ${self.task_definition} instead of ${var.task_definition_arn}: the deployment was rolled back. See the service events and the container logs."
    }
  }

  depends_on = [module.this]
}
