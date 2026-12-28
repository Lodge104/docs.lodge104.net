variable "name" {
  description = "Name for the NodeClass and NodePool."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name (for the node access entry)."
  type        = string
}

variable "node_role_name" {
  description = "IAM role name that Auto Mode nodes assume (spec.role on NodeClass)."
  type        = string
}

variable "node_role_arn" {
  description = "IAM role ARN that Auto Mode nodes assume (access entry principal)."
  type        = string
}

variable "cluster_security_group_id" {
  description = "EKS-managed cluster security group ID (eks-cluster-sg-*) attached to Auto Mode nodes."
  type        = string
}

variable "architecture" {
  description = "Kubernetes architecture label for the NodePool (arm64 or amd64)."
  type        = string
  default     = "arm64"
}

variable "capacity_types" {
  description = "Karpenter capacity types the NodePool may use."
  type        = list(string)
  default     = ["on-demand"]
}

variable "instance_categories" {
  description = "EC2 instance categories (e.g. c, m, r, t)."
  type        = list(string)
  default     = ["c", "m", "r"]
}

variable "min_instance_generation" {
  description = "Minimum EC2 instance generation (strictly greater than)."
  type        = number
  default     = 4
}

variable "cpu_limit" {
  description = "Maximum total vCPUs the NodePool may provision."
  type        = number
  default     = 100
}

variable "memory_limit_gib" {
  description = "Maximum total memory (GiB) the NodePool may provision."
  type        = number
  default     = 400
}

variable "tags" {
  description = "Tags applied to access-entry resources."
  type        = map(string)
  default     = {}
}
