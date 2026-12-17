# modules/platform

Ghép mọi thành phần: KMS, VPC, security group, ALB, EC2, ECS (cluster, task definition, service), EKS, RDS, S3, ECR,
IAM, Lambda, CloudWatch. Module nối output giữa các thành phần (VPC → RDS, KMS → mọi thứ, ALB ↔ ECS service) và
bật/tắt từng thành phần theo `enabled` hoặc theo collection rỗng.

Module này không được gọi trực tiếp. Entry module ở root repo gọi nó với giá trị đã render từ `values.yml` qua
`modules/values`. Mọi biến có kiểu chặt và không có default: thiếu hoặc sai kiểu một khóa thì plan báo lỗi.

Precondition trên output: thành phần cần VPC mà `vpc.enabled = false`; `ecs_services` khi `ecs.enabled = false`;
service có `expose_via_alb: true` khi `alb.enabled = false`.
