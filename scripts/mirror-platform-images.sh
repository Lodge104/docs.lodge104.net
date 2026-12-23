#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Mirror the public container images used by the docs platform into private
# ECR. Auto Mode nodes run in private subnets with no NAT, so they cannot pull
# from ghcr.io or public.ecr.aws directly.
#
# Usage:
#   scripts/mirror-platform-images.sh
#
# Requires: docker (with buildx), AWS CLI v2 and credentials for the project
# account. Re-run whenever an image tag in _common/shared/docs.hcl changes.
# -----------------------------------------------------------------------------
set -euo pipefail

repo_root="$(git rev-parse --show-toplevel)"
region="${AWS_REGION:-us-east-1}"
account_id="$(aws sts get-caller-identity --query Account --output text)"

# source image => ECR repository (same as the upstream path)
images=(
  "ghcr.io/requarks/wiki:3.10.2"
  "public.ecr.aws/aws-observability/adot-autoinstrumentation-node:v0.12.0"
  "public.ecr.aws/cloudwatch-agent/cloudwatch-agent:1.300072.0b1766"
  "public.ecr.aws/cloudwatch-agent/cloudwatch-agent-operator:3.7.0"
)

aws ecr get-login-password --region "$region" | \
  docker login --username AWS --password-stdin "${account_id}.dkr.ecr.${region}.amazonaws.com" >/dev/null

for source_image in "${images[@]}"; do
  repo="${source_image#*\/}"
  tag="${repo##*:}"
  repo="${repo%:*}"
  target="${account_id}.dkr.ecr.${region}.amazonaws.com/${repo}:${tag}"

  echo "Mirroring ${source_image} -> ${target}"
  docker buildx imagetools create --tag "$target" "$source_image"
done

echo "Done."
