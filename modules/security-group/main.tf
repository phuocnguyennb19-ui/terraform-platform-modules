module "this" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "6.0.0"

  name            = var.name
  use_name_prefix = false
  description     = coalesce(var.description, "Managed by Terraform: ${var.name}")
  vpc_id          = var.vpc_id

  ingress_rules = var.ingress_rules
  egress_rules  = local.egress_rules

  revoke_rules_on_delete = true

  tags = var.tags
}

