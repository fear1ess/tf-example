# Terraform configuration

Shared root configuration for dev, stage and prod. Select inputs with `envs/<environment>.tfvars` and configure a distinct backend for each environment. The network module now defines VPC/subnets, routing, single-AZ ECR/Logs interface endpoints and an S3 gateway endpoint. ECS remains a scaffold. No real AWS plan/apply has run.

Dev backend configuration lives in `state/dev.hcl`. Actual state files remain Git-ignored. See the [project README](../README.md#select-an-environment) for init and environment-selection commands.

## Regenerate documentation

Using terraform-docs 0.25.1 or newer, run from the repository root:

```sh
terraform-docs --config terrafform/.terraform-docs.yml terrafform/
```

This updates the generated sections below and in both module READMEs. It reads configuration declarations, not resource output values or Terraform state. Keep manual notes outside the generated markers. Run `terraform -chdir=terrafform test` after initialization for the eight AWS-mocked network cases; they create no real resources.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | ~> 1.14.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_ecs_service"></a> [ecs\_service](#module\_ecs\_service) | ./modules/ecs-service | n/a |
| <a name="module_network"></a> [network](#module\_network) | ./modules/network | n/a |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_availability_zones"></a> [availability\_zones](#input\_availability\_zones) | At least two distinct zones in aws\_region; verify availability before deployment. | `list(string)` | <pre>[<br/>  "us-east-2a",<br/>  "us-east-2b"<br/>]</pre> | no |
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | AWS region selected for the example environment. | `string` | `"us-east-2"` | no |
| <a name="input_container_image"></a> [container\_image](#input\_container\_image) | Application image reference. Select and pin a reviewed image digest before deployment. | `string` | n/a | yes |
| <a name="input_container_port"></a> [container\_port](#input\_container\_port) | Port exposed by the application container. | `number` | `8080` | no |
| <a name="input_desired_count"></a> [desired\_count](#input\_desired\_count) | Number of tasks; zero by default until deployment is deliberately configured. | `number` | `0` | no |
| <a name="input_endpoint_availability_zone"></a> [endpoint\_availability\_zone](#input\_endpoint\_availability\_zone) | One of availability\_zones hosting ECR and Logs interface endpoints; not highly available. | `string` | `"us-east-2a"` | no |
| <a name="input_environment"></a> [environment](#input\_environment) | Environment selected explicitly through envs/<environment>.tfvars. | `string` | n/a | yes |
| <a name="input_project_name"></a> [project\_name](#input\_project\_name) | Short prefix used for resource names and tags. | `string` | `"tf-example"` | no |
| <a name="input_vpc_cidr"></a> [vpc\_cidr](#input\_vpc\_cidr) | IPv4 address space for the example VPC. | `string` | `"10.42.0.0/16"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_implementation_status"></a> [implementation\_status](#output\_implementation\_status) | Implementation status, not a deployment confirmation. |
| <a name="output_interface_endpoint_ids"></a> [interface\_endpoint\_ids](#output\_interface\_endpoint\_ids) | ECR and CloudWatch Logs interface endpoints in the selected single AZ. |
| <a name="output_service_name"></a> [service\_name](#output\_service\_name) | Will be populated when the ECS service module is implemented. |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | VPC ID after applying the network configuration. |
<!-- END_TF_DOCS -->
