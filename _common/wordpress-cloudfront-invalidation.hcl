# -----------------------------------------------------------------------------
# wordpress-cloudfront-invalidation – IAM policy letting the C3 CloudFront
# Cache Controller WordPress plugin invalidate this env's CloudFront
# distribution (attached to the EKS node role by the eks stack).
#
# Why the NODE role and not the WordPress Pod Identity role: the plugin
# (v7.x) only reads static keys or EC2 instance metadata (IMDS); it ignores
# the AWS_CONTAINER_CREDENTIALS_FULL_URI that EKS Pod Identity injects. Pods
# reach IMDS (hop limit 2, see _common/eks.hcl), so they get the node role.
# Trade-off: every pod on these nodes inherits this permission.
#
# Full Terragrunt fragment included by <env>/<region>/wordpress-cloudfront-invalidation/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/wordpress-cloudfront-invalidation"
}

dependency "cloudfront" {
  config_path = "../cloudfront"

  mock_outputs = {
    cloudfront_distribution_arn = "arn:aws:cloudfront::123456789012:distribution/MOCK"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  distribution_arn = dependency.cloudfront.outputs.cloudfront_distribution_arn
  policy_name      = "${local.ctx.name}-wordpress-cloudfront-invalidation"
}
