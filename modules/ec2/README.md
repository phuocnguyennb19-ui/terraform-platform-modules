# modules/ec2

EC2 instance trong private subnet, quản lý qua SSM.

Parent module: `terraform-aws-modules/ec2-instance/aws 6.4.1`.

## Mặc định an toàn

- IMDSv2 bắt buộc, hop limit 1.
- Root volume gp3 mã hoá (KMS nếu được cung cấp).
- Không public IP, không key pair; role luôn có `AmazonSSMManagedInstanceCore`.
- AMI mặc định: Amazon Linux 2023 mới nhất qua SSM, bỏ qua thay đổi AMI sau lần tạo đầu tiên.

## Ví dụ

```hcl
module "bastion" {
  source             = "../modules/ec2"
  name               = "dev-myapp-bastion-ec2"
  subnet_id          = module.vpc.private_subnet_ids[0]
  security_group_ids = [module.sg_app.security_group_id]
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Instance name (Name tag). |
| `instance_type` | `string` | **có** | EC2 instance type. |
| `ami_id` | `string` | không | AMI ID. Null resolves the latest Amazon Linux 2023 AMI via SSM (pinned at first apply). |
| `subnet_id` | `string` | **có** | Subnet for the instance; use a private subnet. |
| `security_group_ids` | `list(string)` | **có** | Security groups attached to the instance. |
| `associate_public_ip_address` | `bool` | **có** | Assign a public IP. Off by default; access the instance through SSM Session Manager. |
| `root_volume_size` | `number` | **có** | Root volume size in GiB. |
| `kms_key_arn` | `string` | không | KMS key for EBS encryption. Null uses the AWS managed aws/ebs key; volumes are always encrypted. |
| `iam_role_policies` | `map(string)` | không | Extra managed policy ARNs for the instance role (map of name => ARN). AmazonSSMManagedInstanceCore is always attached. |
| `user_data` | `string` | không | Cloud-init user data (plain text). Never put secrets here; read them from SSM or Secrets Manager at boot. |
| `disable_api_termination` | `bool` | **có** | Protect the instance from API termination. |
| `tags` | `map(string)` | không | Tags applied to the instance, its volumes and role. |

## Outputs

| Tên | Mô tả |
|---|---|
| `instance_id` | EC2 instance ID. |
| `private_ip` | Private IPv4 address. |
| `iam_role_arn` | ARN of the instance role. |
