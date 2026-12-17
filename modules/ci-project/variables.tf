variable "project" {
  description = "Project of the application, as in its value.yml."
  type        = string
}

variable "environment" {
  description = "dev, staging or production."
  type        = string
}

variable "environment_short" {
  description = "Short environment code, as in naming.environment_short of the application."
  type        = string
}

variable "region" {
  description = "AWS region."
  type        = string
}

variable "account_id" {
  description = "AWS account ID."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the GitLab OIDC provider in IAM."
  type        = string
}

variable "oidc_provider_host" {
  description = "Host of the GitLab OIDC provider, without https://."
  type        = string
}

variable "gitlab_project_path" {
  description = "GitLab project of the application: <group>/<project>."
  type        = string
}

variable "gitlab_project_id" {
  description = "GitLab project ID, part of the state key."
  type        = number
}

variable "refs" {
  description = "Refs that may assume the roles: branch:<name> or tag:<name>, * allowed."
  type        = list(string)
}

variable "state_bucket" {
  description = "S3 bucket with the Terraform state of the applications."
  type        = string
}

variable "ecs_cluster_name" {
  description = "Cluster the application's services run in."
  type        = string
}

variable "alb_name" {
  description = "Load balancer the application adds its rules to."
  type        = string
}

variable "kms_key_arn" {
  description = "KMS key of the infra stack."
  type        = string
}

variable "tags" {
  description = "Tags applied to the roles and the boundary."
  type        = map(string)
  default     = {}
}
