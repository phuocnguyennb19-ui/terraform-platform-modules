################################################################################
# EKS
################################################################################

variable "eks" {
  description = "EKS cluster."
  type = object({
    enabled                      = bool
    kubernetes_version           = string
    endpoint_public_access       = bool
    endpoint_public_access_cidrs = list(string)
    enabled_log_types            = list(string)
    oidc_thumbprints             = list(string)
    cluster_creator_admin        = bool
  })
}

variable "eks_node_groups" {
  description = "EKS managed node groups keyed by short name."
  type = map(object({
    instance_types = list(string)
    capacity_type  = string
    ami_type       = string
    min_size       = number
    max_size       = number
    desired_size   = number
    disk_size      = number
  }))
}

variable "eks_access_entries" {
  description = "EKS access entries (terraform-aws-modules/eks shape)."
  type        = any
}

variable "eks_addons" {
  description = "EKS add-ons (terraform-aws-modules/eks shape)."
  type        = any
}

module "eks" {
  source = "../eks"
  count  = var.eks.enabled ? 1 : 0

  name                     = "${local.prefix}-eks"
  kubernetes_version       = var.eks.kubernetes_version
  vpc_id                   = local.vpc_id
  subnet_ids               = local.private_subnet_ids
  control_plane_subnet_ids = local.intra_subnet_ids

  endpoint_public_access       = var.eks.endpoint_public_access
  endpoint_public_access_cidrs = var.eks.endpoint_public_access_cidrs

  enabled_log_types     = var.eks.enabled_log_types
  log_retention_in_days = var.global.log_retention_days
  kms_key_arn           = local.kms_key_arn
  create_kms_key        = !local.kms_enabled
  oidc_thumbprints      = var.eks.oidc_thumbprints
  deletion_protection   = var.global.deletion_protection
  permissions_boundary  = var.global.permissions_boundary_arn

  enable_cluster_creator_admin_permissions = var.eks.cluster_creator_admin
  access_entries                           = var.eks_access_entries
  addons                                   = var.eks_addons
  node_groups                              = var.eks_node_groups

  tags = local.tags
}
