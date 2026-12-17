variable "name" {
  description = "Service name, e.g. <project>-<env>-<service>; also names its security group."
  type        = string
}

variable "security_group_name" {
  description = "Name of the service's security group. Null gives <name>-ecs."
  type        = string
  default     = null
}

variable "cluster_arn" {
  description = "ARN of the ECS cluster (modules/ecs)."
  type        = string

  validation {
    condition     = var.cluster_arn != null && var.cluster_arn != ""
    error_message = "cluster_arn is required; enable the ECS cluster first."
  }
}

variable "task_definition_arn" {
  description = "Task definition ARN with revision (modules/ecs-task-definition). A new revision rolls the service."
  type        = string
}

variable "container_name" {
  description = "Container receiving load balancer traffic."
  type        = string
}

variable "container_port" {
  description = "Port of that container."
  type        = number
}

variable "vpc_id" {
  description = "VPC of the service security group."
  type        = string
}

variable "vpc_cidr_block" {
  description = "VPC CIDR; egress other than HTTPS is limited to it."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the tasks."
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) > 0
    error_message = "subnet_ids must not be empty."
  }
}

variable "security_group_ids" {
  description = "Extra security groups attached to the tasks (e.g. one a database allows)."
  type        = list(string)
  default     = []
}

variable "allowed_security_group_ids" {
  description = "Security groups allowed to reach the container port, besides the load balancer."
  type        = list(string)
  default     = []
}

variable "load_balancer" {
  description = "Target group and load balancer security group when the service sits behind an ALB. Null for internal-only services."
  type = object({
    target_group_arn  = string
    security_group_id = string
  })
  default = null
}

variable "desired_count" {
  description = "Initial number of tasks (autoscaling owns it afterwards)."
  type        = number
}

variable "min_capacity" {
  description = "Autoscaling minimum."
  type        = number
}

variable "max_capacity" {
  description = "Autoscaling maximum."
  type        = number
}

variable "health_check_grace_period_seconds" {
  description = "Grace period before load balancer health checks count (only with a load balancer)."
  type        = number
}

variable "enable_execute_command" {
  description = "Allow ECS Exec into the tasks (the task definition must grant it too)."
  type        = bool
}

variable "tags" {
  description = "Tags applied to the service and its security group."
  type        = map(string)
  default     = {}
}
