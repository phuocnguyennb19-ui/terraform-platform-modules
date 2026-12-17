output "context" {
  description = "Naming and tags shared by every component."
  value = {
    project           = var.project
    environment       = var.environment
    environment_short = var.environment_short
    region            = var.region
    region_short      = local.region_short
    name_prefix       = local.name_prefix
    tags              = local.tags
  }
}

output "name_prefix" {
  description = "Resource name prefix: <project>-<env_short>."
  value       = local.name_prefix
}

output "region_short" {
  description = "Short region code, e.g. apse1."
  value       = local.region_short
}

output "tags" {
  description = "Standard tags merged with the caller's extra tags."
  value       = local.tags
}
