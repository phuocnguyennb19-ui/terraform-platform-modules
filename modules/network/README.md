# modules/network

Entry module cho một stack network AWS độc lập (VPC dùng chung cho nhiều application). Module chỉ chứa logic. Mọi
giá trị nằm trong `values.yml` của từng environment; root chỉ gọi:

```hcl
module "network" {
  source      = "git::https://git.example.com/platform/terraform-aws-platform.git//modules/network?ref=v1.0.0"
  values      = yamldecode(file("${path.module}/values.yml"))
  environment = "production"
}
```

Ví dụ đầy đủ (template): `examples/infra/network/` gồm `main.tf` + `values.yml`.

## Thành phần

| Thành phần | Module | Ghi chú |
|---|---|---|
| Render values | `../network-values` | Không tạo resource. Kiểm tra schema (thiếu khóa, khóa lạ), merge item với `item_defaults`, mở rộng ký hiệu CIDR của NACL |
| Naming, tags | `../common` | `<env_short>-<project>-...`, tag chuẩn |
| KMS (flow logs) | `../kms` → `terraform-aws-modules/kms/aws` 4.2.2 | Bật rotation, cho phép CloudWatch Logs |
| VPC, subnet, IGW, NAT, route table, NACL, flow logs | `terraform-aws-modules/vpc/aws` 6.9.0 | |
| Security group | `terraform-aws-modules/security-group/aws` 6.0.0 | Rule là resource riêng (xem bên dưới) |
| VPC endpoint | `terraform-aws-modules/vpc/aws//modules/vpc-endpoints` 6.9.0 | Gateway: S3, DynamoDB. Interface: theo values |

## Topology

```mermaid
flowchart TB
  INET((Internet)) --- IGW[Internet gateway]
  subgraph VPC["VPC /16 (mỗi env một dải riêng)"]
    subgraph PUB["public /24 x AZ · NACL public"]
      ALB[ALB]
      NAT[NAT gateway: 1 dùng chung hoặc 1 mỗi AZ]
    end
    subgraph PRI["private /19 x AZ · NACL private"]
      APP[Workload: ECS / EKS / EC2]
      VPCE[Interface endpoints]
    end
    subgraph DB["database /24 x AZ · NACL database · không có route ra internet"]
      RDS[(RDS subnet group)]
    end
    subgraph INTRA["intra /24 x AZ · NACL intra · chỉ route local + gateway endpoints (tùy chọn)"]
      INT[EKS control plane ENI / Lambda nội bộ]
    end
  end
  IGW --- PUB
  APP -- 0.0.0.0/0 --> NAT
  APP -- S3 / DynamoDB --> GW[Gateway endpoints]
  ALB --> APP --> RDS
```

## Guardrail cố định (không nằm trong values)

- Mỗi tier (public, private, database) có NACL riêng. Default NACL, default SG và default route table được adopt và
  xoá sạch rule/route, nên subnet hay ENI nào lỡ rơi vào default đều bị chặn.
- `map_public_ip_on_launch = false`. Subnet database và intra có route table riêng, không có route qua IGW hay NAT.
  Tầng intra là tùy chọn (`vpc.intra_subnets: []` thì không tạo).
- Flow logs `ALL` vào CloudWatch, log group mã hoá bằng CMK riêng, tên cố định `/aws/vpc-flow-log/<prefix>-vpc`.
  Mặc định của upstream đặt tên theo VPC ID, nên thay VPC sẽ thay luôn log group. `vpc.flow_log_skip_destroy: true` giữ
  log group khi destroy.
- Gateway endpoint gắn vào route table private, database và intra.
- `prevent_destroy` không đặt được lên resource trong module upstream, nên `examples/infra/network/plan-guard.sh` chặn
  plan có delete/replace VPC, subnet, IGW, NAT, EIP, route table, KMS, log group, flow log, DB subnet group, endpoint.
- Production đặt `single_nat_gateway: false`: mỗi AZ có một NAT, private subnet đi ra qua NAT cùng AZ.
- Security group: mỗi rule chỉ có đúng một nguồn. Ingress từ `0.0.0.0/0` hoặc `::/0` làm plan thất bại, trừ khi group
  đặt `allow_public_ingress: true`. `aws_vpc_security_group_rules_exclusive` xoá rule được thêm ngoài Terraform ở lần apply sau.
- Service name của endpoint được ghép từ region, không tra cứu (data source của upstream báo lỗi "multiple services
  matched" với `s3`, `dynamodb`, `sts`, ...).

Vì sao rule của SG không truyền vào module upstream: rule tham chiếu group khác trong cùng `for_each`
(`alb` → `app` → `database`), mà input của một module không thể tham chiếu chính module đó (sẽ thành cycle). Vì vậy
module upstream chỉ tạo group (`enable_exclusive_rules = false`), còn rule và tính exclusive nằm ở module này.

## NACL trong values

Rule được đặt tên theo tier và chiều; `cidr` nhận CIDR cụ thể hoặc ký hiệu `internet`, `vpc`, `public`, `private`,
`database`. Ký hiệu của một tier được mở rộng thành một rule cho mỗi subnet, đánh số `rule_number`, `rule_number + 1`, ...
Plan thất bại khi hai rule trùng số hoặc số nằm ngoài 1–32766. NACL là stateless nên phải mở cả ephemeral port
(1024–65535) cho chiều trả về.

## Lưu ý

- Source dạng đường dẫn tuyệt đối không dùng được: Terraform coi đường dẫn đó là một package riêng, nên `../common`
  bị chặn ("Local module path escapes module package"). Hãy dùng đường dẫn tương đối hoặc `git::...//modules/network?ref=`.
- `vpc-endpoints` nhận `region` tường minh để bỏ qua bước tra cứu dịch vụ.
