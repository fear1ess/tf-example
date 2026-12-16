output "vpc_id" {
  description = "Created VPC ID."
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs in the input AZ order. Public IP assignment is disabled by default."
  value       = [for az in var.availability_zones : aws_subnet.public[az].id]
}

output "private_subnet_ids" {
  description = "Private subnet IDs in the input AZ order; no internet default route."
  value       = [for az in var.availability_zones : aws_subnet.private[az].id]
}

output "interface_endpoint_ids" {
  description = "Interface endpoint IDs keyed by ecr.api, ecr.dkr and logs."
  value       = { for name, endpoint in aws_vpc_endpoint.interface : name => endpoint.id }
}

output "endpoint_security_group_id" {
  description = "Endpoint security group ID for future task egress rules."
  value       = aws_security_group.endpoints.id
}

output "s3_prefix_list_id" {
  description = "S3 managed prefix list ID for future task egress rules."
  value       = aws_vpc_endpoint.s3.prefix_list_id
}
