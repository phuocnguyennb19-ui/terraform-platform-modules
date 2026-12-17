# modules/ecs-task-definition

Task definition Fargate cho một container ứng dụng, kèm execution role, task role và log group của container. Tuỳ
chọn thêm sidecar (`sidecars`) và Fluent Bit làm log router FireLens (`log_router`); mặc định cả hai tắt, khi đó task
definition sinh ra giống hệt trước khi có hai input này (đã so sánh bằng plan, 2026-12-09).

Parent module: `terraform-aws-modules/ecs/aws//modules/service 7.8.0` với `create_service = false`. Submodule này
tạo task definition độc lập, không tạo service.

## Mặc định an toàn

- `awsvpc` + `FARGATE`; chọn `X86_64` hoặc `ARM64`.
- Image bắt buộc pin bằng tag version hoặc digest; `:latest` và image không có tag bị từ chối.
- Container chạy non-root (mặc định `1000:1000`; `root`/`0` bị từ chối), root filesystem read-only, `privileged = false`,
  drop ALL capabilities, bật `initProcessEnabled`.
- `secrets` chỉ nhận ARN của Secrets Manager hoặc SSM. Execution role chỉ được đọc đúng các ARN đó, không có wildcard.
- Hai role tách biệt, tên theo convention: `<name>-exec` (pull image, ghi log, đọc secret) và `<name>-task` (quyền của
  ứng dụng, chỉ có các policy truyền vào `task_role_policy_arns`). Hỗ trợ permissions boundary.
- Log của container ghi vào CloudWatch, mã hoá KMS, có retention.

Mỗi thay đổi (image, env, cpu/memory, ...) tạo một revision mới; `ecs-service` nhận ARN có revision nên sẽ rolling
deploy, và circuit breaker tự rollback nếu deploy lỗi.

## Sidecar và FireLens

- `sidecars`: container phụ trong cùng task, dùng chung network namespace (gọi nhau qua `127.0.0.1`). Cùng guard như
  container chính: image pin, non-root, read-only, drop ALL capabilities. Volume ghi được của sidecar tên
  `<container>-scratch-<i>`; container chính giữ `scratch-<i>`.
- `depends_on_containers` / `sidecars.*.depends_on`: thứ tự khởi động (`START`, `HEALTHY`, `COMPLETE`, `SUCCESS`).
- `log_router`: thêm container `log-router` (FireLens, Fluent Bit). Container chính và sidecar log qua `awsfirelens` vào
  một log group `/aws/ecs/<name>/app` (KMS, retention), stream `ecs/<container>-firelens-<task id>`, và chờ router
  `START`. Router tự log qua `awslogs`. Task role chỉ được `CreateLogStream`/`PutLogEvents`/`DescribeLogStreams` trên
  đúng log group đó. Router chạy với user mặc định của image (ECS tạo socket và config FireLens cho nó), vẫn drop ALL
  capabilities và read-only root filesystem.

## Ví dụ

```hcl
module "api_task" {
  source         = "../modules/ecs-task-definition"
  name           = "prod-myapp-api-task"
  container_name = "api"
  image          = "333333333333.dkr.ecr.ap-southeast-1.amazonaws.com/prod-myapp-api-ecr:1.0.0"
  container_port = 8080
  cpu            = 512
  memory         = 1024
  environment    = { APP_ENV = "production" }
  secrets        = { DB_SECRET = "arn:aws:secretsmanager:ap-southeast-1:333333333333:secret:prod-myapp-db-AbCdEf" }
  kms_key_arn    = module.kms.key_arn
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Task definition family, e.g. <project>-<env>-<service>. Also prefixes the task and execution role names. |
| `container_name` | `string` | **có** | Name of the application container (referenced by the service's load balancer mapping). |
| `image` | `string` | **có** | Container image pinned by version tag or digest. |
| `container_port` | `number` | **có** | Port the container listens on. |
| `cpu` | `number` | **có** | Task CPU units (Fargate combinations: 256, 512, 1024, 2048, 4096, ...). |
| `memory` | `number` | **có** | Task memory in MiB (must be valid for the chosen cpu). |
| `cpu_architecture` | `string` | **có** | X86_64 or ARM64. |
| `command` | `list(string)` | không | Override of the image command. |
| `environment` | `map(string)` | không | Non-secret environment variables. |
| `secrets` | `map(string)` | không | Secrets injected as environment variables: name => Secrets Manager or SSM parameter ARN. The execution role may read exactly these ARNs. |
| `health_check_command` | `list(string)` | không | Container health check command, e.g. [\"CMD-SHELL\", \"wget -qO- http://localhost:8080/health || exit 1\"]. Null relies on the load balancer health check. |
| `writable_paths` | `list(string)` | **có** | Container paths backed by an ephemeral task volume, so the root filesystem can stay read-only (e.g. /tmp). |
| `readonly_root_filesystem` | `bool` | **có** | Mount the root filesystem read-only. |
| `user` | `string` | **có** | uid[:gid] the container runs as. Root is rejected. |
| `enable_execute_command` | `bool` | **có** | Grant the task role the SSM permissions ECS Exec needs (the service must enable it too). |
| `task_role_policy_arns` | `map(string)` | không | Managed policies for the task (application) role, name => ARN. |
| `log_retention_in_days` | `number` | **có** | Retention of the container log group. |
| `kms_key_arn` | `string` | không | KMS key for the container log group. |
| `permissions_boundary` | `string` | không | Permissions boundary for the task and execution roles. |
| `tags` | `map(string)` | không | Tags applied to the task definition, roles and log group. |
| `depends_on_containers` | `map(string)` | không | Containers the application container waits for: name => START, HEALTHY, COMPLETE or SUCCESS. |
| `sidecars` | `map(object)` | không | Extra containers in the same task, keyed by container name. |
| `log_router` | `object({image, memory_reservation})` | không | FireLens log router (Fluent Bit); null: each container logs to its own CloudWatch group. |

## Outputs

| Tên | Mô tả |
|---|---|
| `task_definition_arn` | Task definition ARN including the revision. |
| `family` | Task definition family. |
| `revision` | Task definition revision. |
| `container_name` | Application container name. |
| `container_port` | Application container port. |
| `task_exec_role_arn` | Task execution role ARN (image pull, logs, secrets). |
| `task_role_arn` | Task role ARN (permissions of the application). |
| `firelens_log_group_name` | Log group the FireLens router writes the containers' logs to; null without log_router. |
