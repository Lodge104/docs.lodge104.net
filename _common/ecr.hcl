# -----------------------------------------------------------------------------
# ecr – private mirrors of the container images used by the docs platform.
#
# Auto Mode nodes run in private subnets with no NAT, so they cannot pull
# directly from ghcr.io or public.ecr.aws. These repositories hold mirrors
# pushed by scripts/mirror-platform-images.sh. They are account/region
# repositories shared by every environment (images are immutable and
# env-agnostic), so they live in global/.
#
# Full Terragrunt fragment included by global/ecr/terragrunt.hcl.
# -----------------------------------------------------------------------------

locals {
  docs = read_terragrunt_config("${get_repo_root()}/_common/shared/docs.hcl").locals

  repository_names = [
    local.docs.image_repository,
    local.docs.adot_image_repository,
    local.docs.cloudwatch_agent_image_repository,
    local.docs.cloudwatch_agent_operator_repository,
  ]
}

terraform {
  source = "${get_repo_root()}//_modules/ecr-repository"
}

inputs = {
  repository_names = local.repository_names
}
