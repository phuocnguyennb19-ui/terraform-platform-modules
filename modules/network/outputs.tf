output "name_prefix" {
  description = "Resource name prefix: <env_short>-<project>."
  value       = local.prefix
}

output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "VPC IPv4 CIDR."
  value       = module.vpc.vpc_cidr_block
}

output "azs" {
  description = "Availability zones in use."
  value       = module.vpc.azs
}

output "igw_id" {
  description = "Internet gateway ID."
  value       = module.vpc.igw_id
}

output "nat_gateway_ids" {
  description = "NAT gateway IDs."
  value       = module.vpc.natgw_ids
}

output "nat_public_ips" {
  description = "Elastic IPs of the NAT gateways (for egress allowlists of third parties)."
  value       = module.vpc.nat_public_ips
}

output "subnets" {
  description = "Subnet IDs and CIDRs per tier."
  value = {
    public   = { ids = module.vpc.public_subnets, cidrs = module.vpc.public_subnets_cidr_blocks }
    private  = { ids = module.vpc.private_subnets, cidrs = module.vpc.private_subnets_cidr_blocks }
    database = { ids = module.vpc.database_subnets, cidrs = module.vpc.database_subnets_cidr_blocks }
    intra    = { ids = module.vpc.intra_subnets, cidrs = module.vpc.intra_subnets_cidr_blocks }
  }
}

output "database_subnet_group_name" {
  description = "DB subnet group name for RDS."
  value       = module.vpc.database_subnet_group_name
}

output "route_table_ids" {
  description = "Route table IDs per tier."
  value = {
    public   = module.vpc.public_route_table_ids
    private  = module.vpc.private_route_table_ids
    database = module.vpc.database_route_table_ids
    intra    = module.vpc.intra_route_table_ids
  }
}

output "network_acl_ids" {
  description = "Dedicated NACL ID per tier, and the locked default NACL."
  value = {
    public   = module.vpc.public_network_acl_id
    private  = module.vpc.private_network_acl_id
    database = module.vpc.database_network_acl_id
    intra    = module.vpc.intra_network_acl_id
    default  = module.vpc.default_network_acl_id
  }
}

output "security_group_ids" {
  description = "Security group IDs by key of security_groups."
  value       = { for k, m in module.security_group : k => m.id }
}

output "vpc_endpoint_ids" {
  description = "VPC endpoint IDs by service."
  value       = { for k, e in module.vpc_endpoints.endpoints : k => e.id }
}

output "flow_log" {
  description = "VPC flow log ID and its destination log group."
  value = {
    id              = module.vpc.vpc_flow_log_id
    destination_arn = module.vpc.vpc_flow_log_destination_arn
  }
}

output "kms_key_arn" {
  description = "KMS key that encrypts the flow log group."
  value       = module.kms.key_arn
}
