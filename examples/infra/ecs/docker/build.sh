#!/usr/bin/env bash
# Build the task's images from docker/<repo>/, scan them with trivy, and with --push send the clean
# ones to their ECR repository. One folder here = one ECR repository = ecr/<repo>:<tag> in ../values.yml.
#
# Usage: ./build.sh <tag> [--push] [nginx|nodejs|fluent-bit ...]   (default: every folder with a Dockerfile)
#   --push    push after a clean scan. Repository URLs come from `terraform output` of ../ (apply the
#             ECR repositories first), and docker must be logged in to the registry:
#             aws ecr get-login-password --region <region> | docker login --username AWS --password-stdin <registry>
#   PLATFORM  default linux/amd64, matching service.cpu_architecture X86_64 in ../values.yml
# Exit: 0 built (and pushed) clean, 1 build/push failed or fixable HIGH/CRITICAL found, 2 usage error.
# Needs: docker (buildx), trivy; with --push also terraform and jq.
set -euo pipefail

usage="usage: $0 <tag> [--push] [image ...]"
tag="${1:?$usage}"
shift
[[ "$tag" != latest && "$tag" =~ ^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$ ]] || {
  echo "invalid tag '$tag': pin a version (ECR tags are IMMUTABLE)" >&2
  exit 2
}
push=false
images=()
for arg in "$@"; do
  case "$arg" in
  --push) push=true ;;
  -*)
    echo "$usage" >&2
    exit 2
    ;;
  *) images+=("$arg") ;;
  esac
done
dir="$(cd "$(dirname "$0")" && pwd)"
if [[ ${#images[@]} -eq 0 ]]; then
  for f in "$dir"/*/Dockerfile; do images+=("$(basename "$(dirname "$f")")"); done
fi
platform="${PLATFORM:-linux/amd64}"

urls='{}'
if $push; then
  urls="$(terraform -chdir="$dir/.." output -json ecs_app | jq -c '.ecr_repository_urls')"
fi

status=0
for name in "${images[@]}"; do
  [[ -f "$dir/$name/Dockerfile" ]] || {
    echo "unknown image: $name (no $dir/$name/Dockerfile)" >&2
    exit 2
  }
  repo="$(jq -r --arg n "$name" '.[$n] // empty' <<<"$urls")"
  if $push && [[ -z "$repo" ]]; then
    echo "!! no ECR repository for $name: reference ecr/$name:<tag> in values.yml and apply" >&2
    status=1
    continue
  fi
  ref="${repo:-local/$name}:$tag"

  echo "== build $ref ($platform)"
  docker buildx build --platform "$platform" --load --pull -t "$ref" "$dir/$name"

  echo "== scan $ref"
  trivy image --quiet --scanners vuln --severity HIGH,CRITICAL "$ref"
  # Gate only on what a rebuild or upgrade can fix; the full report is printed above.
  if ! trivy image --quiet --scanners vuln --severity HIGH,CRITICAL --ignore-unfixed --exit-code 1 "$ref" >/dev/null; then
    echo "!! $ref has fixable HIGH/CRITICAL vulnerabilities: not pushed" >&2
    status=1
    continue
  fi

  if $push; then
    echo "== push $ref"
    docker push "$ref"
  fi
done
exit "$status"
