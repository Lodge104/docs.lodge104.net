# -----------------------------------------------------------------------------
# route53 – public records for the env's wiki.
#
# Prod serves docs.<domain> directly, so its records live in the
# docs.<domain> hosted zone (global/route53-docs). Other envs use their own
# delegated <env>.docs.<domain> zone (global/route53-<env>).
#
# Records: the wiki A/AAAA alias to CloudFront and the origin. alias to the
# docs ALB that CloudFront connects to.
#
# Full Terragrunt fragment included by <env>/<region>/route53/terragrunt.hcl.
# Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx    = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
  shared = read_terragrunt_config("${get_repo_root()}/_common/shared/route53.hcl").locals

  # Prod's records live in the shared docs.<domain> zone; other envs have
  # their own delegated <env>.docs.<domain> zone.
  zone_stack = local.ctx.serves_root_domain ? "route53-docs" : "route53-${local.ctx.env}"
}

# Prod's records are written into global/route53-docs' state, so this stack
# must not also try to manage the zone itself. Non-prod stacks create their
# own delegated zone via global/route53-<env> and only manage records here.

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
  # During `run -a destroy`, cloudfront may already be torn down by the time
  # its outputs are read here, leaving them empty; fall back to mocks.
  mock_outputs_merge_strategy_with_state = "shallow"
}

dependency "docs" {
  config_path = "../docs"

  mock_outputs = {
    ingress_hostname = "mock-alb-123456789.${local.ctx.region}.elb.amazonaws.com"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Ordering only: the hosted zone must exist before records go in.
dependency "zone" {
  config_path  = "${get_repo_root()}/global/${local.zone_stack}"
  skip_outputs = true
}

inputs = merge(
  local.shared,
  {
    name = local.ctx.env_domain
    records = {
      cloudfront_ipv4 = {
        full_name = local.ctx.env_domain
        type      = "A"
        alias = {
          name    = dependency.cloudfront.outputs.cloudfront_distribution_domain_name
          zone_id = dependency.cloudfront.outputs.cloudfront_distribution_hosted_zone_id
        }
      }
      cloudfront_ipv6 = {
        full_name = local.ctx.env_domain
        type      = "AAAA"
        alias = {
          name    = dependency.cloudfront.outputs.cloudfront_distribution_domain_name
          zone_id = dependency.cloudfront.outputs.cloudfront_distribution_hosted_zone_id
        }
      }
      # CloudFront origin domain – lets CloudFront connect to the ALB over
      # HTTPS using a hostname covered by the env's ACM cert instead of the
      # ALB's own auto-generated domain (which the cert doesn't cover,
      # causing TLS handshake failures / 502s from CloudFront).
      origin_alb = {
        name = "origin"
        type = "A"
        alias = {
          name    = dependency.docs.outputs.ingress_hostname
          zone_id = local.ctx.alb_hosted_zone_id
        }
      }
    }
  }
)
