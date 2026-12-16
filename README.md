# Terraform AWS ECS example

A small infrastructure project for a containerized application on AWS. The goal is to make the network, container runtime, IAM boundaries, observability, and delivery decisions easy to inspect and reproduce.

**Status: network configuration and web container implemented; ECS remains a scaffold.** Terraform now defines a VPC, public/private subnets, routing, endpoint security controls, three interface endpoints in one AZ, and an S3 gateway endpoint. Eight AWS-mocked network tests run in the Terraform workflow. No real AWS plan or apply has been run; nothing is deployed. The image build/scan/ECR workflow is separate and publishing still requires AWS setup.

## CV webpage container

The container serves static HTML on port 8080 as a non-root user, with a `/healthz` endpoint. The committed image contains a generic placeholder only. A separate local Compose override mounts a private resume file read-only, without copying it into the image or repository.

```mermaid
flowchart LR
    subgraph Local["Local preview"]
        Browser["Browser"] --> Port["127.0.0.1:8080"]
        Port --> Web["NGINX container<br/>non-root, read-only filesystem"]
        Web --> Health["/healthz"]
        Sample["Generic page in image"] -->|"default content"| Web
        Resume["Private resume HTML<br/>outside Git"] -.->|"optional read-only bind mount"| Web
        Env["Ignored .env<br/>file path only"] -.->|"configures resume override"| Resume
    end
```

The resume override replaces the sample page at runtime. It does not add the resume to an image layer or send it to CI.

With Docker running, preview the public placeholder:

```sh
docker compose up --build -d
# Open http://localhost:8080
docker compose down
```

For your own resume, put an absolute file path into a private, ignored `.env` file:

```text
RESUME_HTML=/absolute/path/to/private/resume.html
```

Then use the override:

```sh
docker compose -f compose.yml -f compose.resume.yml up --build -d
# Open http://localhost:8080
docker compose -f compose.yml -f compose.resume.yml down
```

The published port binds to `127.0.0.1` only. `robots.txt` and noindex headers discourage indexing but are not authentication. No public resume hosting is configured. The image pipeline publishes only the generic sample to private ECR after AWS setup. The mount expects a self-contained HTML file with inline styles; separate assets are not mounted.

Run `bash scripts/check-web.sh` to build and smoke-test the generic page. This requires a running Docker engine and access to the public base-image registry. The base image is pinned by digest; review and rescan deliberate base-image updates. For ECS, a local host bind mount is not portable: decide how to deliver reviewed private/public content separately before deploying an actual resume.

## Image pipeline

Pull requests build the public sample, smoke-test it, and scan with Trivy. Successful main-branch runs can push the **same scanned image** to private ECR through AWS OIDC. HIGH/CRITICAL vulnerabilities or scanner errors block publishing. Tags use the full commit SHA.

```mermaid
flowchart TD
    Trigger["Pull request, push to main,<br/>or manual run"] --> Build["Build public image once<br/>linux/amd64"]
    Build --> Smoke["Smoke tests<br/>page, health, 404, user, headers"]
    Smoke --> Scan["Trivy image scan"]
    Scan -.-> Report["JSON report artifact<br/>when generated"]
    Scan --> Gate{"Scan passed with no<br/>HIGH or CRITICAL findings?"}
    Gate -->|"No, or scan error"| Stop["Fail job<br/>no image publication"]
    Gate -->|"Yes"| Main{"Non-PR run<br/>on main?"}
    Main -->|"No"| Done["Checks complete<br/>no AWS access"]
    Main -->|"Yes"| Archive["Export scanned image<br/>as workflow artifact"]
    subgraph Publish["Publish job: AWS setup required"]
        Archive --> Verify["Load image<br/>verify original image ID"]
        Verify --> OIDC["GitHub OIDC<br/>assume ECR push role"]
        OIDC --> ECR["Push to private ECR<br/>tag: sha-full-commit-SHA"]
    end
```

