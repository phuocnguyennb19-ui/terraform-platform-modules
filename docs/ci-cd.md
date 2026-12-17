# CI/CD (GitLab)

`.gitlab-ci.yml` chạy cho module, `infra/<env>` và hai root mẫu `examples/infra/network`, `examples/infra/ecs`. Job chỉ chạy
khi đường dẫn liên quan thay đổi (`rules:changes`). Khung chung của các job Terraform nằm ở `ci/terraform.yml`.

Pipeline của application nằm ở repo `devops-ci-template` (README, mục Terraform và ECS). Application pin module này bằng tag
`vX.Y.Z` (`TF_MODULE_REF`).

| Stage | Job | Khi nào | Làm gì |
|---|---|---|---|
| lint | `terraform:fmt`, `terraform:validate`, `terraform:test`, `terraform:scan`, `terraform:templates`, `shellcheck`, `hadolint` | MR, nhánh mặc định; `terraform:test` cả ở tag | fmt, validate mọi root, `../backend.sh --check`, `terraform test` với AWS giả lập, `trivy config` (chỉ báo cáo), kiểm tra `examples/template/` với schema, lint script và Dockerfile |
| build | `image:build` (×3) | thay đổi trong `docker/`, tag | BuildKit rootless (không DinD) → `image-<repo>.tar` |
| scan | `image:scan` (×3) | cùng lúc với build | trivy: báo cáo container scanning trên MR; fail nếu còn HIGH/CRITICAL có bản fix |
| release | `image:push` (×3) | tag `vX.Y.Z` | OIDC → `crane push` lên ECR với tag `X.Y.Z` (IMMUTABLE) |
| plan | `plan:infra-dev`, `-staging`, `-production`, `plan:network`, `plan:ecs` | MR, nhánh mặc định | `plan -out`, artifact `tfplan`/`plan.txt` (chỉ developer xem), report terraform trên MR; `ci/plan-guard.sh` làm job fail khi plan xoá hoặc tạo lại VPC, ALB, cluster, KMS, RDS, ECR, S3, ... |
| deploy | `apply:infra-dev` → `-staging` → `-production`, `apply:network`, `apply:ecs` | nhánh mặc định, bấm tay | `apply tfplan` đúng plan đã review; `resource_group` chạy tuần tự. Environment sau chờ environment trước khi thay đổi đụng cả hai |

Phát hành: tag `vX.Y.Z` đẩy image `X.Y.Z` lên ECR → MR đổi `ecr/<repo>:X.Y.Z` trong `examples/infra/ecs/values.yml` →
review plan → merge → bấm `apply:ecs`. ECS rolling deploy, circuit breaker tự rollback nếu task không healthy.
Rollback: MR trả lại tag cũ rồi apply lại; image cũ vẫn còn trên ECR.

Thiết lập trong GitLab (chưa làm, cần quyền trên project):

- IAM OIDC provider cho GitLab (`aud = sts.amazonaws.com`), trust policy giới hạn theo `project_path` và `ref`/`environment`.
- Biến `RUNNER_TAG`: tag của runner chạy các job Terraform (Docker executor).
- `infra`: biến `AWS_ROLE_ARN` và `TF_STATE_BUCKET` cho từng scope `infra-<env>-plan` (read-only, cộng quyền ghi object
  `.tflock`) và `infra-<env>` (deploy, chỉ nhánh mặc định). Hai role này tạo bên ngoài `infra/`, vì `infra/` cần chúng để
  chạy. Protect `infra-staging`, `infra-production` và đặt người duyệt. State key: `infra/<env>/terraform.tfstate`.
- Biến `AWS_ROLE_ARN` theo environment, scope đúng tên, không wildcard: `network-production-plan`,
  `ecs-production-plan` dùng role read-only (cộng quyền ghi object `.tflock`); `network-production`, `ecs-production` (protected, chỉ nhánh mặc định) dùng role deploy;
  `ecr-production` (protected tag `v*`) dùng role push vào `prod-corenet-web-*-ecr`.
- Biến `IMAGE_PREFIX` = output `ecr_repository_urls` bỏ phần `-<repo>-ecr`.
- Runner cho build: BuildKit rootless cần seccomp/AppArmor unconfined (Kubernetes executor:
  `container.apparmor.security.beta.kubernetes.io/build: unconfined`, `container.seccomp.security.alpha.kubernetes.io/build: unconfined`).
- CI chạy với AWS thật: `values.yml` của hai root mẫu phải để `provider.endpoint: null` (hiện đang trỏ emulator). Job terraform dừng ngay nếu endpoint đang trỏ emulator.
- Không apply `examples/infra/network` vào account của `infra/production`: cả hai cùng tạo `prod-corenet-vpc`.

Đã kiểm tra trên máy: xem [test-log.md](test-log.md). Chưa chạy `glab ci lint` (lệnh này gửi file lên GitLab) và chưa chạy
pipeline thật.
