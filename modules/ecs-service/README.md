# modules/ecs-service

ECS service chạy một task definition có sẵn, kèm security group riêng, autoscaling và (tùy chọn) gắn vào target group
của ALB.

Parent module: `terraform-aws-modules/ecs/aws//modules/service 7.8.0` với `create_task_definition = false` và
`task_definition_arn` lấy từ `ecs-task-definition`.

## Mặc định an toàn

- Task đặt trong private subnet, không gán public IP.
- Security group riêng `<name>-ecs`:
  - Ingress: chỉ trên container port, từ SG của ALB (khi có `load_balancer`) và từ các SG trong `allowed_security_group_ids`.
  - Egress: HTTPS 443 ra ngoài, và mọi port trong CIDR của VPC.
- Deployment circuit breaker có rollback.
- Autoscaling target tracking theo CPU và memory (`min_capacity`..`max_capacity`).
- Không đặt `launch_type`, nên dùng capacity provider strategy mặc định của cluster (trọng số FARGATE/FARGATE_SPOT lấy từ section `ecs` trong values).
- ECS Exec tắt mặc định.

## Ví dụ

```hcl
module "api_service" {
  source              = "../modules/ecs-service"
  name                = "prod-myapp-api-ecs"
  cluster_arn         = module.ecs.cluster_arn
  task_definition_arn = module.api_task.task_definition_arn
  container_name      = module.api_task.container_name
  container_port      = module.api_task.container_port

  vpc_id         = module.vpc.vpc_id
  vpc_cidr_block = module.vpc.vpc_cidr_block
  subnet_ids     = module.vpc.private_subnet_ids

  load_balancer = {
    target_group_arn  = module.alb.target_groups["ecs-api"].arn
    security_group_id = module.alb.security_group_id
  }

  desired_count = 3
  min_capacity  = 3
  max_capacity  = 10
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Service name, e.g. <project>-<env>-<service>; also names its security group. |
| `cluster_arn` | `string` | **có** | ARN of the ECS cluster (modules/ecs). |
| `task_definition_arn` | `string` | **có** | Task definition ARN with revision (modules/ecs-task-definition). A new revision rolls the service. |
| `container_name` | `string` | **có** | Container receiving load balancer traffic. |
| `container_port` | `number` | **có** | Port of that container. |
| `vpc_id` | `string` | **có** | VPC of the service security group. |
| `vpc_cidr_block` | `string` | **có** | VPC CIDR; egress other than HTTPS is limited to it. |
| `subnet_ids` | `list(string)` | **có** | Private subnets for the tasks. |
| `security_group_ids` | `list(string)` | không | Extra security groups attached to the tasks (e.g. one a database allows). |
| `allowed_security_group_ids` | `list(string)` | không | Security groups allowed to reach the container port, besides the load balancer. |
| `load_balancer` | `object` | không | Target group and load balancer security group when the service sits behind an ALB. Null for internal-only services. |
| `desired_count` | `number` | **có** | Initial number of tasks (autoscaling owns it afterwards). |
| `min_capacity` | `number` | **có** | Autoscaling minimum. |
| `max_capacity` | `number` | **có** | Autoscaling maximum. |
| `health_check_grace_period_seconds` | `number` | **có** | Grace period before load balancer health checks count (only with a load balancer). |
| `enable_execute_command` | `bool` | **có** | Allow ECS Exec into the tasks (the task definition must grant it too). |
| `tags` | `map(string)` | không | Tags applied to the service and its security group. |

## Outputs

| Tên | Mô tả |
|---|---|
| `name` | Service name. |
| `id` | Service ARN. |
| `security_group_id` | Security group of the service tasks. |
