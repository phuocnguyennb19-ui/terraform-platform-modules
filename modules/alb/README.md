# modules/alb

Application Load Balancer cùng security group riêng.

Parent module: `terraform-aws-modules/alb/aws 10.5.1`.

## Mặc định an toàn

- Mặc định internal; ALB public bắt buộc có `certificate_arn`.
- Listener mặc định: HTTP 301 sang HTTPS, HTTPS dùng `ELBSecurityPolicy-TLS13-1-2-Res-2021-06`, default action trả 404.
- `drop_invalid_header_fields`, desync mitigation `defensive`, deletion protection.
- SG chỉ cho phép listener port từ `ingress_cidr_blocks`; egress chỉ vào CIDR của VPC.

## Ví dụ

```hcl
module "alb" {
  source              = "../modules/alb"
  name                = "prod-myapp-alb"
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.public_subnet_ids
  internal            = false
  ingress_cidr_blocks = ["0.0.0.0/0"]
  certificate_arn     = "arn:aws:acm:...:certificate/..."
  enable_access_logs  = false
  associate_web_acl   = false
  target_groups = {
    api = { protocol = "HTTP", port = 8080, target_type = "ip", create_attachment = false }
  }
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | Load balancer name (max 32 chars). |
| `vpc_id` | `string` | **có** | VPC of the load balancer and its security group. |
| `subnet_ids` | `list(string)` | **có** | Subnets for the load balancer (public subnets when internal = false). |
| `internal` | `bool` | **có** | Internal (private) load balancer. Secure default; set false for an internet-facing ALB. |
| `ingress_cidr_blocks` | `list(string)` | **có** | IPv4 CIDRs allowed to reach the listeners. |
| `certificate_arn` | `string` | không | ACM certificate for the HTTPS listener. Null creates an HTTP-only listener (non-production only). |
| `ssl_policy` | `string` | **có** | TLS policy of the HTTPS listener. |
| `create_default_listeners` | `bool` | **có** | Create the secure default listeners: HTTP->HTTPS redirect plus HTTPS (404 default action), or HTTP only when certificate_arn is null. |
| `listeners` | `any` | không | Additional listeners (terraform-aws-modules/alb shape), merged over the defaults; reuse a default key (http, https) to replace it. |
| `listener_rules` | `any` | không | Rules (terraform-aws-modules/alb shape) attached to the default forwarding listener: HTTPS when certificate_arn is set, otherwise HTTP. |
| `target_groups` | `any` | không | Target group map (terraform-aws-modules/alb shape). |
| `deletion_protection` | `bool` | **có** | Enable deletion protection. |
| `enable_access_logs` | `bool` | **có** | Write access logs to access_logs_bucket. |
| `access_logs_bucket` | `string` | không | S3 bucket for access logs (needs the ELB log delivery policy, SSE-S3). |
| `associate_web_acl` | `bool` | **có** | Attach web_acl_arn. |
| `web_acl_arn` | `string` | không | WAFv2 web ACL to associate. |
| `idle_timeout` | `number` | **có** | Idle timeout in seconds. |
| `tags` | `map(string)` | không | Tags applied to the load balancer resources. |

## Outputs

| Tên | Mô tả |
|---|---|
| `arn` | Load balancer ARN. |
| `dns_name` | Load balancer DNS name. |
| `zone_id` | Hosted zone ID of the load balancer (Route 53 alias records). |
| `security_group_id` | Security group attached to the load balancer. |
| `listeners` | Created listeners. |
| `target_groups` | Created target groups. |
