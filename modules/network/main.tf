# Network entry module. A network root calls only this module:
#
#   module "network" {
#     source      = "git::https://git.example.com/platform/terraform-aws-platform.git//modules/network?ref=v1.0.0"
#     values      = yamldecode(file("${path.module}/values.yml"))
#     environment = "production"
#   }
#
# Values are rendered by ../network-values; this file holds the wiring and the fixed guardrails.

module "values" {
  source = "../network-values"

  values = var.values
}

module "common" {
  source = "../common"

  project             = local.identity.project
  environment         = var.environment
  environment_short   = module.values.environment_short
  region              = local.identity.region
  owner               = local.identity.owner
  cost_center         = local.global.cost_center
  repository          = local.global.repository
  data_classification = local.global.data_classification
  tags                = local.global.tags
}

################################################################################
# Encryption key for the flow log group
################################################################################

module "kms" {
  source = "../kms"

  name                            = "${local.prefix}-network-kms"
  description                     = "Encrypts the VPC flow logs of ${local.prefix}"
  deletion_window_in_days         = local.kms.deletion_window_in_days
  rotation_period_in_days         = local.kms.rotation_period_in_days
  multi_region                    = local.kms.multi_region
  key_administrators              = local.kms.key_administrators
  allow_cloudwatch_logs           = true
  allow_fargate_ephemeral_storage = false

  tags = local.tags
}

################################################################################
# VPC: subnets, internet gateway, NAT gateways, route tables, NACLs, flow logs
################################################################################

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = "${local.prefix}-vpc"
  cidr = local.vpc.cidr
  azs  = module.values.azs

  public_subnets   = local.vpc.public_subnets
  private_subnets  = local.vpc.private_subnets
  database_subnets = local.vpc.database_subnets
  intra_subnets    = local.vpc.intra_subnets

  public_subnet_names   = local.subnet_names["public"]
  private_subnet_names  = local.subnet_names["private"]
  database_subnet_names = local.subnet_names["database"]
  intra_subnet_names    = local.subnet_names["intra"]

  # Per-AZ private and database route tables keep the upstream names: one Name applies to all of them.
  igw_tags                  = { Name = "${local.prefix}-igw" }
  nat_gateway_names         = [for c in local.az_codes : "${local.prefix}-${c}-nat"]
  nat_eip_names             = [for c in local.az_codes : "${local.prefix}-nat-${c}-eip"]
  public_route_table_tags   = { Name = "${local.prefix}-public-rtb" }
  intra_route_table_tags    = { Name = "${local.prefix}-intra-rtb" }
  private_route_table_tags  = local.vpc.single_nat_gateway ? { Name = "${local.prefix}-private-rtb" } : {}
  database_route_table_tags = local.vpc.single_nat_gateway ? { Name = "${local.prefix}-database-rtb" } : {}
  public_acl_tags           = { Name = "${local.prefix}-public-nacl" }
  private_acl_tags          = { Name = "${local.prefix}-private-nacl" }
  database_acl_tags         = { Name = "${local.prefix}-database-nacl" }
  intra_acl_tags            = { Name = "${local.prefix}-intra-nacl" }
  vpc_flow_log_tags         = { Name = "${local.prefix}-vpc-flow-log" }

  database_subnet_group_name = "${local.prefix}-database-subnet-group"

  public_subnet_tags  = local.vpc.enable_eks_subnet_tags ? { "kubernetes.io/role/elb" = "1" } : {}
  private_subnet_tags = local.vpc.enable_eks_subnet_tags ? { "kubernetes.io/role/internal-elb" = "1" } : {}

  enable_dns_hostnames    = true
  enable_dns_support      = true
  map_public_ip_on_launch = false

  # Internet gateway for the public tier; NAT for the private tier (one shared or one per AZ).
  create_igw             = true
  enable_nat_gateway     = true
  single_nat_gateway     = local.vpc.single_nat_gateway
  one_nat_gateway_per_az = !local.vpc.single_nat_gateway

  # Database tier: own route table with no route to the internet, plus the RDS subnet group.
  create_database_subnet_group           = true
  create_database_subnet_route_table     = true
  create_database_internet_gateway_route = false
  create_database_nat_gateway_route      = false

  # Intra tier: one route table with local routes only (plus gateway endpoints), no IGW or NAT.

  # One dedicated NACL per tier, rules rendered from values.
  public_dedicated_network_acl   = true
  public_inbound_acl_rules       = module.values.nacl_rules.public.inbound
  public_outbound_acl_rules      = module.values.nacl_rules.public.outbound
  private_dedicated_network_acl  = true
  private_inbound_acl_rules      = module.values.nacl_rules.private.inbound
  private_outbound_acl_rules     = module.values.nacl_rules.private.outbound
  database_dedicated_network_acl = true
  database_inbound_acl_rules     = module.values.nacl_rules.database.inbound
  database_outbound_acl_rules    = module.values.nacl_rules.database.outbound
  intra_dedicated_network_acl    = true
  intra_inbound_acl_rules        = module.values.nacl_rules.intra.inbound
  intra_outbound_acl_rules       = module.values.nacl_rules.intra.outbound

  # Defaults adopted and emptied: nothing may rely on them implicitly.
  manage_default_security_group  = true
  default_security_group_name    = "${local.prefix}-default-sg"
  default_security_group_ingress = []
  default_security_group_egress  = []
  manage_default_network_acl     = true
  default_network_acl_name       = "${local.prefix}-default-nacl"
  default_network_acl_ingress    = []
  default_network_acl_egress     = []
  manage_default_route_table     = true
  default_route_table_name       = "${local.prefix}-default-rtb"
  default_route_table_routes     = []

  enable_flow_log                                 = true
  create_flow_log_cloudwatch_log_group            = true
  create_flow_log_cloudwatch_iam_role             = true
  flow_log_traffic_type                           = "ALL"
  flow_log_max_aggregation_interval               = local.vpc.flow_log_max_aggregation_interval
  flow_log_cloudwatch_log_group_retention_in_days = local.vpc.flow_log_retention_in_days
  flow_log_cloudwatch_log_group_kms_key_id        = module.kms.key_arn
  # Stable name (not the VPC ID, the upstream default), so replacing the VPC keeps the log group.
  flow_log_cloudwatch_log_group_name_suffix = "${local.prefix}-vpc"
  # true: terraform destroy leaves the log group (and its logs) in place.
  flow_log_cloudwatch_log_group_skip_destroy = local.vpc.flow_log_skip_destroy

  tags = local.tags
}

