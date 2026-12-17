module "this" {
  source  = "terraform-aws-modules/rds/aws"
  version = "6.13.1"

  identifier = var.name

  engine               = var.engine
  engine_version       = var.engine_version
  family               = local.engine.family
  major_engine_version = local.major_engine_version
  instance_class       = var.instance_class
  port                 = local.engine.port

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true
  kms_key_id            = var.kms_key_arn

  db_name  = var.db_name
  username = var.username
  # RDS generates and rotates the master password in Secrets Manager; nothing lands in state.
  manage_master_user_password   = true
  master_user_secret_kms_key_id = var.kms_key_arn

  iam_database_authentication_enabled = true

  create_db_subnet_group = false
  db_subnet_group_name   = var.db_subnet_group_name
  vpc_security_group_ids = var.security_group_ids
  publicly_accessible    = false
  multi_az               = var.multi_az
  ca_cert_identifier     = var.ca_cert_identifier

  backup_retention_period  = var.backup_retention_period
  backup_window            = var.backup_window
  maintenance_window       = var.maintenance_window
  copy_tags_to_snapshot    = true
  delete_automated_backups = false
  deletion_protection      = var.deletion_protection
  skip_final_snapshot      = var.skip_final_snapshot

  auto_minor_version_upgrade  = true
  allow_major_version_upgrade = false

  performance_insights_enabled          = var.performance_insights_enabled
  performance_insights_retention_period = var.performance_insights_enabled ? var.performance_insights_retention_period : null
  performance_insights_kms_key_id       = var.performance_insights_enabled ? var.kms_key_arn : null

  monitoring_interval                  = var.monitoring_interval
  create_monitoring_role               = var.monitoring_interval > 0
  monitoring_role_name                 = "${var.name}-monitoring-role"
  monitoring_role_permissions_boundary = var.permissions_boundary

  enabled_cloudwatch_logs_exports        = local.engine.log_exports
  create_cloudwatch_log_group            = true
  cloudwatch_log_group_retention_in_days = var.log_retention_in_days
  cloudwatch_log_group_kms_key_id        = var.kms_key_arn

  parameters = concat(local.engine.parameters, var.parameters)
  # PostgreSQL has no option groups.
  create_db_option_group = var.engine != "postgres"

  tags = var.tags
}
