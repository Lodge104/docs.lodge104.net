# -----------------------------------------------------------------------------
# cloudfront – Wiki.js CloudFront distribution in front of the ALB origin
# (origin.<env>.docs.<domain>), with WAF and branded 502/503/403 error pages.
#
# Env-level knobs (<env>/env.hcl):
#   serves_root_domain              also alias docs.<domain>
#   cloudfront_origin_read_timeout  ALB origin read timeout in seconds
#                                   (default: 60)
#   cloudfront_access_logs          standard access logs to the env's
#                                   cloudfront-logs stack (default: false;
#                                   <env>/<region>/cloudfront-logs must exist)
#
# Full Terragrunt fragment included by <env>/<region>/cloudfront/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
#
# Caching strategy tuned for Wiki.js:
#   - Static build assets (/ _assets, /_blocks, /_icons, favicon, robots) are
#     content-hashed or otherwise safe to cache hard; they're served without
#     a session cookie by the app.
#   - Everything else is dynamic (pages, GraphQL/API, login, admin). It is
#     never shared between visitors: the session cookie (wikiSession) is
#     forwarded and all cookies are part of the cache key, so responses are
#     per-visitor. Writes (POST/PUT/...) are forwarded and never cached.
# -----------------------------------------------------------------------------
locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  origin_read_timeout = try(local.ctx.env_vars.cloudfront_origin_read_timeout, 60)
  access_logs         = try(local.ctx.env_vars.cloudfront_access_logs, false)

  # Prod serves docs.<domain> directly; other envs use
  # <env>.docs.<domain>. There is no separate prod.<env-domain> alias.
  aliases = concat([local.ctx.env_domain], local.ctx.extra_domains)

  # Shared https-only custom origin settings (ALB + error-page origins).
  https_origin = {
    http_port              = 80
    https_port             = 443
    origin_protocol_policy = "https-only"
    origin_ssl_protocols   = ["TLSv1.2"]
  }

  price_class = "PriceClass_100" # US, Canada, Europe

  is_ipv6_enabled     = true
  http_version        = "http2and3"
  wait_for_deployment = false

  # Default behavior – pages, GraphQL/API, login and admin. Never shared
  # between visitors: all cookies are forwarded (wikiSession is the
  # session), and write methods are never cached.
  default_cache_behavior = {
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    allowed_methods        = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods         = ["GET", "HEAD"]

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0

    use_forwarded_values = true
    query_string         = true
    # Host is required for the ALB ingress host rule. User-Agent and
    # Authorization are passed through for correct audit logs and API-key
    # clients. No caching happens on this behavior (max_ttl = 0), so there's
    # no cache-key fragmentation cost.
    headers         = ["Host", "User-Agent", "Authorization"]
    cookies_forward = "all"
  }

  # Public, session-less assets the app serves with long-lived caching
  # headers (/_assets has maxAge 7d; /_blocks, /_icons and /_site are
  # content-derived). Query strings are dropped here; paths that need them
  # use query_asset_behavior.
  static_asset_behavior = {
    viewer_protocol_policy = "redirect-to-https"
    compress               = true
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD", "OPTIONS"]

    min_ttl     = 0
    default_ttl = 86400
    max_ttl     = 31536000

    use_forwarded_values = true
    query_string         = false
    headers              = ["Host"]
    cookies_forward      = "none"
  }

  # Static assets whose query string must reach the origin and be part of the
  # cache key:
  #   /_site/*  admin-uploaded images, cache-busted with ?<timestamp>.
  #   /_icons/* icon data, selected with ?icons=<names> (400 without it).
  query_asset_behavior = merge(local.static_asset_behavior, {
    query_string = true
  })

  error_page_behavior = {
    viewer_protocol_policy = "https-only"
    compress               = true
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    min_ttl                = 0
    default_ttl            = 60
    max_ttl                = 300
    use_forwarded_values   = true
    query_string           = false
    cookies_forward        = "none"
  }

  error_page_origins = {
    error_502 = {
      domain_name = "aesthetic-brigadeiros-9506ea.netlify.app"
    }
    error_503 = {
      domain_name = "elegant-squirrel-53e205.netlify.app"
    }
    error_403 = {
      domain_name = "tubular-hummingbird-cbcd8e.netlify.app"
    }
  }

  custom_error_response = [
    {
      error_code            = 502
      response_code         = 502
      response_page_path    = "/502"
      error_caching_min_ttl = 0
    },
    {
      error_code            = 503
      response_code         = 503
      response_page_path    = "/503"
      error_caching_min_ttl = 0
    },
    {
      error_code            = 403
      response_code         = 403
      response_page_path    = "/403"
      error_caching_min_ttl = 0
    }
  ]

  # Ordered cache behaviors implementing the strategy above. The ALB is the
  # origin for everything.
  ordered_cache_behavior = concat(
    [
      merge(local.error_page_behavior, {
        path_pattern     = "/502"
        target_origin_id = "error-502"
      }),
      merge(local.error_page_behavior, {
        path_pattern     = "/503"
        target_origin_id = "error-503"
      }),
      merge(local.error_page_behavior, {
        path_pattern     = "/403"
        target_origin_id = "error-403"
      })
    ],
    [
      for path_pattern in [
        "/_site/*",
        "/_icons/*",
        ] : merge(local.query_asset_behavior, {
          path_pattern     = path_pattern
          target_origin_id = "alb"
      })
    ],
    [
      for path_pattern in [
        "/_assets/*",
        "/_blocks/*",
        "/favicon.ico",
        "/robots.txt",
        ] : merge(local.static_asset_behavior, {
          path_pattern     = path_pattern
          target_origin_id = "alb"
      })
    ]
  )

  viewer_certificate = {
    minimum_protocol_version = "TLSv1.2_2021"
    ssl_support_method       = "sni-only"
  }

  geo_restriction = {
    restriction_type = "none"
    locations        = []
  }
}

