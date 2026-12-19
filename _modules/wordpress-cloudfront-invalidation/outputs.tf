output "policy_arn" {
  description = "ARN of the WordPress CloudFront invalidation IAM policy."
  value       = aws_iam_policy.this.arn
}
