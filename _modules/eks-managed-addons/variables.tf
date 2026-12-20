variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes minor version of the cluster."
  type        = string
}

variable "metrics_server" {
  description = "Install the metrics-server add-on (required by the HPA)."
  type        = bool
  default     = true
}

variable "secrets_store_csi_driver_provider" {
  description = "Install the AWS Secrets Store CSI Driver provider add-on (includes the core driver)."
  type        = bool
  default     = true
}

variable "cloudwatch_observability" {
  description = "Install the Amazon CloudWatch Observability add-on (Container Insights)."
  type        = bool
  default     = true
}
