# Security, Cost & Reliability

> **Transparency Principle:** Every control below is marked as **Implemented** (live in `dev`), **Coded / Optional** (disabled in `dev`), or **Not Yet Implemented**. Cost figures are estimates based on published AWS `us-west-1` pricing as of December 2026 — always verify actual charges in AWS Cost Explorer / AWS Pricing Calculator.

---

## 1. Security Posture

### 1.1 IAM Least-Privilege & Zero Static Credentials
- **No long-lived AWS keys in GitHub:** All AWS workflows authenticate via OIDC (`sts:AssumeRoleWithWebIdentity`).
- **4 separated CI roles (`infra/bootstrap/`):**

| Role | Allowed Trust `sub` | Scope Summary |
| --- | --- | --- |
| `it-tools-github-tf-plan` | `:ref:refs/heads/main` | Read-only describe/get/list across workload services + read S3 state & write lockfile |
| `it-tools-github-tf-apply` | `:environment:dev` | Scoped create/update/delete for project infra + `iam:PassRole` on `it-tools-*ecs*execution*` + explicit state-prefix S3 protections |
| `it-tools-github-ecr-push` | `:ref:refs/heads/main` | `ecr:GetAuthorizationToken` + layer/image push scoped strictly to `it-tools-dev-frontend` |
| `it-tools-github-ecs-deploy` | `:ref:refs/heads/main` | `DescribeServices`/`UpdateService` scoped to `it-tools-dev-cluster/it-tools-dev-frontend-service` + task def register + `iam:PassRole` (`ecs-tasks.amazonaws.com` only) |

