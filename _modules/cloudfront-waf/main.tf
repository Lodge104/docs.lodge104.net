terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.72"
    }
  }
}

resource "aws_wafv2_web_acl" "this" {
  name  = var.name
  scope = "CLOUDFRONT"

  default_action {
    allow {}
  }

  # Login brute-force protection. Counts login POSTs per viewer IP over a
  # sliding window and blocks the IP with a 429 once it exceeds the limit;
  # the block lifts automatically when the rate drops back. Wiki.js serves
  # its login form at /login and authentication API under /_api, so both are
  # covered. Runs before the managed rule group (priority 5) so abusive IPs
  # are cut off cheaply.
  rule {
    name     = "LoginRateLimit"
    priority = 5

    action {
      block {
        custom_response {
          response_code = 429
        }
      }
    }

    statement {
      rate_based_statement {
        limit                 = var.login_rate_limit
        evaluation_window_sec = var.login_rate_window_seconds
        aggregate_key_type    = "IP"

        scope_down_statement {
          and_statement {
            statement {
              byte_match_statement {
                search_string         = "POST"
                positional_constraint = "EXACTLY"

                field_to_match {
                  method {}
                }

                text_transformation {
                  priority = 0
                  type     = "NONE"
                }
              }
            }

            statement {
              or_statement {
                statement {
                  byte_match_statement {
                    search_string         = "/login"
                    positional_constraint = "STARTS_WITH"

                    field_to_match {
                      uri_path {}
                    }

                    text_transformation {
                      priority = 0
                      type     = "URL_DECODE"
                    }
                  }
                }

                statement {
                  regex_match_statement {
                    # Wiki.js auth API routes: /_api/sites/<siteId>/auth/... .
                    # Limits credential-guessing (login, register, forgot /
                    # reset password, passkeys) without throttling ordinary
                    # authenticated page edits elsewhere under /_api.
                    regex_string = "^/_api/sites/[^/]+/auth/"

                    field_to_match {
                      uri_path {}
                    }

                    text_transformation {
                      priority = 0
                      type     = "URL_DECODE"
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name}-login-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # AWS managed baseline. Body-inspection rules are set to count: Wiki.js
  # accepts rich-text page content (HTML/markdown/JSON) over its API, which
  # the size/XSS/LFI body rules reliably false-positive on. The managed
  # rules still surface as labels/metrics for visibility.
  rule {
    name     = "AWSManagedRulesCommonRuleSet"
    priority = 10

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"

        rule_action_override {
          name = "SizeRestrictions_BODY"
          action_to_use {
            count {}
          }
        }

        rule_action_override {
          name = "CrossSiteScripting_BODY"
          action_to_use {
            count {}
          }
        }

        rule_action_override {
          name = "GenericLFI_BODY"
          action_to_use {
            count {}
          }
        }

        # MCP OAuth dynamic client registration carries loopback redirect
        # URIs (http://127.0.0.1:<port>/...) for native clients such as
        # VS Code, which the SSRF/RFI body rules block. Only that one
        # endpoint is exempt; everything else stays fully inspected.
        scope_down_statement {
          not_statement {
            statement {
              byte_match_statement {
                search_string         = "/_oauth/register"
                positional_constraint = "EXACTLY"
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "NONE"
                }
              }
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.name}-common"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = var.name
    sampled_requests_enabled   = true
  }
}

# WAF logging requires a CloudWatch Logs log group whose name is prefixed
# with "aws-waf-logs-" and a resource policy granting the WAF logging
# service permission to write to it.
resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-${var.name}"
  retention_in_days = var.log_retention_days
}

data "aws_iam_policy_document" "waf_logging" {
  statement {
    sid    = "AWSWAFLogging"
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["delivery.logs.amazonaws.com"]
    }

    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.waf.arn}:*"]
  }
}

resource "aws_cloudwatch_log_resource_policy" "waf" {
  policy_name     = "${var.name}-waf-logging"
  policy_document = data.aws_iam_policy_document.waf_logging.json
}

resource "aws_wafv2_web_acl_logging_configuration" "this" {
  resource_arn            = aws_wafv2_web_acl.this.arn
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]

  redacted_fields {
    single_header {
      name = "cookie"
    }
  }

  redacted_fields {
    single_header {
      name = "authorization"
    }
  }

  depends_on = [aws_cloudwatch_log_resource_policy.waf]
}