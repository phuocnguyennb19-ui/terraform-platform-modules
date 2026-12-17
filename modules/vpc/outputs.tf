output "vpc_id" {
  description = "VPC ID."
  value       = module.this.vpc_id
}

output "vpc_cidr_block" {
  description = "VPC IPv4 CIDR."
  value       = module.this.vpc_cidr_block
}

output "azs" {
  description = "Availability zones in use."
  value       = local.azs
}

output "public_subnet_ids" {
  description = "Public subnet IDs."
  value       = module.this.public_subnets
}

output "private_subnet_ids" {
  description = "Private subnet IDs."
  value       = module.this.private_subnets
}

output "database_subnet_ids" {
  description = "Database subnet IDs."
  value       = module.this.database_subnets
}

output "database_subnet_group_name" {
  description = "DB subnet group name for RDS."
  value       = module.this.database_subnet_group_name
}

output "intra_subnet_ids" {
  description = "Intra subnet IDs."
  value       = module.this.intra_subnets
}

output "nat_public_ips" {
  description = "Elastic IPs of the NAT gateways (egress allowlisting)."
  value       = module.this.nat_public_ips
}
