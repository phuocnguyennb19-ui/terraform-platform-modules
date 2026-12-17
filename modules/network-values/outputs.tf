output "identity" {
  description = "aws_account_id, region, project, owner and environment."
  value       = local.identity

  precondition {
    condition     = length(local.missing) == 0
    error_message = "The values file is missing required keys: ${join(", ", local.missing)}."
  }

  precondition {
    condition     = can(regex("^[0-9]{12}$", try(local.identity.aws_account_id, "")))
    error_message = "aws_account_id must be a quoted 12-digit AWS account ID."
  }
}

output "environment_short" {
  description = "Short environment code used in names (naming.environment_short)."
  value       = try(local.sections.naming.environment_short, null)
}

output "sections" {
  description = "Resolved sections: backend, provider, global, naming, kms, vpc, nacl, vpc_endpoints."
  value       = local.sections

  precondition {
    condition     = length(local.unknown_keys) == 0
    error_message = "Unknown keys in the values file: ${join(", ", local.unknown_keys)}."
  }

  precondition {
    condition     = length(local.subnet_errors) == 0
    error_message = "Subnet layout: ${join("; ", local.subnet_errors)}."
  }

  precondition {
    condition     = length(local.backend_errors) == 0
    error_message = "Backend: ${join("; ", local.backend_errors)}."
  }
}

output "azs" {
  description = "Availability zones in use: the first N of vpc.azs, N = subnets per tier."
  value       = slice(try(local.vpc.azs, []), 0, min(local.az_span, length(try(local.vpc.azs, []))))
}

output "security_groups" {
  description = "Security groups by key: description (rules are in security_group_rules)."
  value       = { for k, sg in local.security_groups : k => sg.description }
}

output "security_group_rules" {
  description = "Flat map <group>/<ingress|egress>/<rule> => rule; security_group is a group key or \"self\"."
  value       = local.security_group_rules

  precondition {
    condition     = length(local.security_group_errors) == 0
    error_message = "Security groups: ${join("; ", local.security_group_errors)}."
  }
}

output "nacl_rules" {
  description = "NACL rules per tier and direction, in the upstream vpc module shape (list(map(string)))."
  value       = local.nacl_rules

  precondition {
    condition     = length(local.nacl_errors) == 0
    error_message = "NACL: ${join("; ", local.nacl_errors)}."
  }
}