Build or smoke-test failures also stop publication. Terraform formatting, validation, and TFLint run in a separate workflow; ECR publication currently depends on container checks only. Publishing an image does not deploy an ECS service.

Set `AWS_REGION`, `AWS_ROLE_ARN`, and `ECR_REPOSITORY` in GitHub Actions variables after creating the repository and OIDC role. See [pipeline setup and IAM templates](docs/image-pipeline.md). The pipeline does not create AWS resources or deploy ECS. Source changes have not been pushed by this setup.

## Planned architecture

```mermaid
flowchart LR
    Client["Client"] --> ALB
    subgraph VPC["VPC: network defined, not deployed"]
        ALB["Future HTTPS load balancer<br/>public subnets across two AZs"] --> Tasks["Future ECS Fargate tasks<br/>private subnets across two AZs"]
        subgraph EndpointAZ["Interface endpoints: us-east-2a only"]
            ECRVPCE["ECR API and Docker endpoints"]
            LogsVPCE["CloudWatch Logs endpoint"]
        end
        Tasks -.->|"HTTPS"| ECRVPCE
        Tasks -.->|"HTTPS"| LogsVPCE
        Tasks -.->|"private route tables"| S3VPCE["S3 gateway endpoint<br/>regional ECR image layers only"]
    end
    ECRVPCE -.-> Registry["Private ECR"]
    LogsVPCE -.-> Logs["CloudWatch Logs"]
    S3VPCE -.-> Layers["S3 image-layer bucket"]
    TF["Shared Terraform configuration"] -.->|"network resources implemented"| VPC
```

The network configuration is implemented; the ALB, ECS service and application IAM roles are still planned. See [architecture](docs/architecture.md).

### Endpoint-only private access

- `ecr.api`, `ecr.dkr`, and `logs` interface endpoints each have one ENI in `endpoint_availability_zone`, currently `us-east-2a` in all example environments.
- An S3 gateway endpoint attaches to both private route tables. Its policy permits only downloads from the region's ECR image-layer bucket.
- VPC DNS support and hostnames are enabled, and interface endpoints use private DNS. Endpoint security groups accept TCP 443 only from private-subnet CIDRs. The default VPC security group has no allow rules.
- Private subnets have no internet default route, NAT Gateway, or automatic public IP assignment. Tasks will need explicit egress rules for endpoint HTTPS and the S3 prefix list when ECS is implemented.
- Public subnets have an internet-gateway route for future public ingress. They do not make private tasks internet-accessible.

**Single-zone trade-off:** subnets span two AZs, but the interface endpoints do not. Losing the selected endpoint AZ disrupts ECR/Logs access; tasks in the other AZ can incur cross-AZ transfer charges. This is a cost-conscious demo choice, including in the file named `prod.tfvars`, not a highly available production design. Endpoint hours are billable after a real apply even when `desired_count = 0`. Add endpoint ENIs in each workload AZ before requiring high availability.

The static page can use this restricted AWS-only access. External APIs, runtime package downloads, secrets, or other AWS services would need separately designed connectivity and permissions. Build-time pulls and package updates happen on the CI runner, outside these private subnets.

## Layout

```text
terrafform/                 Shared root module for every environment
terrafform/envs/            Public dev/stage/prod .tfvars examples
terrafform/state/dev.hcl    Dev backend configuration; actual state is ignored
terrafform/modules/network/ Implemented VPC, routing and VPC endpoints
terrafform/modules/ecs-service/ Container service interface and TODOs
terrafform/tests/           Mock-provider network tests; no AWS access
app/                    Public sample page, Dockerfile and NGINX configuration
compose.yml             Localhost-only public preview
compose.resume.yml      Optional private resume mount
scripts/check.sh       Formatting, initialization, and validation
.github/workflows/     Terraform checks and build/scan/ECR image pipeline
docs/                  Architecture, decisions, implementation checklist
```

## Local checks

