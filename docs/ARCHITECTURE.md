# Architecture Documentation

> **Live Endpoint:** `https://app.provisionglobal.org` · **Region:** `us-west-1` · **Environment:** `dev`
>
> All account IDs, emails, and resource-specific IDs/IPs are intentionally replaced with placeholders (`<AWS_ACCOUNT_ID>`, `<ALERT_EMAIL>`, `<TF_STATE_BUCKET>`) for safe sharing.

---

## 1. Project Overview

- **Project Title:** End-to-End AWS ECS Fargate Deployment
- **Application:** `it-tools` (`2024.10.22-7ca5933`), a client-side collection of developer utilities built with Vue 3, Vite 4, TypeScript, and Naive UI (`app/`, GNU GPLv3). Served as static assets by `nginx:1.28-alpine` on port `8080`.
- **Business Goal:** Host the application on AWS ECS Fargate with automated CI/CD, HTTPS on a dedicated subdomain (`app.provisionglobal.org`), monitoring/budget alerts, and zero disruption to the existing root website (`provisionglobal.org`).

---

## 2. Deployed AWS Architecture (`dev`, `us-west-1`)

```mermaid
flowchart TB
    subgraph External["External Services"]
        USER["Browser / Client"]
        DNS["External DNS Provider"]
        GHA["GitHub Actions (main / dev env)"]
    end

    subgraph AWS["AWS Account (<AWS_ACCOUNT_ID>) — Region: us-west-1"]
        ACM["ACM Public Certificate\n(app.provisionglobal.org only)"]
        ECR["Amazon ECR\n(it-tools-dev-frontend)\nIMMUTABLE | scan_on_push"]
        S3STATE["S3 Remote State Bucket\n(<TF_STATE_BUCKET>)\nencrypt=true | use_lockfile"]
        IAM["IAM + GitHub OIDC Provider\n(4 least-privilege CI roles)"]
        CW["CloudWatch Logs (7d)\n+ 5 Metric Alarms"]
        BUD["AWS Budgets ($90/mo)\nAlert-only (4 thresholds)"]
        SNS["SNS Topic\n(it-tools-dev-alerts)"]

        subgraph VPC["VPC (10.0.0.0/16) — 2 AZs (us-west-1a, us-west-1c)"]
            IGW["Internet Gateway"]
            S3EP["S3 Gateway VPC Endpoint\n(Free private S3 route)"]

            subgraph PUB["Public Subnets (10.0.1.0/24, 10.0.2.0/24)"]
                ALB["Application Load Balancer\n(it-tools-dev-alb)\nHTTP 80->301 | HTTPS 443"]
                NAT["NAT Gateway (x1)\nin us-west-1a"]
            end

            subgraph PRIV["Private Subnets (10.0.3.0/24, 10.0.4.0/24)"]
                subgraph TASK["ECS Fargate Task (256 CPU / 512 MiB)"]
                    INIT["tmp-init (essential=false)\n0:0, chown/chmod /tmp, exits"]
                    APP["it-tools-dev-frontend\nUID 101:101, RO rootfs, cap-drop ALL\nnginx :8080"]
                end
            end
        end
    end

    USER -->|"HTTPS 443"| DNS
    DNS -->|"CNAME app -> ALB"| ALB
    DNS -.->|"Root A (untouched)"| ROOT["Existing Root Website"]
    ACM -.->|"TLS 1.3 cert"| ALB
    IGW --- ALB
    NAT --- IGW
    ALB -->|"HTTP :8080 (ALB SG -> ECS SG)"| APP
    PRIV -->|"Outbound 443"| NAT
    PRIV -.->|"S3 traffic"| S3EP
    ECR -->|"Image pull (exec role)"| TASK
    INIT -->|"dependsOn: SUCCESS"| APP
    TASK -->|"stdout/stderr logs"| CW
    ALB -->|"ALB/TG metrics"| CW
    CW --> SNS
    BUD --> SNS
    SNS -->|"Email (<ALERT_EMAIL>)"| OPS["Operations Email"]
    GHA -->|"OIDC AssumeRole"| IAM
    GHA -->|"Push SHA tag"| ECR
    GHA -->|"Update service"| TASK
    GHA -->|"Plan / Apply"| S3STATE
```

---

## 3. Request Flow (Browser → Application)

