locals {
  service_trust = length(var.trusted_services) == 0 ? {} : {
    services = {
      actions    = ["sts:AssumeRole", "sts:TagSession"]
      principals = [{ type = "Service", identifiers = var.trusted_services }]
    }
  }

  role_trust = length(var.trusted_role_arns) == 0 ? {} : {
    roles = {
      actions    = ["sts:AssumeRole", "sts:TagSession"]
      principals = [{ type = "AWS", identifiers = var.trusted_role_arns }]
    }
  }

  trust_policy_permissions = merge(local.service_trust, local.role_trust, var.trust_policy_permissions)
}
