# modules/security-group

Security group theo kiểu một resource cho mỗi rule (`aws_vpc_security_group_*_rule`).

Parent module: `terraform-aws-modules/security-group/aws 6.0.0`.

## Mặc định an toàn

- Mặc định không có rule ingress lẫn egress.
- Ingress từ `0.0.0.0/0` hoặc `::/0` làm plan thất bại, trừ khi đặt `allow_public_ingress = true`.
- `revoke_rules_on_delete = true`.

## Ví dụ

```hcl
module "sg_app" {
  source = "../modules/security-group"
  name   = "dev-myapp-app-sg"
  vpc_id = module.vpc.vpc_id
  ingress_rules = {
    app = { description = "App from VPC", from_port = 8080, to_port = 8080, cidr_ipv4 = "10.10.0.0/16" }
  }
  egress_rules = {
    https = { description = "HTTPS out", from_port = 443, to_port = 443, cidr_ipv4 = "0.0.0.0/0" }
  }
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Security group name. |
| `description` | `string` | không | Security group description. |
| `vpc_id` | `string` | **có** | VPC in which to create the group. |
| `ingress_rules` | `map(object` | không | Map of ingress rules (terraform-aws-modules/security-group v6 shape). Exactly one source per rule. |
| `egress_rules` | `map(object` | không | Map of egress rules. Empty means no egress at all; set allow_all_egress for the common case. |
| `allow_all_egress` | `bool` | **có** | Add an egress rule allowing all IPv4 traffic. |
| `allow_public_ingress` | `bool` | **có** | Permit ingress rules from 0.0.0.0/0 or ::/0. Off by default; turn on only for internet-facing entry points. |
| `tags` | `map(string)` | không | Tags applied to the group and its rules. |

## Outputs

| Tên | Mô tả |
|---|---|
| `security_group_id` | Security group ID. |
| `security_group_arn` | Security group ARN. |
