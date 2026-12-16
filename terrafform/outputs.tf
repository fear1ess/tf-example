output "implementation_status" {
  description = "Implementation status, not a deployment confirmation."
  value       = "network-implemented-ecs-scaffold"
}

output "vpc_id" {
  description = "VPC ID after applying the network configuration."
  value       = module.network.vpc_id
}

output "interface_endpoint_ids" {
  description = "ECR and CloudWatch Logs interface endpoints in the selected single AZ."
  value       = module.network.interface_endpoint_ids
}

output "service_name" {
  description = "Will be populated when the ECS service module is implemented."
  value       = module.ecs_service.service_name
}