1. **DNS Resolution:** The browser resolves `app.provisionglobal.org`. An explicit `CNAME` record at the external DNS provider overrides the zone's existing wildcard `*` record and points only `app.provisionglobal.org` to the ALB DNS name. Root `provisionglobal.org` (`A` record) is completely unaffected.
2. **HTTP → HTTPS Redirect:** Any plain HTTP request arriving on port `80` hits `aws_lb_listener.http`, which returns an `HTTP_301` redirect to `https://<host>:443/`.
3. **TLS Termination at ALB:** Port `443` traffic hits `aws_lb_listener.https`, configured with `ELBSecurityPolicy-TLS13-1-2-2021-06` and the DNS-validated ACM certificate issued strictly for `app.provisionglobal.org`. `drop_invalid_header_fields = true` is enabled on the ALB.
4. **Target Group Routing:** The ALB forwards requests over HTTP on port `8080` to the `ip`-mode target group (`it-tools-dev-frontend-tg`), which routes directly to the Fargate task ENI IP in the private subnet.
5. **Security Group Enforcement:** Ingress on the ECS task security group allows TCP `8080` **only** from the ALB security group (`referenced_security_group_id`). Tasks have no public IP (`assign_public_ip = false`).
6. **Nginx Handling (`nginx.conf`):**
   - `GET /health` returns `200 {"status":"ok"}` with `access_log off;` (prevents ~172,800 noisy health-check log lines per month).
   - `GET /assets/*` uses `try_files $uri =404;` so missing JS/CSS bundles return proper `404` instead of HTML.
   - All other paths use `try_files $uri /index.html;` for client-side SPA routing.
   - Security headers (`X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`, `Strict-Transport-Security`, `Content-Security-Policy`) and `Cache-Control` are applied globally at the `server` block level via a `map $uri $cache_control` directive so every location inherits them.

---

## 4. Component Breakdown

### Networking (`infra/modules/vpc/`)
- **VPC:** `10.0.0.0/16` with DNS support and DNS hostnames enabled; default security group locked down (`aws_default_security_group.default`).
- **Subnets across 2 AZs (`us-west-1a`, `us-west-1c`):**
  - Public: `10.0.1.0/24`, `10.0.2.0/24` (ALB + NAT Gateway)
  - Private: `10.0.3.0/24`, `10.0.4.0/24` (ECS Fargate tasks)
- **NAT Gateway:** Single NAT Gateway in `us-west-1a` (`nat_gateway_count = 1`) serving both private route tables — saves ~$33–$35/mo in `dev`, with a known single-AZ outage and cross-AZ data transfer trade-off.
- **S3 Gateway VPC Endpoint:** `aws_vpc_endpoint.s3` routes S3 traffic (such as ECR image layer downloads backed by S3) privately at $0 gateway cost.
- **VPC Flow Logs:** Coded behind `enable_vpc_flow_logs` (`false` in `dev`, `true` in `prod.tfvars.example`).

### Security Groups (`infra/main.tf`)
Defined as standalone `aws_vpc_security_group_*_rule` resources to avoid circular dependencies between the ALB and ECS modules:
- **ALB SG:** Ingress `80/tcp` and `443/tcp` from `0.0.0.0/0`; egress `8080/tcp` strictly to ECS SG.
- **ECS SG:** Ingress `8080/tcp` strictly from ALB SG; egress `443/tcp` (`0.0.0.0/0`, for ECR/CloudWatch APIs via NAT/S3 endpoint) and `53/tcp` + `53/udp` strictly within `vpc_cidr` (`10.0.0.0/16`).

### Load Balancer & TLS (`infra/modules/alb/`, `infra/modules/acm/`)
- **ALB:** Internet-facing, `drop_invalid_header_fields = true`, `deregistration_delay = 30`.
- **Health Check:** HTTP `GET /health` on `traffic-port` (`8080`), matcher `200`, `interval = 30s`, `timeout = 5s`, `healthy_threshold = 2`, `unhealthy_threshold = 3`.
- **ACM:** `validation_method = "DNS"` scoped strictly to `var.domain_name` (`app.provisionglobal.org`). `aws_acm_certificate_validation` blocks listener creation until DNS validation succeeds.
- **Optional Prod Toggles (off in `dev`):** `enable_alb_deletion_protection`, `enable_alb_access_logs` (creates AES256-encrypted, versioned, public-access-blocked S3 bucket with HTTPS-only deny policy and lifecycle expiry), and `enable_waf` (REGIONAL WAFv2 with `AWSManagedRulesCommonRuleSet` + IP rate limit).

### Container Registry (`infra/modules/ecr/`)
- Repository `it-tools-dev-frontend` with **`image_tag_mutability = "IMMUTABLE"`**, **`scan_on_push = true`**, `force_delete = false`.
- Encryption: `AES256` in `dev` (`KMS` when `enable_kms_encryption = true`).
- Lifecycle policy: expires untagged images after `7` days and retains the last `15` images (`infra/modules/ecr/variables.tf`).

