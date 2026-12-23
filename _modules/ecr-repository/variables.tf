variable "repository_names" {
  description = "ECR repository names to create. Each name should match the upstream image path used in a pull-through mirror."
  type        = list(string)
}

variable "keep_image_count" {
  description = "Number of images to retain in each repository."
  type        = number
  default     = 10
}

variable "tags" {
  description = "Tags applied to the repositories."
  type        = map(string)
  default     = {}
}
