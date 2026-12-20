# -----------------------------------------------------------------------------
# Wiki.js Helm release identifiers shared with OTHER stacks.
#
# Lives outside _common/docs.hcl because that file is a full Terragrunt fragment
# (env-dependent locals + dependency blocks), which read_terragrunt_config()
# cannot evaluate from another stack. Read with:
#   read_terragrunt_config("${get_repo_root()}/_common/shared/docs.hcl").locals
# -----------------------------------------------------------------------------
locals {
  # Source: https://github.com/requarks/wiki/tree/scarlett/dev/chart
  chart         = "wiki"
  repository    = "oci://ghcr.io/requarks/charts"
  chart_version = "3.10.2"
  release_name  = "wiki"
  namespace     = "wiki"

  # Private mirror of ghcr.io/requarks/wiki (Auto Mode nodes have no
  # internet egress). `image_tag` is the upstream version; the mirror script
  # pushes it to the ECR repository below.
  image_tag        = "3.10.2"
  image_repository = "requarks/wiki"
}
