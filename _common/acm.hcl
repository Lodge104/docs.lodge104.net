# -----------------------------------------------------------------------------
# acm – TLS certificate for the env's CloudFront distribution
# (<env>.docs.<domain>, *.<env>.docs.<domain>).
#
# Env-level knob (<env>/env.hcl):
#   extra_domains       additional hostnames in the apex <domain> zone (added
#                       as SANs and DNS-validated in that zone).
#   serves_root_domain  also cover docs.<domain>. It must be DNS-validated
#                       in the parent <domain> zone, not the delegated
#                       <env>.docs.<domain> zone.
#
# Full Terragrunt fragment included by <env>/<region>/acm/terragrunt.hcl. Env
# shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  # Mock zone IDs per env (only used before global/route53-<env> is applied).
  mock_zone_ids = { dev = "Z1111111111111", test = "Z2222222222222", prod = "Z3333333333333" }

  docs_root_sans = [
    "docs.${local.ctx.domain}",
  ]
}

terraform {
  source = "tfr:///terraform-aws-modules/acm/aws?version=5.1.1"
}

# Prod's cert validates in the shared docs.<domain> zone; other envs use
# their own delegated zone.
dependency "zone" {
  config_path = "${get_repo_root()}/global/${local.ctx.serves_root_domain ? "route53-docs" : "route53-${local.ctx.env}"}"

  mock_outputs = {
    id = lookup(local.mock_zone_ids, local.ctx.env, "Z0000000000000")
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  domain_name = local.ctx.env_domain
  # Prod serves docs.<domain> directly from the docs zone, so its cert is
  # just that name (a wildcard would be redundant and would also need a
  # validation record in the parent zone, where the name is only delegated).
  # Other envs use <env>.docs.<domain> + wildcard in their own zone.
  subject_alternative_names = concat(
    local.ctx.serves_root_domain ? [] : ["*.${local.ctx.env_domain}"],
    local.ctx.extra_domains,
  )

  # Extra domains live in the apex zone, not the env's docs zone.
  zones = { for d in local.ctx.extra_domains : d => local.ctx.parent_zone_id }

  validation_method   = "DNS"
  wait_for_validation = true

  zone_id = dependency.zone.outputs.id
}
