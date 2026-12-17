locals {
  # Schema (logic, not values): the keys a values file is made of. Sections merge one level
  # deep; collections are maps of items, each merged over item_defaults.<template> (null: no template):
  # defaults, then the item at the top level, then the item in environments.<env>.
  # A values file only carries what its application uses:
  #   - required sections must be present and complete;
  #   - an optional section left out is off: enabled = false, its other keys null;
  #   - a collection left out is empty;
  #   - an item template is required only when its collection has items.
  required_sections = {
    global = ["cost_center", "data_classification", "repository", "tags", "permissions_boundary_arn", "log_retention_days", "deletion_protection", "force_destroy"]
    naming = ["environment_short"]
  }
  optional_sections = {
    infra      = ["enabled", "project", "alb_listener_port", "vpc_name", "alb_name", "ecs_cluster_name", "kms_name"]
    vpc        = ["enabled", "name", "cidr", "az_count", "subnets", "create_database_subnets", "create_intra_subnets", "enable_nat_gateway", "single_nat_gateway", "one_nat_gateway_per_az", "enable_flow_log", "flow_log_max_aggregation_interval"]
    kms        = ["enabled", "name", "deletion_window_in_days", "rotation_period_in_days", "multi_region", "key_administrators", "allow_cloudwatch_logs", "allow_fargate_ephemeral_storage"]
    alb        = ["enabled", "name", "internal", "certificate_arn", "ingress_cidr_blocks", "ssl_policy", "create_default_listeners", "idle_timeout", "access_logs_bucket", "web_acl_arn"]
    ecs        = ["enabled", "name", "container_insights", "fargate_weight", "fargate_spot_weight", "fargate_base"]
    eks        = ["enabled", "kubernetes_version", "endpoint_public_access", "endpoint_public_access_cidrs", "enabled_log_types", "oidc_thumbprints", "cluster_creator_admin"]
    cloudwatch = ["alarm_actions", "evaluation_periods"]
    waf        = ["enabled", "name", "rate_limit_per_5min", "common_rules_action"]
    ci         = ["enabled", "gitlab_url", "state_bucket"]
  }
  section_keys = merge(local.required_sections, local.optional_sections)
  sections     = keys(local.section_keys)
  collections = {
    security_groups    = "security_group"
    alb_listeners      = null
    alb_target_groups  = null
    ec2_instances      = "ec2_instance"
    ecs_services       = "ecs_service"
    eks_node_groups    = "eks_node_group"
    eks_access_entries = null
    eks_addons         = null
    rds_instances      = "rds_instance"
    s3_buckets         = "s3_bucket"
    ecr_repositories   = "ecr_repository"
    iam_roles          = "iam_role"
    lambda_functions   = "lambda_function"
    log_groups         = "log_group"
    metric_alarms      = "metric_alarm"
    ci_projects        = null
  }
  item_templates = [
    "security_group", "security_group_rule", "ec2_instance", "ecs_service", "eks_node_group", "rds_instance",
    "s3_bucket", "ecr_repository", "iam_role", "lambda_function", "log_group", "metric_alarm",
  ]
  identity_keys     = ["aws_account_id", "region", "project", "owner"]
  allowed_top_level = concat(local.sections, keys(local.collections), ["item_defaults"], local.identity_keys)

  # Layer 1: the top level of the file. Layer 2: environments.<env>. merge() ignores null arguments.
  values = merge({}, var.values)
  shared = { for k, v in local.values : k => v if k != "environments" }
  env    = merge({}, try(local.values.environments[var.environment], null))

  present_sections = [for s in local.sections : s if contains(keys(local.shared), s)]

  # Templates the file has to define: those of the collections that end up with items.
  needed_templates = distinct(concat(
    [for c, tpl in local.collections : tpl if tpl != null && length(local.raw_collections[c]) > 0],
    length(local.raw_collections.security_groups) > 0 ? ["security_group_rule"] : [],
  ))

  missing = concat(
    [for k in keys(local.required_sections) : k if !contains(keys(local.shared), k)],
    [for t in local.needed_templates : "item_defaults.${t}" if !contains(keys(try(local.shared.item_defaults, {})), t)],
    [for k in local.identity_keys : k if try(local.env[k], local.shared[k], null) == null],
  )

  identity = { for k in local.identity_keys : k => try(local.env[k], local.shared[k], null) }

  # Two filtered for-expressions instead of a conditional: present and absent sections differ in type.
  resolved_sections = merge(
    { for s in local.present_sections : s => merge(local.shared[s], try(local.env[s], null)) },
    {
      # Untyped nulls (a conditional would type them as bool), then enabled = false on top.
      for s, ks in local.optional_sections : s => merge({ for k in ks : k => null }, { for k in ks : k => false if k == "enabled" })
      if !contains(local.present_sections, s)
    },
  )

  item_defaults = {
    for t in local.item_templates : t => merge(try(local.shared.item_defaults[t], {}), try(local.env.item_defaults[t], null))
  }

  # An item may be in both layers: the environment's keys win, the others stay.
  shared_items = { for c, _ in local.collections : c => merge({}, try(local.shared[c], null)) }
  env_items    = { for c, _ in local.collections : c => merge({}, try(local.env[c], null)) }
  raw_collections = {
    for c, _ in local.collections : c => {
      for k in distinct(concat(keys(local.shared_items[c]), keys(local.env_items[c]))) :
      k => merge({}, try(local.shared_items[c][k], null), try(local.env_items[c][k], null))
    }
  }

  # Two filtered for-expressions instead of a conditional: the branches have different object types.
  resolved_collections = merge(
    { for c, tpl in local.collections : c => local.raw_collections[c] if tpl == null },
    {
      for c, tpl in local.collections : c => {
        for k, v in local.raw_collections[c] : k => merge(local.item_defaults[tpl], v)
      } if tpl != null
    },
  )

  # Security group rules are a second level of items.
  security_groups = {
    for k, sg in local.resolved_collections.security_groups : k => merge(sg, {
      ingress_rules = { for rk, r in sg.ingress_rules : rk => merge(local.item_defaults.security_group_rule, r) }
      egress_rules  = { for rk, r in sg.egress_rules : rk => merge(local.item_defaults.security_group_rule, r) }
    })
  }

  # Typo detection. A section present at the top level must be complete (the stack's strict types
  # enforce it), so an environment override, an item or a rule may only use keys that the top level
  # defines. An environment cannot switch on a section the top level leaves out.
  unknown_keys = concat(
    [for s in keys(local.optional_sections) : "environments.${var.environment}.${s} (define ${s} at the top level first)" if contains(keys(local.env), s) && !contains(local.present_sections, s)],
    [for k in setsubtract(keys(local.shared), local.allowed_top_level) : k],
    flatten([
      for s in local.present_sections : [
        for k in setsubtract(keys(merge({}, local.shared[s])), local.section_keys[s]) : "${s}.${k}"
      ]
    ]),
    [for k in setsubtract(keys(local.env), local.allowed_top_level) : "environments.${var.environment}.${k}"],
    [for t in setsubtract(keys(try(local.shared.item_defaults, {})), local.item_templates) : "item_defaults.${t}"],
    flatten([
      for s in local.present_sections : [
        for k in setsubtract(keys(try(local.env[s], {})), keys(local.shared[s])) : "environments.${var.environment}.${s}.${k}"
      ]
    ]),
    flatten([
      for t, v in try(local.env.item_defaults, {}) : [
        for k in setsubtract(keys(v), keys(try(local.shared.item_defaults[t], {}))) : "environments.${var.environment}.item_defaults.${t}.${k}"
      ]
    ]),
    flatten([
      for c, tpl in local.collections : [
        for k, v in local.raw_collections[c] : [for a in setsubtract(keys(v), keys(local.item_defaults[tpl])) : "${c}.${k}.${a}"]
      ] if tpl != null
    ]),
    flatten([
      for k, sg in local.resolved_collections.security_groups : [
        for dir in ["ingress_rules", "egress_rules"] : [
          for rk, r in sg[dir] : [
            for a in setsubtract(keys(r), keys(local.item_defaults.security_group_rule)) : "security_groups.${k}.${dir}.${rk}.${a}"
          ]
        ]
      ]
    ]),
  )
}
