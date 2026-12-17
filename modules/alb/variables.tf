variable "name" {
  description = "Load balancer name (max 32 chars)."
  type        = string

  validation {
    condition     = length(var.name) <= 32
    error_message = "ALB names are limited to 32 characters."
  }
}

variable "security_group_name" {
  description = "Name of the load balancer's security group. Null gives <name>-alb."
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "VPC of the load balancer and its security group."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the load balancer (public subnets when internal = false)."
  type        = list(string)
}

variable "internal" {
  description = "Internal (private) load balancer; false for an internet-facing ALB (then certificate_arn is required)."
  type        = bool
}

variable "ingress_cidr_blocks" {
  description = "IPv4 CIDRs allowed to reach the listeners."
  type        = list(string)
}

variable "certificate_arn" {
  description = "ACM certificate for the HTTPS listener. Null creates an HTTP-only listener (non-production only)."
  type        = string
  default     = null
}

variable "ssl_policy" {
  description = "TLS policy of the HTTPS listener."
  type        = string
}

variable "create_default_listeners" {
  description = "Create the secure default listeners: HTTP->HTTPS redirect plus HTTPS (404 default action), or HTTP only when certificate_arn is null."
  type        = bool
}

variable "listeners" {
  description = "Additional listeners (terraform-aws-modules/alb shape), merged over the defaults; reuse a default key (http, https) to replace it."
  type        = any
  default     = {}
}

variable "listener_rules" {
  description = "Rules (terraform-aws-modules/alb shape) attached to the default forwarding listener: HTTPS when certificate_arn is set, otherwise HTTP."
  type        = any
  default     = {}
}

variable "target_groups" {
  description = "Target group map (terraform-aws-modules/alb shape)."
  type        = any
  default     = {}
}

variable "deletion_protection" {
  description = "Enable deletion protection."
  type        = bool
}

variable "enable_access_logs" {
  description = "Write access logs to access_logs_bucket. Its own flag, because the bucket may be created in the same apply."
  type        = bool
}

variable "associate_web_acl" {
  description = "Attach web_acl_arn. Its own flag, because the web ACL may be created in the same apply."
  type        = bool
}

variable "access_logs_bucket" {
  description = "S3 bucket for access logs (needs the ELB log delivery policy, SSE-S3)."
  type        = string
  default     = null
}

variable "web_acl_arn" {
  description = "WAFv2 web ACL to associate."
  type        = string
  default     = null
}

variable "idle_timeout" {
  description = "Idle timeout in seconds."
  type        = number
}

variable "tags" {
  description = "Tags applied to the load balancer resources."
  type        = map(string)
  default     = {}
}
