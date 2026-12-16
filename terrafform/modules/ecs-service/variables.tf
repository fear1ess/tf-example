variable "name_prefix" {
  description = "Prefix for container service resource names."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID; null is allowed only during scaffold development."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for tasks; empty only during scaffold development."
  type        = list(string)
}

variable "container_image" {
  description = "Application container image, pinned by digest before deployment."
  type        = string
}

variable "container_port" {
  description = "Application listening port."
  type        = number
}

variable "desired_count" {
  description = "Desired service task count."
  type        = number
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days."
  type        = number
  default     = 7
}

variable "tags" {
  description = "Tags applied to resources created by this module."
  type        = map(string)
  default     = {}
}
