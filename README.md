# IT Tools Frontend Deployment on AWS ECS

This project deploys the containerized **IT Tools** frontend application (**Vue 3 + Vite 4 + Nginx**, 86 developer utility tools, upstream **GNU GPLv3**) on AWS using Terraform, Docker, Amazon ECS Fargate, and GitHub Actions.

The infrastructure is organized into reusable Terraform modules. The application runs on Amazon ECS Fargate behind an Application Load Balancer (ALB). Docker images are stored in Amazon ECR (with `scan_on_push = true` enabled), and GitHub Actions automates CI checks, container builds, ECS deployments, and Terraform workflows using OpenID Connect (OIDC). HTTPS is provided through AWS Certificate Manager (ACM), and Amazon CloudWatch collects container logs streamed from Nginx (`/dev/stdout` and `/dev/stderr`).

---

# Architecture Diagram

<p align="center">
  <img src="docs/architecture-diagram..png" alt="AWS Architecture Diagram" width="100%">
</p>

> **Diagram notes:** The committed image filename intentionally has a double dot (`docs/architecture-diagram..png`). The diagram depicts two ECS tasks for high availability, while the current **dev** Terraform defaults run `desired_count = 1` (`256` CPU / `512` MiB memory). See [Dev vs Production Sizing](#dev-vs-production-sizing).

The architecture consists of a custom Amazon VPC in **`us-west-1`** with public and private subnets across two Availability Zones:

- Users access the application using a custom domain. An external DNS provider points the domain to the Application Load Balancer.
- The ALB terminates HTTPS using ACM (validated via `aws_acm_certificate_validation`) and forwards traffic to ECS Fargate tasks in private subnets.
- ECS tasks pull Docker images from Amazon ECR and stream Nginx logs to Amazon CloudWatch. Outbound internet access is provided through a single NAT Gateway.
- Terraform stores remote state in Amazon S3 with encryption enabled (`encrypt = true`) and native S3 state locking (`use_lockfile = true`, Terraform `>= 1.10.0`).

---

# Application Overview

- **Stack:** Vue 3, Vite 4, TypeScript, Naive UI, served as static assets by Nginx (`nginx:1.28-alpine`, pinned by SHA256 digest)
- **Catalog:** 86 browser-based developer and IT utilities (converters, generators, encoders, decoders, formatters, etc.)
- **License:** Upstream IT-Tools is licensed under **GNU GPLv3** — see [LICENSES.md](LICENSES.md) for compliance details
- **Container hardening:** Multi-stage build (`node:22-alpine` pinned by digest → `nginx:1.28-alpine` pinned by digest), `VITE_VERCEL_ENV=production` (excludes demo routes), root-owned read-only static assets, non-root `USER nginx`, unprivileged port `8080`, `STOPSIGNAL SIGQUIT`, `HEALTHCHECK`, root `.dockerignore`, `server_tokens off`, `gzip`, CSP/HSTS/security headers, and `Cache-Control` via `map` (so server-level headers inherit cleanly across all locations).

---

# HTTPS & Health Check

- **Application URL:** `https://tm.awstutorpro.com`
- **Health Endpoint:** `https://tm.awstutorpro.com/health` (returns HTTP `200` JSON `{"status":"ok"}` with `access_log off;`)

<p align="center">
  <img src="docs/https.png" alt="HTTPS Application" width="100%">
</p>

<p align="center">
  <img src="docs/health-check.png" alt="Health Check" width="100%">
</p>

> **Live AWS Status (Unverified without credentials):** Deployment screenshots and URLs reflect prior runs documented in git history. Current live AWS resources, ACM validation status, DNS records, IAM OIDC trust policy, and runtime endpoint health have **not** been independently verified in this environment because no AWS credentials or live API access are present.

---

# GitHub Actions Workflows

All workflows pin actions to full commit SHAs, set `persist-credentials: false` on checkout, define `concurrency` groups, and enforce `timeout-minutes`.

## 1. CI (`.github/workflows/ci.yml`)
Runs on `pull_request` and `push` to `main` (no AWS credentials required):
- **App job:** `pnpm install --frozen-lockfile`, `pnpm lint`, `pnpm typecheck`, `pnpm test:unit:run`, `pnpm build` (with `VITE_VERCEL_ENV=production`) on Node `22` / `pnpm@9.11.0`.
- **Terraform job:** `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate` (Terraform `1.11.4`).

## 2. Build and Push Docker Image (`.github/workflows/build-push.yml`)
Runs on `push` to `main` (path-filtered) and `workflow_dispatch` (guarded to `refs/heads/main`). Authenticates via GitHub OIDC, logs into ECR, and builds/pushes **both** `:${GITHUB_SHA}` and `:latest`.

<p align="center">
  <img src="docs/workflow-build-push.png" alt="Build and Push Docker Image Workflow" width="100%">
</p>

## 3. Deploy to ECS (`.github/workflows/deploy.yml`)
Triggers after **Build and Push Docker Image** succeeds (`head_branch == 'main'` required) or via `workflow_dispatch` on `main`. Forces a new ECS deployment, waits for service stability, and verifies `https://tm.awstutorpro.com/health` with retries and a JSON `"ok"` check.

<p align="center">
  <img src="docs/workflow-deploy-ecs.png" alt="Deploy to ECS Workflow" width="100%">
</p>

## 4. Terraform Deploy (`.github/workflows/terraform.yml`)
- **`pull_request`:** Runs credential-free `terraform fmt -check -recursive`, `terraform init -backend=false`, and `terraform validate` (no `plan` or `apply`).
- **`push` to `main`:** Runs `validate` followed by `terraform plan -out=tfplan` (no `apply`).
- **`workflow_dispatch` on `main`:** Runs `validate` followed by `plan` and `apply`, gated by the **`production`** GitHub environment.

<p align="center">
  <img src="docs/workflow-terraform-deploy.png" alt="Terraform Deploy Workflow" width="100%">
</p>

## 5. Terraform Destroy (`.github/workflows/terraform-destroy.yml`)
Manual `workflow_dispatch` only on `main`. Requires typing `DESTROY` in the `confirm` input, approval on the **`destroy`** GitHub environment, shares the `terraform-infra` concurrency group, and generates a `terraform plan -destroy -out=tfdestroy` plan before applying it.

<p align="center">
  <img src="docs/workflow-terraform-destroy.png" alt="Terraform Destroy Workflow" width="100%">
</p>

---

# Dev vs Production Sizing

| Setting | Dev Default (`infra/modules/ecs/variables.tf`) | Recommended Production Baseline |
| --- | --- | --- |
| `cpu` | `256` (0.25 vCPU) | `512`–`1024` (validate under load) |
| `memory` | `512` MiB | `1024`–`2048` MiB |
| `desired_count` | `1` task | `>= 2` tasks across AZs |
| `log_retention_days` | `7` days | `30`–`90+` days per compliance policy |
| `force_delete` (ECR) | `false` | `false` |

See [AWS_COST_ESTIMATE.md](AWS_COST_ESTIMATE.md) for detailed cost breakdowns.

---

# Local Setup & Validation Commands

## Docker (Local Run)

```bash
docker build -t it-tools-frontend .
docker run --rm -p 8080:8080 it-tools-frontend
curl -fsS http://localhost:8080/health
```

Open `http://localhost:8080` in your browser.

## Local Validation Commands

```bash
# Terraform (no AWS credentials or remote backend required)
terraform fmt -check -recursive infra/
terraform -chdir=infra init -backend=false
terraform -chdir=infra validate

# Static analysis & security checks (when installed)
tflint --recursive --chdir=infra
actionlint
hadolint Dockerfile
trivy config infra/
checkov -d infra/

# Frontend checks
pnpm --dir app install --frozen-lockfile
pnpm --dir app lint
pnpm --dir app typecheck
pnpm --dir app test:unit:run
VITE_VERCEL_ENV=production pnpm --dir app build
```

---

# Project Structure

```text
it-tools-ecs-deployment/
├── .github/workflows/
│   ├── ci.yml
│   ├── build-push.yml
│   ├── deploy.yml
│   ├── terraform.yml
│   └── terraform-destroy.yml
├── app/                              # Upstream IT-Tools (Vue 3 + Vite 4, GNU GPLv3)
├── docs/
│   ├── architecture-diagram..png     # Double-dot filename in git history
│   ├── github-oidc-trust-policy.json
│   ├── health-check.png
│   ├── https.png
│   ├── workflow-build-push.png
│   ├── workflow-deploy-ecs.png
│   ├── workflow-terraform-deploy.png
│   └── workflow-terraform-destroy.png
├── infra/
│   ├── main.tf
│   ├── outputs.tf
│   ├── provider.tf                   # Includes S3 backend block (no separate backend.tf)
│   ├── variables.tf
│   ├── .terraform.lock.hcl
│   └── modules/
│       ├── acm/                      # Certificate + aws_acm_certificate_validation
│       ├── alb/                      # Public ALB, TLS 1.3 HTTPS, HTTP->HTTPS 301
│       ├── ecr/                      # scan_on_push = true, force_delete var (default false)
│       ├── ecs/                      # Fargate cluster/task/service, parameterized region/sizing
│       └── vpc/                      # 2-AZ public/private VPC, 1 NAT GW in us-west-1
├── .dockerignore
├── .gitignore
├── Dockerfile
├── nginx.conf
├── AWS_COST_ESTIMATE.md
├── CLIENT_STARTER_KIT_READINESS.md
├── COMMERCIAL_STARTER_KIT_PLAN.md
├── LICENSES.md
└── README.md
```

---

# Security

- GitHub Actions authenticates to AWS via **OpenID Connect (OIDC)** — no long-lived AWS access keys are stored in GitHub.
- All GitHub Actions are pinned to full commit SHAs with `persist-credentials: false`, least-privilege `permissions`, `concurrency` groups, and `timeout-minutes`.
- Terraform state is stored remotely in Amazon S3 with `encrypt = true` and native S3 locking (`use_lockfile = true`).
- Amazon ECR has **`scan_on_push = true`** enabled (`infra/modules/ecr/main.tf`).
- HTTPS is terminated at the ALB using ACM with TLS 1.3 (`ELBSecurityPolicy-TLS13-1-2-2021-06`) and HTTP→HTTPS 301 redirect.
- ECS tasks run in private subnets behind security groups restricting ingress to the ALB security group on port `8080`.
- Container runs as non-root `USER nginx` with root-owned read-only static assets, `server_tokens off`, and strict HTTP security headers.

---

# Deferred Items (S3 Scope)

The following production hardening items are intentionally **deferred** from the current phase and remain documented for future work:

- Terraform-managed IAM / OIDC bootstrap stack
- Terraform-managed S3 remote state bucket resource (versioning/KMS/public access block)
- AWS Budgets and cost anomaly alerts
- VPC Interface/Gateway endpoints (ECR, Logs, S3) to reduce NAT Gateway data transfer
- CloudWatch alarms, metric filters, dashboards, and SNS notification stacks
- AWS WAF on the ALB
- ALB access-log S3 bucket and logging configuration
- ECS `readonlyRootFilesystem = true` with `/tmp` ephemeral volume mount
- ECR image lifecycle policies and immutable tag enforcement (`IMMUTABLE`)
- Region migration evaluation (current deployment remains in **`us-west-1`**)
- Blue/green deployments and multi-environment workspaces/overlays

---

# Project Documentation

- [LICENSES.md](LICENSES.md) — Open-source licensing and GNU GPLv3 considerations
- [AWS_COST_ESTIMATE.md](AWS_COST_ESTIMATE.md) — Estimated AWS costs across dev and production profiles
- [CLIENT_STARTER_KIT_READINESS.md](CLIENT_STARTER_KIT_READINESS.md) — Starter-kit readiness assessment
- [COMMERCIAL_STARTER_KIT_PLAN.md](COMMERCIAL_STARTER_KIT_PLAN.md) — Commercialization and packaging roadmap