locals {
  name_prefix = "${var.project_name}-${var.environment}"
  tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

module "network" {
  source = "./modules/network"

  name_prefix                = local.name_prefix
  vpc_cidr                   = var.vpc_cidr
  availability_zones         = var.availability_zones
  aws_region                 = var.aws_region
  endpoint_availability_zone = var.endpoint_availability_zone
  tags                       = local.tags
}

module "ecs_service" {
  source = "./modules/ecs-service"

  name_prefix        = local.name_prefix
  vpc_id             = module.network.vpc_id
  private_subnet_ids = module.network.private_subnet_ids
  container_image    = var.container_image
  container_port     = var.container_port
  desired_count      = var.desired_count
  log_retention_days = 7
  tags               = local.tags
}

# TODO: Compose ingress/TLS after choosing certificate/domain handling.
# TODO: Configure remote state only after separately bootstrapping its storage.
# Do not enable AWS deployment CI until authentication and plan review exist.
