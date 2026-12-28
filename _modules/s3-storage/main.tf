terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.73"
    }
  }
}

data "aws_caller_identity" "current" {}

locals {
  # Bucket names are global; the account ID keeps the name unique and stable.
  bucket_name = "${var.name}-storage-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket" "this" {
  bucket        = local.bucket_name
  force_destroy = var.force_destroy

  tags = merge(var.tags, {
    Name = local.bucket_name
  })
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Move objects into Intelligent-Tiering on creation. Only the automatic
# Frequent/Infrequent/Archive Instant Access tiers apply (no opt-in async
# archive tiers), so objects are always immediately readable by Wiki.js.
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    id     = "intelligent-tiering"
    status = "Enabled"

    filter {}

    transition {
      days          = 0
      storage_class = "INTELLIGENT_TIERING"
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      aws_s3_bucket.this.arn,
      "${aws_s3_bucket.this.arn}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "this" {
  bucket = aws_s3_bucket.this.id
  policy = data.aws_iam_policy_document.tls_only.json

  depends_on = [aws_s3_bucket_public_access_block.this]
}

# ---------------------------------------------------------------------------
# IAM user for Wiki.js's S3 storage target (which takes a static access key).
# ---------------------------------------------------------------------------
resource "aws_iam_user" "wiki" {
  name = "${var.name}-storage"
  path = "/s3-storage/"
}

data "aws_iam_policy_document" "wiki" {
  statement {
    effect    = "Allow"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.this.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:AbortMultipartUpload",
    ]
    resources = ["${aws_s3_bucket.this.arn}/*"]
  }
}

resource "aws_iam_user_policy" "wiki" {
  name   = "${var.name}-storage-access"
  user   = aws_iam_user.wiki.name
  policy = data.aws_iam_policy_document.wiki.json
}

resource "aws_iam_access_key" "wiki" {
  user = aws_iam_user.wiki.name
}

# An IAM secret access key is only shown once; persist it like the SES and
# RDS credentials.
resource "aws_secretsmanager_secret" "credentials" {
  name                    = var.secret_name
  description             = "S3 storage credentials for the ${var.name} Wiki.js storage target."
  recovery_window_in_days = var.secret_recovery_window_in_days
}

resource "aws_secretsmanager_secret_version" "credentials" {
  secret_id = aws_secretsmanager_secret.credentials.id
  secret_string = jsonencode({
    access_key_id     = aws_iam_access_key.wiki.id
    secret_access_key = aws_iam_access_key.wiki.secret
    bucket            = aws_s3_bucket.this.id
    region            = var.region
  })
}
