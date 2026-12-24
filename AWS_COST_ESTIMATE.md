# AWS Cost Estimate & FinOps Analysis (`it-tools-ecs-deployment`)

> **Disclaimer:** All figures below are **directional estimates** prepared as of **December 2026** (730 hours/month, excluding taxes and AWS Free Tier credits unless explicitly stated). They are **not** guaranteed bills. Validate exact pricing with **`infracost breakdown`** and the [AWS Pricing Calculator](https://calculator.aws/) prior to deployment.

---

## 1. Published Pricing Inputs & Regional Assumptions

All estimates are grounded in AWS published pricing patterns for **Dec 2026**:

| Service | `us-east-1` / `us-west-2` / `us-east-2` | `us-west-1` (Current Repo Region) | Source / Notes |
|---|---|---|---|
| **NAT Gateway** | **$0.045/hr** (`$32.85/mo`) + **$0.045/GB** data proc | **$0.048/hr** (`$35.04/mo`) + **$0.048/GB** data proc | No Free Tier. [VPC Pricing](https://aws.amazon.com/vpc/pricing/) |
| **Public IPv4 Address** *(in-use or idle, since Feb 1, 2024)* | **$0.005/hr** (`$3.65/mo` each) | **$0.005/hr** (`$3.65/mo` each) | Applies to NAT EIP (×1 or ×2) **and** internet-facing ALB nodes (**×2 AZs = `$7.30/mo`**). [AWS Public IPv4 Blog](https://aws.amazon.com/blogs/aws/new-aws-public-ipv4-address-charge-public-ip-insights/) |
| **Application Load Balancer (ALB)** | **$0.0225/hr** (`$16.43/mo`) + **$0.008/LCU-hr** (`$5.84/mo` per avg LCU) | ~**$0.0252/hr** (`$18.40/mo`, *est. +12% regional multiplier*) + ~**$0.008/LCU-hr** | Confirm exact `us-west-1` rate in AWS Pricing Calculator. [ELB Pricing](https://aws.amazon.com/elasticloadbalancing/pricing/) |
| **ECS Fargate — On-Demand (Linux/x86_64)** | `$0.04048/vCPU-hr` + `$0.004445/GB-hr`<br>• `0.25/0.5`: **`$9.02/mo`**<br>• `0.5/1.0`: **`$18.04/mo`** | ~`$0.04656/vCPU-hr` + ~`$0.00511/GB-hr` (*est. +15% regional multiplier*)<br>• `0.25/0.5`: **`$10.36/mo`**<br>• `0.5/1.0`: **`$20.73/mo`** | Confirm exact `us-west-1` rate in AWS Pricing Calculator. 20 GB ephemeral storage free. [Fargate Pricing](https://aws.amazon.com/fargate/pricing/) · [ECS Pricing](https://aws.amazon.com/ecs/pricing/) |
| **ECS Fargate — Spot (`us-east-1`, Linux/x86_64)** | `$0.01274894/vCPU-hr` + `$0.00139993/GB-hr` (~**68% cheaper**)<br>• `0.25/0.5`: **`$2.84/mo`**<br>• `0.5/1.0`: **`$5.68/mo`** | *Spot price fluctuates dynamically* | Recommended only for fault-tolerant dev/non-critical workloads. [Fargate Pricing](https://aws.amazon.com/fargate/pricing/) |
| **ECS Fargate — ARM64 Graviton2 (`us-east-1`, On-Demand)** | `$0.0000089944/vCPU-sec` + `$0.0000009889/GB-sec` (~**20% cheaper**)<br>• `0.25/0.5`: **`$7.21/mo`**<br>• `0.5/1.0`: **`$14.42/mo`** | *Est. ~20% below `us-west-1` x86_64* | Requires building multi-arch or `linux/arm64` container images. [Fargate Pricing](https://aws.amazon.com/fargate/pricing/) |
| **VPC Interface Endpoints** *(optional replacement for NAT)* | ~$0.01/hr/ENI (`$7.30/mo` each; 3 × 2 AZs = **`$43.80/mo`**) + `$0.01/GB` | ~**$0.012/hr/ENI** (*est. `$8.76/mo` each*; 3 × 2 AZs = **`$52.56/mo`**) + `$0.01/GB` | S3 Gateway Endpoint is **`$0.00`**. Confirm `us-west-1` rate in Calculator. [VPC Pricing](https://aws.amazon.com/vpc/pricing/) |
| **CloudWatch Logs** | ~$0.50/GB ingest + ~$0.03/GB-mo storage | ~$0.50/GB ingest + ~$0.03/GB-mo storage | Phase 4 S1 fixes nginx stdout/stderr logging and sets `access_log off;` on `/health` (saves ~172,800 lines/mo: 2 AZs × 30s checks). |
| **Amazon ECR** | `$0.10/GB-mo` storage; Basic scan free | `$0.10/GB-mo` storage; Basic scan free | Lifecycle policy deferred to S3 (`infra/modules/ecr/main.tf`). |
| **Route 53** *(not in TF today)* | `$0.50/mo` per hosted zone + `$0.40/M` queries | Global | Alias queries to ALB/S3/CloudFront are free. [Route 53 Pricing](https://aws.amazon.com/route53/pricing/) |
| **ACM Public Certificate** | **`$0.00`** | **`$0.00`** | Free for ALB / CloudFront. |
| **S3 Remote State** *(external)* | **`<$0.05/mo`** | **`<$0.05/mo`** | Uses native S3 locking (`use_lockfile = true`, `infra/provider.tf:13`) — no DynamoDB table cost. |
| **Data Transfer** | First 100 GB/mo internet egress shared free globally, then **`$0.09/GB`**; Cross-AZ **`$0.01/GB` each way** (`$0.02/GB` round-trip) | Same egress tier (`$0.09/GB` after free 100 GB); Cross-AZ `$0.01/GB` each way | Single NAT GW in `us-west-1a` incurs cross-AZ fee for tasks in `us-west-1c`. |
| **CloudFront** *(alternative architecture)* | **1 TB/mo free transfer out** (pay-as-you-go), plus flat-rate plans launched Nov 2025 (**Free `$0`**, **Pro `$15`**, **Business `$200`**) | Global edge network | [CloudFront Pricing](https://aws.amazon.com/cloudfront/pricing/) |

---

## 2. Monthly Cost Scenarios

### Scenario 1: Development & Testing (`us-west-1`, Right-Sized `256 CPU / 512 MiB` × 1)
*Assumes 1 NAT GW, 1 ALB, 3 Public IPv4s (1 NAT + 2 ALB), 1 Fargate task (`0.25 vCPU / 0.5 GB` On-Demand), light traffic (<0.2 LCU, <10 GB), `access_log off;` on `/health`.*

| Resource | Always-On (730 hrs/mo) | Torn-Down-When-Idle *(~40 hrs/mo active)* |
|---|---|---|
| NAT Gateway (×1) + light data proc | `$35.04` + `~$0.05–$0.50` | `$1.92` + `~$0.05` |
| Public IPv4 (1 NAT EIP + 2 ALB nodes) | `$10.95` | `$0.60` |
| ALB Base + light LCU | `$18.40` + `~$0.60–$1.17` | `$1.01` + `~$0.10` |
| ECS Fargate (`1 × 0.25 vCPU / 0.5 GB`, On-Demand) | `$10.36` | `$0.57` |
| ECR Storage (1–5 images, ~0.1–0.5 GB) | `$0.01–$0.05` | `$0.01–$0.05` *(persists)* |
| CloudWatch Logs (7d retention, <0.5 GB/mo) | `$0.05–$0.25` | `$0.05` *(residual)* |
| S3 Remote State + ACM + minor cross-AZ | `$0.05–$0.10` | `$0.05` *(S3 persists)* |
| **Estimated Total** | **`~$75 – $77 / mo`** *(fixed base `$74.75`)* | **`~$4.30 – $5.00 / mo`** *(~94% savings)* |

> **Baseline Comparison:** At the original `512 CPU / 1024 MiB` × 1 sizing (`8393812`), always-on cost is **`~$86 – $90 / mo`** (fixed base `$85.12`). Right-sizing to `256/512` saves **`~$10.37/mo`** immediately in `us-west-1` (`50%` off Fargate compute).

---

### Scenario 2: Small Client Production (Multi-AZ HA, 2× Tasks, `us-west-1`)
*Assumes 2 Fargate tasks across 2 AZs (`0.5 vCPU / 1.0 GB` On-Demand; right-sized `0.25/0.5` noted), 1 ALB (~1 LCU), CloudWatch 30-day retention (5–10 GB/mo), ALB S3 access logs, ECR (2 GB), Route 53 (1 zone, free Alias queries).*

| Resource | 2A: 2 NAT GWs (General Outbound) | 2B: 3 Interface Endpoints × 2 AZs + S3 GW *(No Internet Egress Needed)* |
|---|---|---|
| NAT Gateways (×2) + 10 GB data proc | `$70.08` + `$0.48` = **`$70.56`** | `$0.00` |
| VPC Interface Endpoints (`ecr.api`, `ecr.dkr`, `logs`) × 2 AZs + S3 GW | `$0.00` | ~**`$52.56`** + `$0.10–$0.20` data |
| Public IPv4 Addresses | 4 × `$3.65` = **`$14.60`** | 2 × `$3.65` (ALB only) = **`$7.30`** |
| ALB Base + 1 avg LCU | **`$24.24`** | **`$24.24`** |
| ECS Fargate (`2 × 0.5 vCPU / 1.0 GB`, On-Demand) | **`$41.46`** *(or `$20.72` at `2×0.25/0.5`)* | **`$41.46`** *(or `$20.72` at `2×0.25/0.5`)* |
| CloudWatch Logs (30d) + S3 ALB Logs + ECR | **`$3.00 – $6.00`** | **`$3.00 – $6.00`** |
| Route 53 Hosted Zone + minor cross-AZ/egress | **`$0.70 – $1.50`** | **`$0.70 – $1.50`** |
| **Estimated Total (`2 × 0.5/1.0`)** | **`~$155 – $158 / mo`** | **`~$129 – $133 / mo`** *(saves `~$25/mo`!)* |
| **Estimated Total (`2 × 0.25/0.5` right-sized)** | **`~$134 – $138 / mo`** | **`~$109 – $113 / mo`** |

> **VPC Endpoints Cost Trap:** Interface Endpoints save `~$25/mo` vs. **2** NAT GWs (`$77.38/mo` incl. EIPs), **but cost `~$14/mo` *more*** than **1** NAT GW (`$38.69/mo` incl. EIP) in single-NAT dev environments. Only adopt them for multi-AZ HA replacement or strict zero-internet-egress requirements.

---

### Scenario 3: Higher Usage Production (`us-west-1`, 4–6 Tasks + Hardening)
*Assumes 4–6 Fargate tasks (`0.5/1.0 GB` On-Demand), 2 NAT GWs (100 GB data proc), 4 public IPv4s, ALB (5 avg LCUs), Container Insights + VPC Flow Logs + CloudWatch (20–50 GB/mo), AWS WAFv2 (~20M req/mo), Route 53, cross-AZ + egress.*

| Resource | Estimated Monthly (`us-west-1`) |
|---|---|
| NAT Gateways (×2) + 100 GB data proc | `$70.08 + $4.80` = **`$74.88`** |
| Public IPv4 (2 NAT + 2 ALB) | **`$14.60`** |
| ALB Base + 5 avg LCUs | `$18.40 + $29.20` = **`$47.60`** |
| ECS Fargate (4–6 × `0.5/1.0 GB`, On-Demand) | **`$82.92 – $124.38`** |
| CloudWatch Logs + Container Insights + Flow Logs + S3 Logs + ECR | **`$15.00 – $35.00`** |
| AWS WAFv2 (1 WebACL `$5` + 3–5 rule groups + ~20M req @ `$0.60/M`) | **`$20.00 – $22.00`** |
| Route 53 + Cross-AZ (50–100 GB) + Egress (above 100 GB free) | **`$1.50 – $12.50`** |
| **Estimated Total** | **`~$257 – $331 / mo`** |

*(Excludes optional Amazon Inspector Enhanced ECR scanning, GuardDuty, or CloudFront CDN offload.)*

---

## 3. Architecture Comparison: ECS Fargate vs. S3 + CloudFront

Because IT Tools is a **100% static Vue 3 + Vite SPA** with zero runtime backend calls, compare container hosting against static edge hosting:

| Criterion | ECS Fargate + ALB + NAT *(Current Pattern)* | S3 (Private + OAC) + CloudFront + ACM (`us-east-1`) |
|---|---|---|
| **Est. Monthly (Low / Small Prod)** | **`$75 – $158 / mo`** | **`<$1 – $3 / mo`** (or **`$0`** on Nov 2025 CloudFront Free flat-rate plan within limits; Pro `$15/mo` includes WAF/DDoS features) |
| **Idle Fixed Cost** | **`$74.75 – $150.38 / mo`** | **`~$0.00 – $0.50 / mo`** (S3 storage + Route 53) |
| **Ops / Security Burden** | VPC, NAT, ALB, SG egress, container CVEs, OS patching | Zero servers/containers; native Response Headers Policy (CSP/HSTS) |
| **Best Fit** | Portfolio/learning template or **starter kit for apps that will add backend APIs** | **Production hosting of IT Tools or any static SPA** |

**FinOps Recommendation:** Use **S3 + CloudFront** for always-on production hosting of static frontends. Retain **ECS Fargate + 1 NAT GW** (right-sized + teardown-gated) strictly as a reusable backend-ready starter kit, and destroy it when idle.

---

## 4. Regional Pricing Summary (Dev Baseline: 1 NAT GW, 1 ALB, 3 IPv4s, `1 × 0.25/0.5` On-Demand)

| Component | `us-west-1` *(Current, est.)* | `us-east-1` / `us-east-2` / `us-west-2` *(Published / Ref)* | Delta |
|---|---|---|---|
| NAT Gateway (×1) | `$35.04` | `$32.85` | `+$2.19` |
| Public IPv4 (×3) | `$10.95` | `$10.95` | `$0.00` |
| ALB Base | `~$18.40` | `$16.43` | `+$1.97` |
| Fargate (`0.25/0.5`, On-Demand) | `~$10.36` | `$9.02` | `+$1.34` |
| **Fixed Baseline Total** | **`~$74.75 / mo`** | **`~$69.25 / mo`** | **`+$5.50 / mo` (+8%)** |

*(Moving to `us-west-2` also provides 4 Availability Zones vs. 2 common AZs in `us-west-1`, and `us-east-1` enables `FARGATE_SPOT` down to `$2.84/mo` for `0.25/0.5` or `ARM64` down to `$7.21/mo`.)*

---

## 5. Idle-Billing Resources, Main Cost Drivers & Unexpected Charge Risks

### Resources That Bill Even at Zero Traffic
1. **NAT Gateway** (`$35.04/mo` each in `us-west-1`) — #1 cost driver (**~47%** of right-sized dev bill!).
2. **ALB Base** (`~$18.40/mo`) — bills continuously while provisioned.
3. **Public IPv4 Addresses** (`$3.65/mo` each) — NAT EIP + 2 ALB AZ nodes (`$10.95/mo` dev; `$14.60/mo` 2-NAT HA).
4. **Running ECS Fargate Tasks** (`$10.36–$20.73/mo` per task) — bills continuously while `desired_count >= 1`.
5. **VPC Interface Endpoints** (if added) — `$7.30–$8.76/mo` per AZ per endpoint.
6. **ECR Storage** (`$0.10/GB-mo`), **S3 State** (`<$0.05/mo`), **Route 53 Hosted Zone** (`$0.50/mo`).

### Unexpected Charge Risks & Mitigations
| Risk | Mechanism | Mitigation |
|---|---|---|
| **NAT Gateway runaway egress / pull loop** | Broken ECS deployment crash-looping and re-pulling images repeatedly through NAT (`$0.048/GB`) | Enable `deployment_circuit_breaker { enable = true; rollback = true }` (S3), right-size image, alert on `BytesOutToDestination`. |
| **Unbounded CloudWatch Logs / health-check noise** | Logging `/health` to stdout generates ~**172,800 lines/mo** (2 AZs × 30s interval) even with zero real users | Set `access_log off;` inside `location /health` (fixed in S1); keep `retention_in_days = 7` in dev (30d prod). |
| **Cross-AZ data transfer surprises** | Single NAT GW in `us-west-1a` serving tasks in `us-west-1c` (`$0.02/GB` round-trip) | Monitor data transfer in Cost Explorer; move to S3 Gateway Endpoint / multi-AZ NAT if volume rises (S3). |
| **Forgotten idle resources after experiments** | Orphaned EIPs (`$3.65/mo` each), ALBs, NAT GWs left running outside Terraform | Run approval-gated `terraform-destroy.yml`, verify empty VPC/EIP console after teardown, add `default_tags` (S3). |
| **Unbounded ECR image accumulation** | No `aws_ecr_lifecycle_policy` — every push keeps old layers indefinitely | Add lifecycle policy (keep last 10 tagged, expire untagged after 7 days) in S3. |
| **Missing spend guardrails** | No `aws_budgets_budget` or Cost Anomaly Detection in Terraform | Add monthly AWS Budget alerts (`$25` / `$50` / `$100` actual + forecasted) and AWS Cost Anomaly Detection (`$10`/day threshold) in S3. |

---

## 6. Pricing References

- Amazon ECS Pricing: https://aws.amazon.com/ecs/pricing/
- AWS Fargate Pricing: https://aws.amazon.com/fargate/pricing/
- Amazon VPC Pricing (NAT Gateway & PrivateLink Endpoints): https://aws.amazon.com/vpc/pricing/
- Elastic Load Balancing Pricing (ALB & LCUs): https://aws.amazon.com/elasticloadbalancing/pricing/
- AWS Public IPv4 Address Charge: https://aws.amazon.com/blogs/aws/new-aws-public-ipv4-address-charge-public-ip-insights/
- Amazon Route 53 Pricing: https://aws.amazon.com/route53/pricing/
- Amazon CloudFront Pricing: https://aws.amazon.com/cloudfront/pricing/
