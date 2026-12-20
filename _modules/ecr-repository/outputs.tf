output "repository_urls" {
  description = "Map of repository name to full ECR repository URL (registry/repository)."
  value       = { for name, repo in aws_ecr_repository.this : name => repo.repository_url }
}

output "repository_arns" {
  description = "Map of repository name to repository ARN."
  value       = { for name, repo in aws_ecr_repository.this : name => repo.arn }
}

output "registry_id" {
  description = "ECR registry account ID."
  value       = values(aws_ecr_repository.this)[0].registry_id
}
