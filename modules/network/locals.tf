locals {
  identity = module.values.identity
  global   = module.values.sections.global
  kms      = module.values.sections.kms
  vpc      = module.values.sections.vpc
  vpce     = module.values.sections.vpc_endpoints

  prefix = module.common.name_prefix
  tags   = module.common.tags

  # ap-southeast-1a -> 1a
  az_codes = [for az in module.values.azs : regex("[0-9]+[a-z]$", az)]
  subnet_names = { for tier in ["public", "private", "database", "intra"] :
    tier => [for c in local.az_codes : "${local.prefix}-${tier}-${c}-subnet"]
  }

  ingress_rules = { for k, r in module.values.security_group_rules : k => r if r.direction == "ingress" }
  egress_rules  = { for k, r in module.values.security_group_rules : k => r if r.direction == "egress" }

  # "self" is the rule's own group; any other value is a key of security_groups.
  referenced_group_ids = {
    for k, r in module.values.security_group_rules : k => (
      r.security_group == null ? null :
      r.security_group == "self" ? module.security_group[r.security_group_key].id :
      module.security_group[r.security_group].id
    )
  }

  interface_security_group_ids = (
    length(local.vpce.interface) == 0 ? [] : [module.security_group[local.vpce.interface_security_group].id]
  )

  # Service names are built here instead of looked up, so plan needs no DescribeVpcEndpointServices.
  # Gateway and interface entries carry the same attributes so the map has one element type.
  vpc_endpoints = merge(
    {
      for svc in local.vpce.gateway : svc => {
        service_type        = "Gateway"
        service_endpoint    = "com.amazonaws.${local.identity.region}.${svc}"
        route_table_ids     = concat(module.vpc.private_route_table_ids, module.vpc.database_route_table_ids, module.vpc.intra_route_table_ids)
        private_dns_enabled = null
        tags                = { Name = "${local.prefix}-${replace(svc, ".", "-")}-vpce" }
      }
    },
    {
      for svc in local.vpce.interface : svc => {
        service_type        = "Interface"
        service_endpoint    = "com.amazonaws.${local.identity.region}.${svc}"
        route_table_ids     = null
        private_dns_enabled = true
        tags                = { Name = "${local.prefix}-${replace(svc, ".", "-")}-vpce" }
      }
    },
  )
}
