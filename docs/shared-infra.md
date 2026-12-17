# Cluster dùng chung (`infra/<env>/`)

Mỗi environment là một thư mục đầy đủ, không kế thừa environment khác; mỗi AWS service là một file:

```
infra/
├── main.tf            # gọi module
├── values.tf          # gộp mọi file YAML của <env>/, tìm khóa khai báo trùng
├── state_guard.tf     # gắn state với environment
├── backend.tf  providers.tf  variables.tf  outputs.tf  versions.tf
├── dev/
│   ├── env.yml        # project, account, region, naming, global
│   ├── kms.yml  vpc.yml  alb.yml  ecs.yml
│   └── ci.yml         # app nào được deploy từ GitLab (mặc định tắt)
├── staging/           # cùng bộ file
└── production/        # thêm s3.yml (access log của ALB) và waf.yml
```

Thêm service: tạo `<env>/<service>.yml` với section của nó (khóa: `examples/values.full.yml`). Một khóa cấp cao
nhất chỉ được nằm trong một file, khai báo trùng thì plan báo lỗi. Thiếu `kms`, `vpc`, `alb` hoặc `ecs` (ví dụ lỡ xoá
file) thì plan cũng báo lỗi; muốn tắt phải giữ section và đặt `enabled: false`. Mọi service của một environment chung một state, mỗi
environment một state key:

```bash
cd infra
terraform init -reconfigure -backend-config="bucket=<bucket>" -backend-config="region=<region>" \
  -backend-config="key=infra/<env>/terraform.tfstate"
terraform plan -var="environment=<env>" -out=tfplan
```

`terraform_data.environment` gắn state với environment: plan environment khác trên cùng state sẽ báo lỗi
(`prevent_destroy`). Nó cũng chặn `terraform destroy`; muốn xoá cả environment phải bỏ `prevent_destroy` trước.

| | dev | staging | production |
|---|---|---|---|
| VPC | 10.10.0.0/16, 2 AZ | 10.20.0.0/16, 2 AZ | 10.30.0.0/16, 3 AZ |
| NAT gateway | 1 | 1 | 1 mỗi AZ |
| ALB | nội bộ, HTTP :80 | nội bộ, HTTP :80 | public, HTTPS :443 |
| ECS cluster | `dev-corenet-ecs` | `stg-corenet-ecs` | `prod-corenet-ecs` |

Application map vào bằng section `infra` (ví dụ đầy đủ: `examples/app-shared-cluster/value.yml`) và bỏ `vpc`, `ecs`, `alb`:

```yaml
infra:
  enabled: true
  project: corenet          # project trong infra/<env>/env.yml
  alb_listener_port: 80     # 443 khi ALB có certificate
```

Tên của từng object: xem [naming.md](naming.md).

Module tìm VPC, ECS cluster và ALB theo tên `<env_short>-<infra.project>-vpc|ecs|alb` (chỉ đọc), kiểm tra tag
`Environment` của VPC, và tìm subnet theo tag `Tier`. Nếu infra đặt tên khác, khai báo thêm `vpc_name`, `alb_name`,
`ecs_cluster_name`, `kms_name` trong section `infra` của application.
Application chỉ sở hữu service, target group và listener rule của mình. RDS, ECR và log group của application dùng KMS key
của infra, trừ khi application tự bật `kms`. Bật `kms` sau khi đã có RDS/ECR sẽ tạo lại chúng.

- Apply infra của environment trước, rồi mới plan application.
- `naming.environment_short` của application phải giống infra.
- `alb_host_headers` bắt buộc, không nhận wildcard. Hai service của một app dùng chung host thì phải đặt `alb_priority`;
  ngoài ra để `null` cho AWS tự cấp số.
- Module không biết host của app khác: hai app khai báo cùng một host thì rule có priority nhỏ hơn thắng. Cần review khi
  thêm host mới.
- Listener 443 phải là HTTPS; listener HTTP chỉ dùng được với ALB nội bộ.
- EC2 (`ec2_instances`) chưa publish được qua ALB dùng chung.

## Access log và WAF (production)

- `s3.yml`: bucket `alb-logs`, log tự xoá theo `expiration_days`. Bucket dùng SSE-S3 vì ALB không ghi được vào SSE-KMS.
- `waf.yml`: chặn IP vượt `rate_limit_per_5min`, IP xấu và các mẫu khai thác đã biết. `common_rules_action: count` chỉ ghi
  log; xem log group `aws-waf-logs-prod-corenet-waf` một thời gian rồi mới đổi sang `block`.
- `waf` và `alb.web_acl_arn` loại trừ nhau.

## Cho một app deploy từ GitLab

1. `infra/<env>/ci.yml`: điền `gitlab_url`, `state_bucket`, đặt `enabled: true`, thêm app vào `ci_projects` (key = `project`
   trong `value.yml` của app). Plan, review, apply infra.
2. Output `ci_projects.<app>` có bốn ARN:

   | ARN | Đặt ở đâu |
   |---|---|
   | `plan` | `AWS_ROLE_ARN`, scope `terraform-plan/<env>` trong repo app |
   | `deploy` | `AWS_ROLE_ARN`, scope `terraform/<env>` |
   | `push` | `AWS_ROLE_ARN`, scope `ecr/<env>` |
   | `boundary` | `global.permissions_boundary_arn` trong `value.yml`, ở `environments.<env>` |

   Thiếu `boundary` thì role deploy không tạo được IAM role.
3. Protect nhánh và tag trong `refs`: mọi job chạy trên các ref đó đều lấy được cả ba role, kể cả khi không qua bước bấm tay.

Giới hạn: quyền chia theo tiền tố tên, nên `shop` và `shop-admin` không được cùng khai báo (plan báo lỗi). Role deploy chưa có
quyền cho EC2 và EKS. Policy mới kiểm tra bằng test giả lập, chưa chạy với AWS thật: lần đầu nên thử ở dev.
