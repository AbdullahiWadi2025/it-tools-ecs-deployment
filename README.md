# End-to-End AWS ECS Fargate Deployment

A live, Terraform-managed AWS ECS Fargate deployment of a containerized web application ([IT Tools](https://github.com/CorentinTh/it-tools), Vue 3 + Vite) served over HTTPS with **passwordless GitHub Actions OIDC CI/CD**, **least-privilege IAM role separation**, **hardened non-root containers**, **CloudWatch alarms**, **AWS Budget alerts**, and **zero disruption to an existing root business website**.

> **Live Application:** [https://app.provisionglobal.org](https://app.provisionglobal.org) · **Health Check:** [https://app.provisionglobal.org/health](https://app.provisionglobal.org/health)
>
> **Region:** `us-west-1` · **IaC:** Terraform `>= 1.10.0` (AWS Provider `6.55.0`) · **CI/CD:** GitHub Actions + OIDC

---

## Business Problem & Why This Project Is Not a Tutorial

Most cloud tutorials deploy a hello-world container using an admin IAM access key, `:latest` image tags, a default VPC, and no consideration for existing DNS or real cloud failures. This deployment solves a practical small-business engineering problem:

- **Safe coexistence with a live website:** Deployed strictly on the `app.provisionglobal.org` subdomain with a subdomain-scoped ACM certificate and explicit `CNAME` override, leaving the existing root `provisionglobal.org` site and DNS wildcard untouched.
- **No static AWS credentials anywhere:** CI/CD authenticates via GitHub Actions OIDC with **four separated least-privilege IAM roles** pinned to immutable repository subject IDs.
- **Real production debugging solved in code:** Resolved GitHub immutable OIDC `sub` mismatches, `-dev-` IAM scoping drift, unnecessary `ecr:GetAuthorizationToken` usage in `deploy.yml`, brand-new AWS account service-linked role requirements, and AWS Fargate's `root:root 0755` ephemeral `/tmp` volume behavior (which crashes non-root `nginx` even when local Docker tests pass).
- **Honest engineering trade-offs:** Explicitly documents what is implemented vs. disabled in `dev`, known container/npm CVEs, GPLv3 licensing considerations, and why **S3 + CloudFront (~$0–$2/mo)** is usually cheaper than **ECS Fargate (~$73–$76/mo)** for purely static SPAs.

---

## Architecture at a Glance

```mermaid
flowchart LR
    U["Users (Browser)"] --> DNS["External DNS (app CNAME)"]
    DNS --> ALB["Public ALB (HTTPS 443 / HTTP 301)"]
    ACM["ACM Public Cert (subdomain only)"] -. "TLS 1.3" .-> ALB
    ALB --> TG["Target Group (IP mode, :8080, /health)"]
    TG --> ECS["ECS Fargate Service (Private Subnets, 256/512)"]
    ECS --> INIT["tmp-init (1s, chown/chmod /tmp)"]
    INIT --> APP["nginx 1.28-alpine (UID 101, RO rootfs, cap-drop ALL)"]
    ECS --> CW["CloudWatch Logs & 5 Alarms"]
    CW --> SNS["SNS Email Alerts"]
    BUD["AWS Budgets ($90/mo alert only)"] --> SNS
    ECR["Amazon ECR (immutable SHA tags, scan_on_push)"] --> ECS
    S3E["S3 Gateway VPC Endpoint"] -. "Private S3 path" .-> ECS
    GHA["GitHub Actions (OIDC, 4 roles)"] --> ECR
    GHA --> ECS
    GHA --> S3S["S3 Remote State (use_lockfile)"]
```

---

## Implemented vs. Optional / Future Features

| Capability | Status in Live `dev` | Notes |
| --- | --- | --- |
| Modular Terraform (`vpc`, `ecr`, `acm`, `alb`, `ecs`, `observability`, `bootstrap`) | **Implemented** | Deployed via S3 backend + native `use_lockfile = true` |
| GitHub Actions OIDC with 4 least-privilege roles (`tf-plan`, `tf-apply`, `ecr-push`, `ecs-deploy`) | **Implemented** | Immutable GitHub subject IDs enforced; zero static keys |
| Subdomain-only ACM HTTPS (`ELBSecurityPolicy-TLS13-1-2-2021-06`) & HTTP→HTTPS `301` | **Implemented** | Root `provisionglobal.org` DNS verified untouched |
| ECR immutable image tags + `scan_on_push = true` + lifecycle policy (keep 15, expire untagged 7d) | **Implemented** | `build-push.yml` pushes `${GITHUB_SHA}` only |
| Hardened container (`USER 101:101`, `readonlyRootFilesystem = true`, `cap-drop ALL`, `tmp-init`) | **Implemented** | `tmp-init` uses default Fargate caps for ~1s then exits |
| Deployment circuit breaker with auto-rollback & `ignore_changes = [task_definition, desired_count]` | **Implemented** | Verified when initial `/tmp` failure rolled back cleanly |
| CloudWatch Logs (7d) + 5 metric alarms + SNS email alerts + $90/mo AWS Budget alert | **Implemented** | Budget is **alert-only**, not a spending cap |
| S3 Gateway VPC Endpoint | **Implemented** | Free gateway endpoint for private-subnet S3 access |
| Multi-AZ HA (`nat_gateway_count = 2`, `desired_count >= 2`, autoscaling) | **Coded, disabled in `dev`** | Configured for `prod` via `infra/envs/prod.tfvars.example` |
| AWS WAFv2, ALB access logs, deletion protection, VPC Flow Logs, CMK KMS, Container Insights | **Coded, disabled in `dev`** | Off in `dev` to minimize cost; enabled in `prod` example |
| Optional S3 + CloudFront static hosting module | **Coded, not deployed** | `infra/modules/static_spa/` & `infra/examples/static-spa/` |
| Automated security gates (`trivy`, `checkov`, `tflint`, `hadolint`, `gitleaks`, `actionlint`) in `ci.yml` | **Future improvement** | Run locally during prep; not yet wired into `ci.yml` |
| Upstream npm dependency & Alpine base image CVE remediation | **Future improvement** | See [DEPENDENCY_CVE_REPORT.md](DEPENDENCY_CVE_REPORT.md) |
| Remote S3 backend for `infra/bootstrap/` state | **Future improvement** | Bootstrap state currently stored locally on operator Mac |

---

## Verified Live Checks

| Check | Verified Result |
| --- | --- |
| `GET https://app.provisionglobal.org/` | `HTTP/2 200`, valid ACM TLS (`ssl_verify_result=0`), security headers set, `server: nginx` |
| `GET https://app.provisionglobal.org/health` | `HTTP/2 200`, `{"status":"ok"}` |
| `GET https://app.provisionglobal.org/assets/missing.js` | `HTTP 404` (proper missing-asset status, not SPA fallback HTML) |
| `GET http://app.provisionglobal.org/` | `301` redirect to `https://app.provisionglobal.org:443/` |
| Root `provisionglobal.org` | Original `A` record unchanged; responds `HTTP 302`, valid TLS |

---

## Technologies Used & Why

| Layer | Technology | Why It Was Chosen |
| --- | --- | --- |
| Application | Vue 3, Vite 4, TypeScript, Naive UI (`app/`, GNU GPLv3) | Real-world client-side developer utility SPA with unit tests, lint, and typecheck |
| Runtime | `nginx:1.28-alpine` (digest-pinned, multi-stage Docker build) | Small attack surface, fast cold starts, full header & SPA routing control |
| Compute | Amazon ECS Fargate (`256` CPU / `512` MiB in `dev`) | Serverless containers — no EC2 OS patching or cluster node management |
| Networking & TLS | Amazon VPC, 2-AZ subnets, NAT GW, S3 Gateway Endpoint, ALB, ACM | Private task isolation, free managed TLS renewal, strict SG-to-SG ingress |
| Registry | Amazon ECR | Private registry with immutable SHA tags, basic push scanning, lifecycle expiry |
| IaC | Terraform (`>= 1.10.0`) + AWS Provider `6.55.0` | Modular, reviewable infrastructure with S3 remote state & native locking |
| CI/CD & Identity | GitHub Actions + OIDC (`aws-actions/configure-aws-credentials`) | Automated build, plan, deploy, and teardown with zero long-lived AWS keys |
| Observability & Cost | CloudWatch Logs/Alarms, SNS, AWS Budgets | Fast failure triage, 5xx/unhealthy/resource alerts, proactive billing warnings |

---

## Documentation Index

### Core Project Documentation
- **[Architecture Documentation](docs/ARCHITECTURE.md)** — Full AWS diagram, request flow, VPC/SG/ECR/IAM/ACM/CloudWatch design, implemented vs. future matrix
- **[Infrastructure as Code & CI/CD Pipeline](docs/TERRAFORM_AND_CICD.md)** — Terraform modules, state & locking, all 5 GitHub Actions workflows, OIDC flow, real bug fixes
- **[Security, Cost & Reliability](docs/SECURITY_COST_AND_RELIABILITY.md)** — Least-privilege IAM, container/network security, known CVEs, verified `us-west-1` monthly costs, HA gaps, ECS vs. S3+CloudFront
- **[Operations Runbook](docs/OPERATIONS_RUNBOOK.md)** — Verified commands for health checks, logs, failed deploy triage, rollback, and safe dev teardown
- **[Provision Global Case Study](docs/PROVISION_GLOBAL_CASE_STUDY.md)** — Client-facing overview of the architecture, implementation, verified results, and cost trade-offs

### Existing Governance, Licensing & Cost Reports
- [AWS_COST_ESTIMATE.md](AWS_COST_ESTIMATE.md) · [DEPENDENCY_CVE_REPORT.md](DEPENDENCY_CVE_REPORT.md) · [LICENSES.md](LICENSES.md) · [LICENSING_REPORT.md](LICENSING_REPORT.md)
- [CLIENT_STARTER_KIT_READINESS.md](CLIENT_STARTER_KIT_READINESS.md) · [COMMERCIAL_STARTER_KIT_PLAN.md](COMMERCIAL_STARTER_KIT_PLAN.md)
- [docs/DEPLOYMENT_APPROVAL_GATES.md](docs/DEPLOYMENT_APPROVAL_GATES.md) · [docs/LIVE_AWS_VERIFICATION_CHECKLIST.md](docs/LIVE_AWS_VERIFICATION_CHECKLIST.md) · [docs/GITHUB_SETUP_AND_PUSH_GUIDE.md](docs/GITHUB_SETUP_AND_PUSH_GUIDE.md)

---

## Operational Considerations & Screenshots

- **Live `dev` baseline:** Single Fargate task (`256` CPU / `512` MiB), single NAT Gateway (`us-west-1a`), `~$73–$77/mo` always-on. Scaling ECS `desired_count` to `0` does **not** stop NAT Gateway or ALB hourly charges.
- **Budget alerts:** The configured `$90/mo` AWS Budget only sends email/SNS alerts — it is **not** a spending cap.
- **Rollbacks:** Every build pushes an immutable Git SHA tag; `deploy.yml` supports rolling back via `image_tag`, and the ECS deployment circuit breaker auto-rolls back failed startups.
- **Screenshots:** Existing PNG files under `docs/` (`architecture-diagram..png`, `health-check.png`, `https.png`, `workflow-*.png`) are preserved as **historical captures from an earlier deployment** (`health-check.png` and `https.png` show the prior domain). They are intentionally not embedded here to avoid presenting outdated screenshots as current `app.provisionglobal.org` evidence.

---

## Quick Local Validation (No AWS Credentials Needed)

```bash
# Container build & local read-only run
docker build -t it-tools-frontend .
docker run --rm -p 8080:8080 --read-only --tmpfs /tmp:rw,mode=1777 it-tools-frontend
curl -fsS http://localhost:8080/health

# Terraform format & offline validation
terraform fmt -check -recursive infra/
terraform -chdir=infra init -backend=false -lockfile=readonly
terraform -chdir=infra validate

# Frontend quality checks
pnpm --dir app install --frozen-lockfile
pnpm --dir app lint
pnpm --dir app typecheck
pnpm --dir app test:unit:run
```

---

## Repository Layout

```text
it-tools-ecs-deployment/
├── .github/workflows/          # ci, build-push, deploy, terraform, terraform-destroy
├── app/                        # Upstream IT Tools SPA (Vue 3 + Vite 4, GNU GPLv3)
├── docs/                       # Architecture, CI/CD, security/cost, runbook, case study
├── infra/
│   ├── bootstrap/              # One-time S3 state bucket, GitHub OIDC provider, 4 IAM roles
│   ├── envs/                   # dev & prod tfvars examples (real *.tfvars are gitignored)
│   ├── examples/static-spa/    # Optional undeployed S3 + CloudFront alternative example
│   ├── modules/                # acm, alb, ecr, ecs, observability, static_spa, vpc
│   ├── main.tf, outputs.tf, provider.tf, variables.tf
│   └── tests/contract.tftest.hcl
├── Dockerfile                  # Multi-stage build, digest-pinned nginx:1.28-alpine, USER 101:101
└── nginx.conf                  # Port 8080, stdout/stderr logs, security headers, /health, /assets/ 404
```

## Licensing Note

The `app/` directory is derived from [`CorentinTh/it-tools`](https://github.com/CorentinTh/it-tools) and is governed by **GNU GPLv3** (`app/LICENSE`). No root `LICENSE` file has been activated yet while legal scope review for the infrastructure wrapper files remains pending; see [LICENSES.md](LICENSES.md) and `docs/licensing-drafts/`.