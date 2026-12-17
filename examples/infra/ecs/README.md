# examples/infra/ecs

Template cho một ECS Fargate service gồm 3 container, chạy trong VPC của `../network`. Logic nằm ở `modules/ecs-app`;
thư mục này chỉ chứa giá trị. Một thư mục tương ứng với một service: copy thư mục rồi sửa `values.yml` (tối thiểu
`service.name`, `backend.key`, `containers`).

```
client ──443──▶ ALB (3 public subnet, SG riêng: 80/443 từ internet)
                 │ target group ip :8080, health check /health
                 ▼
        task (3 private subnet, SG riêng + SG "app" của network)
        ┌─────────────────────────────────────────────────────────┐
        │ nginx :8080 ──127.0.0.1:3000──▶ nodejs                  │
        │    │ stdout/stderr                  │                   │
        │    └──────────▶ log-router (fluent-bit, FireLens) ◀─────┘│
        └──────────────────────│──────────────────────────────────┘
                               ▼
              CloudWatch /aws/ecs/prod-corenet-web-task/app (KMS, 365 ngày)
```

```
examples/infra/
├── backend.sh          # dùng chung: render backend.tf từ values.yml của root hiện tại
├── network/            # VPC platform
└── ecs/
    ├── values.yml      # TOÀN BỘ giá trị của service
    ├── main.tf         # provider + đọc state network + một lời gọi module
    ├── backend.tf      # SINH RA bởi ../backend.sh; commit, không sửa tay
    ├── .terraform.lock.hcl
    └── docker/         # mỗi thư mục = một ECR repo <prefix>-web-<tên>-ecr = ecr/<tên>:<tag> trong values.yml
        ├── build.sh    # build + trivy; --push chỉ đẩy image sạch lên ECR
        ├── nginx/      # Alpine + nginx của Alpine, nginx.conf đóng gói sẵn, uid 101
        ├── nodejs/     # app (src/), runtime đã gỡ npm/npx/corepack, uid 1000
        └── fluent-bit/ # build từ source v5.2.1 trên Alpine (FireLens: forward + cloudwatch_logs)
```

## Container

| Container | Image | Vai trò |
|---|---|---|
| `nginx` | ECR `prod-corenet-web-nginx-ecr` (`docker/nginx`) | Nhận traffic từ ALB ở :8080, proxy sang nodejs; config đóng gói trong image |
| `nodejs` | ECR `prod-corenet-web-nodejs-ecr` (`docker/nodejs`) | Ứng dụng (`src/server.js`), chỉ listen `127.0.0.1:3000`, VPC không gọi trực tiếp được |
| `log-router` | ECR `prod-corenet-web-fluent-bit-ecr` (`docker/fluent-bit`) | FireLens: nhận log của nginx và nodejs, đẩy vào CloudWatch |

Thứ tự khởi động: log-router `START` → nodejs `HEALTHY` → nginx. ALB health check `/health` đi qua nginx tới nodejs, nên
task chỉ healthy khi cả hai trả lời. Mọi container: root filesystem read-only, drop ALL capabilities; nginx và nodejs
chạy non-root (`101`, `1000`).

Service: 3 task (một task mỗi AZ), autoscaling 3–9 theo CPU/memory, chỉ on-demand FARGATE, circuit breaker tự rollback.

## Image

Baseline trivy (HIGH/CRITICAL, 2026-12-09) của image upstream và cách Dockerfile xử lý:

| Container | Upstream | Lỗ hổng | Cách xử lý |
|---|---|---|---|
| nginx | `nginxinc/nginx-unprivileged:1.30.6-alpine` | 33 (5 CRITICAL: nginx ×4, brotli), đều có bản fix | Chưa có tag nginxinc mới hơn → `alpine:3.25.0` + package `nginx` của Alpine, `apk upgrade`; không cài libxml2/libxslt/curl |
| nodejs | `node:24.23.0-alpine` | 22, đều ở `tar` trong npm CLI | Cài dependency ở stage build, stage runtime gỡ npm, npx, corepack |
| fluent-bit | `fluent/fluent-bit:5.2.1` (Debian 13) | 6 (3 chưa có fix của Debian) | Build từ source trên Alpine 3.25 như stack Monitor, chỉ giữ plugin FireLens cần |

Trong `values.yml`, image viết dạng `ecr/<tên>:<tag>`. Module tạo repo `<prefix>-web-<tên>-ecr` (tag IMMUTABLE, scan on
push, KMS, lifecycle) và thay ref đó bằng URL thật trong task definition. Tag không đổi được nữa: build mới thì đặt tag
mới, rồi đổi tag trong `values.yml` để ECS rolling deploy.

## Chạy

Network phải được apply trước: root này đọc `vpc_id`, subnet và security group từ state của nó
(`network.state_key` trong `values.yml`). Image phải có trên ECR trước khi service chạy, nên lần đầu cần tạo repo trước:

```bash
cd ~/Dylan/terraform/examples/infra/ecs
../backend.sh                # chỉ cần khi section backend hoặc provider trong values.yml đổi
terraform init

# Lần đầu: chỉ tạo KMS + ECR repo
terraform plan -out=tfplan -target=module.ecs_app.module.ecr
terraform apply tfplan

# Build, scan, push (chỉ image sạch HIGH/CRITICAL có bản fix mới được push)
aws ecr get-login-password --region ap-southeast-1 | docker login --username AWS --password-stdin <account>.dkr.ecr.ap-southeast-1.amazonaws.com
docker/build.sh 1.0.0 --push

# Toàn bộ service
terraform plan -out=tfplan
terraform apply tfplan       # chỉ apply sau khi plan đã được review
```

Các lần sau: `docker/build.sh 1.0.1 --push`, đổi tag trong `values.yml`, rồi `plan` và `apply`. Task definition có
revision mới, service rolling deploy, circuit breaker tự rollback nếu task không healthy.

Thay `alb.certificate_arn` (hiện là placeholder) bằng certificate ACM thật trước khi apply trên AWS thật.

## Kiểm tra (2026-12-09, Terraform 1.17.3, provider AWS 6.75.0, AWS emulator, không apply)

| Bước | Kết quả |
|---|---|
| `yq`, `terraform fmt -check`, `../backend.sh --check` | OK |
| `terraform init`, `terraform validate` | OK |
| `terraform plan` | `38 to add, 0 to change, 0 to destroy`. ALB ở 3 subnet public, service ở 3 subnet private của VPC trong state network; 3 ECR repo `prod-corenet-web-{nginx,nodejs,fluent-bit}-ecr` IMMUTABLE + scan on push + KMS |
| Guard (plan exit 1, đúng thông báo) | khóa sai tên, `ingress_container` không tồn tại, SG không có trong network, sidecar chạy root, image không pin, `depends_on` trỏ container lạ, `ecr/<tên>` thiếu tag, tag `latest` |

Chưa kiểm tra được: build và trivy scan các image trong `docker/` (Docker Desktop không kéo được image qua proxy `http.docker.internal:3128`), push ECR, task chạy thật (emulator không chạy container), FireLens với Fluent Bit chính thức trên Fargate, ALB
health check thật, và AWS thật (không có account).
