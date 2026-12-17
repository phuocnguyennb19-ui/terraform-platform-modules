data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

module "this" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = var.name
  cidr = var.cidr
  azs  = local.azs

  public_subnets   = local.public_subnets
  private_subnets  = local.private_subnets
  database_subnets = local.database_subnets
  intra_subnets    = local.intra_subnets

  public_subnet_names   = local.subnet_names["public"]
  private_subnet_names  = local.subnet_names["private"]
  database_subnet_names = local.subnet_names["database"]
  intra_subnet_names    = local.subnet_names["intra"]

  # Tier: how application stacks find the subnets, whatever their names.
  public_subnet_tags   = merge({ Tier = "public" }, local.public_subnet_tags)
  private_subnet_tags  = merge({ Tier = "private" }, local.private_subnet_tags)
  database_subnet_tags = { Tier = "database" }
  intra_subnet_tags    = { Tier = "intra" }

  igw_tags                  = local.name_tags["igw"]
  nat_gateway_names         = [for c in local.az_codes : "${var.base_name}-${c}-nat"]
  nat_eip_names             = [for c in local.az_codes : "${var.base_name}-nat-${c}-eip"]
  public_route_table_tags   = local.name_tags["public-rtb"]
  intra_route_table_tags    = local.name_tags["intra-rtb"]
  private_route_table_tags  = var.single_nat_gateway ? local.name_tags["private-rtb"] : {}
  database_route_table_tags = var.single_nat_gateway ? local.name_tags["database-rtb"] : {}
  vpc_flow_log_tags         = local.name_tags["vpc-flow-log"]

  database_subnet_group_name  = "${var.base_name}-database-subnet-group"
  default_security_group_name = "${var.base_name}-default-sg"
  default_network_acl_name    = "${var.base_name}-default-nacl"
  default_route_table_name    = "${var.base_name}-default-rtb"

  create_database_subnet_group       = var.create_database_subnets
  create_database_subnet_route_table = var.create_database_subnets

  enable_dns_hostnames    = true
  enable_dns_support      = true
  map_public_ip_on_launch = false

  enable_nat_gateway     = var.enable_nat_gateway
  single_nat_gateway     = var.single_nat_gateway
  one_nat_gateway_per_az = var.one_nat_gateway_per_az

  # Lock down the default security group and NACL so nothing relies on them implicitly.
  manage_default_security_group  = true
  default_security_group_ingress = []
  default_security_group_egress  = []
  manage_default_network_acl     = true

  enable_flow_log                                 = var.enable_flow_log
  create_flow_log_cloudwatch_log_group            = var.enable_flow_log
  create_flow_log_cloudwatch_iam_role             = var.enable_flow_log
  flow_log_traffic_type                           = "ALL"
  flow_log_max_aggregation_interval               = var.flow_log_max_aggregation_interval
  flow_log_cloudwatch_log_group_retention_in_days = var.flow_log_retention_in_days
  flow_log_cloudwatch_log_group_kms_key_id        = var.kms_key_arn
  vpc_flow_log_iam_role_name                      = "${var.base_name}-vpc-flow-log-role"
  vpc_flow_log_iam_role_use_name_prefix           = false
  vpc_flow_log_iam_policy_name                    = "${var.base_name}-vpc-flow-log-policy"
  vpc_flow_log_iam_policy_use_name_prefix         = false
  vpc_flow_log_permissions_boundary               = var.permissions_boundary

  tags = var.tags
}
