variable "name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes minor version. Pin it; upgrades are a deliberate change."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the cluster."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for worker nodes."
  type        = list(string)
}

variable "control_plane_subnet_ids" {
  description = "Subnets for the control plane ENIs (intra subnets). Null reuses subnet_ids."
  type        = list(string)
  default     = null
}

variable "endpoint_public_access" {
  description = "Expose the API server endpoint publicly. Keep false and reach it through VPN, bastion or SSM."
  type        = bool
}

variable "endpoint_public_access_cidrs" {
  description = "CIDRs allowed to reach the public endpoint. Must not be empty when the endpoint is public."
  type        = list(string)
  default     = []

  validation {
    condition     = !contains(var.endpoint_public_access_cidrs, "0.0.0.0/0")
    error_message = "endpoint_public_access_cidrs must not contain 0.0.0.0/0; list the admin networks instead."
  }
}

variable "enabled_log_types" {
  description = "Control plane log types sent to CloudWatch."
  type        = list(string)
}

variable "log_retention_in_days" {
  description = "Retention of the control plane log group."
  type        = number
}

variable "kms_key_arn" {
  description = "Existing KMS key for envelope encryption of Kubernetes secrets and the control plane log group. Used when create_kms_key = false."
  type        = string
  default     = null
}

variable "create_kms_key" {
  description = "Create a dedicated KMS key for the cluster. Set false when passing kms_key_arn; a plain flag keeps count known at plan time even if the key is created in the same apply."
  type        = bool
}

variable "oidc_thumbprints" {
  description = "Thumbprints recorded on the IRSA OIDC provider. IAM ignores them for EKS issuers; a fixed value avoids a recurring diff."
  type        = list(string)
}

variable "deletion_protection" {
  description = "Protect the cluster from deletion."
  type        = bool
}

variable "enable_cluster_creator_admin_permissions" {
  description = "Grant the identity that creates the cluster cluster-admin through an access entry."
  type        = bool
}

variable "access_entries" {
  description = "EKS access entries (terraform-aws-modules/eks shape). Preferred over aws-auth."
  type        = any
  default     = {}
}

variable "addons" {
  description = "EKS add-ons (terraform-aws-modules/eks shape), e.g. coredns, kube-proxy, vpc-cni, eks-pod-identity-agent."
  type        = any
  default     = {}
}

variable "node_groups" {
  description = "EKS managed node groups (eks_managed_node_groups attributes plus disk_size for the root volume)."
  type        = any
}

variable "permissions_boundary" {
  description = "Permissions boundary of the cluster and node roles. Null sets none."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the cluster and its resources."
  type        = map(string)
  default     = {}
}
