module "this" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.30.2"

  name               = var.name
  kubernetes_version = var.kubernetes_version

  vpc_id                   = var.vpc_id
  subnet_ids               = var.subnet_ids
  control_plane_subnet_ids = var.control_plane_subnet_ids != null ? var.control_plane_subnet_ids : var.subnet_ids

  endpoint_private_access      = true
  endpoint_public_access       = var.endpoint_public_access
  endpoint_public_access_cidrs = var.endpoint_public_access ? var.endpoint_public_access_cidrs : null

  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = var.enable_cluster_creator_admin_permissions
  access_entries                           = var.access_entries

  iam_role_permissions_boundary      = var.permissions_boundary
  node_iam_role_permissions_boundary = var.permissions_boundary

  enable_irsa = true
  # IAM validates EKS OIDC issuers against its own trusted CAs and ignores the thumbprint.
  # A fixed value avoids a TLS fetch at plan time and keeps thumbprint_list (optional+computed)
  # from drifting against the value IAM would otherwise fill in.
  include_oidc_root_ca_thumbprint = false
  custom_oidc_thumbprints         = var.oidc_thumbprints

  create_kms_key = var.create_kms_key
  encryption_config = {
    provider_key_arn = var.create_kms_key ? null : var.kms_key_arn
    resources        = ["secrets"]
  }

  enabled_log_types                      = var.enabled_log_types
  cloudwatch_log_group_retention_in_days = var.log_retention_in_days
  cloudwatch_log_group_kms_key_id        = var.kms_key_arn

  deletion_protection = var.deletion_protection

  addons                  = var.addons
  eks_managed_node_groups = local.node_groups

  tags = var.tags
}
