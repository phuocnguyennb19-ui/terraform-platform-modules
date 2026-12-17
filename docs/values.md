# `values.yml`: cấu trúc và thứ tự ưu tiên

Một file `values.yml` cho mỗi application. Giá trị đứng sau ghi đè giá trị đứng trước:

1. Cấp cao nhất của file: giá trị dùng chung cho mọi environment. File chỉ ghi những gì application dùng:
   - `global`, `naming` bắt buộc và phải đủ khóa;
   - section tùy chọn (`infra`, `vpc`, `kms`, `alb`, `waf`, `ecs`, `eks`, `cloudwatch`, `ci`) bỏ đi thì coi như tắt; đã ghi thì phải đủ khóa;
   - collection bỏ đi thì rỗng;
   - template `item_defaults.<loại>` chỉ bắt buộc khi collection tương ứng có item.

   Module không tự điền giá trị nào: phần bị bỏ chỉ là "tắt" hoặc "rỗng". Ví dụ ngắn nhất: `examples/nginx-ecs/values.yml`.
2. `environments.<env>`: `aws_account_id`, phần khác biệt theo environment và resource riêng của environment.

`project`, `owner`, `region` và `aws_account_id` đặt ở cấp cao nhất hoặc trong `environments.<env>`.

| Loại khóa | Ví dụ | Cách merge |
|---|---|---|
| Section | `global`, `naming`, `infra`, `kms`, `vpc`, `alb`, `waf`, `ecs`, `eks`, `cloudwatch`, `ci` | Merge một cấp: khóa đặt trong `environments.<env>` thay cả giá trị của khóa đó (list/map bị thay, không merge sâu) |
| Collection | `security_groups`, `ecs_services`, `rds_instances`, `s3_buckets`, `eks_node_groups`, `eks_addons`, ... | Mỗi item: template `item_defaults.<loại>` → item ở cấp cao nhất → item trong `environments.<env>`. Item của environment chỉ cần ghi khóa khác biệt |
| Template item | `item_defaults.ecs_service`, `item_defaults.rds_instance`, ... | Merge một cấp giữa 2 tầng; rule của security group dùng `item_defaults.security_group_rule` |

Plan exit 1 trong các trường hợp: khóa không có trong schema, ở cả cấp cao nhất lẫn environment (ví dụ `vpc.cidrr`,
`ecs_services.api.cpuu`), khóa cấp cao nhất lạ, thiếu section bắt buộc, collection có item mà thiếu template,
`environments.<env>` bật một section không có ở cấp cao nhất, thiếu khối `environments.<env>`, thiếu identity,
`aws_account_id` không phải chuỗi 12 chữ số. Danh sách khóa hợp lệ (schema) là logic nằm trong `modules/values/locals.tf`;
giá trị thì không. Lưu ý YAML 1.1: phải đặt version trong ngoặc kép (`"1.34"`, `"17"`), và cả các từ `yes/no/on/off/y/n`
khi muốn dùng chúng như chuỗi.

## Khác biệt giữa các environment trong file mẫu

| Giá trị trong `examples/values.full.yml` (trích) | dev | staging | production |
|---|---|---|---|
| `vpc.az_count` | 2 | 2 | 3 |
| NAT gateway | 1 dùng chung | 1 dùng chung | 1 mỗi AZ |
| `global.log_retention_days` | 30 | 90 | 365 |
| `global.deletion_protection` | false | true | true |
| `global.force_destroy` (S3/ECR) | true | false | false |
| `item_defaults.rds_instance.instance_class` | db.t4g.micro | db.t4g.small | db.m7g.large |
| RDS `multi_az` / backup (ngày) | false / 1 | false / 7 | true / 30 |
| EKS node | t3.medium SPOT | m6i.large ON_DEMAND | m6i.large ON_DEMAND |
| ECS | Fargate Spot 4:1, 1 task (1–2) | Spot 1:1, 2 task (2–4) | chỉ on-demand, Container Insights enhanced, 3 task (3–10) |

