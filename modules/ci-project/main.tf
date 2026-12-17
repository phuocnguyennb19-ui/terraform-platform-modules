# Access of one application's pipeline to one environment. Everything here has the path /ci/, which the
# deploy role cannot write to: an application cannot lift its own limits.

resource "aws_iam_policy" "boundary" {
  name        = "${local.prefix}-boundary-policy"
  path        = "/ci/"
  description = "Most that a role created by the pipeline of ${var.project} can do"
  policy      = jsonencode({ Version = "2012-10-17", Statement = local.boundary_statements })

  tags = var.tags
}

resource "aws_iam_role" "this" {
  for_each = local.role_statements

  name               = "${local.prefix}-ci-${each.key}-role"
  path               = "/ci/"
  description        = "GitLab CI ${each.key}: ${var.gitlab_project_path}"
  assume_role_policy = jsonencode({ Version = "2012-10-17", Statement = [local.trust_statement] })

  tags = var.tags
}

resource "aws_iam_role_policy" "this" {
  for_each = local.role_statements

  name   = "${local.prefix}-ci-${each.key}-policy"
  role   = aws_iam_role.this[each.key].name
  policy = jsonencode({ Version = "2012-10-17", Statement = each.value })
}
