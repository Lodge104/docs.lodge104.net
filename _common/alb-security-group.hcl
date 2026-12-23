# -----------------------------------------------------------------------------
# alb-security-group – resolves CloudFront's global origin-facing managed
# prefix list so the EKS Auto Mode IngressClassParams can restrict the ALB
# listener to CloudFront only (the origin can't be reached directly,
# bypassing CloudFront/any WAF in front of it).
#
# The ALB security group itself is created and managed by EKS Auto Mode's
# built-in load-balancing capability; this stack only exposes the prefix
# list ID (it must be referenced in IngressClassParams.spec.prefixListsIDs).
#
# Full Terragrunt fragment included by <env>/<region>/alb-security-group/
# terragrunt.hcl. Env shims only carry real overrides in `inputs`.
# -----------------------------------------------------------------------------

locals {
  ctx = read_terragrunt_config("${get_repo_root()}/_common/_env.hcl").locals

  # CloudFront's global "origin-facing" managed prefix list ID is
  # account/partition-specific, so resolve it via the AWS CLI at plan time
  # rather than hardcoding it.
  cloudfront_origin_facing_prefix_list_id = run_cmd(
    "--terragrunt-quiet",
    "aws", "ec2", "describe-managed-prefix-lists",
    "--filters", "Name=prefix-list-name,Values=com.amazonaws.global.cloudfront.origin-facing",
    "--query", "PrefixLists[0].PrefixListId",
    "--output", "text"
  )
}

terraform {
  source = "${get_repo_root()}//_modules/cloudfront-prefix-list"
}

inputs = {
  prefix_list_id = local.cloudfront_origin_facing_prefix_list_id
}
