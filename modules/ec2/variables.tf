variable "name" {
  description = "Instance name (Name tag)."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
}

variable "ami_id" {
  description = "AMI ID. Null resolves the latest Amazon Linux 2023 AMI via SSM (pinned at first apply)."
  type        = string
  default     = null
}

variable "subnet_id" {
  description = "Subnet for the instance; use a private subnet."
  type        = string
}

variable "security_group_ids" {
  description = "Security groups attached to the instance."
  type        = list(string)
}

variable "associate_public_ip_address" {
  description = "Assign a public IP. Keep false and reach the instance through SSM Session Manager."
  type        = bool
}

variable "root_volume_size" {
  description = "Root volume size in GiB."
  type        = number
}

variable "kms_key_arn" {
  description = "KMS key for EBS encryption. Null uses the AWS managed aws/ebs key; volumes are always encrypted."
  type        = string
  default     = null
}

variable "iam_role_policies" {
  description = "Extra managed policy ARNs for the instance role (map of name => ARN). AmazonSSMManagedInstanceCore is always attached."
  type        = map(string)
  default     = {}
}

variable "user_data" {
  description = "Cloud-init user data (plain text). Never put secrets here; read them from SSM or Secrets Manager at boot."
  type        = string
  default     = null
}

variable "disable_api_termination" {
  description = "Protect the instance from API termination."
  type        = bool
}

variable "permissions_boundary" {
  description = "Permissions boundary of the instance role. Null sets none."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the instance, its volumes and role."
  type        = map(string)
  default     = {}
}