Use Terraform 1.14.3 and TFLint 0.66.0, pinned in `.terraform-version` and `.tflint-version`. Install TFLint using the [official installation instructions](https://github.com/terraform-linters/tflint#installation).

```sh
terraform version
tflint --version
bash scripts/check.sh
```

Checks initialize modules, validate Terraform, run eight mocked network tests, and run TFLint against dev/stage/prod inputs and each reusable module. They download the AWS provider and the pinned AWS lint ruleset, requiring access to the Terraform registry and GitHub. They require no AWS credentials and create no real resources. Terraform test plan/apply operations use a mock AWS provider, not the AWS APIs. Review and commit the generated provider lock file with the configuration; CI uses it read-only.

When adding or updating providers or their version constraints, refresh the lock file for both developer and CI platforms:

```sh
terraform -chdir=terrafform providers lock \
  -platform=darwin_arm64 \
  -platform=linux_amd64 \
  -platform=linux_arm64
```

Commit the resulting `.terraform.lock.hcl` changes. Platform-specific package hashes let read-only CI initialization and subsequent validation verify the installed provider. Keep CI's `-lockfile=readonly` setting; do not bypass checksum verification to resolve a platform mismatch.

Run linting alone with `bash scripts/lint.sh`. Terraform recommended rules and AWS rules are enabled. Only unused inputs in the unfinished ECS module are temporarily exempt from the unused-declarations rule. The network module and root retain the full recommended rules. TFLint is not a security scanner. Downloaded lint plugins live in ignored `.tools/`.

To format changes:

```sh
terraform fmt -recursive
```

Environment inputs live in `terrafform/envs/dev.tfvars`, `stage.tfvars`, and `prod.tfvars`. These are public demonstration inputs with placeholder images; their names do not indicate deployed or production-ready infrastructure. They are explicitly allowed in Git. Other local `*.tfvars`, state, plan files, and `.terraform/` are ignored. Never put credentials, customer data, or employer code in these files.

## Select an environment

Every environment uses the same root configuration and modules. The `environment` variable controls resource prefixes and tags; each input file also supplies its own CIDR. Terraform does not automatically load files in `envs/`.

See the [generated Terraform reference](terrafform/README.md) for requirements, modules, inputs and outputs, plus regeneration instructions.

```mermaid
flowchart LR
    Dev["envs/dev.tfvars"] --> Select["Explicit -var-file selection"]
    Stage["envs/stage.tfvars"] --> Select
    Prod["envs/prod.tfvars"] --> Select
    Select --> Root["Shared terrafform/ root"]
    Root --> Network["modules/network<br/>VPC, routing, endpoints"]
    Root --> Service["modules/ecs-service<br/>resource TODOs"]
    Backend["Explicit backend config<br/>state/dev.hcl for dev"] --> State["Separate dev, stage, or prod state"]
    Root -.->|"uses configured backend"| State
```

Selecting a variable file and selecting the matching backend are separate steps. The diagram does not imply automatic state isolation or deployed AWS resources.

For a future real deployment, review the billable network resources and complete the application configuration first. Initialize with an environment-specific state path and explicitly select the matching input file:

```sh
# Future deployment workflow; these commands are not part of validation CI.
terraform -chdir=terrafform init -reconfigure -backend-config=state/dev.hcl
terraform -chdir=terrafform plan -var-file=envs/dev.tfvars
```

`state/dev.hcl` configures the local backend to store dev state at `terrafform/state/dev.tfstate`. The HCL file is configuration only; it contains no resource state or credentials. Actual `.tfstate` files remain ignored.

For stage or prod, create a matching backend HCL file with a distinct state path and change **both** the backend config and the variable file. Variable files alone do not isolate state. Run environments sequentially in this local checkout, reinitializing when switching; do not share a working directory between concurrent runs. Before actual multi-environment use, replace the local backend with separately bootstrapped remote state and a distinct backend key/account per environment. These state files remain private.


## Implementation progress

The current milestone is **network code and a locally tested container**. AWS provisioning, ECR publication and ECS deployment have not been executed. Workflow files are configured locally; their presence does not establish a successful GitHub Actions run.

### Completed

| Area | Implemented | Verification and remaining boundary |
| --- | --- | --- |
| Terraform layout | Shared root, reusable network/ECS module interfaces, dev/stage/prod variable files and a dev local-backend configuration | Formatting and validation pass. Separate remote state and stage/prod backend configurations remain to be added. |
| Network | VPC, public/private subnet pairs across two AZs, public internet routing and private route tables without NAT or an internet default route | Eight mocked tests pass, including subnet allocation, routing associations and invalid CIDR/AZ inputs. Real AWS connectivity is not yet verified. |
| Private AWS access | ECR API, ECR Docker and CloudWatch Logs interface endpoints in one selected AZ; S3 gateway endpoint for both private route tables | Tests cover private DNS settings, endpoint placement, HTTPS ingress boundaries and the ECR-layer-only S3 policy. Single-zone availability remains a deliberate demo limitation. |
| Web container | Non-root NGINX serving a generic static page, health endpoint, read-only filesystem settings and response headers | Local image build and page/health/404/non-root/header smoke tests pass. The actual resume stays outside Git and is mounted only for local preview. |
| Image security | Digest-pinned base image, BusyBox security updates and a blocking Trivy vulnerability gate | The patched local image passed with zero HIGH/CRITICAL findings at the time of scanning. Future builds must be rescanned. |
| CI configuration | Terraform validation/mock tests/TFLint, plus image build/smoke test/scan and main-only ECR publishing through OIDC | Actionlint and ShellCheck pass. The publish job transfers and verifies the scanned image instead of rebuilding it. AWS role/repository setup and a real workflow run remain outstanding. |
| Documentation | Architecture diagrams, environment/state instructions, generated Terraform root/module references and IAM policy templates | Generated documentation is reproducible. Templates still require account-specific configuration outside tracked files. |

### Next milestones

1. **Implement the ECS service module.** Create the cluster, task definition, service and CloudWatch log group. Separate execution-role permissions from application permissions, define CPU/memory and image-digest inputs, disable task public IPs, and add health checks and deployment rollback. Add explicit task egress to the interface endpoint security group and S3 prefix list. Replace placeholder outputs, remove the ECS lint exemption, and add mocked tests for these controls.
2. **Complete the ECR publishing prerequisites.** Define or separately provision a private ECR repository with immutable tags and image retention. Create the repository/branch-scoped GitHub OIDC role, then set `AWS_REGION`, `AWS_ROLE_ARN` and `ECR_REPOSITORY`. Verify a real build/scan/publish run before using its digest-pinned image in ECS.
3. **Add website ingress.** Implement an ALB, target group and listener, then configure the domain/TLS certificate and limited demo access. Allow task ingress only from the ALB security group. Decide separately whether any resume content should be publicly accessible; the current private local mount is not an ECS content-delivery mechanism.
4. **Prepare deployment state and operational controls.** Bootstrap protected remote state with locking, encryption and distinct environment keys/accounts. Add infrastructure scanning, network flow logs and useful service alarms. Extend interface endpoints to each workload AZ before requiring high availability.
5. **Verify the complete path in a sandbox.** Review the real plan and cost estimate, then deploy deliberately. Check private ECR image pulls, DNS, logs, application health, HTTPS and failed-rollout recovery. Record actual results, destroy the demo and confirm no billable resources remain. Mock tests do not prove live network reachability or deployment success.

The detailed acceptance criteria are in [the implementation checklist](docs/implementation.md). An ECS deployment workflow is not implemented yet. Each milestone should update this progress section with what was implemented and how it was actually verified.

## Scope and provenance

This is a personal demonstration in development, not evidence of previous production work. The initial scaffold was prepared with AI assistance and requires human implementation and review. Record completed work, trade-offs, and actual test results as the project develops. No SOC 2 compliance, customer-tenant isolation, or production-readiness claim is made.
