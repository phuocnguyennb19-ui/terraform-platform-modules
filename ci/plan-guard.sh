#!/usr/bin/env bash
# Fail when a saved plan deletes or replaces something that every application depends on, or that holds data.
# Usage: bash ci/plan-guard.sh <root> [planfile, default tfplan]
# Exit: 0 nothing critical, 1 critical delete/replace found, 2 usage error. Needs: terraform, jq.
set -euo pipefail

root="${1:?usage: plan-guard.sh <root> [planfile]}"
plan="${2:-tfplan}"
[[ -f "$root/$plan" ]] || {
  echo "missing plan $root/$plan" >&2
  exit 2
}

critical='["aws_vpc","aws_subnet","aws_internet_gateway","aws_nat_gateway","aws_eip","aws_route_table","aws_db_subnet_group",
  "aws_lb","aws_lb_listener","aws_ecs_cluster","aws_eks_cluster","aws_kms_key","aws_kms_alias","aws_db_instance",
  "aws_ecr_repository","aws_s3_bucket","aws_wafv2_web_acl","aws_iam_openid_connect_provider"]'

json="$(terraform -chdir="$root" show -json "$plan")"
hits="$(jq -r --argjson critical "$critical" '
  .resource_changes[]?
  | select(.type as $t | $critical | index($t))
  | select(.change.actions | index("delete"))
  | "\(.change.actions | join("/"))\t\(.address)"' <<<"$json")"

if [[ -n "$hits" ]]; then
  echo "plan-guard: the plan deletes or replaces critical resources:" >&2
  while IFS= read -r line; do echo "  $line" >&2; done <<<"$hits"
  echo "If this is intended, review it and run the pipeline with ALLOW_CRITICAL_CHANGES=true." >&2
  exit 1
fi
echo "plan-guard: no critical resource is deleted or replaced"
