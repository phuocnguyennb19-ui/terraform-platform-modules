locals {
  capacity_provider_strategy = merge(
    {
      FARGATE = {
        weight = var.fargate_weight
        base   = var.fargate_base
      }
    },
    var.fargate_spot_weight > 0 ? {
      FARGATE_SPOT = {
        weight = var.fargate_spot_weight
        base   = 0
      }
    } : {},
  )

}
