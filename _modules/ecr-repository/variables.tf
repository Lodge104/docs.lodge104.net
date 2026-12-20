variable "name" {
  description = "ECR repository name."
  type        = string
}

variable "keep_image_count" {
  description = "Number of images to retain in the repository."
  type        = number
  default     = 10
}

variable "tags" {
  description = "Tags applied to the repository."
  type        = map(string)
  default     = {}
}
