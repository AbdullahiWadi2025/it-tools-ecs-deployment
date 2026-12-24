# Infrastructure as Code & CI/CD Pipeline

This document reflects the **actual** Terraform modules under `infra/` and GitHub Actions workflows under `.github/workflows/`.

---

## 1. Infrastructure as Code (Terraform)

### Tooling & Versions
- **Terraform:** `>= 1.10.0` (pinned to `1.11.4` in GitHub Actions)
- **AWS Provider:** `hashicorp/aws` `6.55.0` (multi-platform lockfiles committed in `infra/`, `infra/bootstrap/`, and `infra/examples/static-spa/`)
- **Default Tags:** Applied globally in `infra/provider.tf` (`Project`, `Environment`, `Owner`, `ManagedBy = "terraform"`, `CostCenter`)

### Module Structure

| Path | Responsibility | Deployed in Live `dev`? |
| --- | --- | --- |
| `infra/bootstrap/` | One-time S3 state bucket, GitHub OIDC provider, 4 IAM CI roles (`ecr-push`, `ecs-deploy`, `tf-plan`, `tf-apply`), optional `tf-destroy` role and permissions boundary | Yes (applied locally from admin CLI) |
| `infra/modules/vpc/` | 2-AZ VPC, public/private subnets, IGW, NAT Gateway(s), route tables, default SG lockdown, S3 Gateway VPC Endpoint, optional VPC Flow Logs | Yes (Flow Logs off) |
| `infra/modules/ecr/` | Private ECR repo (`IMMUTABLE`, `scan_on_push = true`), optional KMS, lifecycle policy (keep 15, expire untagged 7d) | Yes (`AES256`) |
| `infra/modules/acm/` | DNS-validated ACM certificate scoped to `var.domain_name` + validation waiter | Yes (`app.provisionglobal.org`) |
| `infra/modules/alb/` | Public ALB, TLS 1.3 HTTPS listener, HTTP→HTTPS `301`, target group, optional access logs S3 bucket & WAFv2 | Yes (logs & WAF off) |
| `infra/modules/ecs/` | ECS cluster, CloudWatch log group, task execution role, task definition (`tmp-init` + hardened `nginx`), Fargate service with circuit breaker, optional CPU autoscaling | Yes (Insights & autoscaling off) |
| `infra/modules/observability/` | SNS topic + source-account policy, email subscription, 5 CloudWatch alarms, optional AWS Budget | Yes (Budget `$90/mo`) |
| `infra/modules/static_spa/` | Optional S3 + CloudFront SPA hosting alternative | **No** (alternative module only) |

### Remote State Storage & Locking
- Configured as a partial backend block (`backend "s3" {}`) in `infra/provider.tf`.
- Backend parameters are passed dynamically at `terraform init` time (via `-backend-config=` flags in CI or a gitignored `backend.hcl` locally):
  - `bucket = <TF_STATE_BUCKET>`
  - `key = <TF_STATE_KEY_PREFIX>/<env>/terraform.tfstate` (e.g., `it-tools/dev/terraform.tfstate`)
  - `region = us-west-1`
  - `encrypt = true`
  - `use_lockfile = true` (**native Terraform S3 locking** — no DynamoDB table required)
- **Honest note:** `infra/bootstrap/` state is currently stored **locally** on the operator's Mac (not in S3) because bootstrap creates the S3 state bucket itself. Back up that state file securely off-repo and never commit it.

### Client-Specific Config Delivery (Without Committing Secrets)
Real `*.tfvars` files (containing domain and alert email) are gitignored. In CI, `terraform.yml` and `terraform-destroy.yml` resolve variable files in this order:
1. Optional validated `tfvars_file` input (`^envs/[A-Za-z0-9._-]+\.tfvars$`, rejecting `..` and missing files).
2. Committed `infra/envs/<environment>.tfvars` if present.
3. Fallback to repository secret `TFVARS_B64`, decoded to `/tmp/ci-env.tfvars` with `umask 077` and deleted in an `if: always()` cleanup step.

