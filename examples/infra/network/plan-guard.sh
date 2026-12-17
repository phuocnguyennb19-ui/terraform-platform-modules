#!/usr/bin/env bash
# Fail when a saved plan deletes or replaces a critical network resource.
# lifecycle.prevent_destroy cannot be set on resources inside the upstream registry modules, so this
# check runs between `terraform plan -out` and `terraform apply` (locally and in CI). A flagged plan
# is applied only after a person has reviewed and approved that destruction explicitly.
#
# Usage: ./plan-guard.sh [planfile, default tfplan]
# Exit: 0 no critical delete/replace, 1 critical delete/replace found, 2 usage error.
# Needs: terraform, jq.
set -euo pipefail

plan="${1:-tfplan}"

dir="$(cd "$(dirname "$0")" && pwd)"
[[ -f "$dir/$plan" ]] || {
  echo "missing plan $dir/$plan: run terraform plan -out=$plan first" >&2
  exit 2
}

critical='["aws_vpc","aws_subnet","aws_internet_gateway","aws_nat_gateway","aws_eip","aws_route_table",
  "aws_kms_key","aws_kms_alias","aws_cloudwatch_log_group","aws_flow_log","aws_db_subnet_group","aws_vpc_endpoint"]'

hits="$(terraform -chdir="$dir" show -json "$plan" | jq -r --argjson critical "$critical" '
  .resource_changes[]?
  | select(.type as $t | $critical | index($t))
  | select(.change.actions | index("delete"))
  | "\(.change.actions | join("/"))\t\(.address)"')"

if [[ -n "$hits" ]]; then
  echo "plan-guard: the plan deletes or replaces critical resources:" >&2
  printf '%s\n' "$hits" | sed 's/^/  /' >&2
  echo "Review why (CIDR, AZ or name change?). Apply only with explicit approval for this destruction." >&2
  exit 1
fi
echo "plan-guard: the plan has no delete/replace of critical resources"
