output "identity" {
  description = "aws_account_id, region, project and owner (environments.<env> wins over the top level)."
  value       = local.identity

  precondition {
    condition     = contains(keys(try(local.values.environments, {})), var.environment)
    error_message = "The values file has no environments.${var.environment} block."
  }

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
  description = "Short environment code from naming.environment_short."
  value       = try(local.resolved_sections.naming.environment_short[var.environment], null)
}

output "sections" {
  description = "Resolved sections: global, naming, infra, kms, vpc, alb, ecs, eks, cloudwatch."
  value       = local.resolved_sections

  precondition {
    condition     = length(local.unknown_keys) == 0
    error_message = "Unknown keys in the values file: ${join(", ", local.unknown_keys)}."
  }
}

output "collections" {
  description = "Resolved collections; every item merged over its item_defaults template."
  value       = merge(local.resolved_collections, { security_groups = local.security_groups })
}
