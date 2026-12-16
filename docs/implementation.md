# Implementation checklist

Work in small changes that can each be explained and reviewed.

## 1. Network

- [x] Create VPC, explicit subnets, routes, associations and internet gateway.
- [x] Validate subnet sizes, CIDR boundaries, overlap and AZ selection.
- [x] Choose private-task egress and document its cost/reliability trade-off.
- [x] Replace null/empty outputs with resource references.
- [x] Add Terraform tests for topology and invalid network inputs.

- [ ] Add network flow logs.
- [ ] Verify real DNS, endpoint availability, image pulls and logging in a sandbox.
- [ ] Expand endpoint AZ coverage before using the design for high availability.

## 2. Container service

- [ ] Create cluster, log group, task definition and Fargate service.
- [ ] Add separate execution/task roles with only required permissions.
- [ ] Add security groups with ALB-to-service access; define egress explicitly.
- [ ] Add CPU/memory inputs, health checks, deployment rollback and image-digest validation.
- [ ] Replace placeholder outputs and reject null/empty networking inputs.
- [ ] Remove the module-only TFLint unused-declarations exemption once resources use the inputs.
- [ ] Add mocked Terraform tests for IAM, no public task IPs and logging.

## 3. Application and ingress

- [ ] Select a minimal application, explain ownership and pin the image digest.
- [ ] Implement ALB, target group, TLS and limited demo access.
- [ ] Build/publish the image only if this repository owns the application.

## 4. Delivery and evidence

- [x] Pin GitHub Actions to resolved commit SHAs and enable dependency update checks.
- [x] Add a blocking Trivy image vulnerability scan and a JSON report.
- [ ] Add infrastructure scanning and document any justified exceptions.
- [ ] Replace the local backend with remote state, using separate keys/accounts per environment and access restrictions.
- [ ] Verify switching env tfvars also selects the matching backend; check CIDRs and naming in each plan.
- [x] Configure main-only OIDC authentication in the ECR publishing workflow.
- [ ] Provision the ECR repository/OIDC role and set GitHub variables; no AWS setup has been executed.
- [ ] Add separate ECS deployment authentication when that workflow is implemented.
- [ ] Manually review a plan in a sandbox account.
- [ ] Record a successful deployment, health check, logs, failed rollout and recovery.
- [ ] Destroy the environment and verify no billable resources remain.
- [ ] Update README status with completed work and honest limitations.

The Terraform workflow checks formatting, configuration, eight mocked network cases and TFLint rules. The separate image workflow adds build, smoke tests, Trivy, and ECR publishing after AWS setup. ECS deployment, infrastructure security scanning and real operational validation remain roadmap items.
