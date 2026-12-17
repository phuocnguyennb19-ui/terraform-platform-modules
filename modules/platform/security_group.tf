################################################################################
# Security groups
################################################################################

variable "security_groups" {
  description = "Security groups keyed by short name; other components reference them by key."
  type = map(object({
    description          = string
    allow_all_egress     = bool
    allow_public_ingress = bool
    ingress_rules = map(object({
      description                  = string
      from_port                    = number
      to_port                      = number
      ip_protocol                  = string
      cidr_ipv4                    = string
      cidr_ipv6                    = string
      prefix_list_id               = string
      referenced_security_group_id = string
    }))
    egress_rules = map(object({
      description                  = string
      from_port                    = number
      to_port                      = number
      ip_protocol                  = string
      cidr_ipv4                    = string
      cidr_ipv6                    = string
      prefix_list_id               = string
      referenced_security_group_id = string
    }))
  }))
}

locals {
  security_group_ids = { for k, m in module.security_group : k => m.security_group_id }
}

module "security_group" {
  source   = "../security-group"
  for_each = var.security_groups

  name                 = "${local.prefix}-${each.key}-sg"
  description          = each.value.description
  vpc_id               = local.vpc_id
  ingress_rules        = each.value.ingress_rules
  egress_rules         = each.value.egress_rules
  allow_all_egress     = each.value.allow_all_egress
  allow_public_ingress = each.value.allow_public_ingress

  tags = local.tags
}
