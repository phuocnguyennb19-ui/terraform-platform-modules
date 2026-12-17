################################################################################
# RDS instances
################################################################################

variable "rds_instances" {
  description = "RDS instances keyed by short name. Each gets its own security group."
  type = map(object({
    engine                                = string
    engine_version                        = string
    instance_class                        = string
    allocated_storage                     = number
    max_allocated_storage                 = number
    db_name                               = string
    username                              = string
    multi_az                              = bool
    backup_retention_period               = number
    skip_final_snapshot                   = bool
    performance_insights_enabled          = bool
    performance_insights_retention_period = number
    monitoring_interval                   = number
    ca_cert_identifier                    = string
    backup_window                         = string
    maintenance_window                    = string
    allowed_security_group_keys           = list(string)
    allowed_cidr_blocks                   = list(string)
  }))
}

locals {
  rds_ports = {
    postgres = 5432
    mysql    = 3306
  }

  rds_ingress_rules = {
    for db_key, db in var.rds_instances : db_key => merge(
      {
        for sg_key in db.allowed_security_group_keys : "sg-${sg_key}" => {
          description                  = "${db.engine} from security group ${sg_key}"
          from_port                    = local.rds_ports[db.engine]
          to_port                      = local.rds_ports[db.engine]
          cidr_ipv4                    = null
          referenced_security_group_id = local.security_group_ids[sg_key]
        }
      },
      {
        for idx, cidr in db.allowed_cidr_blocks : "cidr-${idx}" => {
          description                  = "${db.engine} from ${cidr}"
          from_port                    = local.rds_ports[db.engine]
          to_port                      = local.rds_ports[db.engine]
          cidr_ipv4                    = cidr
          referenced_security_group_id = null
        }
      },
    )
  }
}

module "rds_security_group" {
  source   = "../security-group"
  for_each = var.rds_instances

  name          = "${local.prefix}-${each.key}-rds-sg"
  description   = "Access to RDS instance ${local.prefix}-${each.key}"
  vpc_id        = local.vpc_id
  ingress_rules = local.rds_ingress_rules[each.key]

  # Guardrail, not a tunable: a database SG never opens egress or public ingress.
  allow_all_egress     = false
  allow_public_ingress = false

  tags = local.tags
}

module "rds" {
  source   = "../rds"
  for_each = var.rds_instances

  name                  = "${local.prefix}-${each.key}-rds"
  engine                = each.value.engine
  engine_version        = each.value.engine_version
  instance_class        = each.value.instance_class
  allocated_storage     = each.value.allocated_storage
  max_allocated_storage = each.value.max_allocated_storage
  db_name               = each.value.db_name
  username              = each.value.username

  db_subnet_group_name = local.database_subnet_group_name
  security_group_ids   = [module.rds_security_group[each.key].security_group_id]

  multi_az                              = each.value.multi_az
  backup_retention_period               = each.value.backup_retention_period
  backup_window                         = each.value.backup_window
  maintenance_window                    = each.value.maintenance_window
  ca_cert_identifier                    = each.value.ca_cert_identifier
  deletion_protection                   = var.global.deletion_protection
  skip_final_snapshot                   = each.value.skip_final_snapshot
  performance_insights_enabled          = each.value.performance_insights_enabled
  performance_insights_retention_period = each.value.performance_insights_retention_period
  monitoring_interval                   = each.value.monitoring_interval
  permissions_boundary                  = var.global.permissions_boundary_arn
  log_retention_in_days                 = var.global.log_retention_days
  kms_key_arn                           = local.kms_key_arn

  tags = local.tags
}
