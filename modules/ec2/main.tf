data "aws_partition" "current" {}

module "this" {
  source  = "terraform-aws-modules/ec2-instance/aws"
  version = "6.4.1"

  name               = var.name
  instance_type      = var.instance_type
  ami                = var.ami_id
  ignore_ami_changes = var.ami_id == null

  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = var.security_group_ids
  create_security_group       = false
  associate_public_ip_address = var.associate_public_ip_address

  # IMDSv2 only, no instance tags in metadata.
  metadata_options = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  ebs_optimized = true
  monitoring    = true
  root_block_device = {
    encrypted             = true
    kms_key_id            = var.kms_key_arn
    type                  = "gp3"
    size                  = var.root_volume_size
    delete_on_termination = true
  }

  create_iam_instance_profile   = true
  iam_role_name                 = "${var.name}-role"
  iam_role_use_name_prefix      = false
  iam_role_policies             = local.iam_role_policies
  iam_role_permissions_boundary = var.permissions_boundary

  user_data_base64            = var.user_data == null ? null : base64encode(var.user_data)
  user_data_replace_on_change = false
  disable_api_termination     = var.disable_api_termination

  tags = var.tags
}
