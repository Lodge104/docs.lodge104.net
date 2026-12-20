# -----------------------------------------------------------------------------
# ecr – private mirror of the Wiki.js image.
#
# Auto Mode nodes run in private subnets with no NAT, so they cannot pull from
# ghcr.io directly. This repository holds a mirror of
# ghcr.io/requarks/wiki, pushed by scripts/mirror-wiki-image.sh. It is a
# single account/region repository shared by every environment (the image is
# immutable and env-agnostic), so it lives in global/.
#
# Full Terragrunt fragment included by global/ecr/terragrunt.hcl.
# -----------------------------------------------------------------------------

locals {
  docs = read_terragrunt_config("${get_repo_root()}/_common/shared/docs.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/ecr-repository"
}

inputs = {
  name = local.docs.image_repository
}
