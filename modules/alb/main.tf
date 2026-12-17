data "aws_vpc" "this" {
  id = var.vpc_id
}

module "this" {
  source  = "terraform-aws-modules/alb/aws"
  version = "10.5.1"

  name               = var.name
  load_balancer_type = "application"
  internal           = var.internal
  vpc_id             = var.vpc_id
  subnets            = var.subnet_ids
  idle_timeout       = var.idle_timeout

  enable_deletion_protection = var.deletion_protection
  drop_invalid_header_fields = true
  desync_mitigation_mode     = "defensive"
  enable_http2               = true

  access_logs = !var.enable_access_logs ? null : {
    bucket = var.access_logs_bucket
    prefix = var.name
  }

  security_group_name            = coalesce(var.security_group_name, "${var.name}-alb")
  security_group_use_name_prefix = false
  security_group_ingress_rules   = local.ingress_rules
  # Egress only towards targets inside the VPC.
  security_group_egress_rules = {
    vpc = {
      ip_protocol = "-1"
      cidr_ipv4   = data.aws_vpc.this.cidr_block
      description = "To targets in the VPC"
    }
  }

  listeners     = local.listeners
  target_groups = var.target_groups

  associate_web_acl = var.associate_web_acl
  web_acl_arn       = var.web_acl_arn

  tags = var.tags
}
