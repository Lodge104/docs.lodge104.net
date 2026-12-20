variable "name" {
  description = "Name prefix for the collector IAM role."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "oidc_provider_arn" {
  description = "EKS OIDC provider ARN used for IRSA."
  type        = string
}

variable "oidc_provider" {
  description = "EKS OIDC provider host (no https://)."
  type        = string
}

variable "agent_repository" {
  description = "ECR registry/repository for the CloudWatch Agent image."
  type        = string
}

variable "agent_tag" {
  description = "CloudWatch Agent image tag."
  type        = string
}

variable "operator_repository" {
  description = "ECR registry/repository for the CloudWatch Agent operator image."
  type        = string
}

variable "operator_tag" {
  description = "CloudWatch Agent operator image tag."
  type        = string
}

variable "chart_version" {
  description = "Version of the amazon-cloudwatch-observability chart to install."
  type        = string
  default     = "6.6.0"
}

variable "region" {
  description = "AWS region."
  type        = string
}
