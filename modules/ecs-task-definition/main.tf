# Task definition only: the parent "service" submodule with create_service = false creates the
# task definition, its execution and task roles and the container log group.
module "this" {
  source  = "terraform-aws-modules/ecs/aws//modules/service"
  version = "7.8.0"

  name                  = var.name
  family                = var.name
  create_service        = false
  create_security_group = false

  cpu                      = var.cpu
  memory                   = var.memory
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  runtime_platform = {
    cpu_architecture        = var.cpu_architecture
    operating_system_family = "LINUX"
  }

  container_definitions = local.container_definitions
  volume                = local.volumes

  enable_execute_command = var.enable_execute_command

  task_exec_iam_role_name                 = coalesce(var.task_exec_role_name, "${var.name}-exec")
  task_exec_iam_role_use_name_prefix      = false
  task_exec_iam_role_permissions_boundary = var.permissions_boundary
  task_exec_secret_arns                   = local.secret_arns
  task_exec_ssm_param_arns                = local.ssm_param_arns
  task_exec_iam_statements                = local.secrets_statements

  tasks_iam_role_name                 = coalesce(var.task_role_name, "${var.name}-task")
  tasks_iam_role_use_name_prefix      = false
  tasks_iam_role_permissions_boundary = var.permissions_boundary
  tasks_iam_role_policies             = var.task_role_policy_arns
  tasks_iam_role_statements           = local.tasks_iam_role_statements

  tags = var.tags
}

data "aws_region" "current" {}

# Destination of the FireLens log router: one group for every container of the task.
resource "aws_cloudwatch_log_group" "firelens" {
  count = local.use_firelens ? 1 : 0

  name              = "/aws/ecs/${var.name}/app"
  retention_in_days = var.log_retention_in_days
  kms_key_id        = var.kms_key_arn

  tags = var.tags
}
