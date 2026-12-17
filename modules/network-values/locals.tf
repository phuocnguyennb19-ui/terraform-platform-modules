locals {
  # Schema (logic, not values): every key a network values file is made of. One file per
  # environment, complete on its own: a missing key or a typo fails the plan.
  schema = {
    # Rendered into backend.tf by backend.sh, checked here, not used by resources.
    backend = ["bucket", "key", "region", "encrypt", "use_lockfile"]
    # Where the provider and backend connect: AWS (endpoint null) or a local emulator. Used by the root.
    provider      = ["endpoint", "profile", "shared_config_files", "shared_credentials_files", "custom_ca_bundle"]
    global        = ["cost_center", "data_classification", "repository", "tags"]
    naming        = ["environment_short"]
    kms           = ["deletion_window_in_days", "rotation_period_in_days", "multi_region", "key_administrators"]
    vpc           = ["cidr", "azs", "public_subnets", "private_subnets", "database_subnets", "intra_subnets", "single_nat_gateway", "enable_eks_subnet_tags", "flow_log_retention_in_days", "flow_log_max_aggregation_interval", "flow_log_skip_destroy"]
    nacl          = ["public", "private", "database", "intra"]
    vpc_endpoints = ["gateway", "interface", "interface_security_group"]
  }
  templates = {
    security_group      = ["description", "allow_public_ingress", "ingress_rules", "egress_rules"]
    security_group_rule = ["description", "ip_protocol", "from_port", "to_port", "cidr_ipv4", "cidr_ipv6", "security_group"]
    nacl_rule           = ["rule_number", "action", "protocol", "from_port", "to_port", "cidr", "icmp_type", "icmp_code"]
  }
  tiers             = ["public", "private", "database", "intra"]
  nacl_directions   = ["inbound", "outbound"]
  identity_keys     = ["aws_account_id", "region", "project", "owner", "environment"]
  allowed_top_level = concat(keys(local.schema), ["security_groups", "item_defaults"], local.identity_keys)

  values   = merge({}, var.values)
  identity = { for k in local.identity_keys : k => try(local.values[k], null) }

  # Object literals: sections differ in type, so a for-expression cannot build them.
  sections = {
    backend       = merge({}, try(local.values.backend, null))
    provider      = merge({}, try(local.values.provider, null))
    global        = merge({}, try(local.values.global, null))
    naming        = merge({}, try(local.values.naming, null))
    kms           = merge({}, try(local.values.kms, null))
    vpc           = merge({}, try(local.values.vpc, null))
    nacl          = merge({}, try(local.values.nacl, null))
    vpc_endpoints = merge({}, try(local.values.vpc_endpoints, null))
  }
  item_defaults = {
    security_group      = merge({}, try(local.values.item_defaults.security_group, null))
    security_group_rule = merge({}, try(local.values.item_defaults.security_group_rule, null))
    nacl_rule           = merge({}, try(local.values.item_defaults.nacl_rule, null))
  }

  vpc     = local.sections.vpc
  az_span = length(try(local.vpc.public_subnets, []))

  ##############################################################################
  # Security groups: every group merged over its template.
  ##############################################################################

  raw_security_groups = merge({}, try(local.values.security_groups, null))
  security_groups     = { for k, sg in local.raw_security_groups : k => merge(local.item_defaults.security_group, sg) }

  # One flat map "<group>/<ingress|egress>/<rule>", each rule merged over the rule template.
  security_group_rules_merged = merge(flatten([
    for sg_key, sg in local.security_groups : [
      for dir in ["ingress", "egress"] : {
        for rk, raw in try(sg["${dir}_rules"], {}) : "${sg_key}/${dir}/${rk}" => merge(
          local.item_defaults.security_group_rule, raw, { security_group_key = sg_key, direction = dir },
        )
      }
    ]
  ])...)

  # Fixed shape for the stack; cidr_ipv4 accepts the symbol "vpc" for the VPC CIDR.
  security_group_rules = {
    for k, r in local.security_group_rules_merged : k => {
      security_group_key = r.security_group_key
      direction          = r.direction
      description        = r.description
      ip_protocol        = r.ip_protocol
      from_port          = r.from_port
      to_port            = r.to_port
      cidr_ipv4          = r.cidr_ipv4 == "vpc" ? local.vpc.cidr : r.cidr_ipv4
      cidr_ipv6          = r.cidr_ipv6
      security_group     = r.security_group
    }
  }

  ##############################################################################
  # NACLs: rules are keyed by name per tier and direction. cidr accepts a literal CIDR or a
  # symbol; a tier symbol expands to one rule per subnet, numbered rule_number + index.
  ##############################################################################

  cidr_symbols = {
    internet = ["0.0.0.0/0"]
    vpc      = [try(local.vpc.cidr, "")]
    public   = try(local.vpc.public_subnets, [])
    private  = try(local.vpc.private_subnets, [])
    database = try(local.vpc.database_subnets, [])
    intra    = try(local.vpc.intra_subnets, [])
  }

  nacl_merged = {
    for tier in local.tiers : tier => {
      for dir in local.nacl_directions : dir => {
        for rk, raw in try(local.sections.nacl[tier][dir], {}) : rk => merge(local.item_defaults.nacl_rule, raw)
      }
    }
  }

  nacl_expanded = {
    for tier in local.tiers : tier => {
      for dir in local.nacl_directions : dir => flatten([
        for rk, r in local.nacl_merged[tier][dir] : [
          for i, cidr in lookup(local.cidr_symbols, r.cidr, [r.cidr]) : {
            name        = rk
            rule_number = r.rule_number + i
            rule = {
              rule_number = r.rule_number + i
              rule_action = r.action
              protocol    = r.protocol
              from_port   = r.from_port
              to_port     = r.to_port
              cidr_block  = cidr
              icmp_type   = r.icmp_type
              icmp_code   = r.icmp_code
            }
          }
        ]
      ])
    }
  }

  # Grouped by rule number (zero-padded so the order is numeric): a group of more than one is a clash.
  nacl_by_number = {
    for tier in local.tiers : tier => {
      for dir in local.nacl_directions : dir => {
        for x in local.nacl_expanded[tier][dir] : format("%05d", x.rule_number) => x...
      }
    }
  }

  # Upstream shape: list(map(string)) in rule-number order, null attributes dropped.
  nacl_rules = {
    for tier in local.tiers : tier => {
      for dir in local.nacl_directions : dir => [
        for n in sort(keys(local.nacl_by_number[tier][dir])) : {
          for k, v in local.nacl_by_number[tier][dir][n][0].rule : k => tostring(v) if v != null
        }
      ]
    }
  }

  ##############################################################################
  # Checks, reported through the output preconditions.
  ##############################################################################

  missing = concat(
    flatten([for name, ks in local.schema : [for k in ks : "${name}.${k}" if !contains(keys(local.sections[name]), k)]]),
    flatten([
      for name, ks in local.templates : [for k in ks : "item_defaults.${name}.${k}" if !contains(keys(local.item_defaults[name]), k)]
    ]),
    [for k in local.identity_keys : k if local.identity[k] == null],
  )

  unknown_keys = concat(
    tolist(setsubtract(keys(local.values), local.allowed_top_level)),
    flatten([for name, ks in local.schema : [for k in setsubtract(keys(local.sections[name]), ks) : "${name}.${k}"]]),
    flatten([for name, ks in local.templates : [for k in setsubtract(keys(local.item_defaults[name]), ks) : "item_defaults.${name}.${k}"]]),
    flatten([for k, sg in local.raw_security_groups : [for a in setsubtract(keys(sg), local.templates.security_group) : "security_groups.${k}.${a}"]]),
    flatten([
      for k, sg in local.security_groups : [
        for dir in ["ingress_rules", "egress_rules"] : [
          for rk, r in try(sg[dir], {}) : [for a in setsubtract(keys(r), local.templates.security_group_rule) : "security_groups.${k}.${dir}.${rk}.${a}"]
        ]
      ]
    ]),
    flatten([for tier in local.tiers : [for d in setsubtract(keys(try(local.sections.nacl[tier], {})), local.nacl_directions) : "nacl.${tier}.${d}"]]),
    flatten([
      for tier in local.tiers : [
        for dir in local.nacl_directions : [
          for rk, r in try(local.sections.nacl[tier][dir], {}) : [for a in setsubtract(keys(r), local.templates.nacl_rule) : "nacl.${tier}.${dir}.${rk}.${a}"]
        ]
      ]
    ]),
  )

  subnet_errors = concat(
    local.az_span >= 2 ? [] : ["vpc.public_subnets needs at least 2 subnets (one per AZ)"],
    [for t in ["private_subnets", "database_subnets"] : "vpc.${t} must have ${local.az_span} subnets, like vpc.public_subnets" if length(try(local.vpc[t], [])) != local.az_span],
    contains([0, local.az_span], length(try(local.vpc.intra_subnets, []))) ? [] : ["vpc.intra_subnets must be empty (no intra tier) or have ${local.az_span} subnets"],
    length(try(local.vpc.azs, [])) >= local.az_span ? [] : ["vpc.azs lists fewer zones than there are subnets per tier"],
  )

  backend = local.sections.backend
  backend_errors = concat(
    try(local.backend.encrypt, null) == true ? [] : ["backend.encrypt must be true"],
    can(regex("\\.tfstate$", try(local.backend.key, ""))) ? [] : ["backend.key must end in .tfstate"],
    try(local.backend.use_lockfile, null) == true ? [] : ["backend.use_lockfile must be true (state is locked in S3)"],
  )

  security_group_errors = concat(
    [
      for k, r in local.security_group_rules : "${k}: set exactly one of cidr_ipv4, cidr_ipv6, security_group"
      if length(compact([r.cidr_ipv4, r.cidr_ipv6, r.security_group])) != 1
    ],
    [
      for k, r in local.security_group_rules : "${k}: security_group ${r.security_group} is not a key of security_groups (or \"self\")"
      if r.security_group != null && r.security_group != "self" && !contains(keys(local.security_groups), coalesce(r.security_group, "self"))
    ],
    [
      for k, r in local.security_group_rules : "${k}: ingress from the internet needs allow_public_ingress: true on the group"
      if r.direction == "ingress" && (r.cidr_ipv4 == "0.0.0.0/0" || r.cidr_ipv6 == "::/0") && !local.security_groups[r.security_group_key].allow_public_ingress
    ],
    length(try(local.sections.vpc_endpoints.interface, [])) == 0 || contains(keys(local.security_groups), try(coalesce(local.sections.vpc_endpoints.interface_security_group, "-"), "-")) ? [] : [
      "vpc_endpoints.interface_security_group must name a key of security_groups when interface endpoints are listed",
    ],
  )

  nacl_errors = concat(
    flatten([
      for tier in local.tiers : [
        for dir in local.nacl_directions : [
          for n, xs in local.nacl_by_number[tier][dir] : "nacl.${tier}.${dir}: rule number ${tonumber(n)} is used by ${join(", ", distinct([for x in xs : x.name]))}"
          if length(xs) > 1
        ]
      ]
    ]),
    flatten([
      for tier in local.tiers : [
        for dir in local.nacl_directions : [
          for x in local.nacl_expanded[tier][dir] : "nacl.${tier}.${dir}.${x.name}: rule number ${x.rule_number} is outside 1-32766"
          if x.rule_number < 1 || x.rule_number > 32766
        ]
      ]
    ]),
  )
}
