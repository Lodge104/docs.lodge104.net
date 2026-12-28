variable "release_name" {
  description = "Helm release name."
  type        = string
}

variable "chart_path" {
  description = "Absolute path to a local chart directory. When set, repository/chart/chart_version are ignored and the local chart is used."
  type        = string
  default     = null
}

variable "repository" {
  description = "Helm chart OCI repository URL (e.g. oci://ghcr.io/requarks/charts)."
  type        = string
}

variable "chart" {
  description = "Helm chart name."
  type        = string
}

variable "chart_version" {
  description = "Helm chart version to pin."
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace for the release."
  type        = string
  default     = "default"
}

variable "create_namespace" {
  description = "Create the Kubernetes namespace if it does not already exist."
  type        = bool
  default     = true
}

variable "timeout" {
  description = "Time in seconds to wait for Helm operations to complete."
  type        = number
  default     = 600
}

variable "wait" {
  description = "Wait until all Kubernetes resources are in a ready state."
  type        = bool
  default     = true
}

variable "atomic" {
  description = "Roll back the release automatically on failure."
  type        = bool
  default     = false
}

variable "values" {
  description = "List of raw YAML values strings (equivalent to -f values.yaml). Rendered in order; later entries override earlier ones."
  type        = list(string)
  default     = []
}

variable "rds_master_user_secret_arn" {
  description = "ARN of the AWS Secrets Manager secret holding the RDS master user credentials (the rds-aurora module's `cluster_master_user_secret[0].secret_arn` output, populated when `manage_master_user_password = true`). When set, a Kubernetes Secret named `rds_secret_name` is created in `namespace` with the password under key `rds_secret_key`, removing the need to create it manually."
  type        = string
  default     = null
}

variable "rds_secret_name" {
  description = "Name of the Kubernetes Secret to create from the RDS master user secret. Required when `rds_master_user_secret_arn` is set."
  type        = string
  default     = null

  validation {
    condition     = var.rds_master_user_secret_arn == null || try(trimspace(var.rds_secret_name) != "", false)
    error_message = "When rds_master_user_secret_arn is set, rds_secret_name must be a non-empty string."
  }
}

variable "rds_secret_key" {
  description = "Key within the created Kubernetes Secret's data map that holds the password."
  type        = string
  default     = "password"
}

variable "use_secrets_store_csi_driver" {
  description = "When true (and rds_master_user_secret_arn is set), skip the static Terraform-managed Kubernetes Secret snapshot and instead grant the release's service account access to the RDS secret via EKS Pod Identity, backed by a SecretProviderClass (AWS Secrets Store CSI Driver) that continuously syncs the current password into rds_secret_name. Requires eks_cluster_name and pod_identity_service_account."
  type        = bool
  default     = false
}

variable "eks_cluster_name" {
  description = "Name of the EKS cluster to register the Pod Identity association against. Required when use_secrets_store_csi_driver is true."
  type        = string
  default     = null
}

variable "pod_identity_service_account" {
  description = "Name of the Kubernetes ServiceAccount (created by the Helm chart) that reads the RDS secret via the Secrets Store CSI Driver. Required when use_secrets_store_csi_driver is true."
  type        = string
  default     = null
}

variable "create_wiki_admin_credentials" {
  description = "Generate an initial Wiki.js admin password, store it with the admin email in an AWS Secrets Manager secret, and sync the password into a Kubernetes Secret referenced via the chart's `admin.existingSecret` value. The email is passed through `wiki_admin_email`."
  type        = bool
  default     = false
}

