#!/usr/bin/env bash
# JMESPath literals use backticks inside single quotes on purpose.
# shellcheck disable=SC2016
# Emulator flow test for examples/nginx-ecs (no AWS account needed).
# Checks what the local AWS emulator can prove after `terraform apply` of the harness:
#   network:       VPC, 4 subnets (2 public + 2 private), routes, security groups
#   IAM, ECR, ECS service autoscaling
#   control plane: task definition hardening, ECS service tasks, target health, listeners
#   client edge:   client container -> emulator ALB: HTTP 301, HTTPS with certificate verification,
#                  TLS 1.1 rejected, wrong hostname rejected
# ALB -> nginx is NOT provable here: emulator ECS tasks are simulated (no process behind the task IP),
# so target health and the backend answer are reported as INFO, not as checks.
# Run it at least ~3 minutes after an apply: a new deployment first goes through ECS task start-up.
#
# Usage: ./emulator-flow-test.sh <ca-cert.pem> [hostname]
#   ca-cert.pem  public certificate imported into the emulator ACM (self-signed test cert)
#   hostname     name on that certificate, default app.emulator.test
# Exit code is the number of failed checks.
set -uo pipefail

ca="${1:?usage: $0 <ca-cert.pem> [hostname]}"
host="${2:-app.emulator.test}"
region=ap-southeast-1
endpoint=https://127.0.0.1:9297
emu_home="$HOME/.aws/emulator/9297"
network=emulator_default
emulator_container=aws-emulator
client_image=curlimages/curl:8.23.0

awse() {
  AWS_CONFIG_FILE="$emu_home/config" AWS_SHARED_CREDENTIALS_FILE="$emu_home/emulator_credentials" \
    AWS_CA_BUNDLE="$emu_home/ca.pem" aws --profile default --region "$region" --endpoint-url "$endpoint" \
    --output text "$@"
}

fail=0
check() { # name expected actual
  if [[ "$2" == "$3" ]]; then echo "PASS  $1 ($3)"; else echo "FAIL  $1: expected '$2', got '$3'"; fail=$((fail + 1)); fi
}

echo "== Network: VPC, subnets, security groups"
vpc=$(awse ec2 describe-vpcs --filters Name=tag:Name,Values=dev-nginxdemo-vpc --query 'Vpcs[0].VpcId')
check "VPC CIDR" "10.40.0.0/16" "$(awse ec2 describe-vpcs --vpc-ids "$vpc" --query 'Vpcs[0].CidrBlock')"
check "subnets: 2 public + 2 private, nothing else" "private private public public" \
  "$(awse ec2 describe-subnets --filters "Name=vpc-id,Values=$vpc" --query 'Subnets[].Tags[?Key==`Name`].Value[]' | tr '\t' '\n' | sed -E 's/^dev-nginxdemo-([a-z]+)-.*-subnet$/\1/' | sort | xargs)"
check "public route via internet gateway" "igw" \
  "$(awse ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpc" Name=tag:Name,Values=dev-nginxdemo-public-rtb --query 'RouteTables[0].Routes[?DestinationCidrBlock==`0.0.0.0/0`].GatewayId | [0]' | cut -c1-3)"
check "private route via NAT gateway" "nat" \
  "$(awse ec2 describe-route-tables --filters "Name=vpc-id,Values=$vpc" Name=tag:Name,Values=dev-nginxdemo-private-rtb --query 'RouteTables[0].Routes[?DestinationCidrBlock==`0.0.0.0/0`].NatGatewayId | [0]' | cut -c1-3)"
alb_sg=$(awse ec2 describe-security-groups --filters "Name=vpc-id,Values=$vpc" Name=group-name,Values=dev-nginxdemo-alb-sg --query 'SecurityGroups[0].GroupId')
check "ALB SG ingress" "tcp:443 tcp:80" \
  "$(awse ec2 describe-security-groups --group-ids "$alb_sg" --query 'SecurityGroups[0].IpPermissions[].[IpProtocol,FromPort]' | awk '{print $1":"$2}' | sort | xargs)"
check "service SG ingress only from the ALB SG" "8080 $alb_sg" \
  "$(awse ec2 describe-security-groups --filters "Name=vpc-id,Values=$vpc" Name=group-name,Values=dev-nginxdemo-web-ecs-sg --query 'SecurityGroups[0].IpPermissions[0].[FromPort,UserIdGroupPairs[0].GroupId]' | xargs)"
check "default SG has no rules" "0 0" \
  "$(awse ec2 describe-security-groups --filters "Name=vpc-id,Values=$vpc" Name=group-name,Values=default --query 'SecurityGroups[0].[length(IpPermissions),length(IpPermissionsEgress)]' | xargs)"

echo "== IAM, ECR, autoscaling"
check "IAM roles (execution, task)" "dev-nginxdemo-web-exec-role dev-nginxdemo-web-task-role" \
  "$(awse iam list-roles --query 'Roles[?starts_with(RoleName,`dev-nginxdemo-web-`)].RoleName' | tr '\t' '\n' | sort | xargs)"
check "ECR repo: immutable tags, scan on push" "IMMUTABLE True" \
  "$(awse ecr describe-repositories --repository-names dev-nginxdemo-web-ecr --query 'repositories[0].[imageTagMutability,imageScanningConfiguration.scanOnPush]' | xargs)"
check "ECR lifecycle policy present" "2" \
  "$(awse ecr get-lifecycle-policy --repository-name dev-nginxdemo-web-ecr --query 'lifecyclePolicyText' | python3 -c 'import json,sys; print(len(json.load(sys.stdin)["rules"]))')"
