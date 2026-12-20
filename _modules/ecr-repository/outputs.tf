output "repository_url" {
  description = "Full ECR repository URL (registry/repository)."
  value       = aws_ecr_repository.this.repository_url
}

output "repository_arn" {
  description = "ECR repository ARN."
  value       = aws_ecr_repository.this.arn
}

output "registry_id" {
  description = "ECR registry account ID."
  value       = aws_ecr_repository.this.registry_id
}
