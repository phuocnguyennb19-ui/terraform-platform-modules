locals {
  is_image       = var.image_uri != null
  in_vpc         = length(var.subnet_ids) > 0
  create_package = !local.is_image && var.local_existing_package == null
}
