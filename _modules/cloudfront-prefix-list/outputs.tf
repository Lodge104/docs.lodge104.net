output "cloudfront_prefix_list_id" {
  description = "CloudFront origin-facing managed prefix list ID."
  value       = data.aws_ec2_managed_prefix_list.this.id
}
