# Ví dụ: nginx trên ECS Fargate sau ALB public

Application mẫu dùng bộ module ở root repo. Toàn bộ giá trị nằm trong `values.yml`. `main.tf` chỉ có backend, provider và một lời gọi tới module ở root repo (`module "nginx"`), không có cấu hình nào khác.

```
client ──HTTP :80──▶ ALB ──301──▶ HTTPS :443 (ELBSecurityPolicy-TLS13-1-2-Res-2021-06)
                          └──▶ target group "ecs-web" (ip, health check /)
                                   └──▶ ECS service dev-nginxdemo-web-ecs (2–4 task, Fargate/Fargate Spot, private subnet)
                                            └──▶ nginxinc/nginx-unprivileged:1.30.6-alpine :8080
                                                 uid 101, root filesystem read-only, /tmp trên volume tạm, drop ALL
```

Ví dụ này chỉ bật đúng các thành phần cần cho ECS: VPC (4 subnet: 2 public cho ALB/NAT, 2 private cho task), security
group, ALB, target group, autoscaling của service, IAM role (execution, task), ECR. KMS, flow log, subnet database/intra
và các component khác đều tắt (`kms.enabled: false`, `vpc.create_database_subnets/create_intra_subnets/enable_flow_log:
false`). Log group CloudWatch của container vẫn giữ vì ECS cần nó cho driver `awslogs`.

| Khóa trong `values.yml` | Ý nghĩa |
|---|---|
| `environments.dev.alb` | ALB public; bắt buộc `certificate_arn` (ACM cho hostname public) |
| `environments.dev.ecs_services.web` | Một block gồm task definition, service và cấu hình publish qua ALB |
| `writable_paths: [/tmp]` | nginx-unprivileged ghi pid và các thư mục tạm vào `/tmp`. Volume tạm cho phép giữ `readonly_root_filesystem: true` |
| `health_check_command` | Health check của container (ECS); health check của ALB dùng `health_check_path: /` |

## Deploy

Đặt `aws_account_id` và `certificate_arn` thật trong `values.yml`, tạo `backend.hcl` cạnh `main.tf` (xem README gốc), sau đó:

```bash
cd examples/nginx-ecs
aws --profile <profile> sts get-caller-identity
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan        # review: chỉ create, không replace/destroy
terraform apply tfplan
terraform output nginx            # alb.dns_name là DNS của ALB
```

Tạo bản ghi DNS (CNAME/alias) từ hostname của certificate tới `dns_name` của ALB.

## Test từ client

```bash
./test/client-test.sh web.example.com                         # sau khi đã có DNS
./test/client-test.sh web.example.com <alb-dns-name>          # trước khi có DNS: nối thẳng vào ALB, vẫn verify cert
```

Script kiểm tra: HTTP trả 301 sang HTTPS, HTTPS (có verify certificate) trả 200 với trang của nginx, 20 request liên tiếp
đều 200, path lạ trả 404 từ nginx, TLS 1.1 bị ALB từ chối. Exit code là số check bị fail.

Rollback: `git revert` thay đổi trong `values.yml` rồi `plan`/`apply`. Gỡ hẳn ví dụ:
`terraform plan -destroy -out=destroy.tfplan`, review, rồi apply (chỉ với môi trường test).

## Test trên AWS emulator (không cần account AWS)

Harness: bản sao `main.tf` với provider trỏ vào emulator (`https://127.0.0.1:9297`, account `000000000000`) và backend
local. Bản sao `values.yml` chỉ khác 3 chỗ: `aws_account_id: "000000000000"`, `certificate_arn` của cert tự ký
`app.emulator.test` đã import vào ACM của emulator, và `health_check_command: null`. Container health check bị bỏ vì
task ECS của emulator chỉ là mô phỏng, không có process nào chạy lệnh check, nên task sẽ fail health check và circuit
breaker dừng deployment. Lệnh check này vẫn chạy đúng trên container thật.

```bash
terraform apply tfplan                                   # trong harness, chờ khoảng 3 phút để ECS ổn định
./test/emulator-flow-test.sh <cert.pem của app.emulator.test>   # chạy trong examples/nginx-ecs
```

Kết quả (2026-12-09): 26 check, `0 check(s) failed`, exit 0.

| Nhóm | Check |
|---|---|
| Mạng | VPC `10.40.0.0/16`; đúng 4 subnet (2 public, 2 private); route public qua IGW, private qua NAT |
| Security group | ALB mở 80/443; SG service chỉ nhận 8080 từ SG của ALB; default SG không có rule |
| IAM, ECR, autoscaling | Role `-exec` và `-task`; repo ECR `IMMUTABLE`, scan on push, có lifecycle policy; scalable target 2–4 với policy CPU và memory 75% |
| Task definition (`describe-task-definition`) | user `101:101`, read-only root FS, `privileged=false`, drop `ALL`, `/tmp` gắn volume tạm |
| ECS | `runningCount == desiredCount` (2); ECS tự đăng ký cả 2 task vào target group `dev-nginxdemo-web-tg` |
| ALB | Listener `HTTP:80` + `HTTPS:443`, policy `ELBSecurityPolicy-TLS13-1-2-Res-2021-06` |
| Client (container `curlimages/curl:8.23.0`) → ALB | HTTP `301` sang `https://app.emulator.test/`; HTTPS verify cert bằng `--cacert` (kết quả `0`); TLS 1.1 bị từ chối; hostname không có trên cert bị từ chối |
| `terraform plan` sau khi test | `No changes` |

Hai thứ emulator không chứng minh được, nên script chỉ ghi INFO: trạng thái health của target (`initial`), và câu trả
lời của backend qua ALB (`502`). Task mô phỏng có IP trong VPC nhưng không có process nào phía sau. Đã thử thêm
container nginx thật làm target (IP ngoài VPC với `AvailabilityZone=all`, và IP trong private subnet). Emulator gọi
thẳng tới container được (`200`), nhưng health checker luôn báo `Target.Timeout` với target do mình tự thêm. Riêng
container nginx đã được kiểm tra bằng docker local với đúng thiết lập của task definition: `healthy`, `uid=101`, root FS
read-only, `/tmp` ghi được, trả `200`.
