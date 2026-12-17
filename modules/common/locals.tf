locals {
  # ap-southeast-1 -> apse1, us-east-1 -> use1, eu-central-1 -> euc1
  direction_short = {
    north     = "n"
    south     = "s"
    east      = "e"
    west      = "w"
    central   = "c"
    northeast = "ne"
    northwest = "nw"
    southeast = "se"
    southwest = "sw"
  }
  region_parts = split("-", var.region)
  region_short = join("", [
    local.region_parts[0],
    lookup(local.direction_short, local.region_parts[length(local.region_parts) - 2], substr(local.region_parts[length(local.region_parts) - 2], 0, 1)),
    local.region_parts[length(local.region_parts) - 1],
  ])

  # <project>-<env>; every component appends "-<component>[-<name>]".
  name_prefix = "${var.environment_short}-${var.project}"

  standard_tags = merge(
    {
      Project            = var.project
      Environment        = var.environment
      Owner              = var.owner
      CostCenter         = var.cost_center
      DataClassification = var.data_classification
      ManagedBy          = "terraform"
    },
    var.repository == null ? {} : { Repository = var.repository },
  )

  # Standard keys win so that governance tags cannot be silently replaced.
  tags = merge(var.tags, local.standard_tags)

}
