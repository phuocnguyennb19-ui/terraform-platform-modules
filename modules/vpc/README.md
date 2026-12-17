# modules/vpc

VPC 4 tầng subnet: public, private, database, intra.

Parent module: `terraform-aws-modules/vpc/aws 6.9.0`.

## Mặc định an toàn

- Subnet tự chia từ `cidr` (/16): private /20, public/database/intra /24.
- Flow logs (ALL, 60s) vào CloudWatch, mã hoá KMS.
- Default security group và NACL bị quản lý và khóa lại; không tự gán public IP.
- Database và intra subnet không có route ra internet.

## Ví dụ

```hcl
module "vpc" {
  source             = "../modules/vpc"
  name               = "dev-myapp-vpc"
  base_name          = "dev-myapp"
  cidr               = "10.10.0.0/16"
  az_count           = 2
  single_nat_gateway = true
  kms_key_arn        = module.kms.key_arn
  tags               = module.common.tags
}
```

## Inputs

Input bắt buộc không có giá trị mặc định: stack truyền giá trị lấy từ `values.yml` của application (xem README gốc). Input "không" bắt buộc chỉ là tham chiếu tùy chọn (null/rỗng).

| Tên | Kiểu | Bắt buộc | Mô tả |
|---|---|---|---|
| `name` | `string` | **có** | VPC name, e.g. <project>-<env>-vpc. |
| `cidr` | `string` | **có** | IPv4 CIDR of the VPC. The default subnet layout assumes a /16. |
| `az_count` | `number` | **có** | Number of availability zones to spread subnets across (ignored when azs is set). |
| `azs` | `list(string)` | không | Explicit availability zones. Null picks the first az_count zones of the region. |
| `public_subnets` | `list(string)` | không | Public subnet CIDRs. Null derives /24s from cidr. |
| `private_subnets` | `list(string)` | không | Private (application) subnet CIDRs. Null derives /20s from cidr. |
| `database_subnets` | `list(string)` | không | Database subnet CIDRs (no internet route). Null derives /24s from cidr. |
| `intra_subnets` | `list(string)` | không | Intra subnet CIDRs (no internet route; e.g. EKS control plane ENIs). Null derives /24s from cidr. |
| `create_database_subnets` | `bool` | **có** | Create the database subnet tier (one subnet per AZ, DB subnet group, route table without internet route). Required by RDS. |
| `create_intra_subnets` | `bool` | **có** | Create the intra subnet tier (one subnet per AZ, no internet route), used for the EKS control plane ENIs. |
| `enable_nat_gateway` | `bool` | **có** | Create NAT gateways for private subnet egress. |
| `single_nat_gateway` | `bool` | **có** | Use one shared NAT gateway (cheaper, single AZ point of failure). |
| `one_nat_gateway_per_az` | `bool` | **có** | One NAT gateway per AZ (highly available). |
| `enable_flow_log` | `bool` | **có** | Ship VPC flow logs to an encrypted CloudWatch log group. |
| `flow_log_retention_in_days` | `number` | **có** | Retention of the flow log group. |
| `flow_log_max_aggregation_interval` | `number` | **có** | Flow log aggregation interval in seconds (60 or 600). |
| `kms_key_arn` | `string` | không | KMS key for the flow log group. Null uses CloudWatch default encryption. |
| `enable_eks_subnet_tags` | `bool` | **có** | Add kubernetes.io/role/elb and internal-elb tags so EKS load balancers discover the subnets. |
| `tags` | `map(string)` | không | Tags applied to all VPC resources. |

## Outputs

| Tên | Mô tả |
|---|---|
| `vpc_id` | VPC ID. |
| `vpc_cidr_block` | VPC IPv4 CIDR. |
| `azs` | Availability zones in use. |
| `public_subnet_ids` | Public subnet IDs. |
| `private_subnet_ids` | Private subnet IDs. |
| `database_subnet_ids` | Database subnet IDs. |
| `database_subnet_group_name` | DB subnet group name for RDS. |
| `intra_subnet_ids` | Intra subnet IDs. |
| `nat_public_ips` | Elastic IPs of the NAT gateways (egress allowlisting). |
