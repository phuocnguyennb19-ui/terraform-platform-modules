variable "name" {
  description = "VPC name, e.g. <project>-<env>-vpc."
  type        = string
}

variable "cidr" {
  description = "IPv4 CIDR of the VPC. The default subnet layout assumes a /16."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.cidr))
    error_message = "cidr must be a valid IPv4 CIDR block."
  }
}

variable "az_count" {
  description = "Number of availability zones to spread subnets across (ignored when azs is set)."
  type        = number
  validation {
    condition     = var.az_count >= 2 && var.az_count <= 6
    error_message = "az_count must be between 2 and 6."
  }
}

variable "azs" {
  description = "Explicit availability zones. Null picks the first az_count zones of the region."
  type        = list(string)
  default     = null
}

variable "public_subnets" {
  description = "Public subnet CIDRs. Null derives /24s from cidr."
  type        = list(string)
  default     = null
}

variable "private_subnets" {
  description = "Private (application) subnet CIDRs. Null derives /20s from cidr."
  type        = list(string)
  default     = null
}

variable "database_subnets" {
  description = "Database subnet CIDRs (no internet route). Null derives /24s from cidr."
  type        = list(string)
  default     = null
}

variable "intra_subnets" {
  description = "Intra subnet CIDRs (no internet route; e.g. EKS control plane ENIs). Null derives /24s from cidr."
  type        = list(string)
  default     = null
}

variable "subnet_names" {
  description = "Subnet names per tier (public, private, database, intra), in the order of azs. A tier left out gets <base_name>-<tier>-<1a>-subnet."
  type        = map(list(string))
  default     = {}
}

variable "base_name" {
  description = "<env>-<project>: names the objects created along with the VPC <base_name>[-<detail>]-<service>, e.g. dev-corenet-igw."
  type        = string
}

variable "create_database_subnets" {
  description = "Create the database subnet tier (one subnet per AZ, DB subnet group, route table without internet route). Required by RDS."
  type        = bool
}

variable "create_intra_subnets" {
  description = "Create the intra subnet tier (one subnet per AZ, no internet route), used for the EKS control plane ENIs."
  type        = bool
}

variable "enable_nat_gateway" {
  description = "Create NAT gateways for private subnet egress."
  type        = bool
}

variable "single_nat_gateway" {
  description = "Use one shared NAT gateway (cheaper, single AZ point of failure)."
  type        = bool
}

variable "one_nat_gateway_per_az" {
  description = "One NAT gateway per AZ (highly available)."
  type        = bool
}

variable "enable_flow_log" {
  description = "Ship VPC flow logs to an encrypted CloudWatch log group."
  type        = bool
}

variable "flow_log_retention_in_days" {
  description = "Retention of the flow log group."
  type        = number
}

variable "flow_log_max_aggregation_interval" {
  description = "Flow log aggregation interval in seconds (60 or 600)."
  type        = number
}

variable "kms_key_arn" {
  description = "KMS key for the flow log group. Null uses CloudWatch default encryption."
  type        = string
  default     = null
}

variable "enable_eks_subnet_tags" {
  description = "Add kubernetes.io/role/elb and internal-elb tags so EKS load balancers discover the subnets."
  type        = bool
}

variable "permissions_boundary" {
  description = "Permissions boundary of the flow log role. Null sets none."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to all VPC resources."
  type        = map(string)
  default     = {}
}