Danh sách đầy đủ nằm trong `examples/values.full.yml`. Một module chỉ còn giữ cố định những gì là guardrail bảo mật hoặc logic,
không phải giá trị để tinh chỉnh: ví dụ ECR `IMMUTABLE`, desync mitigation `defensive` của ALB, X-Ray tracing và log
JSON của Lambda, IMDSv2, mã hoá, SG của RDS không mở egress/public, port theo engine của RDS.

## Ví dụ

Các đoạn dưới đây đặt trong `environments.<env>` (riêng một environment) hoặc ở cấp cao nhất (mọi environment).

Thêm bucket và repository, dùng toàn bộ mặc định:

```yaml
s3_buckets:
  artifacts: {}
  reports:
    use_kms: false
ecr_repositories:
  api: {}
  worker: {}
```

Ghi đè giá trị cho toàn environment (section hoặc template item), trong `environments.<env>`:

```yaml
global:
  log_retention_days: 180
item_defaults:
  rds_instance:
    instance_class: db.t4g.small
```

Ghi đè cho một thành phần:

```yaml
rds_instances:
  main:
    engine_version: "17"
    multi_az: true
    allowed_security_group_keys: [app]
```

Bật EKS, khai báo node group và quyền admin:

```yaml
eks:
  enabled: true
  kubernetes_version: "1.34"

eks_node_groups:
  general: {}                     # dùng item_defaults.eks_node_group
  batch:
    instance_types: [c6i.xlarge]
    min_size: 0
    max_size: 10
    desired_size: 0

eks_access_entries:
  admins:
    principal_arn: arn:aws:iam::111111111111:role/platform-admin
    policy_associations:
      admin:
        policy_arn: arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy
        access_scope:
          type: cluster
```

ECS: mỗi service là **một block** trong `ecs_services`, gồm cả task definition, service và cấu hình publish qua ALB.
Cluster dùng chung (`ecs`) và chỉ được tham chiếu. Mỗi phần tử tạo ra:
- một task definition qua `modules/ecs-task-definition`, gồm family `<prefix>-<key>-task`, role `-exec-role`/`-task-role` và log group;
- một service qua `modules/ecs-service`, tên `<prefix>-<key>-ecs`, gồm SG `<prefix>-<key>-ecs-sg` và autoscaling;
- nếu `expose_via_alb: true`: thêm target group `ecs-<key>` và một rule trên listener.

```yaml
ecs:
  enabled: true
alb:
  enabled: true
  internal: false
  certificate_arn: arn:aws:acm:ap-southeast-1:111111111111:certificate/...

ecs_services:
  api:
    image: 111111111111.dkr.ecr.ap-southeast-1.amazonaws.com/dev-myapp-api-ecr:1.0.0
    container_port: 8080
    cpu: 512
    memory: 1024
    security_group_keys: [app]          # RDS cho phép SG "app"
    environment:
      APP_ENV: dev
    secrets:
      DB_SECRET: arn:aws:secretsmanager:ap-southeast-1:111111111111:secret:...
    expose_via_alb: true                # tạo target group + rule cho listener
    alb_path_patterns: ["/api/*"]
    health_check_path: /health
```

Role cho GitHub Actions (OIDC, chỉ cho phép branch main):

```yaml
iam_roles:
  ci-deploy:
    github_oidc_subjects: ["repo:my-org/my-repo:ref:refs/heads/main"]
    managed_policy_arns:
      ecr: arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser
```

## File mẫu đủ mọi khóa

Mỗi module đọc `values.yml` có một file mẫu đủ mọi khóa, kèm chú thích: khóa nào bắt buộc, giá trị hợp lệ, mặc định
production. Chưa biết module cần gì thì mở file mẫu, không cần đọc code. Chi tiết: `examples/template/README.md`.

| Template | Module | Schema |
|---|---|---|
| `network.values.yml` | `modules/network` (root `examples/infra/network`) | `modules/network-values` |
| `ecs-app.values.yml` | `modules/ecs-app` (root `examples/infra/ecs`) | `modules/ecs-app-values` |
| `../values.full.yml` | entry module `./main.tf` | `modules/values` |

Job `terraform:templates` plan `examples/template/check` (không provider, không credentials): template lệch schema thì
pipeline fail, nên template luôn đúng với module.
