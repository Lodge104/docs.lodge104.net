output "bucket_name" {
  description = "Name of the storage bucket."
  value       = aws_s3_bucket.this.id
}

output "bucket_arn" {
  description = "ARN of the storage bucket."
  value       = aws_s3_bucket.this.arn
}

output "credentials_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the Wiki.js S3 access key and secret."
  value       = aws_secretsmanager_secret.credentials.arn
}
