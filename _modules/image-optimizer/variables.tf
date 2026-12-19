variable "name" {
  description = "Lambda function / IAM role name."
  type        = string
}

variable "bucket_name" {
  description = "CDN uploads bucket to optimize images in."
  type        = string
}

variable "bucket_arn" {
  description = "ARN of the CDN uploads bucket."
  type        = string
}

variable "filter_prefix" {
  description = "Only objects under this key prefix trigger the optimizer."
  type        = string
  default     = "wp-content/uploads/"
}

variable "filter_suffixes" {
  description = "Object key suffixes that trigger the optimizer (S3 filters are case-sensitive)."
  type        = list(string)
  default     = [".jpg", ".jpeg", ".png", ".webp", ".JPG", ".JPEG", ".PNG"]
}

variable "jpeg_quality" {
  description = "JPEG re-encode quality (1-95)."
  type        = number
  default     = 82
}

variable "webp_quality" {
  description = "WebP re-encode quality (1-100)."
  type        = number
  default     = 80
}

variable "max_dimension" {
  description = "Downscale images whose longest side exceeds this many pixels."
  type        = number
  default     = 2560
}

variable "png_quantize" {
  description = "Reduce PNGs to a 256-colour palette (lossy, large savings on screenshots)."
  type        = bool
  default     = true
}

variable "memory_size" {
  description = "Lambda memory in MB (also scales CPU)."
  type        = number
  default     = 1536
}

variable "timeout_seconds" {
  description = "Lambda timeout in seconds."
  type        = number
  default     = 120
}

variable "reserved_concurrency" {
  description = "Reserved concurrent executions (-1 = unreserved)."
  type        = number
  default     = -1
}

variable "log_retention_in_days" {
  description = "CloudWatch Logs retention."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags applied to resources."
  type        = map(string)
  default     = {}
}
