# examples/infra/network

Template cho một network AWS chuẩn production. Logic nằm ở `modules/network`; thư mục này chỉ chứa giá trị.
Một thư mục tương ứng với một network. Cần thêm network khác (environment, account hay region khác) thì copy thư mục rồi
sửa `values.yml`: tối thiểu `environment`, `aws_account_id`, `backend.key`, `vpc.cidr` và danh sách subnet.

```
examples/infra/network/
├── values.yml        # TOÀN BỘ giá trị: identity, backend, provider, VPC, NACL, SG, endpoint
├── main.tf           # provider + một lời gọi module; environment lấy từ values.yml
├── backend.tf        # SINH RA bởi ../backend.sh (dùng chung các root) từ values.yml; commit, không sửa tay
├── plan-guard.sh     # chặn plan có delete/replace resource quan trọng (chạy trước apply)
└── .terraform.lock.hcl
```

## Cấu hình trong `values.yml`

| | Giá trị |
|---|---|
| Region / VPC | `ap-southeast-1`, `10.10.0.0/16`, 3 AZ (1a, 1b, 1c) |
| Subnet | public 3 × /24 (10.10.0–2), private 3 × /19 (10.10.32–127), database 3 × /24 (10.10.8–10), intra 3 × /24 (10.10.16–18) |
| Đi ra internet | IGW cho public; mỗi AZ một NAT, mỗi private route table trỏ tới NAT cùng AZ |
| Database, intra | Route table riêng, không route qua IGW/NAT; database chỉ nhận 5432 từ private |
| Endpoint | Gateway: S3, DynamoDB (route table private, database, intra). Interface: ecr.api, ecr.dkr, kms, logs, ssm, ssmmessages, ec2messages, sts, secretsmanager |
| Security group | `alb` (443/80 từ internet → 8080 app), `app` (8080 từ alb → 443 ra ngoài, 5432 database), `database` (5432 từ app, không egress), `vpce` (443 chỉ từ app) |
| NACL | Mỗi tầng một NACL riêng; default NACL, SG, route table bị khoá |
| Log, mã hoá | Flow log ALL vào `/aws/vpc-flow-log/<prefix>-vpc`, 365 ngày, KMS CMK (rotation, deletion window 30 ngày), `skip_destroy` |
| State | S3 (`corenet-tfstate-000000000000`, key `network/production/terraform.tfstate`), lock bằng S3 (`use_lockfile`) |

## Chạy

Cần Terraform >= 1.11 (S3 native locking) và một bucket state đã có sẵn (versioning, mã hoá, chặn public access).

```bash
cd ~/Dylan/terraform/examples/infra/network
../backend.sh                # chỉ cần khi section backend hoặc provider trong values.yml đổi
terraform init
terraform plan -out=tfplan
./plan-guard.sh              # exit 1 nếu plan xoá/thay VPC, subnet, NAT, EIP, route table, KMS, log group, ...
terraform apply tfplan       # chỉ apply sau khi plan đã được review
```

Khối backend không đọc được file (Terraform không cho dùng biểu thức ở đó). Vì vậy `../backend.sh` render section `backend`
và `provider` thành `backend.tf`, và Terraform tự decode YAML qua `terraform console`. `backend.tf` ghi lại các giá trị
gốc; precondition trong `main.tf` báo lỗi khi `backend.tf` lệch với `values.yml`.

## Kết nối: AWS emulator hoặc AWS thật

Section `provider` quyết định nơi Terraform kết nối, cho cả provider lẫn backend. Hiện template trỏ vào emulator local
(`AWS/Emulator`, `https://127.0.0.1:9297`, account `000000000000`). Để dùng AWS thật:

1. Đặt `provider.endpoint: null` và các khóa còn lại của `provider` là `null` (hoặc chỉ giữ `profile`).
2. Điền `aws_account_id` và `backend.bucket` thật.
3. Chạy `../backend.sh`, rồi `terraform init -migrate-state` (hoặc `-reconfigure` nếu bắt đầu state mới).

Bucket state trên emulator được tạo một lần:

```bash
H=~/.aws/emulator/9297
awse() { AWS_CONFIG_FILE=$H/config AWS_SHARED_CREDENTIALS_FILE=$H/emulator_credentials AWS_CA_BUNDLE=$H/ca.pem \
  aws --profile default --region ap-southeast-1 --endpoint-url https://127.0.0.1:9297 "$@"; }
awse s3api create-bucket --bucket corenet-tfstate-000000000000 --create-bucket-configuration LocationConstraint=ap-southeast-1
awse s3api put-bucket-versioning --bucket corenet-tfstate-000000000000 --versioning-configuration Status=Enabled
```

## Kiểm tra (2026-12-09, Terraform 1.17.3, provider AWS 6.75.0, AWS emulator, không apply)

| Bước | Kết quả |
|---|---|
| `../backend.sh` → `terraform init` | `Successfully configured the backend "s3"!` |
| `terraform validate` | `Success! The configuration is valid.` |
| `terraform plan` | `104 to add, 3 to change, 92 to destroy`, đều do đổi CIDR 10.30 → 10.10 (`replace_paths: cidr_block` của `aws_vpc`) trên state cũ, cộng một lần đổi tên log group sang tên cố định. KMS key, alias và 3 EIP của NAT là `no-op` |
| `./plan-guard.sh` | exit 1 (đúng như mong đợi: plan thay VPC) |
| `../backend.sh --check`, `shellcheck`, `terraform fmt -check` | OK |

Guard của values đã kiểm tra bằng `plan` (đều exit 1 với đúng thông báo): khóa sai tên hoặc thiếu khóa, khóa lạ trong NACL
rule, SG mở `0.0.0.0/0` mà không có `allow_public_ingress`, trùng số rule NACL, số subnet giữa các tầng lệch nhau, SG tham
chiếu group không tồn tại, rule có 2 nguồn, `aws_account_id` sai định dạng, `backend.encrypt: false`,
`backend.use_lockfile: false`, còn khóa `backend.dynamodb_table`, `backend.key` không kết thúc bằng `.tfstate`,
`backend.tf` lệch với `values.yml`.

Chưa kiểm tra được: traffic thật qua NACL và NAT (emulator không có data plane cho VPC); AWS thật (không có account).
