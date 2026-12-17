# Terraform AWS platform

Bộ module Terraform cho AWS, cùng cấu hình hạ tầng dùng chung (`infra/`). Application không viết code Terraform: mọi giá trị
nằm trong một file YAML, module được kéo về theo git ref đã pin rồi render, giống `helm install -f values.yml`.

## Cấu trúc

```
terraform/
├── main.tf  variables.tf  outputs.tf  versions.tf   # entry module: thứ duy nhất application gọi
├── infra/         # hạ tầng dùng chung: dev/  staging/  production/, mỗi AWS service một file YAML
├── modules/
│   ├── values/    # render và kiểm tra file values
│   ├── platform/  # ghép các service: vpc.tf, ecs.tf, rds.tf, ...
│   ├── common/    # tên và tag chuẩn
│   ├── kms/  vpc/  security-group/  alb/  waf/  ec2/  eks/  rds/  s3/  ecr/  iam/  lambda/  cloudwatch/
│   ├── ecs/  ecs-task-definition/  ecs-service/
│   ├── ci-project/  # role CI và permissions boundary của một app
│   └── network/  ecs-app/  (kèm *-values/)          # cách dựng cũ, sẽ gộp vào platform/
├── examples/      # app mẫu, values.full.yml (đủ mọi khóa)
├── ci/            # job Terraform dùng chung, plan-guard.sh
├── docs/
└── tests/         # terraform test, không cần AWS
```

## Muốn làm gì thì mở đâu

