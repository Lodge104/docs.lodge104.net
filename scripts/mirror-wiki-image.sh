#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Mirror the upstream Wiki.js image (ghcr.io/requarks/wiki:<tag>) into the
# private ECR repository Terraform created, so Auto Mode nodes -- which have
# no internet egress -- can pull it.
#
# Usage:
#   scripts/mirror-wiki-image.sh <env> [region]
#
# Requires: docker (with buildx), AWS CLI v2 and credentials for the project
# account. Re-run whenever chart_version/image_tag changes.
# -----------------------------------------------------------------------------
set -euo pipefail

env="${1:?usage: mirror-wiki-image.sh <env> [region]}"
region="${2:-us-east-1}"
repo_root="$(git rev-parse --show-toplevel)"

# The tag is shared with the docs stack; read it directly from the shared
# locals rather than evaluating the whole stack.
image_repo="$(sed -nE 's/^  image_repository = "([^"]+)"/\1/p' "$repo_root/_common/shared/docs.hcl")"
image_tag="$(sed -nE 's/^  image_tag        = "([^"]+)"/\1/p' "$repo_root/_common/shared/docs.hcl")"
source_image="ghcr.io/${image_repo}:${image_tag}"

account_id="$(aws sts get-caller-identity --query Account --output text)"
target="${account_id}.dkr.ecr.${region}.amazonaws.com/${image_repo}:${image_tag}"

echo "Mirroring ${source_image} -> ${target}"
aws ecr get-login-password --region "$region" | \
  docker login --username AWS --password-stdin "${account_id}.dkr.ecr.${region}.amazonaws.com" >/dev/null

# buildx imagetools copies the multi-arch manifest (amd64 + arm64) without
# needing to pull/run the image locally.
docker buildx imagetools create --tag "$target" "$source_image"

echo "Done."
