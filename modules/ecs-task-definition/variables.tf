variable "name" {
  description = "Task definition family, e.g. <project>-<env>-<service>. Also prefixes the task and execution role names."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_-]{1,255}$", var.name))
    error_message = "name must contain only letters, digits, '_' or '-'."
  }
}

variable "task_exec_role_name" {
  description = "Name of the execution role. Null gives <name>-exec."
  type        = string
  default     = null
}

variable "task_role_name" {
  description = "Name of the task role. Null gives <name>-task."
  type        = string
  default     = null
}

variable "container_name" {
  description = "Name of the application container (referenced by the service's load balancer mapping)."
  type        = string
}

variable "image" {
  description = "Container image pinned by version tag or digest."
  type        = string

  validation {
    condition     = !endswith(var.image, ":latest") && length(regexall(":[^/]+$|@sha256:", var.image)) > 0
    error_message = "image must be pinned to a version tag or digest; ':latest' and untagged images are rejected."
  }
}

variable "container_port" {
  description = "Port the container listens on."
  type        = number
}

variable "cpu" {
  description = "Task CPU units (Fargate combinations: 256, 512, 1024, 2048, 4096, ...)."
  type        = number
}

variable "memory" {
  description = "Task memory in MiB (must be valid for the chosen cpu)."
  type        = number
}

variable "cpu_architecture" {
  description = "X86_64 or ARM64."
  type        = string
  validation {
    condition     = contains(["X86_64", "ARM64"], var.cpu_architecture)
    error_message = "cpu_architecture must be X86_64 or ARM64."
  }
}

variable "command" {
  description = "Override of the image command."
  type        = list(string)
  default     = null
}

variable "environment" {
  description = "Non-secret environment variables."
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Secrets injected as environment variables: name => Secrets Manager or SSM parameter ARN. The execution role may read exactly these ARNs."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for arn in values(var.secrets) : can(regex("^arn:aws[a-z-]*:(secretsmanager|ssm):", arn))])
    error_message = "secrets values must be Secrets Manager or SSM parameter ARNs."
  }
}

variable "health_check_command" {
  description = "Container health check command, e.g. [\"CMD-SHELL\", \"wget -qO- http://localhost:8080/health || exit 1\"]. Null relies on the load balancer health check."
  type        = list(string)
  default     = null
}

variable "writable_paths" {
  description = "Container paths backed by an ephemeral task volume, so the root filesystem can stay read-only (e.g. /tmp)."
  type        = list(string)
}

variable "readonly_root_filesystem" {
  description = "Mount the root filesystem read-only."
  type        = bool
}

variable "user" {
  description = "uid[:gid] the container runs as. Root is rejected."
  type        = string
  validation {
    condition     = var.user != "root" && var.user != "0" && !startswith(var.user, "0:") && !startswith(var.user, "root:")
    error_message = "Containers must not run as root."
  }
}

variable "enable_execute_command" {
  description = "Grant the task role the SSM permissions ECS Exec needs (the service must enable it too)."
  type        = bool
}

variable "task_role_policy_arns" {
  description = "Managed policies for the task (application) role, name => ARN."
  type        = map(string)
  default     = {}
}

variable "log_retention_in_days" {
  description = "Retention of the container log group."
  type        = number
}

variable "kms_key_arn" {
  description = "KMS key for the container log group."
  type        = string
  default     = null
}

variable "secrets_kms_key_arns" {
  description = "Customer managed keys of the referenced secrets: the execution role may decrypt with them. The number of keys must be known at plan time."
  type        = list(string)
  default     = []
}

variable "permissions_boundary" {
  description = "Permissions boundary for the task and execution roles."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to the task definition, roles and log group."
  type        = map(string)
  default     = {}
}

variable "depends_on_containers" {
  description = "Containers the application container waits for: name => START, HEALTHY, COMPLETE or SUCCESS."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for c in values(var.depends_on_containers) : contains(["START", "HEALTHY", "COMPLETE", "SUCCESS"], c)])
    error_message = "depends_on_containers conditions must be START, HEALTHY, COMPLETE or SUCCESS."
  }
}

variable "sidecars" {
  description = "Extra containers in the same task, keyed by container name. They share the task's network namespace: a sidecar reaches the others on 127.0.0.1."
  type = map(object({
    image                    = string
    container_port           = optional(number)
    memory_reservation       = optional(number)
    command                  = optional(list(string))
    environment              = optional(map(string), {})
    secrets                  = optional(map(string), {})
    essential                = optional(bool, true)
    user                     = string
    readonly_root_filesystem = optional(bool, true)
    writable_paths           = optional(list(string), [])
    health_check_command     = optional(list(string))
    depends_on               = optional(map(string), {})
  }))
  default = {}

  validation {
    condition = alltrue([for s in values(var.sidecars) :
    !endswith(s.image, ":latest") && length(regexall(":[^/]+$|@sha256:", s.image)) > 0])
    error_message = "Every sidecar image must be pinned to a version tag or digest; ':latest' and untagged images are rejected."
  }

  validation {
    condition = alltrue([for s in values(var.sidecars) :
    s.user != "root" && s.user != "0" && !startswith(s.user, "0:") && !startswith(s.user, "root:")])
    error_message = "Sidecars must not run as root."
  }

  validation {
    condition = alltrue(flatten([for s in values(var.sidecars) :
    [for c in values(s.depends_on) : contains(["START", "HEALTHY", "COMPLETE", "SUCCESS"], c)]]))
    error_message = "Sidecar depends_on conditions must be START, HEALTHY, COMPLETE or SUCCESS."
  }
}

variable "log_router" {
  description = <<-EOT
    FireLens log router (Fluent Bit), added as container "log-router". When set, the application
    container and every sidecar send stdout/stderr through it to one CloudWatch log group
    (/aws/ecs/<name>/app, stream <container>/...); the router logs to its own group via awslogs.
    It runs as the image's default user, because ECS creates the FireLens socket and config for it.
    Null: each container logs to its own CloudWatch group via awslogs.
  EOT
  type = object({
    image              = string
    memory_reservation = number
  })
  default = null

  validation {
    condition     = var.log_router == null || (!endswith(try(var.log_router.image, ""), ":latest") && length(regexall(":[^/]+$|@sha256:", try(var.log_router.image, ""))) > 0)
    error_message = "log_router.image must be pinned to a version tag or digest."
  }
}
