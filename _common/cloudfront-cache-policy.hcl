# -----------------------------------------------------------------------------
# cloudfront-cache-policy – response headers policy that forces a long-lived,
# immutable Cache-Control on the WordPress distribution's static-asset
# behaviors (themes/plugins/wp-includes/uploads) served via the ALB origin,
# regardless of what the origin sends.
#
# Full Terragrunt fragment included by <env>/<region>/cloudfront-cache-policy/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
}

terraform {
  source = "${get_repo_root()}/_modules/response-headers-policy"
}

inputs = {
  name = "${local.ctx.name}-static-assets-cache"

  # Same security headers as _common/cloudfront-security-headers.hcl; a
  # behavior can only use one response headers policy, so the static-asset
  # behaviors get them here alongside the forced Cache-Control. Keep in sync.
  security_headers = {
    hsts_max_age            = 31536000
    hsts_include_subdomains = true
    hsts_preload            = true
    frame_option            = "SAMEORIGIN"
    xss_filter              = true
    referrer_policy         = "strict-origin-when-cross-origin"
  }

  permissions_policy = "camera=(), microphone=(), geolocation=(), usb=()"
  remove_headers     = ["Server", "Server-Timing"]
}
