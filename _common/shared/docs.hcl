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

  # Private mirrors of public images (Auto Mode nodes have no internet egress).
  image_tag        = "3.10.2"
  image_repository = "requarks/wiki"

  adot_image_repository = "aws-observability/adot-autoinstrumentation-node"
  adot_image_tag        = "v0.12.0"

  cloudwatch_agent_image_repository = "cloudwatch-agent/cloudwatch-agent"
  cloudwatch_agent_image_tag        = "1.300072.0b1766"

  # The CloudWatch Agent operator image is only used by the standalone
  # collector chart; it is mirrored alongside the agent itself.
  cloudwatch_agent_operator_repository = "cloudwatch-agent/cloudwatch-agent-operator"
  cloudwatch_agent_operator_tag        = "3.7.0"
}
