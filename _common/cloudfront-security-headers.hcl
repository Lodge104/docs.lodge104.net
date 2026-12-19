# -----------------------------------------------------------------------------
# cloudfront-security-headers – CloudFront response headers policy that adds
# browser security headers (HSTS, X-Frame-Options, X-XSS-Protection,
# X-Content-Type-Options) to every response from the WordPress distribution's
# dynamic behaviors (default, wp-admin/login/json/cart/etc. and error pages).
# It deliberately does NOT set Cache-Control.
#
# The static-asset behaviors (themes/plugins/wp-includes/uploads) use the
# separate cloudfront-cache-policy stack, which forces a long-lived
# Cache-Control AND carries the same security headers -- a behavior can only
# reference ONE response headers policy, so keep the two `security_headers`
# objects in sync (see _common/cloudfront-cache-policy.hcl).
#
# Values match what the site already sent from plugins/origin, so this
# standardises them at the edge (override = true) rather than tightening them.
# X-Frame-Options stays SAMEORIGIN: the Divi Visual Builder loads the page in
# a same-origin iframe, which DENY would break.
#
# Not handled here (not response headers an edge policy can set): the PHP
# session cookie flags (session.use_cookies / use_only_cookies,
# session.cookie_httponly, session.cookie_secure) are php.ini settings, and
# WordPress itself does not use PHP sessions.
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

  # Disable browser features the site does not use. `payment` is deliberately
  # NOT restricted so WooCommerce payment gateways keep working.
  permissions_policy = "camera=(), microphone=(), geolocation=(), usb=()"

  # Don't disclose the web server or origin render timings.
  remove_headers = ["Server", "Server-Timing"]
}
