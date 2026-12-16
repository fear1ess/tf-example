# Build, scan, and ECR publishing

The container workflow builds the public sample once, smoke-tests it, scans the local image with pinned Trivy, and passes that exact image to the ECR publishing job. Private resume HTML is never part of the Docker build context or CI.

## Triggers and gates

- Pull requests: build, smoke test, scan. No AWS credentials, OIDC permission, or publishing.
- Pushes to main, or manual runs on main: the same checks, followed by ECR publishing on success.
- HIGH or CRITICAL vulnerabilities, including unfixed ones, block the scan. Download/database errors also block it. There is no continue-on-error or ignore-unfixed bypass.
- The JSON report is retained for seven days when generated. The scanned image artifact is retained for one day on main only. Its Docker image ID is checked again before authentication/publishing; the publish job never rebuilds it.
- AWS access is scoped to the publish job. OIDC exchanges a main-branch identity for temporary credentials. Do not add static access keys.

Image scanning and Terraform checks are separate workflows; ECR publishing currently depends on container checks only. Publishing does not deploy to ECS. The build uses linux/amd64; a future Fargate task must use the matching architecture.

## AWS setup required before publishing

Use a private ECR repository in a sandbox AWS account. Provision the repository and the GitHub OIDC role separately; this pipeline does not create AWS resources. Enable immutable tags, encryption, and a lifecycle policy for old images. Do not apply lifecycle expiry to images still used by a service or required for rollback.

1. Configure the account's GitHub OIDC provider with audience `sts.amazonaws.com` if it does not already exist.
2. Create a role with [the trust policy template](aws/oidc-trust-policy.json.example), replacing `<AWS_ACCOUNT_ID>`. It trusts only `fear1ess/tf-example` on `main`, not PR identities.
3. Attach [the ECR push policy template](aws/ecr-push-policy.json.example), substituting account, region, and repository name. It permits authentication plus pushing to that repository; it does not allow creating repositories, managing IAM, or deploying ECS.
4. Set GitHub repository Actions variables:

| Variable | Value |
| --- | --- |
| `AWS_REGION` | Region containing the ECR repository, for example `us-east-2` |
| `AWS_ROLE_ARN` | ARN of the OIDC publishing role |
| `ECR_REPOSITORY` | Existing private repository name, for example `tf-example-web` |

These are configuration identifiers, not long-lived credentials. Keep account-specific configuration in GitHub variables and out of tracked examples. Templates target the standard AWS commercial partition.

No AWS account or role has been configured by generating these files. Without the variables, the main-branch publish job fails with an explicit setup message; build and scanning can still run.

## Tags and later deployment

Published images use `sha-<full commit SHA>`, never `latest`. The base image is pinned by digest; the Dockerfile also installs available BusyBox package fixes before switching back to the non-root runtime user. Package repository updates can affect rebuilds. With immutable ECR tags, ECR rejects replacing an existing commit tag; rebuilding can still change image metadata. Promote the existing image or create a new commit rather than turning off immutability for retries. Deliberate base-image updates must be rescanned.

The pushed image reference is written to the workflow summary. For a future ECS deployment, resolve its ECR digest and use the digest-pinned reference in `container_image`; publishing alone does not update a task definition or start tasks.

## Local commands

Install Docker and the Trivy version in `.trivy-version`, then:

```sh
docker build --pull --platform linux/amd64 -t tf-example-web:ci app
bash scripts/check-web.sh --image tf-example-web:ci
bash scripts/scan-image.sh tf-example-web:ci
```

The default local JSON report is ignored under `.tools/reports/`. This local sequence never authenticates to AWS or pushes an image.

References: [AWS ECR push permissions](https://docs.aws.amazon.com/AmazonECR/latest/userguide/image-push-iam.html), [GitHub OIDC with AWS](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws), [Trivy](https://github.com/aquasecurity/trivy).

## Local verification

The public linux/amd64 image built and passed HTTP/health/404/non-root/header smoke checks. The first Trivy run blocked CVE-2026-140044 in three BusyBox-related packages; updating them from 1.37.0-r31 to 1.37.0-r32 produced a passing scan with zero HIGH/CRITICAL findings. Actionlint and ShellCheck passed. ECR authentication/pushing have not been exercised; AWS configuration is still required. These results describe the local run, not a GitHub Actions execution.
