# -----------------------------------------------------------------------------
# image-optimizer – Lambda that shrinks images (JPEG/PNG/WebP) uploaded to the
# env's CDN S3 bucket. Replaces WP Smush, which can't reach files in S3.
#
# Triggered by S3 ObjectCreated events under wp-content/uploads/; rewrites the
# object in place (same key + format, so URLs in WordPress keep working) and
# flags it with `optimized=1` metadata to avoid re-triggering itself.
# Existing media: scripts/backfill-image-optimizer.sh <env>.
#
# Env-level knobs (<env>/env.hcl):
#   image_optimizer_png_quantize   256-colour PNG palette (lossy) (default: true)
#   image_optimizer_jpeg_quality   (default: 82)
#   image_optimizer_max_dimension  longest side in px (default: 2560)
#
# Full Terragrunt fragment included by <env>/<region>/image-optimizer/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  png_quantize  = try(local.ctx.env_vars.image_optimizer_png_quantize, true)
  jpeg_quality  = try(local.ctx.env_vars.image_optimizer_jpeg_quality, 82)
  max_dimension = try(local.ctx.env_vars.image_optimizer_max_dimension, 2560)
}

terraform {
  source = "${get_repo_root()}//_modules/image-optimizer"

  # Builds ./build (handler + Pillow wheels) in the module directory.
  before_hook "build_package" {
    commands = ["init", "validate", "plan", "apply"]
    execute  = ["bash", "${get_repo_root()}/scripts/build-image-optimizer.sh"]
  }
}

dependency "cdn" {
  config_path = "../cdn"

  mock_outputs = {
    cdn_bucket_name = "mock-cdn-bucket"
    cdn_bucket_arn  = "arn:aws:s3:::mock-cdn-bucket"
  }
  mock_outputs_allowed_terraform_commands = local.ctx.mock_outputs_allowed_terraform_commands
  mock_outputs_merge_strategy_with_state  = "shallow"
}

inputs = {
  name          = "${local.ctx.name}-image-optimizer"
  bucket_name   = dependency.cdn.outputs.cdn_bucket_name
  bucket_arn    = dependency.cdn.outputs.cdn_bucket_arn
  png_quantize  = local.png_quantize
  jpeg_quality  = local.jpeg_quality
  max_dimension = local.max_dimension
}
