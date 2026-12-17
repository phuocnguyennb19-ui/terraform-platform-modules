module "this" {
  source  = "terraform-aws-modules/ecs/aws"
  version = "7.8.0"

  cluster_name = var.name

  cluster_setting = [{
    name  = "containerInsights"
    value = var.container_insights
  }]

  cluster_configuration = {
    execute_command_configuration = {
      kms_key_id = var.kms_key_arn
      logging    = "OVERRIDE"
      log_configuration = {
        cloud_watch_encryption_enabled = true
        # Replaced by the log group the module creates.
        cloud_watch_log_group_name = "placeholder"
      }
    }
    managed_storage_configuration = var.kms_key_arn == null ? null : {
      fargate_ephemeral_storage_kms_key_id = var.kms_key_arn
    }
  }

  create_cloudwatch_log_group            = true
  cloudwatch_log_group_retention_in_days = var.log_retention_in_days
  cloudwatch_log_group_kms_key_id        = var.kms_key_arn

  cluster_capacity_providers         = ["FARGATE", "FARGATE_SPOT"]
  default_capacity_provider_strategy = local.capacity_provider_strategy

  # Services live in modules/ecs-service, task definitions in modules/ecs-task-definition.
  services = {}

  tags = var.tags
}
