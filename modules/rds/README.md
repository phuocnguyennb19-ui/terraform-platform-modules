# modules/rds

RDS PostgreSQL/MySQL single instance (có thể Multi-AZ).

Parent module: `terraform-aws-modules/rds/aws 6.13.1`.

## Mặc định an toàn

- Storage gp3 mã hoá; master password do RDS quản lý trong Secrets Manager nên không nằm trong state.
- IAM database authentication; không public; CA `rds-ca-rsa2048-g1`.
- Bắt buộc SSL bằng parameter group (`rds.force_ssl=1` / `require_secure_transport=ON`).
- Backup 1–35 ngày (không cho phép 0), copy tags vào snapshot, final snapshot, deletion protection.
- Xuất log ra CloudWatch (mã hoá); Performance Insights và Enhanced Monitoring tùy chọn.
- Version 6.13.1 được pin để tương thích Terraform 1.5.7 (bản 7.x cần Terraform >= 1.11.1).

## Ví dụ

```hcl
module "db" {
  source               = "../modules/rds"
  name                 = "prod-myapp-main-rds"
  engine_version       = "17"
  instance_class       = "db.m7g.large"
  multi_az             = true
  db_subnet_group_name = module.vpc.database_subnet_group_name
  security_group_ids   = [module.sg_db.security_group_id]
  kms_key_arn          = module.kms.key_arn
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | DB instance identifier. |
| `engine` | `string` | **có** | Database engine: postgres or mysql. |
| `engine_version` | `string` | **có** | Engine version (major or major.minor). Minor upgrades are applied automatically in the maintenance window. |
| `major_engine_version` | `string` | không | Major version used for the parameter/option group family. Null derives it from engine_version. |
| `instance_class` | `string` | **có** | DB instance class. |
| `allocated_storage` | `number` | **có** | Initial storage in GiB. |
| `max_allocated_storage` | `number` | **có** | Storage autoscaling ceiling in GiB (0 disables autoscaling). |
| `db_name` | `string` | **có** | Initial database name. |
| `username` | `string` | **có** | Master username. The password is generated and stored in Secrets Manager by RDS. |
| `db_subnet_group_name` | `string` | **có** | Existing DB subnet group (database subnets of the VPC module). |
| `security_group_ids` | `list(string)` | **có** | Security groups attached to the instance. |
| `multi_az` | `bool` | **có** | Deploy a standby in another AZ. |
| `backup_retention_period` | `number` | **có** | Days of automated backups (1-35). |
| `deletion_protection` | `bool` | **có** | Protect the instance from deletion. |
| `skip_final_snapshot` | `bool` | **có** | Skip the final snapshot on deletion. |
| `performance_insights_enabled` | `bool` | **có** | Enable Performance Insights. |
| `monitoring_interval` | `number` | **có** | Enhanced Monitoring interval in seconds (0 disables). |
| `log_retention_in_days` | `number` | **có** | Retention of the exported database log groups. |
| `kms_key_arn` | `string` | không | KMS key for storage, Performance Insights, the master secret and logs. Null uses AWS managed keys. |
| `parameters` | `list(map(string))` | không | Extra DB parameters (list of {name, value, apply_method}), appended to the secure defaults. |
| `ca_cert_identifier` | `string` | **có** | Server certificate authority, e.g. rds-ca-rsa2048-g1. |
| `backup_window` | `string` | **có** | Daily automated backup window (UTC), e.g. 03:00-04:00. |
| `maintenance_window` | `string` | **có** | Weekly maintenance window (UTC), e.g. Sun:04:30-Sun:05:30. |
| `performance_insights_retention_period` | `number` | **có** | Performance Insights retention in days (7 or a multiple of 31). |
| `tags` | `map(string)` | không | Tags applied to the instance and its groups. |

## Outputs

| Tên | Mô tả |
|---|---|
| `db_instance_identifier` | DB instance identifier. |
| `db_instance_endpoint` | Connection endpoint (host:port). |
| `db_instance_port` | Database port. |
| `master_user_secret_arn` | ARN of the Secrets Manager secret holding the master credentials. |
