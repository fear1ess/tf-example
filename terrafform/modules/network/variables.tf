variable "name_prefix" {
  description = "Prefix for network resource names."
  type        = string
}

variable "vpc_cidr" {
  description = "Canonical IPv4 VPC CIDR, /16 through /24; divided into 16 subnet slots."
  type        = string

  validation {
    condition = try(
      can(cidrnetmask(var.vpc_cidr)) &&
      tonumber(split("/", var.vpc_cidr)[1]) >= 16 &&
      tonumber(split("/", var.vpc_cidr)[1]) <= 24 &&
      cidrhost(var.vpc_cidr, 0) == split("/", var.vpc_cidr)[0],
      false
    )
    error_message = "Use a canonical IPv4 network CIDR with prefix /16 through /24 (no host bits)."
  }
}

variable "availability_zones" {
  description = "Two to four distinct AZ names in aws_region. Preserve ordering after deployment."
  type        = list(string)

  validation {
    condition = (
      length(var.availability_zones) >= 2 && length(var.availability_zones) <= 4 &&
      length(distinct(var.availability_zones)) == length(var.availability_zones) &&
      alltrue([for az in var.availability_zones : can(regex("^${var.aws_region}[a-z]$", az))])
    )
    error_message = "Provide two to four distinct standard AZ names in aws_region."
  }
}

variable "aws_region" {
  description = "AWS commercial region used for service endpoint names; must match the provider region."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]+$", var.aws_region))
    error_message = "Use a standard AWS commercial region name, for example us-east-2."
  }
}

variable "endpoint_availability_zone" {
  description = "One AZ in availability_zones that hosts all three interface endpoint ENIs. Not highly available."
  type        = string

  validation {
    condition     = contains(var.availability_zones, var.endpoint_availability_zone)
    error_message = "The endpoint AZ must be present in availability_zones."
  }
}

variable "tags" {
  description = "Tags applied to resources created by this module."
  type        = map(string)
  default     = {}
}
