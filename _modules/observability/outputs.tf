output "collector_endpoint" {
  description = "In-cluster OTLP/HTTP endpoint for application telemetry."
  value       = "http://cloudwatch-agent.amazon-cloudwatch.svc.cluster.local:4318"
}

output "collector_role_arn" {
  description = "IAM role used by the collector."
  value       = aws_iam_role.collector.arn
}