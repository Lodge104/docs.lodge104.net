variable "name" {
  description = "Name prefix for the bucket and IAM user."
  type        = string
}

variable "region" {
  description = "AWS region of the bucket (stored in the credentials secret for the Wiki.js S3 target)."
  type        = string
}

variable "secret_name" {
  description = "Name of the Secrets Manager secret holding the access key, secret key, bucket and region."
  type        = string
}

variable "force_destroy" {
  description = "Allow destroying the bucket even when it contains objects."
  type        = bool
  default     = false
}

variable "secret_recovery_window_in_days" {
  description = "Days Secrets Manager waits before permanently deleting the credentials secret after destruction. 0 deletes immediately."
  type        = number
  default     = 0

  validation {
    condition     = var.secret_recovery_window_in_days == 0 || (var.secret_recovery_window_in_days >= 7 && var.secret_recovery_window_in_days <= 30)
    error_message = "secret_recovery_window_in_days must be 0 or an integer from 7 through 30."
  }
}

variable "tags" {
  description = "Tags applied to the bucket."
  type        = map(string)
  default     = {}
}