check "service autoscaling min/max" "2 4" \
  "$(awse application-autoscaling describe-scalable-targets --service-namespace ecs --resource-ids service/dev-nginxdemo-ecs/dev-nginxdemo-web-ecs --query 'ScalableTargets[0].[MinCapacity,MaxCapacity]' | xargs)"
check "service autoscaling policies" "ECSServiceAverageCPUUtilization ECSServiceAverageMemoryUtilization" \
  "$(awse application-autoscaling describe-scaling-policies --service-namespace ecs --resource-id service/dev-nginxdemo-ecs/dev-nginxdemo-web-ecs --query 'ScalingPolicies[].TargetTrackingScalingPolicyConfiguration.PredefinedMetricSpecification.PredefinedMetricType' | tr '\t' '\n' | sort | xargs)"

echo "== Control plane"
td=dev-nginxdemo-web-task
check "task definition user" "101:101" "$(awse ecs describe-task-definition --task-definition "$td" --query 'taskDefinition.containerDefinitions[0].user')"
check "read-only root filesystem" "True" "$(awse ecs describe-task-definition --task-definition "$td" --query 'taskDefinition.containerDefinitions[0].readonlyRootFilesystem')"
check "privileged" "False" "$(awse ecs describe-task-definition --task-definition "$td" --query 'taskDefinition.containerDefinitions[0].privileged')"
check "capabilities dropped" "ALL" "$(awse ecs describe-task-definition --task-definition "$td" --query 'taskDefinition.containerDefinitions[0].linuxParameters.capabilities.drop[0]')"
check "/tmp on task volume" "/tmp" "$(awse ecs describe-task-definition --task-definition "$td" --query 'taskDefinition.containerDefinitions[0].mountPoints[0].containerPath')"

counts=$(awse ecs describe-services --cluster dev-nginxdemo-ecs --services dev-nginxdemo-web-ecs --query 'services[0].[runningCount,desiredCount]')
check "ECS running == desired" "$(awk '{print $2}' <<<"$counts")" "$(awk '{print $1}' <<<"$counts")"

tg=$(awse elbv2 describe-target-groups --names dev-nginxdemo-web-tg --query 'TargetGroups[0].TargetGroupArn')
registered=$(awse elbv2 describe-target-health --target-group-arn "$tg" --query 'length(TargetHealthDescriptions[?TargetHealth.State!=`draining`])')
check "ECS registered its tasks in the target group" "$(awk '{print $2}' <<<"$counts")" "$registered"
# Simulated tasks have no process behind their IP, so their health state is not meaningful here.
echo "INFO  target health states: $(awse elbv2 describe-target-health --target-group-arn "$tg" --query 'TargetHealthDescriptions[].TargetHealth.State' | tr '\t' ' ')"

lb=$(awse elbv2 describe-load-balancers --names dev-nginxdemo-alb --query 'LoadBalancers[0].[LoadBalancerArn,DNSName]')
lb_arn=$(awk '{print $1}' <<<"$lb")
lb_port=$(awk '{print $2}' <<<"$lb"); lb_port="${lb_port##*:}"
check "listeners" "HTTP:80 HTTPS:443" "$(awse elbv2 describe-listeners --load-balancer-arn "$lb_arn" --query 'sort_by(Listeners,&Port)[].[Protocol,Port]' | awk '{printf "%s%s:%s", (NR>1?" ":""), $1, $2}')"
check "HTTPS policy" "ELBSecurityPolicy-TLS13-1-2-Res-2021-06" "$(awse elbv2 describe-listeners --load-balancer-arn "$lb_arn" --query 'Listeners[?Port==`443`].SslPolicy | [0]')"

echo "== Client -> ALB (container $client_image on $network)"
emu_ip=$(docker inspect "$emulator_container" --format "{{(index .NetworkSettings.Networks \"$network\").IPAddress}}")
client() {
  docker run --rm --network "$network" -v "$(cd "$(dirname "$ca")" && pwd)/$(basename "$ca"):/ca.pem:ro" "$client_image" \
    --silent --max-time 10 --resolve "${host}:${lb_port}:${emu_ip}" --cacert /ca.pem "$@"
}

check "HTTP redirects to HTTPS" "301 https://${host}/" "$(client -o /dev/null -w '%{http_code} %{redirect_url}' "http://${host}:${lb_port}/")"
check "TLS handshake, certificate verified" "0" "$(client -o /dev/null -w '%{ssl_verify_result}' "https://${host}:${lb_port}/")"
if client -o /dev/null --tls-max 1.1 "https://${host}:${lb_port}/"; then r=accepted; else r=rejected; fi
check "TLS 1.1 rejected" rejected "$r"
if docker run --rm --network "$network" -v "$(cd "$(dirname "$ca")" && pwd)/$(basename "$ca"):/ca.pem:ro" "$client_image" \
  --silent --max-time 10 --resolve "wrong.test:${lb_port}:${emu_ip}" --cacert /ca.pem -o /dev/null "https://wrong.test:${lb_port}/"; then r=accepted; else r=rejected; fi
check "hostname not on certificate rejected" rejected "$r"

echo "INFO  backend answer through ALB: $(client -o /dev/null -w '%{http_code}' "https://${host}:${lb_port}/") (502 expected on the emulator: simulated ECS tasks)"

echo "== $fail check(s) failed"
exit "$fail"
