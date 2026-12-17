# Data sources of the mocked AWS provider, shared by every file in tests/.

mock_data "aws_caller_identity" {
  defaults = { account_id = "111111111111" }
}
mock_data "aws_region" {
  defaults = { region = "ap-southeast-1" }
}
mock_data "aws_partition" {
  defaults = { partition = "aws", dns_suffix = "amazonaws.com" }
}
mock_data "aws_availability_zones" {
  defaults = { names = ["ap-southeast-1a", "ap-southeast-1b", "ap-southeast-1c"] }
}
mock_data "aws_iam_policy_document" {
  defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
}
mock_data "aws_vpc" {
  defaults = { id = "vpc-0a", cidr_block = "10.10.0.0/16" }
}
mock_data "aws_subnets" {
  defaults = { ids = ["subnet-0b", "subnet-0a"] }
}
mock_data "aws_ecs_cluster" {
  defaults = { arn = "arn:aws:ecs:ap-southeast-1:111111111111:cluster/shared" }
}
mock_data "aws_lb" {
  defaults = {
    arn             = "arn:aws:elasticloadbalancing:ap-southeast-1:111111111111:loadbalancer/app/shared/0a"
    security_groups = ["sg-0a"]
  }
}
mock_data "aws_lb_listener" {
  defaults = {
    arn      = "arn:aws:elasticloadbalancing:ap-southeast-1:111111111111:listener/app/shared/0a/0b"
    protocol = "HTTPS"
  }
}
mock_data "aws_kms_alias" {
  defaults = { target_key_arn = "arn:aws:kms:ap-southeast-1:111111111111:key/00000000-0000-0000-0000-000000000000" }
}