### Compute (`infra/modules/ecs/`)
- **Cluster:** `it-tools-dev-cluster` (`containerInsights` disabled in `dev`).
- **Task Definition (`it-tools-dev-frontend-task`):** Fargate `awsvpc`, `256` CPU / `512` MiB, ephemeral volume `tmp` mounted at `/tmp`.
  - **`tmp-init` container:** Runs ~1s as `0:0` using the same pinned image (`entryPoint: ["sh", "-c"]`, `command: ["chown 101:101 /tmp && chmod 0700 /tmp"]`, `readonlyRootFilesystem: true`, `essential: false`), omitting `capabilities.drop` only for this step because Fargate creates empty ephemeral volumes as `root:root 0755` and rejects `capabilities.add: ["CHOWN"]`.
  - **`it-tools-dev-frontend` container:** Starts with `dependsOn: [{ containerName: "tmp-init", condition: "SUCCESS" }]`, runs as `101:101`, `readonlyRootFilesystem: true`, `capabilities.drop: ["ALL"]`, `stopTimeout: 30`, container health check on `http://127.0.0.1:8080/health`, logs to CloudWatch (`/ecs/it-tools-dev-frontend`, 7-day retention).
- **Service (`it-tools-dev-frontend-service`):** `desired_count = 1`, `health_check_grace_period_seconds = 30`, `deployment_circuit_breaker { enable = true, rollback = true }`, `lifecycle { ignore_changes = [task_definition, desired_count] }`.

### Identity & Access (`infra/bootstrap/`)
- GitHub Actions OIDC Provider (`token.actions.githubusercontent.com`) + 4 dedicated IAM roles: `it-tools-github-tf-plan`, `it-tools-github-tf-apply`, `it-tools-github-ecr-push`, and `it-tools-github-ecs-deploy` (plus optional `tf_destroy` role, disabled in `dev`).
- Runtime task execution role: `it-tools-dev-ecs-task-execution-role` attached to AWS managed `AmazonECSTaskExecutionRolePolicy` for ECR pulls and CloudWatch log delivery. No task role is attached because the static SPA calls no AWS APIs at runtime.

### Observability & Cost Guardrails (`infra/modules/observability/`)
- **SNS Topic:** `it-tools-dev-alerts` with a topic policy restricting `sns:Publish` to `cloudwatch.amazonaws.com` and `budgets.amazonaws.com` with `aws:SourceAccount` scoping. Email subscription confirmed by the operator.
- **5 CloudWatch Alarms** (all notify SNS on `ALARM` and `OK`):
  1. `it-tools-dev-alb-unhealthy-hosts` — `UnHealthyHostCount > 0` (`2 × 60s`, max)
  2. `it-tools-dev-alb-elb-5xx` — `HTTPCode_ELB_5XX_Count > 5` (`1 × 300s`, sum)
  3. `it-tools-dev-alb-target-5xx` — `HTTPCode_Target_5XX_Count > 5` (`1 × 300s`, sum)
  4. `it-tools-dev-ecs-cpu-high` — `CPUUtilization > 80%` (`2 × 300s`, avg)
  5. `it-tools-dev-ecs-memory-high` — `MemoryUtilization > 80%` (`2 × 300s`, avg)
- **AWS Budget:** Monthly cost budget (`$90` USD in `dev`) with 4 notifications: >50% actual, >80% actual, >100% actual, and >100% forecasted. **Alert-only — does not stop spend.**

---

## 5. Implemented Now vs. Future Production Upgrades

| Area | Implemented in Live `dev` | Future / Production Target |
| --- | --- | --- |
| Availability | 1 Fargate task, 1 NAT GW (`us-west-1a`) | `desired_count >= 2`, `nat_gateway_count = 2`, CPU autoscaling (`2–6`) |
| Edge Security | ALB TLS 1.3, `drop_invalid_header_fields`, HTTP security headers | Enable `enable_waf = true` + `enable_alb_access_logs = true` + `enable_alb_deletion_protection = true` |
| Encryption | S3 SSE, ECR `AES256`, ACM TLS | Enable `enable_kms_encryption = true` (CMK with rotation) |
| Observability | 5 alarms + `/ecs/it-tools-dev-frontend` (7d) + SNS email | Enable `enable_container_insights = true`, `enable_vpc_flow_logs = true`, 30–90d retention, dashboards |
| DNS Automation | External DNS managed manually (2 `CNAME` records) | Optional Route 53 hosted zone + Terraform-managed records |
| Bootstrap State | Local `infra/bootstrap/terraform.tfstate` on operator Mac | Migrate bootstrap state to an encrypted, backed-up remote state or Terraform Cloud |
