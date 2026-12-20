# -----------------------------------------------------------------------------
# route53-prod-cutover – docs.<domain> records in the docs.<domain> hosted
# zone (global/route53-docs), pointing at prod's CloudFront distribution.
# The docs.<domain> zone is itself delegated from the parent <domain> zone
# (global/route53-parent); the per-env zones (<env>.docs.<domain>) are
# delegated from it in turn. Delegated per-env zones remain separate.
#
# Full Terragrunt fragment included by global/route53-prod-cutover/
# terragrunt.hcl.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  record_types = { ipv4 = "A", ipv6 = "AAAA" }
}

terraform {
  source = "tfr:///terraform-aws-modules/route53/aws?version=6.5.0"
}

dependency "zone" {
  config_path = "${get_repo_root()}/global/route53-docs"

  mock_outputs = {
    id = "Z0000000000000"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "cloudfront" {
  config_path = "${get_repo_root()}/prod/us-east-1/cloudfront"

  mock_outputs = {
    cloudfront_distribution_domain_name    = "d111111abcdef8.cloudfront.net"
    cloudfront_distribution_hosted_zone_id = "Z2FDTNDATAQYW2"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
}

inputs = {
  # Existing zone -- this stack manages records only.
  create_zone = false
  zone_id     = dependency.zone.outputs.id
  name        = "docs.${local.ctx.domain}"

  records = merge([
    for key, host in { docs = "docs.${local.ctx.domain}" } : {
      for suffix, type in local.record_types : "${key}_${suffix}" => {
        full_name = host
        type      = type
        alias = {
          name    = dependency.cloudfront.outputs.cloudfront_distribution_domain_name
          zone_id = dependency.cloudfront.outputs.cloudfront_distribution_hosted_zone_id
        }
      }
    }
  ]...)
}
