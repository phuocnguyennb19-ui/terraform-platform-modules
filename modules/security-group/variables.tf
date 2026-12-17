variable "name" {
  description = "Security group name."
  type        = string
}

variable "description" {
  description = "Security group description."
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "VPC in which to create the group."
  type        = string
}

variable "ingress_rules" {
  description = "Map of ingress rules (terraform-aws-modules/security-group v6 shape). Exactly one source per rule."
  type = map(object({
    description                  = string
    from_port                    = optional(number)
    to_port                      = optional(number)
    ip_protocol                  = optional(string)
    cidr_ipv4                    = optional(string)
    cidr_ipv6                    = optional(string)
    prefix_list_id               = optional(string)
    referenced_security_group_id = optional(string)
  }))
  default = {}
}

variable "egress_rules" {
  description = "Map of egress rules. Empty means no egress at all; set allow_all_egress for the common case."
  type = map(object({
    description                  = string
    from_port                    = optional(number)
    to_port                      = optional(number)
    ip_protocol                  = optional(string)
    cidr_ipv4                    = optional(string)
    cidr_ipv6                    = optional(string)
    prefix_list_id               = optional(string)
    referenced_security_group_id = optional(string)
  }))
  default = {}
}

variable "allow_all_egress" {
  description = "Add an egress rule allowing all IPv4 traffic."
  type        = bool
}

variable "allow_public_ingress" {
  description = "Permit ingress rules from 0.0.0.0/0 or ::/0. Turn on only for internet-facing entry points."
  type        = bool
}

variable "tags" {
  description = "Tags applied to the group and its rules."
  type        = map(string)
  default     = {}
}
