# -----------------------------------------------------------------------------
# route53-cdn-alias – <env>.cdn.<domain> (e.g. test.cdn.lodge104.net) A/AAAA
# aliases to the env's uploads CDN, in the existing apex <domain> zone
# (project.hcl parent_zone_id). Only for envs that don't serve the apex domain
# (see env_cdn_domain in _env.hcl); prod's cdn.<domain> lives in
# global/route53-prod-cutover.
#
# Full Terragrunt fragment included by <env>/<region>/route53-cdn-alias/
# terragrunt.hcl.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  record_types = { ipv4 = "A", ipv6 = "AAAA" }
}

terraform {
  source = "tfr:///terraform-aws-modules/route53/aws?version=6.5.0"
}

dependency "cdn" {
  config_path = "../cdn"

  mock_outputs = {
    cloudfront_distribution_domain_name    = "d111111abcdef8.cloudfront.net"
    cloudfront_distribution_hosted_zone_id = "Z2FDTNDATAQYW2"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  # Existing zone -- this stack manages records only.
  create_zone = false
  zone_id     = local.ctx.parent_zone_id
  name        = local.ctx.domain

  records = {
    for suffix, type in local.record_types : "cdn_alias_${suffix}" => {
      full_name = local.ctx.env_cdn_domain
      type      = type
      alias = {
        name    = dependency.cdn.outputs.cloudfront_distribution_domain_name
        zone_id = dependency.cdn.outputs.cloudfront_distribution_hosted_zone_id
      }
    }
  }
}
