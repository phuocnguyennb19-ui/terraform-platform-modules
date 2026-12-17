output "identity" {
  description = "project, environment, owner, region, aws_account_id."
  value = {
    project        = local.values.project
    environment    = local.values.environment
    owner          = local.values.owner
    region         = local.values.region
    aws_account_id = tostring(local.values.aws_account_id)
  }

  precondition {
    condition     = length(local.missing) == 0
    error_message = "values.yml is missing keys: ${join(", ", local.missing)}."
  }

  precondition {
    condition     = length(local.unknown_keys) == 0
    error_message = "values.yml has unknown keys (typo?): ${join(", ", local.unknown_keys)}."
  }

  precondition {
    condition     = length(local.errors) == 0
    error_message = join("; ", local.errors)
  }
}

output "sections" {
  description = "Sections of values.yml (network, global, naming, kms, cluster, alb, service, ecr), complete and checked."
  value       = { for k, v in local.sections : k => v if !contains(["health_check", "item_defaults", "backend", "provider"], k) }
}

output "containers" {
  description = "Containers merged over item_defaults.container, keyed by name."
  value       = local.containers
}

output "ingress_container" {
  description = "Key of the container the ALB forwards to."
  value       = local.ingress_key
}

output "log_router" {
  description = "FireLens log router {image, memory_reservation}, or null when off."
  value       = local.log_router
}

output "image_refs" {
  description = "Image of every container (log-router included) as written in values.yml."
  value       = local.image_refs
}

output "ecr_images" {
  description = "Containers whose image is ecr/<repo>:<tag>: name => {repository, tag}."
  value       = local.ecr_images
}
