# Schema of the values.yml that modules/ecs-app reads. Logic only: no resources, no provider, so the
# template and every root's values.yml can be checked offline (examples/template/check.sh, CI lint).
locals {
  values = var.values

  # Keys each section must hold, no more, no less: a typo or a forgotten key fails the plan.
  schema = {
    top           = ["project", "environment", "owner", "region", "aws_account_id", "backend", "provider", "network", "global", "naming", "kms", "cluster", "alb", "service", "ecr", "containers", "log_router", "item_defaults"]
    backend       = ["bucket", "key", "region", "encrypt", "use_lockfile"]
    provider      = ["endpoint", "profile", "shared_config_files", "shared_credentials_files", "custom_ca_bundle"]
    network       = ["state_bucket", "state_key", "task_security_groups"]
    global        = ["cost_center", "data_classification", "repository", "tags", "log_retention_days", "permissions_boundary_arn"]
    naming        = ["environment_short"]
    kms           = ["deletion_window_in_days", "rotation_period_in_days", "multi_region", "key_administrators"]
    cluster       = ["name", "container_insights", "fargate_weight", "fargate_spot_weight", "fargate_base"]
    alb           = ["internal", "certificate_arn", "ingress_cidr_blocks", "ssl_policy", "idle_timeout", "deletion_protection", "access_logs_bucket", "web_acl_arn", "path_patterns", "deregistration_delay", "health_check"]
    health_check  = ["path", "matcher", "interval", "timeout", "healthy_threshold", "unhealthy_threshold"]
    service       = ["name", "ingress_container", "cpu", "memory", "cpu_architecture", "desired_count", "min_capacity", "max_capacity", "health_check_grace_period_seconds", "enable_execute_command", "task_role_policy_arns"]
    ecr           = ["force_delete", "untagged_expiry_days", "keep_tagged_images", "read_write_access_arns"]
    item_defaults = ["container"]
    container     = ["image", "container_port", "memory_reservation", "command", "environment", "secrets", "essential", "user", "readonly_root_filesystem", "writable_paths", "health_check_command", "depends_on"]
    log_router    = ["image", "memory_reservation"]
  }
  # Keys of the container template whose null means "every container must set it".
  container_required = ["image", "user"]

  sections = {
    backend       = merge({}, try(local.values.backend, null))
    provider      = merge({}, try(local.values.provider, null))
    network       = merge({}, try(local.values.network, null))
    global        = merge({}, try(local.values.global, null))
    naming        = merge({}, try(local.values.naming, null))
    kms           = merge({}, try(local.values.kms, null))
    cluster       = merge({}, try(local.values.cluster, null))
    alb           = merge({}, try(local.values.alb, null))
    health_check  = merge({}, try(local.values.alb.health_check, null))
    service       = merge({}, try(local.values.service, null))
    ecr           = merge({}, try(local.values.ecr, null))
    item_defaults = merge({}, try(local.values.item_defaults, null))
  }

  container_template = merge({}, try(local.values.item_defaults.container, null))
  containers = {
    for k, c in merge({}, try(local.values.containers, null)) : k => merge(local.container_template, c)
  }

  # Third container: Fluent Bit as FireLens log router; log_router: null turns it off.
  log_router_raw = try(local.values.log_router, null)
  log_router = local.log_router_raw == null ? null : {
    image              = try(local.log_router_raw.image, null)
    memory_reservation = try(local.log_router_raw.memory_reservation, null)
  }

  ingress_key = try(local.sections.service.ingress_container, null)
  ingress     = lookup(local.containers, coalesce(local.ingress_key, "-"), local.container_template)

  # Images written ecr/<repo>:<tag> come from this service's ECR repositories, built from docker/<repo>/.
  image_refs = merge(
    { for k, c in local.containers : k => c.image },
    local.log_router == null ? {} : { "log-router" = local.log_router.image },
  )
  ecr_image_pattern = "^ecr/([a-z0-9][a-z0-9._-]*):([A-Za-z0-9_][A-Za-z0-9._-]{0,127})$"
  ecr_images = {
    for k, img in local.image_refs : k => { repository = regex(local.ecr_image_pattern, img)[0], tag = regex(local.ecr_image_pattern, img)[1] }
    if can(regex(local.ecr_image_pattern, img))
  }

  missing = concat(
    [for k in local.schema.top : k if !contains(keys(local.values), k)],
    flatten([for s, m in local.sections : [for k in local.schema[s] : "${s}.${k}" if !contains(keys(m), k)]]),
    [for k in local.schema.container : "item_defaults.container.${k}" if !contains(keys(local.container_template), k)],
    local.log_router_raw == null ? [] : [for k in local.schema.log_router : "log_router.${k}" if !contains(try(keys(local.log_router_raw), []), k)],
    flatten([for n, c in local.containers : [for k in local.container_required : "containers.${n}.${k}" if try(c[k], null) == null]]),
  )
  unknown_keys = concat(
    [for k in keys(local.values) : k if !contains(local.schema.top, k)],
    flatten([for s, m in local.sections : [for k in keys(m) : "${s}.${k}" if !contains(local.schema[s], k) && !(s == "alb" && k == "health_check")]]),
    flatten([for n, c in local.containers : [for k in keys(c) : "containers.${n}.${k}" if !contains(local.schema.container, k)]]),
    local.log_router_raw == null ? [] : [for k in try(keys(local.log_router_raw), []) : "log_router.${k}" if !contains(local.schema.log_router, k)],
  )
  errors = concat(
    can(regex("^[0-9]{12}$", tostring(try(local.values.aws_account_id, "")))) ? [] : ["aws_account_id must be a quoted 12-digit string"],
    length(local.containers) > 0 ? [] : ["containers needs at least one container"],
    contains(keys(local.containers), coalesce(local.ingress_key, "-")) ? [] : ["service.ingress_container ${coalesce(local.ingress_key, "null")} is not a key of containers"],
    try(local.ingress.container_port, null) != null ? [] : ["the ingress container needs a container_port"],
    try(local.sections.alb.internal, true) || try(local.sections.alb.certificate_arn, null) != null ? [] : ["an internet-facing ALB needs alb.certificate_arn (HTTPS only)"],
    try(local.sections.backend.encrypt, false) == true ? [] : ["backend.encrypt must be true"],
    try(local.sections.backend.use_lockfile, false) == true ? [] : ["backend.use_lockfile must be true (S3 native locking)"],
    endswith(try(local.sections.backend.key, ""), ".tfstate") ? [] : ["backend.key must end with .tfstate"],
    [for k, img in local.image_refs : "image of ${k} (${img}) must be ecr/<repo>:<tag>" if startswith(coalesce(img, "-"), "ecr/") && !contains(keys(local.ecr_images), k)],
    [for k, m in local.ecr_images : "image of ${k} must not use the tag latest" if m.tag == "latest"],
  )
}
