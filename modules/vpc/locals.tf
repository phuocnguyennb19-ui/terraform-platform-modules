locals {
  azs      = var.azs != null ? var.azs : slice(data.aws_availability_zones.available.names, 0, var.az_count)
  az_range = range(length(local.azs))

  # /16 layout: private 10.x.0.0/20 .. ; public 10.x.48.0/24 ..; database 10.x.64.0/24 ..; intra 10.x.80.0/24 ..
  private_subnets  = var.private_subnets != null ? var.private_subnets : [for i in local.az_range : cidrsubnet(var.cidr, 4, i)]
  public_subnets   = var.public_subnets != null ? var.public_subnets : [for i in local.az_range : cidrsubnet(var.cidr, 8, 48 + i)]
  database_subnets = !var.create_database_subnets ? [] : var.database_subnets != null ? var.database_subnets : [for i in local.az_range : cidrsubnet(var.cidr, 8, 64 + i)]
  intra_subnets    = !var.create_intra_subnets ? [] : var.intra_subnets != null ? var.intra_subnets : [for i in local.az_range : cidrsubnet(var.cidr, 8, 80 + i)]

  # ap-southeast-1a -> 1a
  az_codes = [for az in local.azs : regex("[0-9]+[a-z]$", az)]

  subnet_names = { for tier in ["public", "private", "database", "intra"] :
    tier => lookup(var.subnet_names, tier, [for c in local.az_codes : "${var.base_name}-${tier}-${c}-subnet"])
  }

  # Name tag per object. With one NAT gateway per AZ, the private and database
  # route tables keep the parent module's names: it takes only one Name for all of them.
  name_tags = { for k in ["igw", "public-rtb", "private-rtb", "database-rtb", "intra-rtb", "vpc-flow-log"] :
    k => { Name = "${var.base_name}-${k}" }
  }

  public_subnet_tags  = var.enable_eks_subnet_tags ? { "kubernetes.io/role/elb" = "1" } : {}
  private_subnet_tags = var.enable_eks_subnet_tags ? { "kubernetes.io/role/internal-elb" = "1" } : {}
}
