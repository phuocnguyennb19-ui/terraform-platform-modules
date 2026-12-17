# Shared infrastructure of one environment: the VPC, ALB and ECS cluster that every application uses.
# Values: every YAML file of <environment>/, merged. One state per environment:
#
#   terraform init -reconfigure -backend-config="bucket=<bucket>" -backend-config="region=<region>" \
#     -backend-config="key=infra/<environment>/terraform.tfstate"
#   terraform plan -var="environment=<environment>" -out=tfplan

module "infra" {
  source = "../"

  values      = local.values
  environment = var.environment
}
