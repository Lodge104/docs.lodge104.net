# -----------------------------------------------------------------------------
# route53-extra-domains – A/AAAA aliases to the env's CloudFront distribution
# for the env's `extra_domains` (<env>/env.hcl), which live in the apex
# <domain> public zone rather than the env's docs zone.
#
# Full Terragrunt fragment included by <env>/<region>/route53-extra-domains/
# terragrunt.hcl. Only envs that set extra_domains need the shim.
# -----------------------------------------------------------------------------

locals {
  ctx    = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  shared = read_terragrunt_config("${get_repo_root()}/_common/shared/route53.hcl").locals

  labels = { for d in local.ctx.extra_domains : d => trimsuffix(d, ".${local.ctx.domain}") }
}

terraform {
  source = "tfr:///terraform-aws-modules/route53/aws?version=6.5.0"
}

dependency "cloudfront" {
  config_path = "../cloudfront"

  mock_outputs = {
    cloudfront_distribution_domain_name    = "d111111abcdef8.cloudfront.net"
    cloudfront_distribution_hosted_zone_id = "Z2FDTNDATAQYW2"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = merge(
  local.shared,
  {
    name = local.ctx.domain
    records = merge([
      for d, label in local.labels : {
        "${label}_a" = {
          name = label
          type = "A"
          alias = {
            name    = dependency.cloudfront.outputs.cloudfront_distribution_domain_name
            zone_id = dependency.cloudfront.outputs.cloudfront_distribution_hosted_zone_id
          }
        }
        "${label}_aaaa" = {
          name = label
          type = "AAAA"
          alias = {
            name    = dependency.cloudfront.outputs.cloudfront_distribution_domain_name
            zone_id = dependency.cloudfront.outputs.cloudfront_distribution_hosted_zone_id
          }
        }
      }
    ]...)
  },
)
