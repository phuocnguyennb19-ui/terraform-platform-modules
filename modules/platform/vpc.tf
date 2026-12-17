################################################################################
# VPC: network of the stack
################################################################################

variable "vpc" {
  description = "VPC settings. name: <env>-<project>-vpc also names the gateways, route tables and the DB subnet group <env>-<project>-...; null gives <prefix>-vpc. subnets: tier => subnet name => AZ and CIDR; left out, az_count subnets per tier are derived from cidr."
  type = object({
    enabled  = bool
    name     = optional(string)
    cidr     = string
    az_count = optional(number)
    subnets = optional(map(map(object({
      az   = string
      cidr = string
    }))))
    create_database_subnets           = bool
    create_intra_subnets              = bool
    enable_nat_gateway                = bool
    single_nat_gateway                = bool
    one_nat_gateway_per_az            = bool
    enable_flow_log                   = bool
    flow_log_max_aggregation_interval = number
  })

  validation {
    condition = var.vpc.subnets == null ? true : (
      length(setsubtract(keys(var.vpc.subnets), ["public", "private", "database", "intra"])) == 0 &&
      alltrue([
        for tier in concat(
          ["public", "private"],
          coalesce(var.vpc.create_database_subnets, false) ? ["database"] : [],
          coalesce(var.vpc.create_intra_subnets, false) ? ["intra"] : [],
        ) : contains(keys(var.vpc.subnets), tier)
      ])
    )
    error_message = "vpc.subnets needs the tiers public and private, plus database and intra when create_database_subnets / create_intra_subnets are true, and no others."
  }

  validation {
    condition = var.vpc.subnets == null ? true : alltrue([
      for tier in values(var.vpc.subnets) :
      join(",", sort([for s in values(tier) : s.az])) == join(",", sort(distinct(flatten([for t in values(var.vpc.subnets) : [for s in values(t) : s.az]]))))
    ])
    error_message = "Every tier of vpc.subnets needs exactly one subnet in each availability zone in use."
  }
}

locals {
  needs_vpc = (
    var.alb.enabled || var.ecs.enabled || var.eks.enabled ||
    length(var.ec2_instances) > 0 || length(var.rds_instances) > 0 || length(var.security_groups) > 0 ||
    anytrue([for f in values(var.lambda_functions) : f.in_vpc])
  )

  vpc_id                     = one(concat(module.vpc[*].vpc_id, data.aws_vpc.infra[*].id))
  vpc_cidr_block             = one(concat(module.vpc[*].vpc_cidr_block, data.aws_vpc.infra[*].cidr_block))
  public_subnet_ids          = try(module.vpc[0].public_subnet_ids, local.shared_subnet_ids["public"], [])
  private_subnet_ids         = try(module.vpc[0].private_subnet_ids, local.shared_subnet_ids["private"], [])
  intra_subnet_ids           = try(module.vpc[0].intra_subnet_ids, local.shared_subnet_ids["intra"], [])
  database_subnet_group_name = one(concat(module.vpc[*].database_subnet_group_name, data.aws_db_subnet_group.infra[*].name))

  # vpc.subnets (tier => name => az, cidr) as lists in AZ order, the shape of the VPC module.
  subnet_azs = var.vpc.subnets == null ? null : sort(distinct(flatten([for t in values(var.vpc.subnets) : [for s in values(t) : s.az]])))

  subnets_by_az = {
    for tier, subnets in coalesce(var.vpc.subnets, {}) : tier => [
      for az in local.subnet_azs : one([for name, s in subnets : { name = name, cidr = s.cidr } if s.az == az])
    ]
  }
}

module "vpc" {
  source = "../vpc"
  count  = var.vpc.enabled ? 1 : 0

  name = coalesce(var.vpc.name, "${local.prefix}-vpc")
  # dev-corenet-vpc: the gateways, route tables, ... become dev-corenet-igw, dev-corenet-1a-nat, ...
  base_name = trimsuffix(coalesce(var.vpc.name, local.prefix), "-vpc")

  cidr     = var.vpc.cidr
  az_count = local.subnet_azs == null ? var.vpc.az_count : length(local.subnet_azs)
  azs      = local.subnet_azs

  public_subnets   = try(local.subnets_by_az["public"][*].cidr, null)
  private_subnets  = try(local.subnets_by_az["private"][*].cidr, null)
  database_subnets = try(local.subnets_by_az["database"][*].cidr, null)
  intra_subnets    = try(local.subnets_by_az["intra"][*].cidr, null)
  subnet_names     = { for tier, subnets in local.subnets_by_az : tier => subnets[*].name }

  create_database_subnets = var.vpc.create_database_subnets
  create_intra_subnets    = var.vpc.create_intra_subnets

  enable_nat_gateway     = var.vpc.enable_nat_gateway
  single_nat_gateway     = var.vpc.single_nat_gateway
  one_nat_gateway_per_az = var.vpc.one_nat_gateway_per_az

  enable_flow_log                   = var.vpc.enable_flow_log
  flow_log_retention_in_days        = var.global.log_retention_days
  flow_log_max_aggregation_interval = var.vpc.flow_log_max_aggregation_interval
  kms_key_arn                       = local.kms_key_arn
  enable_eks_subnet_tags            = var.eks.enabled
  permissions_boundary              = var.global.permissions_boundary_arn

  tags = local.tags
}
