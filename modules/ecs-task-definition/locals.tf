locals {
  log_router_name = "log-router"
  use_firelens    = var.log_router != null

  # The application container and the sidecars share one shape.
  specs = merge(var.sidecars, {
    (var.container_name) = {
      image                    = var.image
      container_port           = var.container_port
      memory_reservation       = null
      command                  = var.command
      environment              = var.environment
      secrets                  = var.secrets
      essential                = true
      user                     = var.user
      readonly_root_filesystem = var.readonly_root_filesystem
      writable_paths           = var.writable_paths
      health_check_command     = var.health_check_command
      depends_on               = var.depends_on_containers
    }
  })

  # The application container keeps its original volume names (scratch-<i>).
  volume_names = {
    for k, s in local.specs : k => [for i, _ in s.writable_paths : k == var.container_name ? "scratch-${i}" : "${k}-scratch-${i}"]
  }

  firelens_log_configuration = local.use_firelens ? {
    logDriver = "awsfirelens"
    options = {
      Name              = "cloudwatch_logs"
      region            = data.aws_region.current.region
      log_group_name    = aws_cloudwatch_log_group.firelens[0].name
      log_stream_prefix = "ecs/"
      auto_create_group = "false"
    }
  } : null

  # A container sending logs to FireLens starts after the router.
  router_dependency = local.use_firelens ? [{ containerName = local.log_router_name, condition = "START" }] : []

  container_definitions = merge(
    {
      for k, s in local.specs : k => {
        image             = s.image
        essential         = s.essential
        command           = s.command
        memoryReservation = s.memory_reservation
        portMappings = s.container_port == null ? null : [{
          name          = k
          containerPort = s.container_port
          protocol      = "tcp"
        }]
        environment = [for name, value in s.environment : { name = name, value = value }]
        secrets     = [for name, arn in s.secrets : { name = name, valueFrom = arn }]
        dependsOn = length(s.depends_on) + length(local.router_dependency) == 0 ? null : concat(
          [for name, condition in s.depends_on : { containerName = name, condition = condition }],
          local.router_dependency,
        )

        user                   = s.user
        privileged             = false
        readonlyRootFilesystem = s.readonly_root_filesystem
        mountPoints = [
          for i, path in s.writable_paths : { sourceVolume = local.volume_names[k][i], containerPath = path, readOnly = false }
        ]
        linuxParameters = {
          initProcessEnabled = true
          capabilities       = { drop = ["ALL"] }
        }

        healthCheck = s.health_check_command == null ? null : {
          command     = s.health_check_command
          interval    = 30
          timeout     = 5
          retries     = 3
          startPeriod = 60
        }

        logConfiguration                       = local.firelens_log_configuration
        enable_cloudwatch_logging              = true
        create_cloudwatch_log_group            = !local.use_firelens
        cloudwatch_log_group_retention_in_days = var.log_retention_in_days
        cloudwatch_log_group_kms_key_id        = var.kms_key_arn
      }
    },
    local.use_firelens ? {
      (local.log_router_name) = {
        image             = var.log_router.image
        essential         = true
        memoryReservation = var.log_router.memory_reservation
        firelensConfiguration = {
          type    = "fluentbit"
          options = { "enable-ecs-log-metadata" = "true" }
        }
        privileged             = false
        readonlyRootFilesystem = true
        linuxParameters = {
          capabilities = { drop = ["ALL"] }
        }

        enable_cloudwatch_logging              = true
        create_cloudwatch_log_group            = true
        cloudwatch_log_group_retention_in_days = var.log_retention_in_days
        cloudwatch_log_group_kms_key_id        = var.kms_key_arn
      }
    } : {},
  )

  # Fargate task storage (encrypted with the cluster's managed storage key), one volume per path.
  # Lets a container with a read-only root filesystem write to /tmp, caches, pid files.
  volumes = { for name in flatten(values(local.volume_names)) : name => { name = name } }

  # The execution role may read exactly the secrets the containers reference.
  secret_arns_all = flatten([for s in values(local.specs) : values(s.secrets)])
  # A reference may go on with :json-key:stage:version. IAM knows only the secret ARN, its first 7 fields.
  secret_arns = distinct([
    for arn in local.secret_arns_all : join(":", slice(split(":", arn), 0, 7)) if strcontains(arn, ":secretsmanager:")
  ])
  ssm_param_arns = distinct([for arn in local.secret_arns_all : arn if strcontains(arn, ":ssm:")])

  secrets_statements = length(local.secret_arns_all) == 0 || length(var.secrets_kms_key_arns) == 0 ? null : [{
    sid       = "DecryptSecrets"
    actions   = ["kms:Decrypt"]
    resources = var.secrets_kms_key_arns
  }]

  # FireLens writes with the task role, only to its own log group. Null (not []) creates no policy.
  tasks_iam_role_statements = local.use_firelens ? [{
    sid       = "FireLensCloudWatchLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams"]
    resources = ["${aws_cloudwatch_log_group.firelens[0].arn}:*"]
  }] : null
}
