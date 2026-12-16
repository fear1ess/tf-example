# All AWS resources use a mock provider. These tests never contact AWS.
mock_provider "aws" {}

variables {
  name_prefix                = "tf-example-test"
  aws_region                 = "us-east-2"
  vpc_cidr                   = "10.42.0.0/16"
  availability_zones         = ["us-east-2a", "us-east-2b"]
  endpoint_availability_zone = "us-east-2a"
  tags                       = { Environment = "test" }
}

run "single_zone_endpoints" {
  command = apply
  module { source = "./modules/network" }

  assert {
    condition     = aws_vpc.this.enable_dns_support && aws_vpc.this.enable_dns_hostnames
    error_message = "Private DNS requires both VPC DNS settings."
  }

  assert {
    condition = (
      length(aws_subnet.public) == 2 && length(aws_subnet.private) == 2 &&
      aws_subnet.public["us-east-2a"].cidr_block == "10.42.0.0/20" &&
      aws_subnet.public["us-east-2b"].cidr_block == "10.42.16.0/20" &&
      aws_subnet.private["us-east-2a"].cidr_block == "10.42.128.0/20" &&
      aws_subnet.private["us-east-2b"].cidr_block == "10.42.144.0/20"
    )
    error_message = "Public/private subnets must occupy separate CIDR slots across two AZs."
  }

  assert {
    condition     = alltrue([for subnet in aws_subnet.private : !subnet.map_public_ip_on_launch])
    error_message = "Private tasks must not automatically receive public IP addresses."
  }

  assert {
    condition = (
      toset(keys(aws_vpc_endpoint.interface)) == toset(["ecr.api", "ecr.dkr", "logs"]) &&
      alltrue([for endpoint in aws_vpc_endpoint.interface :
        endpoint.vpc_endpoint_type == "Interface" && endpoint.private_dns_enabled &&
        endpoint.subnet_ids == toset([aws_subnet.private["us-east-2a"].id]) &&
        endpoint.security_group_ids == toset([aws_security_group.endpoints.id])
      ])
    )
    error_message = "Exactly ECR API, ECR Docker and Logs endpoints must use the selected one-zone private subnet and endpoint SG."
  }

  assert {
    condition = alltrue([for service, endpoint in aws_vpc_endpoint.interface :
      endpoint.service_name == "com.amazonaws.us-east-2.${service}"
    ])
    error_message = "Endpoint service names must match the configured AWS region."
  }

  assert {
    condition = alltrue([for az, rule in aws_vpc_security_group_ingress_rule.endpoint_https :
      rule.ip_protocol == "tcp" && rule.from_port == 443 && rule.to_port == 443 &&
      rule.cidr_ipv4 == aws_subnet.private[az].cidr_block
    ])
    error_message = "Endpoint ingress must permit only HTTPS from private-subnet CIDRs."
  }

  assert {
    condition = (
      aws_vpc_endpoint.s3.vpc_endpoint_type == "Gateway" &&
      aws_vpc_endpoint.s3.route_table_ids == toset([for table in aws_route_table.private : table.id]) &&
      jsondecode(aws_vpc_endpoint.s3.policy).Statement[0].Action == "s3:GetObject" &&
      jsondecode(aws_vpc_endpoint.s3.policy).Statement[0].Resource == "arn:aws:s3:::prod-us-east-2-starport-layer-bucket/*"
    )
    error_message = "S3 endpoint must attach to every private route table and allow only regional ECR-layer downloads."
  }

  assert {
    condition = (
      aws_route.public_default.destination_cidr_block == "0.0.0.0/0" &&
      aws_route.public_default.route_table_id == aws_route_table.public.id &&
      aws_route.public_default.gateway_id == aws_internet_gateway.this.id &&
      alltrue([for az, association in aws_route_table_association.private :
        association.subnet_id == aws_subnet.private[az].id &&
        association.route_table_id == aws_route_table.private[az].id
      ])
    )
    error_message = "Only public subnets use the internet route; private subnets must have their own route tables."
  }

  assert {
    condition     = length(aws_default_security_group.this.ingress) == 0 && length(aws_default_security_group.this.egress) == 0
    error_message = "The VPC default security group must have no allow rules."
  }
}

run "select_second_endpoint_zone" {
  command = apply
  module { source = "./modules/network" }
  variables { endpoint_availability_zone = "us-east-2b" }

  assert {
    condition = alltrue([for endpoint in aws_vpc_endpoint.interface :
      endpoint.subnet_ids == toset([aws_subnet.private["us-east-2b"].id])
    ])
    error_message = "All endpoint ENIs must follow the explicitly selected AZ."
  }
}

run "smallest_supported_vpc" {
  command = apply
  module { source = "./modules/network" }
  variables { vpc_cidr = "10.42.0.0/24" }

  assert {
    condition = (
      aws_subnet.public["us-east-2a"].cidr_block == "10.42.0.0/28" &&
      aws_subnet.private["us-east-2a"].cidr_block == "10.42.0.128/28"
    )
    error_message = "The /24 boundary must produce valid separate /28 subnets."
  }
}

run "reject_host_bits" {
  command = plan
  module { source = "./modules/network" }
  variables { vpc_cidr = "10.42.1.0/16" }
  expect_failures = [var.vpc_cidr]
}

run "reject_small_cidr" {
  command = plan
  module { source = "./modules/network" }
  variables { vpc_cidr = "10.42.0.0/25" }
  expect_failures = [var.vpc_cidr]
}

run "reject_duplicate_zones" {
  command = plan
  module { source = "./modules/network" }
  variables { availability_zones = ["us-east-2a", "us-east-2a"] }
  expect_failures = [var.availability_zones]
}

run "reject_endpoint_outside_vpc_zones" {
  command = plan
  module { source = "./modules/network" }
  variables { endpoint_availability_zone = "us-east-2c" }
  expect_failures = [var.endpoint_availability_zone]
}

run "reject_wrong_region_zone" {
  command = plan
  module { source = "./modules/network" }
  variables { availability_zones = ["us-east-2a", "us-west-2b"] }
  expect_failures = [var.availability_zones]
}