variable "wiki_admin_secret_name" {
  description = "Name for the AWS Secrets Manager secret and matching Kubernetes Secret holding the initial Wiki.js admin credentials. Must be a valid Kubernetes DNS subdomain because it is used unchanged for both resources. Required when `create_wiki_admin_credentials` is true."
  type        = string
  default     = null

  validation {
    condition     = !var.create_wiki_admin_credentials || try(trimspace(var.wiki_admin_secret_name) != "", false)
    error_message = "When create_wiki_admin_credentials is true, wiki_admin_secret_name must be a non-empty string."
  }

  validation {
    condition = !var.create_wiki_admin_credentials || try(
      length(var.wiki_admin_secret_name) <= 253 && can(regex("^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$", var.wiki_admin_secret_name)),
      false
    )
    error_message = "When create_wiki_admin_credentials is true, wiki_admin_secret_name must be a valid Kubernetes DNS subdomain (lowercase alphanumeric, '-', or '.', start/end alphanumeric, max 253 chars)."
  }
}

variable "wiki_admin_email" {
  description = "Email address for the initial Wiki.js root administrator account (created on first boot against an empty database)."
  type        = string
  default     = "admin@example.com"
}

variable "wiki_admin_password_length" {
  description = "Length of the randomly generated initial Wiki.js admin password."
  type        = number
  default     = 24
}

variable "wiki_admin_secret_recovery_window_in_days" {
  description = "Number of days AWS Secrets Manager waits before permanently deleting the Wiki.js admin credentials secret after destruction. Set to 0 to delete immediately (useful for ephemeral/dev environments)."
  type        = number
  default     = 0

  validation {
    condition     = var.wiki_admin_secret_recovery_window_in_days == 0 || (var.wiki_admin_secret_recovery_window_in_days >= 7 && var.wiki_admin_secret_recovery_window_in_days <= 30)
    error_message = "wiki_admin_secret_recovery_window_in_days must be 0 or an integer from 7 through 30."
  }
}

variable "hpa_enabled" {
  description = "Create a HorizontalPodAutoscaler for the release's Deployment (the Wiki.js chart has no built-in HPA)."
  type        = bool
  default     = false
}

variable "hpa_min_replicas" {
  description = "Minimum replicas for the HPA."
  type        = number
  default     = 1
}

variable "hpa_max_replicas" {
  description = "Maximum replicas for the HPA."
  type        = number
  default     = 2
}

variable "hpa_target_cpu" {
  description = "Target average CPU utilization (%) for the HPA."
  type        = number
  default     = 60
}

variable "hpa_target_memory" {
  description = "Target average memory utilization (%) for the HPA."
  type        = number
  default     = 75
}

variable "expose_ingress_hostname" {
  description = "Read back the hostname of a Kubernetes Ingress created by this release (e.g. an ALB DNS name) once it's provisioned, exposed via the `ingress_hostname` output."
  type        = bool
  default     = false
}

variable "ingress_name" {
  description = "Name of the Kubernetes Ingress resource to read back when `expose_ingress_hostname` is true. Required when `expose_ingress_hostname` is set."
  type        = string
  default     = null

  validation {
    condition     = !var.expose_ingress_hostname || try(trimspace(var.ingress_name) != "", false)
    error_message = "When expose_ingress_hostname is true, ingress_name must be a non-empty string."
  }
}
variable "create_ingress_class" {
  description = "Create the EKS Auto Mode IngressClassParams and IngressClass for the built-in ALB controller."
  type        = bool
  default     = false
}

variable "ingress_class_name" {
  description = "Name of the IngressClass / IngressClassParams to create."
  type        = string
  default     = "alb"
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for the ALB HTTPS listener. Required when create_ingress_class is true."
  type        = string
  default     = null
}

variable "cloudfront_prefix_list_id" {
  description = "CloudFront origin-facing managed prefix list ID used to restrict ALB ingress."
  type        = string
  default     = null
}

variable "rds_ca_bundle_path" {
  description = "Path to the RDS global CA bundle PEM. When set, a Kubernetes Secret is created and the chart mounts it for Aurora TLS verification."
  type        = string
  default     = null
}

variable "rds_ca_secret_name" {
  description = "Name of the Kubernetes Secret holding the RDS CA bundle (key ca.crt)."
  type        = string
  default     = "wiki-rds-ca"
}