| Việc | Nơi sửa | Tài liệu |
|---|---|---|
| Đổi VPC, ALB, ECS cluster, KMS của một environment | `infra/<env>/<service>.yml` | [docs/shared-infra.md](docs/shared-infra.md) |
| Cho một app deploy từ GitLab | `infra/<env>/ci.yml` | [docs/shared-infra.md](docs/shared-infra.md#cho-một-app-deploy-từ-gitlab) |
| Deploy một app lên cluster chung | `terraform/value.yml` trong repo app, mẫu: `examples/app-shared-cluster/` | [docs/values.md](docs/values.md) |
| Tra một khóa | `examples/values.full.yml` | [docs/values.md](docs/values.md) |
| Quy tắc đặt tên, tag | `modules/common/`, `modules/platform/` | [docs/naming.md](docs/naming.md) |
| Sửa hoặc thêm một AWS service | `modules/<service>/`, `modules/platform/<service>.tf` | [docs/development.md](docs/development.md) |
| Mặc định bảo mật | `modules/<service>/` | [docs/security.md](docs/security.md) |
| Pipeline | `.gitlab-ci.yml` | [docs/ci-cd.md](docs/ci-cd.md) |
| Kết quả test trước đây | | [docs/test-log.md](docs/test-log.md) |

## Kiến trúc

```mermaid
flowchart LR
  subgraph APP["Repo application"]
    VALUES_YML["values.yml<br/>toàn bộ giá trị"]
    ROOT["main.tf<br/>backend + provider + 1 module call"]
  end
  subgraph MOD["Repo module (repo này, ref đã pin)"]
    ENTRY["entry module (root)<br/>values + environment"]
    VALUES["modules/values<br/>render + kiểm tra khóa"]
    PLATFORM["modules/platform<br/>ghép các module"]
    COMMON["modules/common<br/>naming, tags"]
    CHILD["modules/&lt;service&gt;<br/>child: guardrail"]
  end
  VALUES_YML --> ROOT
  ROOT -- "source = git::...?ref=vX" --> ENTRY
  ENTRY --> VALUES --> PLATFORM
  PLATFORM --> COMMON
  PLATFORM --> CHILD
  CHILD --> PARENT["terraform-aws-modules/*<br/>parent: registry, pin version"]
```

| Tầng | Vị trí | Vai trò |
|---|---|---|
| Parent module | `terraform-aws-modules/*` trên Terraform Registry | Tài nguyên AWS thực tế, version được pin chính xác |
| Child module | `modules/<service>/` | Wrapper mỏng: guardrail bảo mật cố định, input bắt buộc và không có giá trị mặc định |
| Universal module | `modules/common/` | Đặt tên và tag chuẩn từ các input. Không tạo resource |
| Values module | `modules/values/` | Render `values.yml`: merge cấp cao nhất → `environments.<env>`, áp template cho từng item, từ chối khóa lạ. Không tạo resource |
| Platform | `modules/platform/` | Ghép các module, nối output giữa chúng (VPC → RDS, KMS → mọi thứ), bật/tắt từng thành phần. Biến có kiểu chặt, không default |
| Entry module | `*.tf` ở root repo | Thứ duy nhất application gọi: nhận `values` + `environment`, gọi `modules/values` rồi `modules/platform`, kiểm tra provider đúng account/region trong values |
| Application | repo application: `values.yml` + `main.tf` | Toàn bộ giá trị; `main.tf` chỉ có backend, provider và một lời gọi module. Ví dụ: `examples/nginx-ecs/`, `examples/app-standalone/` |

Application hoặc `infra/` giữ backend và provider (ví dụ: `examples/nginx-ecs/main.tf`). Terraform chỉ đọc backend ở root module. Nếu một module tự khai báo
provider, Terraform sẽ cấm dùng `count`/`for_each`/`depends_on` với module đó, và việc gỡ module khỏi config cũng bị
lỗi. Entry module có `check "provider_matches_values"` để cảnh báo khi provider chạy sai account hoặc region so với
values.

## Sử dụng

### 1. Backend state (một lần cho mỗi account)

Cần một S3 bucket cho state, đã bật versioning, mã hoá và chặn public access. Bucket này phải được tạo bên ngoài stack.
Tạo file `backend.hcl` cạnh `main.tf` trong repo application, file này bị `.gitignore` bỏ qua:

```hcl
bucket       = "myapp-tfstate-111111111111"
region       = "ap-southeast-1"
use_lockfile = true # Terraform >= 1.10; với 1.5.x thay bằng dynamodb_table = "<table>"
```

### 2. Chạy một environment

```bash
cd <thư mục chứa main.tf của application>
aws --profile <profile> sts get-caller-identity   # xác nhận đúng account trước khi chạy
terraform init -backend-config=backend.hcl
terraform fmt -check -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan                            # chỉ chạy sau khi đã review plan
```

Production: chạy `plan` và đưa đi review. `apply` cần được phê duyệt riêng cho production.

## Giới hạn đã biết

- `aws_account_id`, ARN certificate và ARN role admin trong `examples/values.full.yml` đều là giá trị mẫu, phải thay
  bằng giá trị thật trước khi `plan`.
- Mẫu tên đổi từ `<project>-<env>-...` sang `<env>-<project>-...-<service>` (2026-12-16). Stack đã deploy bằng bản cũ mà nâng
  lên bản này sẽ bị tạo lại hoặc đổi tên hầu hết resource (RDS, S3, ALB, ECS, ...): xem kỹ plan, không apply thẳng.
- Lần deploy đầu của app: ECR repo và ECS service được tạo trong cùng một lần apply nên image chưa có và apply thất bại.
  Tạo ECR và push image trước, rồi apply phần còn lại. `terraform apply` chờ ECS service ổn định và báo lỗi nếu deployment bị rollback.
- Đổi khóa trong các map (`s3_buckets`, `rds_instances`, ...) sẽ tạo lại resource. Muốn đổi tên mà giữ resource thì
  dùng block `moved`.
- `alb.access_logs_bucket` cần một bucket mã hoá SSE-S3 (`use_kms = false`, `attach_lb_log_delivery_policy = true`),
  vì ALB không ghi được log vào bucket dùng SSE-KMS.
- Section merge một cấp (không deep merge như Helm): đặt `eks.enabled_log_types` hay `eks_addons.vpc-cni` trong `environments.<env>`
  sẽ thay toàn bộ giá trị của khóa đó.
# terraform-platform-modules