### How to Recreate Infrastructure From Scratch
1. Run `infra/bootstrap/` locally with an admin IAM identity (creating S3 state bucket, OIDC provider, and 4 IAM roles with verified immutable GitHub `sub` prefix).
2. Create the one-time AWS service-linked roles for ELB and ECS (`elasticloadbalancing.amazonaws.com` and `ecs.amazonaws.com`) if the account is brand new.
3. Set GitHub repository variables (`AWS_REGION`, `TF_STATE_BUCKET`, `TF_STATE_KEY_PREFIX`, `ECR_REPOSITORY`, `ECS_CLUSTER`, `ECS_SERVICE`, `TASK_FAMILY`, `CONTAINER_NAME`, `HEALTH_URL`, and the 4 `AWS_ROLE_*_ARN` variables), create the `dev` GitHub Environment, and upload `TFVARS_B64`.
4. Dispatch `terraform.yml` with `environment=dev` and `bootstrap_ecr_only=true` (creates ECR before first image push).
5. Dispatch `build-push.yml` on `main` (builds and pushes immutable `${GITHUB_SHA}` image).
6. Request the ACM certificate resource (`-target=module.acm.aws_acm_certificate.main`) to obtain its DNS validation `CNAME` without hitting the workflow's 20-minute timeout. Add the validation `CNAME` in DNS and wait for propagation.
7. Dispatch `terraform.yml` with `environment=dev` and `bootstrap_ecr_only=false` to provision the full stack.
8. Add DNS Record #2 (`CNAME app -> <alb_dns_name>`) and confirm the SNS subscription email.
9. Run `deploy.yml` (if needed to align the service with the latest task definition revision) and verify `/health`, `/`, and `/assets/missing.js`.

### How Changes Are Planned & Applied Safely
- **Pull requests touching `infra/**`:** Credential-free `terraform fmt -check -recursive`, `terraform init -backend=false -lockfile=readonly`, and `terraform validate` only.
- **Pushes to `main` touching `infra/**`:** Runs `validate`, then read-only `terraform plan -lock=false -out=tfplan` using `tf-plan`, posts a **redacted resource-address-only summary** (no raw attribute values) to `GITHUB_STEP_SUMMARY`, and uploads `tfplan` with `retention-days: 1`.
- **Manual `workflow_dispatch` on `main`:** Runs `apply` inside GitHub Environment `dev` (or `production` for `prod`) using `tf-apply`.
- **ECS drift protection:** `aws_ecs_service.frontend` sets `lifecycle { ignore_changes = [task_definition, desired_count] }`, preventing Terraform runs from reverting CI-driven image rollouts or future autoscaling changes.
- **Contract tests:** `infra/tests/contract.tftest.hcl` exists for offline Terraform contract testing.

---

## 2. CI/CD Pipeline (GitHub Actions)

All third-party actions are pinned to **full commit SHAs**, set `persist-credentials: false`, enforce explicit `permissions`, `concurrency` groups, and `timeout-minutes`.

| Workflow File | Trigger | Auth Role | What It Actually Does |
| --- | --- | --- | --- |
| `.github/workflows/ci.yml` | PR & push to `main` | None | App: `pnpm install --frozen-lockfile`, `lint`, `typecheck`, `test:unit:run`, `VITE_VERCEL_ENV=production pnpm build`. Infra: `terraform fmt -check -recursive`, `init -backend=false`, `validate`. |
| `.github/workflows/build-push.yml` | Push to `main` (`app/**`, `Dockerfile`, `nginx.conf`, `.dockerignore`, workflow) or `workflow_dispatch` | `AWS_ROLE_ECR_PUSH_ARN` | Builds Docker image tagged strictly with `${GITHUB_SHA}` (no `:latest`), logs into ECR, pushes immutable image. |
| `.github/workflows/deploy.yml` | `workflow_run` after `build-push.yml` succeeds on `main`, or `workflow_dispatch` | `AWS_ROLE_ECS_DEPLOY_ARN` | Rejects empty/`latest` tags; computes registry URI via `aws sts get-caller-identity` (no ECR login step); fetches latest task definition, swaps image URI via `jq`, registers new revision, updates ECS service, runs `aws ecs wait services-stable`, checks `HEALTH_URL` (retries for JSON `"ok"`). |
| `.github/workflows/terraform.yml` | PR, push to `main` (`infra/**`, workflow), or `workflow_dispatch` | `AWS_ROLE_TF_PLAN_ARN` (plan) / `AWS_ROLE_TF_APPLY_ARN` (apply) | PR: validate only. Push: read-only plan (`-lock=false`). Dispatch: optional `bootstrap_ecr_only` (`-target=module.ecr`), plan + redacted summary + `apply -auto-approve tfplan`. |
| `.github/workflows/terraform-destroy.yml` | `workflow_dispatch` only on `main` | `AWS_ROLE_TF_DESTROY_ARN` | Requires typing `DESTROY` verbatim and `destroy` GitHub Environment. Generates `-destroy` plan + redacted summary, then applies destroy. *(Note: `enable_destroy_role = false` in current `dev` bootstrap.)* |

