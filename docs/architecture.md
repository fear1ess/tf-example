# Architecture and trade-offs

## Target

One containerized application on ECS Fargate, with shared configuration and dev/stage/prod input files. Reusable Terraform modules separate network lifecycle from service lifecycle. The `terrafform/` root composes the modules; `envs/*.tfvars` selects names, tags and address space. Environment-specific state is configured separately; a variable file does not provide state isolation.

## Current implementation

The network module defines a VPC, two public/private subnet pairs by default, public internet routing, private route tables with no internet default route, one-zone ECR/Logs interface endpoints and a restrictive S3 gateway endpoint. Network outputs reference real resources; ECS outputs are still placeholders. Eight mock-provider tests exercise the network without AWS credentials. No real AWS plan/apply has run and no resources have been provisioned. Real image pulls, DNS, AZ/service availability and connectivity still need sandbox verification.

## Decisions to implement and explain

| Area | Proposed direction | Decision still needed |
| --- | --- | --- |
| Runtime | ECS Fargate | Task CPU/memory, health check, image and rollout settings |
| Network | Two AZs of subnets; ECR/Logs interface endpoints in one selected AZ; S3 gateway endpoint; no NAT | Single-AZ failure dependency and cross-AZ cost accepted for demo; measure real cost, add multi-AZ endpoints for HA |
| Ingress | HTTPS ALB, service accepts only ALB traffic | Domain, certificate and restricted demo access |
| Identity | Distinct execution and application task roles | Resource-scoped policies and exact trust relationships |
| Images | ECR or reviewed external image, digest pinned | Build ownership, vulnerability scan, image update process |
| Observability | CloudWatch logs with finite retention | Dashboard, alert thresholds, failure and recovery exercise |
| State | Separate state per environment (local scaffold backend, remote before real use) | S3 encryption, versioning, locking and bootstrap ownership |
| Delivery | Credential-free validation first | OIDC trust restricted to repository/ref/environment; reviewed plans |

AWS accounts and environments in this demo are not customer tenants. Network separation alone does not establish a tenant-isolation design. This project does not implement a compliance framework.

## Before deployment

Choose a sandbox account, review the complete plan, estimate ALB/Fargate/egress/logging costs, and write a teardown procedure. Do not connect validation jobs to AWS. Record actual outcomes only after implementation and testing.

## Network contract

The module supports canonical IPv4 VPC CIDRs from /16 through /24, splitting the network into 16 equal slots. Two to four distinct standard AZ names are accepted. In input order, public subnets occupy slots 0-3 and private subnets slots 8-11. Preserve AZ ordering after a real deployment to avoid CIDR replacement. AZ and service availability are not queried during offline tests.

Interface endpoint ingress is limited to private-subnet CIDRs on TCP 443. Responses are stateful; the endpoint SG has no outbound allow rule. Endpoint API policies retain AWS defaults and do not replace IAM authorization; scope future execution/task roles to the required repositories and log groups. The S3 endpoint policy is intentionally restricted to the regional ECR layer bucket, so it is not general application S3 access. Future task egress must explicitly allow endpoint HTTPS and the S3 managed prefix list.

No NAT Gateway or private internet default route exists. General internet access, Secrets Manager, additional APIs and other services are outside the current connectivity contract. Public-subnet routes are for the planned ALB. Flow logs remain TODO. All example environment files intentionally share the single-endpoint-AZ demo topology.
