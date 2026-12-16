variable "environment" {
  description = "Environment selected explicitly through envs/<environment>.tfvars."
  type        = string

  validation {
    condition     = contains(["dev", "stage", "prod"], var.environment)
    error_message = "Environment must be dev, stage, or prod."
  }
}

variable "aws_region" {
  description = "AWS region selected for the example environment."
  type        = string
  default     = "us-east-2"
}

variable "project_name" {
  description = "Short prefix used for resource names and tags."
  type        = string
  default     = "tf-example"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,23}$", var.project_name))
    error_message = "Use 3-24 lowercase letters, digits, or hyphens, starting with a letter."
  }
}

variable "vpc_cidr" {
  description = "IPv4 address space for the example VPC."
  type        = string
  default     = "10.42.0.0/16"

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "Provide a valid IPv4 CIDR block."
  }
}

variable "availability_zones" {
  description = "At least two distinct zones in aws_region; verify availability before deployment."
  type        = list(string)
  default     = ["us-east-2a", "us-east-2b"]

  validation {
    condition     = length(var.availability_zones) >= 2 && length(distinct(var.availability_zones)) == length(var.availability_zones)
    error_message = "Provide at least two distinct availability zones."
  }
}

variable "container_image" {
  description = "Application image reference. Select and pin a reviewed image digest before deployment."
  type        = string

  validation {
    condition     = length(trimspace(var.container_image)) > 0
    error_message = "Provide a nonempty container image reference."
  }
}

variable "endpoint_availability_zone" {
  description = "One of availability_zones hosting ECR and Logs interface endpoints; not highly available."
  type        = string
  default     = "us-east-2a"

  validation {
    condition     = contains(var.availability_zones, var.endpoint_availability_zone)
    error_message = "Choose an endpoint AZ included in availability_zones."
  }
}

variable "container_port" {
  description = "Port exposed by the application container."
  type        = number
  default     = 8080

  validation {
    condition     = var.container_port >= 1 && var.container_port <= 65535 && floor(var.container_port) == var.container_port
    error_message = "Use an integer port between 1 and 65535."
  }
}

variable "desired_count" {
  description = "Number of tasks; zero by default until deployment is deliberately configured."
  type        = number
  default     = 0

  validation {
    condition     = var.desired_count >= 0 && var.desired_count <= 2 && floor(var.desired_count) == var.desired_count
    error_message = "Use an integer task count between zero and two for this example."
  }
}
