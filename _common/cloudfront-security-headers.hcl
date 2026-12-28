# -----------------------------------------------------------------------------
# cloudfront-security-headers – CloudFront response headers policy that adds
# browser security headers (HSTS, X-Frame-Options, X-XSS-Protection,
# X-Content-Type-Options) to every response from the Wiki.js distribution's
# dynamic behaviors (default and error pages).
# It deliberately does NOT set Cache-Control.
#
# Values are standardised at the edge (override = true). X-Frame-Options
# stays SAMEORIGIN so the wiki can embed its own pages in same-origin iframes.
#
# Not handled here (not response headers an edge policy can set): Wiki.js
# session cookie flags are application settings (Admin -> Security), and the
# wikiSession cookie is only set on dynamic responses.
#
# Full Terragrunt fragment included by <env>/<region>/cloudfront-security-headers/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/response-headers-policy"
}

inputs = {
  name = "${local.ctx.name}-security-headers"

  # No forced Cache-Control on dynamic pages.
  cache_control_value = null

  security_headers = {
    hsts_max_age            = 31536000
    hsts_include_subdomains = true
    hsts_preload            = true
    frame_option            = "SAMEORIGIN"
    xss_filter              = true # "1; mode=block"
    referrer_policy         = "strict-origin-when-cross-origin"
  }

  # Disable browser features the site does not use.
  permissions_policy = "camera=(), microphone=(), geolocation=(), usb=()"

  # Don't disclose the web server or origin render timings.
  remove_headers = ["Server", "Server-Timing"]
}