terraform {
  source = "tfr:///terraform-aws-modules/cloudfront/aws?version=3.4.1"
}

dependency "acm" {
  config_path = "../acm"

  mock_outputs = {
    acm_certificate_arn = "arn:aws:acm:${local.ctx.region}:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Security headers (HSTS, X-Frame-Options, ...) for every non-static behavior.
dependency "security_headers" {
  config_path = "../cloudfront-security-headers"

  mock_outputs = {
    id = "mock-security-headers-policy-id"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

dependency "waf" {
  config_path = "../cloudfront-waf"

  mock_outputs = {
    web_acl_arn = "arn:aws:wafv2:us-east-1:123456789012:global/webacl/mock/00000000-0000-0000-0000-000000000000"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

# Only wired up when cloudfront_access_logs = true (disabled dependencies are
# not added to the run graph and resolve to their mocks).
dependency "logs" {
  enabled     = local.access_logs
  config_path = "../cloudfront-logs"

  mock_outputs = {
    bucket_domain_name = "mock-cloudfront-logs.s3.amazonaws.com"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = merge(
  {
    comment = "${local.ctx.project} ${local.ctx.env} distribution"
    aliases = local.aliases

    price_class         = local.price_class
    is_ipv6_enabled     = local.is_ipv6_enabled
    http_version        = local.http_version
    wait_for_deployment = local.wait_for_deployment
    geo_restriction     = local.geo_restriction

    viewer_certificate = merge(local.viewer_certificate, {
      acm_certificate_arn = dependency.acm.outputs.acm_certificate_arn
    })

    origin = {
      alb = {
        # A DNS alias to the ALB, covered by the *.<env>.docs.<domain> ACM
        # wildcard cert (see _common/route53.hcl) – CloudFront's HTTPS
        # handshake to a custom origin validates the cert against the origin
        # domain name, which the ALB's own auto-generated hostname is never
        # covered by.
        domain_name = "origin.${local.ctx.env_domain}"
        custom_origin_config = merge(local.https_origin, {
          # Reuse persistent connections to the ALB instead of a fresh
          # TCP+TLS handshake per cache-miss request (AWS max is 60s).
          origin_keepalive_timeout = 60
          origin_read_timeout      = local.origin_read_timeout
        })
      }
      error-502 = {
        domain_name          = local.error_page_origins.error_502.domain_name
        custom_origin_config = local.https_origin
      }
      error-503 = {
        domain_name          = local.error_page_origins.error_503.domain_name
        custom_origin_config = local.https_origin
      }
      error-403 = {
        domain_name          = local.error_page_origins.error_403.domain_name
        custom_origin_config = local.https_origin
      }
    }

    default_cache_behavior = merge(local.default_cache_behavior, {
      target_origin_id           = "alb"
      response_headers_policy_id = dependency.security_headers.outputs.id
    })

    # Every behavior uses the security-headers policy. Cache-Control is
    # left to the origin: Wiki.js serves content-hashed bundles with a
    # 7-day max-age, but its fixed-name renderer.js must revalidate on every
    # request (it imports the hashed chunk of the current build) -- forcing
    # a long-lived Cache-Control here would pin clients to a stale renderer
    # after an upgrade.
    ordered_cache_behavior = concat(
      # OAuth discovery for the MCP server (/_mcp). Served dynamically by
      # Wiki.js, so it needs Host (ALB ingress host rule), no caching and
      # no redirect-to-https surprises -- unlike the static error pages.
      [merge(local.default_cache_behavior, {
        path_pattern               = "/.well-known/*"
        allowed_methods            = ["GET", "HEAD", "OPTIONS"]
        target_origin_id           = "alb"
        response_headers_policy_id = dependency.security_headers.outputs.id
      })],
      [
        for behavior in local.ordered_cache_behavior : merge(
          behavior,
          { response_headers_policy_id = dependency.security_headers.outputs.id }
        )
      ]
    )
    custom_error_response = local.custom_error_response
    web_acl_id            = dependency.waf.outputs.web_acl_arn
  },
  # Standard access logs (status, time-taken, edge result type, cache
  # hit/miss) for debugging edge-side failures such as issue #40; WAF logs
  # carry no response status. Cookies are not logged (they hold session
  # tokens). Objects expire after 30 days (see _modules/cloudfront-logs).
  local.access_logs ? {
    logging_config = {
      bucket          = dependency.logs.outputs.bucket_domain_name
      prefix          = "${local.ctx.env}/"
      include_cookies = false
    }
  } : {},
)