################################################################################
# Security groups
################################################################################

module "security_group" {
  source   = "terraform-aws-modules/security-group/aws"
  version  = "6.0.0"
  for_each = module.values.security_groups

  name                   = "${local.prefix}-${each.key}-sg"
  use_name_prefix        = false
  description            = each.value
  vpc_id                 = module.vpc.vpc_id
  revoke_rules_on_delete = true

  # Rules reference other groups of this same for_each, which a module input cannot do without a
  # cycle, so they are resources below; aws_vpc_security_group_rules_exclusive keeps them exclusive.
  enable_exclusive_rules = false

  tags = local.tags
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = local.ingress_rules

  security_group_id            = module.security_group[each.value.security_group_key].id
  description                  = each.value.description
  ip_protocol                  = each.value.ip_protocol
  from_port                    = each.value.ip_protocol == "-1" ? null : each.value.from_port
  to_port                      = each.value.ip_protocol == "-1" ? null : each.value.to_port
  cidr_ipv4                    = each.value.cidr_ipv4
  cidr_ipv6                    = each.value.cidr_ipv6
  referenced_security_group_id = local.referenced_group_ids[each.key]

  tags = merge(local.tags, { Name = "${local.prefix}-${replace(each.key, "/", "-")}-sgr" })
}

resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = local.egress_rules

  security_group_id            = module.security_group[each.value.security_group_key].id
  description                  = each.value.description
  ip_protocol                  = each.value.ip_protocol
  from_port                    = each.value.ip_protocol == "-1" ? null : each.value.from_port
  to_port                      = each.value.ip_protocol == "-1" ? null : each.value.to_port
  cidr_ipv4                    = each.value.cidr_ipv4
  cidr_ipv6                    = each.value.cidr_ipv6
  referenced_security_group_id = local.referenced_group_ids[each.key]

  tags = merge(local.tags, { Name = "${local.prefix}-${replace(each.key, "/", "-")}-sgr" })
}

# Rules added outside Terraform (console, other stacks) are removed on the next apply.
resource "aws_vpc_security_group_rules_exclusive" "this" {
  for_each = module.values.security_groups

  security_group_id = module.security_group[each.key].id
  ingress_rule_ids  = [for k, r in aws_vpc_security_group_ingress_rule.this : r.security_group_rule_id if local.ingress_rules[k].security_group_key == each.key]
  egress_rule_ids   = [for k, r in aws_vpc_security_group_egress_rule.this : r.security_group_rule_id if local.egress_rules[k].security_group_key == each.key]
}

################################################################################
# VPC endpoints: gateway (S3, DynamoDB) on the private, database and intra route tables,
# interface endpoints in the private subnets
################################################################################

module "vpc_endpoints" {
  source  = "terraform-aws-modules/vpc/aws//modules/vpc-endpoints"
  version = "6.9.0"

  # An explicit region skips the module's aws_vpc_endpoint_service lookup, which fails when a
  # region offers several services under one short name (e.g. s3 gateway and interface).
  region                = local.identity.region
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.private_subnets
  create_security_group = false
  security_group_ids    = local.interface_security_group_ids

  endpoints = local.vpc_endpoints

  tags = local.tags
}

################################################################################
# The provider must run in the account and region of the values file.
################################################################################

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

check "provider_matches_values" {
  assert {
    condition     = data.aws_caller_identity.current.account_id == tostring(local.identity.aws_account_id)
    error_message = "The AWS provider runs in account ${data.aws_caller_identity.current.account_id}, but the values file says ${local.identity.aws_account_id}."
  }
  assert {
    condition     = data.aws_region.current.region == local.identity.region
    error_message = "The AWS provider runs in ${data.aws_region.current.region}, but the values file says ${local.identity.region}."
  }
}