- **Immutable OIDC subject enforcement:** Trust policies pin numeric owner/repo IDs (`repo:<OWNER>@<OWNER_ID>/<REPO>@<REPO_ID>:...`), preventing impersonation if a repository name or account name is renamed/recreated.
- **No `ecr:GetAuthorizationToken` in `deploy.yml`:** Removed the unnecessary `aws-actions/amazon-ecr-login` step (PR #2) instead of widening IAM permissions.
- **No `iam:CreateServiceLinkedRole` in CI:** Created the one-time ELB and ECS service-linked roles directly via admin CLI.
- **Runtime task isolation:** `it-tools-dev-ecs-task-execution-role` grants only `AmazonECSTaskExecutionRolePolicy` (ECR pulls + CloudWatch logs). No application `task_role_arn` is assigned because the frontend makes no AWS API calls.

### 1.2 Network Access Controls
- ECS tasks run in **private subnets** with `assign_public_ip = false`.
- Default VPC security group has all ingress/egress revoked (`aws_default_security_group.default`).
- ECS SG accepts TCP `8080` **only** from the ALB SG; egress allows `443/tcp` (ECR/CloudWatch APIs via NAT/S3 endpoint) and VPC-local DNS (`53/tcp`, `53/udp`).
- ALB accepts `80/tcp` (redirect only) and `443/tcp` from `0.0.0.0/0`, with `drop_invalid_header_fields = true`.
- S3 Gateway VPC Endpoint keeps S3 traffic inside the AWS backbone.

### 1.3 HTTPS & Certificate Management
- ACM public certificate is DNS-validated and **scoped strictly to `app.provisionglobal.org`** (not the root domain, not a wildcard).
- ALB HTTPS listener enforces `ELBSecurityPolicy-TLS13-1-2-2021-06`.
- Port `80` listener permanently redirects to HTTPS (`HTTP_301`).
- DNS validation `CNAME` remains in DNS for automatic AWS ACM renewal.

### 1.4 Container Hardening & Vulnerability Scanning
- **Multi-stage Docker build:** `node:22-alpine` build stage (digest-pinned) → `nginx:1.28-alpine` runtime stage (digest-pinned).
- **Non-root runtime:** `USER 101:101` (`nginx`), static files owned by `root:root` (read-only to `nginx`).
- **Read-only root filesystem:** `readonlyRootFilesystem = true` on both containers; `/tmp` is an ephemeral volume prepared by the 1-second `tmp-init` container (`chown 101:101 /tmp && chmod 0700 /tmp`).
- **Capabilities:** Main `it-tools-dev-frontend` container drops `ALL` Linux capabilities. *(Trade-off: ephemeral `tmp-init` runs ~1s as `0:0` without `capabilities.drop` because Fargate creates empty volumes as `root:root 0755` and rejects `capabilities.add: ["CHOWN"]`.)*
- **HTTP headers (`nginx.conf`):** `server_tokens off`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy`, `Strict-Transport-Security` (1 yr + `includeSubDomains`), and `Content-Security-Policy`.
- **Scanning status (honest distinction):**
  - **Implemented on AWS:** ECR `scan_on_push = true` (AWS Basic scanning — *advisory only; does not block deploys*).
  - **Run locally during prep:** Hadolint, Checkov, TFLint, actionlint, Trivy (`config` & `image`), and Gitleaks (narrow `.gitleaks.toml` allowing only a public JWT.io sample literal and gitignored `app/dist/` minified helpers).
  - **Not yet in `ci.yml`:** Automated Trivy/Checkov/TFLint/Hadolint/Gitleaks jobs are **not** yet wired into GitHub Actions.

### 1.5 Known Security Limitations & Production Client Recommendations
1. **Application & Base Image CVEs (Documented, Not Yet Upgraded):** Per [DEPENDENCY_CVE_REPORT.md](../DEPENDENCY_CVE_REPORT.md), the upstream `it-tools` (`2024.10.22-7ca5933`) snapshot carries `160` production npm advisories (`1` critical `crypto-js@4.1.1`, `69` high including `node-forge@1.3.1` and `dompurify@3.0.6`), and the pinned `nginx:1.28-alpine` digest had `105` Alpine OS CVEs (`8` critical, `97` high) at audit time. Upgrade/replace dependencies and bump the base image digest with regression tests before handling sensitive client data.
2. **WAF, ALB Access Logs & VPC Flow Logs are OFF in `dev`:** Enable `enable_waf = true`, `enable_alb_access_logs = true`, and `enable_vpc_flow_logs = true` for production client workloads.
3. **CMK KMS Encryption is OFF in `dev`:** Enable `enable_kms_encryption = true` for customer-managed encryption across ECR, CloudWatch Logs, and SNS if required by compliance.
4. **No PR Approval Protection Rules on `dev` GitHub Environment:** Add required reviewers on `production` (and optionally `dev`) environments for client accounts.
5. **Bootstrap IAM Permissions & State:** `tf-apply` uses broader action sets (e.g., `ec2:*` / `ecs:*` inside the `bootstrap` boundary design) and `infra/bootstrap/terraform.tfstate` sits locally on the operator's Mac. Migrate bootstrap state to an encrypted, backed-up store and narrow `tf-apply` further as needed.
6. **Licensing:** `app/` is **GNU GPLv3** (`app/LICENSE`); there is no root `LICENSE` file yet. Complete legal review before commercial redistribution (see [LICENSES.md](../LICENSES.md)).

---

## 2. Cost Breakdown & Analysis (`us-west-1`)

### 2.1 Actual Live `dev` Configuration
- `aws_region = "us-west-1"` (2 AZs: `us-west-1a`, `us-west-1c`)
- `nat_gateway_count = 1` + `1` NAT Elastic IP
- `1` internet-facing ALB (`2` public IPv4 nodes across 2 AZs)
- `1` ECS Fargate task (`256` CPU / `0.25 vCPU`, `512 MiB` / `0.5 GB`, On-Demand Linux/x86_64)
- CloudWatch Logs (`7`-day retention, `/health` access logging disabled)
- S3 Gateway VPC Endpoint (`$0.00`), ACM Public Cert (`$0.00`), AWS Budget (`$90/mo`), 5 CloudWatch Alarms

### 2.2 Estimated Monthly Cost (Live Always-On `dev`, 730 hrs/mo)

| Resource | Pricing Assumption (`us-west-1`, Dec 2026) | Est. Monthly Cost |
| --- | --- | --- |
| **NAT Gateway (×1)** | `~$0.045–$0.048/hr` × 730 hrs + light data proc (`$0.045–$0.048/GB`) | **`~$32.90 – $35.50`** |
| **Application Load Balancer (base)** | `~$0.0252/hr` × 730 hrs | **`~$18.40`** |
| **ALB LCU usage (light)** | `$0.008/LCU-hr` (est. `0.1–0.2` avg LCU) | **`~$0.60 – $1.20`** |
| **Public IPv4 Addresses (×3)** | `$0.005/hr` × 730 hrs × 3 (1 NAT EIP + 2 ALB nodes) | **`$10.95`** |
| **ECS Fargate (`1 × 0.25 vCPU / 0.5 GB`)** | `$0.04530/vCPU-hr` (`$8.27`) + `$0.004975/GB-hr` (`$1.82`) | **`$10.08`** |
| **ECR Storage** | `$0.10/GB-mo` (1–5 images, `< 0.5 GB`) | **`$0.01 – $0.05`** |
| **CloudWatch Logs & 5 Alarms** | Low ingest (`7d` retention, `access_log off` on `/health`) + free tier alarms | **`$0.05 – $0.50`** |
| **S3 Remote State / ACM / S3 GW Endpoint** | S3 `< $0.05/mo`; ACM & S3 Gateway Endpoint `$0.00` | **`~$0.05`** |
| **Estimated Monthly Total** | *Excludes taxes, new-account AWS credits, & heavy egress* | **`~$73 – $77 / mo`** |

*(Exact `us-west-1` NAT Gateway hourly rates should be confirmed in the AWS Pricing Calculator; [AWS_COST_ESTIMATE.md](../AWS_COST_ESTIMATE.md) includes full `dev`, small-prod, and high-traffic scenarios.)*

### 2.3 Main Cost Drivers & How to Reduce Costs
1. **NAT Gateway + EIP (`~$37–$39/mo`, ~50% of the bill)** and **ALB + 2 ALB IPv4s (`~$26–$27/mo`, ~35%)** dominate the fixed baseline — **both keep charging 24/7 even with zero traffic or `desired_count = 0`.**
2. **Cheapest option for purely static SPAs:** Deploy the bundled `infra/modules/static_spa/` (**S3 + CloudFront**) instead — typically **`~$0–$2/mo`** at low traffic (no NAT Gateway, no ALB, no idle containers).
3. **Pause `dev` when idle:** Tear down with `terraform destroy` when not actively demoing (`~$4–$5/mo` for ~40 active hours/month vs. `~$75/mo` always on).
4. **Region choice:** `us-west-2` or `us-east-1` typically saves ~10–15% on ALB/Fargate compute vs. `us-west-1` (`us-west-1` remains fine for learning/California latency).
5. **Compute optimizations:** Fargate Spot (non-critical `dev`) or ARM64/Graviton images (~20% lower compute cost).

> **CRITICAL — Budget Alert Is NOT a Spending Cap:**
> The configured **`$90/month` AWS Budget** only sends email/SNS warnings at >50% actual, >80% actual, >100% actual, and >100% forecasted spend. **It will NOT shut down resources or cap your AWS bill.** Monitor AWS Cost Explorer regularly.

---

## 3. Reliability & Availability Limitations

### Current `dev` Limitations
- **Single Fargate task (`desired_count = 1`):** Brief interruption occurs during task crash or AZ failure while ECS launches a replacement.
- **Single NAT Gateway (`nat_gateway_count = 1` in `us-west-1a`):** Outage in `us-west-1a` cuts outbound internet/ECR/CloudWatch API access for tasks in `us-west-1c`; cross-AZ traffic through the NAT also adds `$0.01/GB` each way.
- **No autoscaling (`enable_autoscaling = false`):** Cannot scale out automatically under traffic spikes.
- **No deletion protection (`enable_alb_deletion_protection = false`):** ALB can be deleted accidentally by an authorized operator.
- **External DNS single point of administration:** DNS lives outside Terraform; changes are manual.
- **No synthetic external uptime check:** CloudWatch monitors ALB/ECS metrics, not end-to-end external DNS + TLS reachability.

### What Must Change for Highly Available Client Production (`infra/envs/prod.tfvars.example`)
| Setting | `dev` (Live) | Production Baseline |
| --- | --- | --- |
| `desired_count` | `1` | `>= 2` across 2 AZs |
| `nat_gateway_count` | `1` | `2` (one per AZ) — or replace with 3 VPC Interface Endpoints × 2 AZs if zero internet egress |
| `cpu` / `memory` | `256` / `512` | `512` / `1024` (validate via load test) |
| `enable_autoscaling` | `false` | `true` (`autoscaling_min = 2`, `autoscaling_max = 6`) |
| `enable_alb_deletion_protection` | `false` | `true` |
| `enable_alb_access_logs` | `false` | `true` |
| `enable_waf` | `false` | `true` |
| `enable_vpc_flow_logs` | `false` | `true` |
| `enable_kms_encryption` | `false` | `true` |
| `enable_container_insights` | `false` | `true` |
| `log_retention_days` | `7` | `30–90+` days |
| External uptime monitoring & backups | None | Route 53 health check / synthetic canary + S3-backed bootstrap state |

---

## 4. Prioritized Technical Improvements

| Priority | Improvement | Technical Impact | Risk Reduced | Est. Cost Impact |
| --- | --- | --- | --- | --- |
| **1** | **Wire `tflint`, `checkov`, `hadolint`, `actionlint`, `gitleaks`, and `trivy` into `.github/workflows/ci.yml`** | Automated PR quality and security gates (currently run locally only) | Configuration regressions, secrets, and vulnerable images reaching ECR | `$0` (within standard Actions usage) |
| **2** | **Remediate upstream npm & Alpine base image CVEs** (or replace the GPLv3 demo app with a minimal permissively licensed app for commercial reuse) | Clears known advisories documented in [DEPENDENCY_CVE_REPORT.md](../DEPENDENCY_CVE_REPORT.md) | Critical/High runtime and supply-chain vulnerabilities | `$0` |
| **3** | **Add a clean-account destroy → redeploy → rollback drill & migrate `infra/bootstrap/` state off local disk** | Proves reproducible lifecycle recovery and enables multi-operator safety | State loss on local laptop and undocumented teardown drift | Saves `~$70/mo` when `dev` is paused |
| **4** | **Tighten `tf-apply` IAM actions & add PR-level `terraform plan` visibility** | Reduces CI IAM blast radius and shows plan diffs before merging to `main` | Over-broad IAM permissions and blind infrastructure merges | `$0` |
| **5** | **Add external synthetic uptime monitoring & optional S3 + CloudFront demo deployment** (`infra/examples/static-spa/`) | Detects end-to-end DNS/TLS outages and benchmarks static vs. container hosting | Silent DNS/TLS failures and unnecessary Fargate spend on static apps | `~$0.50–$2/mo` |
