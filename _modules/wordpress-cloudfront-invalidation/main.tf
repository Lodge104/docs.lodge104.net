terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
  }
}

data "aws_caller_identity" "current" {}

# Permissions the C3 CloudFront Cache Controller WordPress plugin needs to
# invalidate the environment's CloudFront distribution. The plugin (v7.x)
# reads credentials from static keys or EC2 instance metadata (IMDS), not from
# EKS Pod Identity, so this policy is attached to the EKS *node* role (see
# _common/eks.hcl), which is what IMDS hands out to pods.
data "aws_iam_policy_document" "this" {
  statement {
    sid    = "DistributionInvalidation"
    effect = "Allow"

    actions = [
      "cloudfront:GetDistribution",
      "cloudfront:GetDistributionConfig",
      "cloudfront:ListInvalidations",
      "cloudfront:GetInvalidation",
      "cloudfront:CreateInvalidation",
    ]

    resources = [var.distribution_arn]
  }

  # Listed in the plugin's documented policy; legacy RTMP API. Scoped to this
  # account's streaming distributions (none exist), so effectively inert.
  statement {
    sid    = "LegacyStreamingDistributionRead"
    effect = "Allow"

    actions   = ["cloudfront:GetStreamingDistribution"]
    resources = ["arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:streaming-distribution/*"]
  }
}

resource "aws_iam_policy" "this" {
  name        = var.policy_name
  description = "C3 CloudFront Cache Controller: invalidate ${var.distribution_arn}"
  policy      = data.aws_iam_policy_document.this.json
}
