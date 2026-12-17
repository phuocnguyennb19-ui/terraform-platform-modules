# Quy tắc đặt tên

Mẫu chung: `{env}-{options}-{aws-service}`. `env` lấy từ `naming.environment_short` (`dev`, `stg`, `prod`); `options` là
project (3–20 ký tự thường, có validation) kèm `<key>` nếu có. `<prefix>` = `<env>-<project>`. VPC và các object mạng: bảng
thứ hai.

| Resource | Mẫu | Ví dụ |
|---|---|---|
| VPC / ALB / ECS / EKS | `<prefix>-vpc`, `-alb`, `-ecs`, `-eks` | `prod-myapp-eks` |
| KMS alias | `alias/<prefix>-kms` | `alias/prod-myapp-kms` |
| ECS service / task definition | `<prefix>-<key>-ecs`, `<prefix>-<key>-task` | `prod-myapp-api-ecs` |
| IAM role của task | `<prefix>-<key>-exec-role`, `<prefix>-<key>-task-role` | `prod-myapp-api-exec-role` |
| Target group | `<prefix>-<key>-tg` (tối đa 32 ký tự: `<prefix>-<key>` dài hơn 29 ký tự bị cắt và thêm 5 ký tự hash) | `prod-myapp-api-tg` |
| EC2, RDS, Lambda, IAM role | `<prefix>-<key>-ec2`, `-rds`, `-lambda`, `-role` | `prod-myapp-main-rds` |
| Security group | `<prefix>-<key>-sg`; của ALB/ECS/EC2/RDS: thêm `-sg` sau tên resource | `prod-myapp-main-rds-sg` |
| S3 bucket | `<prefix>-<key>-<region_short>-<account_id>-s3` (duy nhất toàn cầu) | `prod-myapp-artifacts-apse1-333333333333-s3` |
| ECR | `<prefix>-<key>-ecr` | `prod-myapp-api-ecr` |
| Log group / alarm | `/<prefix>-<key>-log`, `<prefix>-<key>-alarm` | `/prod-myapp-app-log` |

Log group do AWS quy ước giữ đường dẫn chuẩn: `/aws/ecs/<tên>`, `/aws/rds/instance/<tên>/...`.

`<key>` là khóa của collection trong file values. Đổi khóa nghĩa là đổi tên resource, và Terraform sẽ tạo lại resource đó.

## VPC và hạ tầng dùng chung

Tên trong infra theo mẫu `{env}-{options}-{aws-service}`; `env` là `dev`, `stg`, `prod`, `options` là project kèm chi tiết.
Khai báo ở `name` của `kms`, `vpc`, `alb`, `ecs` và key của từng subnet; object tạo kèm VPC/ALB lấy tên theo đó:

| Object | Ví dụ |
|---|---|
| VPC, ALB, ECS, KMS | `dev-corenet-vpc`, `dev-corenet-alb`, `dev-corenet-ecs`, `dev-corenet-kms` |
| Subnet | `dev-corenet-private-1a-subnet` |
| Internet gateway, NAT gateway, EIP | `dev-corenet-igw`, `dev-corenet-1a-nat`, `dev-corenet-nat-1a-eip` |
| Route table | `dev-corenet-private-rtb`; ngoại lệ ở production: `prod-corenet-vpc-private-<az>`, `prod-corenet-vpc-db-<az>` |
| Security group của ALB, DB subnet group | `dev-corenet-alb-sg`, `dev-corenet-database-subnet-group` |
| Role và policy của flow log | `dev-corenet-vpc-flow-log-role`, `dev-corenet-vpc-flow-log-policy` |
| WAF, log group của WAF | `prod-corenet-waf`, `aws-waf-logs-prod-corenet-waf` (AWS bắt buộc tiền tố `aws-waf-logs-`) |
| Role CI và boundary của app (path `/ci/`) | `dev-shop-ci-plan-role`, `dev-shop-ci-deploy-role`, `dev-shop-ci-push-role`, `dev-shop-boundary-policy` |

## Tag chuẩn

Mọi resource đều có các tag `Project`, `Environment`, `Owner`, `CostCenter`, `DataClassification`, `ManagedBy=terraform`.
Tag `Repository` được thêm khi `global.repository` khác null. Tag bổ sung khai báo qua `global.tags`. Các tag chuẩn luôn thắng nên
không bị ghi đè. `default_tags` của provider gắn thêm `Project`, `Environment`, `ManagedBy` cho các resource mà parent
module tạo ra nhưng không nhận tag.
