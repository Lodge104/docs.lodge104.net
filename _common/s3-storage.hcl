# -----------------------------------------------------------------------------
# s3-storage – private S3 bucket (Intelligent-Tiering) for Wiki.js plus an IAM
# user scoped to it. The access key, secret key, bucket and region are stored
# as JSON in Secrets Manager; copy them into Wiki.js (Admin → Storage → AWS S3)
# since that target only supports static access keys.
#
# Full Terragrunt fragment included by <env>/<region>/s3-storage/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals
}

terraform {
  source = "${get_repo_root()}//_modules/s3-storage"
}

inputs = {
  name          = local.ctx.name
  region        = local.ctx.region
  secret_name   = "${local.ctx.name}-s3-storage-credentials"
  force_destroy = !local.ctx.is_prod
}
