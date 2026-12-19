variable "distribution_arn" {
  description = "ARN of the CloudFront distribution the WordPress plugin may invalidate."
  type        = string
}

variable "policy_name" {
  description = "IAM policy name."
  type        = string
}