### Honest CI Gap Note
Tools such as **Trivy, Checkov, TFLint, Hadolint, actionlint, and Gitleaks** were executed **locally** during engineering hardening, **not** yet wired as automated jobs inside `.github/workflows/ci.yml`. Adding them to `ci.yml` is listed as a top next improvement in [SECURITY_COST_AND_RELIABILITY.md](SECURITY_COST_AND_RELIABILITY.md#4-prioritized-technical-improvements).

### GitHub OIDC Authentication & Immutable Subject Claim
- No AWS access keys or secret access keys exist in GitHub Secrets.
- Each job requests a short-lived JWT from `token.actions.githubusercontent.com` with `audience = sts.amazonaws.com` and assumes its scoped IAM role via `sts:AssumeRoleWithWebIdentity`.
- This repository has GitHub's **immutable OIDC subject format** enabled (`use_immutable_subject: true`), emitting:
  - Branch jobs (`ecr-push`, `ecs-deploy`, `tf-plan`): `repo:<OWNER>@<OWNER_ID>/<REPO>@<REPO_ID>:ref:refs/heads/main`
  - Environment jobs (`tf-apply`): `repo:<OWNER>@<OWNER_ID>/<REPO>@<REPO_ID>:environment:dev`
- **Important gotcha:** When a GitHub Actions job declares `environment: dev`, GitHub replaces `:ref:refs/heads/main` with `:environment:dev` in the `sub` claim.

### Code Change → Live Deployment Flow
1. Developer opens a PR → `ci.yml` (lint, typecheck, unit tests, build, `terraform fmt/validate`) + `terraform.yml` (`validate` job) run with zero AWS credentials.
2. PR merges to `main`:
   - If `app/**`, `Dockerfile`, or `nginx.conf` changed → `build-push.yml` builds and pushes `:<commit_sha>` to ECR → triggers `deploy.yml` → registers a new ECS task definition revision, rolls out the service, waits for stability, and verifies `https://app.provisionglobal.org/health`.
   - If `infra/**` changed → `terraform.yml` runs a read-only `plan` and publishes a redacted resource summary. An operator reviews it and manually dispatches `terraform.yml` (`apply`) inside the `dev` environment.

### How Deployment Failures Are Detected
- **CI failures:** Non-zero exit codes in lint, typecheck, Vitest, Vite build, or Terraform fmt/validate block PR confidence.
- **Bad container rollouts:**
  - Container `healthCheck` + ALB target group `/health` check catch unhealthy processes.
  - ECS **deployment circuit breaker (`enable = true, rollback = true`)** detects tasks that repeatedly fail to start or stay healthy and automatically marks the deployment failed / rolls back.
  - `deploy.yml` runs `aws ecs wait services-stable`; on failure, its `Print ECS Failure Diagnostics` step logs the rollback task-definition ARN and the latest 10 ECS service events.
  - Post-rollout `Check Application Health` step polls `HEALTH_URL` verifying HTTP `200` and `"ok"`.
- **Live post-deploy failures:** 5 CloudWatch alarms (`UnHealthyHostCount`, ALB `5XX`, Target `5XX`, CPU >80%, Memory >80%) notify the confirmed SNS email topic.

### Verified Deployment Workflow Runs (Audit Trail)
- ECR bootstrap (`bootstrap_ecr_only=true`): [run 51497243583](https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment/actions/runs/51497243583) — passed
- Immutable Docker build & ECR push: [run 51498272171](https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment/actions/runs/51498272171) — passed (1m46s)
- Full `dev` Terraform apply: [run 51501680936](https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment/actions/runs/51501680936) — passed (2m44s)
- Task definition update (`tmp-init`, PRs #2 & #3): [run 51505212865](https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment/actions/runs/51505212865) — passed (29s)
- Live ECS rollout (`deploy.yml`, no ECR login): [run 51505562268](https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment/actions/runs/51505562268) — passed (1m12s) + health check passed
