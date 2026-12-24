# Portfolio, Interview Preparation & Career Differentiation Guide

> **Redaction Check Before Sharing Publicly:** Never publish your AWS Account ID, personal email, `.tfvars`, `terraform.tfstate`, ALB IPs, or raw ARNs in LinkedIn posts or public portfolios.

---

## 1. Resume Summary & Bullets

### Concise Project Summary (For Resume / Portfolio)
> **End-to-End AWS ECS Fargate Deployment** (`Terraform · Docker · ECR · GitHub Actions OIDC · ALB · ACM · CloudWatch`) — Designed, secured, and deployed a live containerized web app at `app.provisionglobal.org` on a fresh AWS account with zero static credentials, 4 least-privilege OIDC roles, hardened non-root containers, automated rollbacks, CloudWatch/Budget alerts, and zero disruption to an existing root business website.

### Copy-Paste Resume Bullets (100% Verified)
- Architected and deployed a containerized web application on **AWS ECS Fargate** via modular **Terraform** (2-AZ VPC, private subnets, NAT Gateway, S3 Gateway Endpoint, ALB, subdomain-scoped ACM TLS 1.3, ECR immutable tags, CloudWatch alarms, SNS, and AWS Budgets) without disrupting the existing root domain.
- Implemented passwordless **GitHub Actions OIDC** CI/CD with 4 separated IAM roles (`tf-plan`, `tf-apply`, `ecr-push`, `ecs-deploy`) pinned to **immutable GitHub repository subject IDs**, S3 remote state with native locking (`use_lockfile`), and deployment circuit breaker rollbacks.
- Hardened runtime containers with digest-pinned `nginx:1.28-alpine`, non-root `UID 101:101`, `readonlyRootFilesystem = true`, `capabilities.drop = ["ALL"]`, full HTTP security headers (HSTS/CSP/XFO/nosniff), stdout/stderr logging, and proper `404` handling for missing `/assets/*`.
- Diagnosed and resolved real cloud failures in production: immutable OIDC `sub` claim mismatch, `-dev-` IAM scoping drift, unneeded `ecr:GetAuthorizationToken` login step in `deploy.yml`, fresh-account service-linked roles, and Fargate's `root:root 0755` `/tmp` + disallowed `CHOWN` capability via a 1-second `tmp-init` container.
- Quantified FinOps trade-offs comparing always-on ECS Fargate (~$73–$77/mo `dev` in `us-west-1`) against S3 + CloudFront (~$0–$2/mo) for static SPAs, documenting clear production HA and security upgrade paths.

---

## 2. LinkedIn Project Description & Ready-to-Post Drafts

### LinkedIn "Projects" Section Entry
- **Title:** End-to-End AWS ECS Fargate Deployment (Terraform & GitHub Actions OIDC)
- **URL:** `https://app.provisionglobal.org`
- **Description:**
  Built and deployed a live containerized web application on AWS ECS Fargate in `us-west-1` using modular Terraform and passwordless GitHub Actions OIDC CI/CD. Designed for safe coexistence on a subdomain without affecting an existing root website. Key highlights: 4 least-privilege IAM roles pinned to immutable GitHub OIDC subject IDs, immutable commit-SHA ECR images, non-root read-only `nginx` container (solved Fargate's ephemeral `/tmp` ownership and `CHOWN` restriction via a 1-second `tmp-init` container), TLS 1.3 via ACM, CloudWatch/SNS alarms, $90/mo AWS Budget alerts, and an honest ECS Fargate vs. S3 + CloudFront cost comparison.

### Post Draft 1 — Technical Deep-Dive (Fargate `/tmp` Story)
> **My container passed every local Docker read-only test. Then AWS Fargate crashed it in 1 second.**
>
> Locally: `docker run --read-only --tmpfs /tmp` passed.
> On Fargate: `nginx: [emerg] mkdir() "/tmp/client_temp" failed (13: Permission denied)`.
>
> Why? Local `--tmpfs /tmp` mounts writable (`1777`). On Fargate, an empty ephemeral volume starts as `root:root` (`0755`), blocking non-root `nginx` (`UID 101:101`).
>
> Plot twist #2: Adding `capabilities.add = ["CHOWN", "FOWNER"]` on an init container failed immediately — `ClientException: CHOWN is not allowed on Fargate` (Fargate only permits `SYS_PTRACE` in `capabilities.add`).
>
> Clean fix: A 1-second `tmp-init` container reusing the same pinned image runs `chown 101:101 /tmp && chmod 0700 /tmp` and exits (omitting `capabilities.drop` only for that init step). The main `nginx` container starts via `dependsOn: SUCCESS` and stays strictly non-root, read-only, with `ALL` capabilities dropped.
>
> Cloud runtimes behave differently from local Docker. Debugging that gap end-to-end is real cloud engineering.
>
> #AWS #DevOps #ECS #Fargate #Terraform #Docker #CloudSecurity

### Post Draft 2 — Security & Least Privilege (OIDC Story)
> **I refused to widen an IAM policy to fix a broken GitHub Actions deploy.**
>
> Three real IAM lessons from wiring passwordless AWS OIDC on ECS Fargate:
>
> 1. **Immutable GitHub OIDC `sub` claims:** Our repo emitted `repo:owner@id/repo@id:...` (`use_immutable_subject: true`), not `repo:owner/repo:...`. Instead of weakening trust, I updated all 4 IAM trust policies in place to match the immutable IDs.
> 2. **4 separated roles:** Split CI into `tf-plan` (read-only), `tf-apply` (`dev` environment only), `ecr-push` (one repo), and `ecs-deploy` (one cluster/service).
> 3. **Remove unneeded steps before adding permissions:** `deploy.yml` failed with `ecr:GetAuthorizationToken`. Checking the workflow showed it never pulled/pushed images — it only fetched the registry hostname! Removing `amazon-ecr-login` and using `aws sts get-caller-identity` fixed the deploy while keeping IAM strictly least-privilege.
>
> #AWSSecurity #IAM #OIDC #GitHubActions #DevSecOps #Terraform

### Post Draft 3 — Architecture + Cost Honesty
> **Just launched a live AWS ECS Fargate deployment with zero static AWS keys — plus an honest cost lesson.**
>
> Built with modular Terraform (2-AZ VPC, private subnets, NAT GW, S3 Gateway Endpoint, ALB, subdomain-scoped ACM TLS 1.3), immutable SHA ECR tags, hardened non-root `nginx`, CloudWatch/SNS alarms, and a $90/mo budget alert (reminder: alerts ≠ spending caps!).
>
> **FinOps reflection:** Running this static SPA 24/7 on ECS Fargate costs ~$73–$77/mo in `us-west-1` (mostly NAT GW + ALB). For purely static frontends, **S3 + CloudFront (~$0–$2/mo)** is usually the smarter choice — which is why I also built an optional `static_spa` Terraform module. Knowing *when not to use* the heavier stack matters as much as building it.
>
> #AWS #Terraform #FinOps #CloudArchitecture #PlatformEngineering #DevOps

---

## 3. STAR-Style Project Walkthrough (60–90 Seconds)

- **Situation:** I needed to deploy a containerized web app onto a brand-new AWS account under `app.provisionglobal.org` without disrupting the live root website (`provisionglobal.org`), and I wanted production-style automation instead of manual console setup.
- **Task:** Build a repeatable, Terraform-managed ECS Fargate platform with passwordless GitHub Actions OIDC CI/CD, hardened containers, HTTPS, monitoring, and transparent cost guardrails.
- **Action:** Modularized VPC, ECR, ACM, ALB, ECS, observability, and IAM bootstrap in Terraform with S3 remote state and native lockfiles. Split CI into 4 least-privilege OIDC roles pinned to immutable GitHub subject IDs. During rollout I diagnosed and fixed 5 real issues: immutable OIDC `sub` mismatches, `-dev-` IAM scoping drift, an unnecessary `amazon-ecr-login` step in `deploy.yml`, missing fresh-account service-linked roles/SNS/Budgets permissions, and Fargate's `root:root 0755` `/tmp` volume crash via a 1-second `tmp-init` container. Verified live DNS isolation and HTTPS responses before closing out.
- **Result:** The app runs live at `https://app.provisionglobal.org` (`HTTP/2 200`, valid TLS 1.3, `/health` OK, `/assets/missing.js` returning `404`), automated deploy completed in `1m12s` with health verification, SNS alarms are confirmed, and the root website never experienced downtime.

---

## 4. 15 Technical Interview Questions & Answers (Based on This Exact Project)

### IAM & OIDC
**1. Why use GitHub Actions OIDC instead of storing `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` in GitHub?**  
Static IAM user keys never expire automatically, are easy to leak in logs or forks, and require manual rotation. With OIDC, GitHub issues a short-lived signed JWT per job (`audience = sts.amazonaws.com`), AWS STS validates it against the IAM OIDC provider, and the job receives temporary credentials scoped strictly to one role for the duration of that run.

**2. What broke with your OIDC `sub` claim, and why did `tf-apply` look different from `tf-plan`?**  
Two distinct gotchas hit simultaneously: (1) This repository had GitHub's `use_immutable_subject: true` enabled, so JWTs contained numeric owner/repo IDs (`repo:<OWNER>@<OWNER_ID>/<REPO>@<REPO_ID>:...`) instead of plain names — blocking rename/recreate spoofing attacks. (2) Jobs that declare a GitHub `environment:` (like `tf-apply` using `environment: dev`) emit `:environment:dev` *instead of* `:ref:refs/heads/main`. Matching each role's trust policy exactly fixed all four roles in place.

**3. Why did you remove `amazon-ecr-login` from `deploy.yml` instead of granting `ecr:GetAuthorizationToken`?**  
`deploy.yml` never runs `docker pull` or `docker push` — it only updates the ECS task definition image string. It had been calling `amazon-ecr-login` solely to read `outputs.registry`. Deriving `<ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com` from `aws sts get-caller-identity` (which works for any IAM identity) removed an unnecessary failure point and kept `it-tools-github-ecs-deploy` strictly least-privilege.

**4. Why create ELB and ECS service-linked roles from your admin CLI instead of giving CI `iam:CreateServiceLinkedRole`?**  
Service-linked roles only need to exist once per AWS account. Granting `iam:CreateServiceLinkedRole` permanently to a CI role widens its blast radius unnecessarily for a one-time account initialization step.

### Terraform & State
**5. How does Terraform state locking work here without DynamoDB?**  
`infra/provider.tf` uses the S3 backend with `use_lockfile = true` (supported in Terraform `>= 1.10`; repo uses `1.11.4`), which creates a conditional `.tflock` object directly in S3 using S3's conditional writes — eliminating DynamoDB table cost and maintenance.

**6. What happens if `terraform apply` runs after `deploy.yml` has rolled out a new container image?**  
Nothing gets reverted, because `aws_ecs_service.frontend` includes `lifecycle { ignore_changes = [task_definition, desired_count] }`. That cleanly separates infrastructure ownership (Terraform) from application release ownership (`deploy.yml`) and future autoscaling adjustments.

**7. What is the risk of `infra/bootstrap/terraform.tfstate` living locally on your Mac?**  
Loss or corruption of that local file means losing Terraform's mapping to the S3 state bucket, OIDC provider, and 4 IAM roles (requiring manual `terraform import` to recover), and it blocks multi-operator collaboration. It must be backed up securely off-repo and eventually migrated to a dedicated remote backend or Terraform Cloud.

**8. Why did you keep `aws_vpc_security_group_*_rule` resources in root `infra/main.tf` instead of inside the ALB and ECS modules?**  
ALB needs egress to the ECS SG, and ECS needs ingress from the ALB SG. Defining inline rules inside both modules creates a circular dependency (`module.alb` ↔ `module.ecs`). Standalone rule resources in `infra/main.tf` break that cycle cleanly.

### ECS Networking & Containers
**9. Why did `readonlyRootFilesystem = true` pass locally in Docker but fail on AWS Fargate?**  
Local testing used `--tmpfs /tmp:rw,mode=1777`, which is writable by non-root users. Fargate doesn't support `tmpfs` and instead provisions an empty ephemeral volume owned by `root:root` (`0755`). Non-root `nginx` (`101:101`) hit `Permission denied` creating `/tmp/client_temp`. Adding `capabilities.add: ["CHOWN", "FOWNER"]` also failed because Fargate only allows `SYS_PTRACE` in `capabilities.add`. The fix was a 1-second `tmp-init` container reusing the pinned image to `chown 101:101 /tmp && chmod 0700 /tmp` (omitting `capabilities.drop` only on that short-lived init container) with `dependsOn: SUCCESS` on the main container.

**10. What happens if the single NAT Gateway in `us-west-1a` goes down?**  
Tasks in **both** `us-west-1a` and `us-west-1c` lose outbound internet access (and any non-S3 AWS API calls like CloudWatch Logs or `ecr.api` token/metadata calls) because both private route tables point to that single NAT Gateway. Production fixes this by setting `nat_gateway_count = 2` (one per AZ) or adding VPC Interface Endpoints (`ecr.api`, `ecr.dkr`, `logs`).

### ALB, Health Checks & HTTPS
**11. Why did you set `try_files $uri =404;` on `/assets/*` and `access_log off;` on `/health`?**  
In a default SPA config (`try_files $uri /index.html;`), a missing or stale JS bundle returns `HTTP 200` with HTML, causing silent MIME-type errors in browsers and breaking caching/monitoring. Returning `404` on `/assets/*` catches broken asset references immediately. Setting `access_log off;` on `/health` avoids polluting CloudWatch Logs with ~172,800 repetitive 30-second ALB health checks per month (2 AZs × 2/min × 720 hrs).

**12. Why did you need *two* DNS records for `app.provisionglobal.org`?**  
Record #1 (`_hash.app` `CNAME` → `acm-validations.aws`) proves domain ownership so ACM can issue and auto-renew the TLS certificate; no user traffic flows through it. Record #2 (`app` `CNAME` → `<alb_dns_name>`) overrides the zone's existing `*` wildcard and routes user traffic strictly for `app.provisionglobal.org` to the ALB while leaving root `provisionglobal.org` untouched.

### CI/CD Failures, Security & Cost
**13. Why did the first full Terraform apply hang or fail before creating the ALB and ECS service?**  
Two distinct reasons: (1) Requesting ACM + waiting on `aws_acm_certificate_validation` inside a single CI apply times out if the DNS validation `CNAME` hasn't been added yet — so we targeted `module.acm.aws_acm_certificate.main` first, added DNS, confirmed propagation, then ran full apply. (2) Brand-new AWS accounts lack the ELB and ECS service-linked roles, and `tf-apply` lacked `sns:GetSubscriptionAttributes` and `budgets:TagResource`.

**14. Does `scan_on_push = true` in ECR protect you from deploying vulnerable containers?**  
No. AWS Basic `scan_on_push` is **advisory only** — it records CVEs in ECR after the push finishes but does **not** block `deploy.yml` or ECS from running the image. Our `DEPENDENCY_CVE_REPORT.md` found `160` prod npm advisories and `105` Alpine OS CVEs; blocking bad builds requires a failing CI gate (e.g., Trivy with `--exit-code 1` on fixed CRITICAL/HIGH) plus regular dependency and base-image updates.

**15. If someone sets `desired_count = 0` on ECS, will their AWS bill drop to `$0`?**  
No — **and neither will the `$90` AWS Budget stop spend.** Scaling ECS to `0` stops only Fargate compute (`~$10/mo`). The NAT Gateway + EIP (`~$37–$39/mo`) and ALB + 2 IPv4s (`~$26–$27/mo`) bill 24/7 even with zero traffic. To pause `dev` spend, run `terraform destroy`.

---

## 5. Professional Differentiation (Honest Senior Critique)

### What Is Genuinely Impressive
1. **Real debugging over happy-path tutorials:** Every major failure (immutable OIDC, `-dev-` scoping, `ecr:GetAuthorizationToken`, fresh-account SLRs, Fargate `/tmp` + `CHOWN`) was diagnosed from real logs and fixed properly in PRs #1–#3.
2. **Security discipline under pressure:** Refused to widen IAM policies (`ecr:GetAuthorizationToken`, `iam:CreateServiceLinkedRole`), kept immutable OIDC subjects, dropped `ALL` capabilities on the long-running app container, and avoided storing static AWS keys.
3. **Production-domain safety:** Verified DNS before and after cutover, scoped ACM strictly to the subdomain, and left the existing business website intact.
4. **Intellectual honesty & FinOps maturity:** Clearly separates live `dev` vs. coded `prod` features, admits known CVEs/GPLv3/CI gaps, and openly points out when S3 + CloudFront (`~$0–$2/mo`) beats ECS Fargate (`~$73–$77/mo`).

### Weaknesses a Senior DevOps Engineer or Client Will Notice
1. **Security scanners aren't wired into `ci.yml` yet** — Trivy, Checkov, TFLint, Hadolint, Gitleaks, and actionlint were run locally, not enforced automatically on every PR.
2. **Known unpatched CVEs in the demo app/image** (`160` prod npm advisories, `105` Alpine OS CVEs documented in `DEPENDENCY_CVE_REPORT.md`).
3. **`infra/bootstrap/terraform.tfstate` is local** (single-laptop risk, no automated backup/lock), and `infra/bootstrap/main.tf` still uses broad wildcard actions (e.g., `ec2:*`, `ecs:*`) in parts of the `tf-apply` policy.
4. **Single-task, single-NAT `dev` topology** — no HA across AZs, no WAF, no ALB access logs, no VPC Flow Logs, no Container Insights, and no external synthetic uptime check.
5. **No PR-level Terraform plan comment & no root `LICENSE`** — PRs validate syntax only (plan runs after merge to `main`), and licensing review is still open. Also note the `it-tools` app itself is a static SPA running on Fargate (great learning demo, heavier than necessary in real client production).

### Top 5 Highest-Value Next Improvements (Prioritized)

| Rank | Improvement | Business Value | Tech Learning | Risk Reduction | Cost Impact |
| --- | --- | --- | --- | --- | --- |
| **1** | **Wire `tflint`, `checkov`, `hadolint`, `actionlint`, `gitleaks`, and `trivy` into `.github/workflows/ci.yml`** | High (repeatable quality gate for clients) | Medium | High | `$0` (GitHub Actions free minutes) |
| **2** | **Swap demo app / remediate CVEs + bump digest-pinned `nginx` image** (or use the permissive starter-kit sample app) | High (unblocks real client/commercial reuse) | Medium | Critical | `$0` |
| **3** | **Deploy a parallel S3 + CloudFront demo (`infra/examples/static-spa/`)** and document a live side-by-side comparison | High (shows clients you pick the right tool, not the priciest) | Medium | Low | `~$0–$2/mo` |
| **4** | **Run a clean-account destroy → redeploy → rollback drill & document timings** (plus optional `bootstrap` remote state / Route 53 automation) | High (proves full lifecycle ownership & lowers idle bill) | High | High | Saves `~$70/mo` when torn down |
| **5** | **Harden `tf-apply` IAM & add PR-level `terraform plan` + synthetic uptime check (Route 53 / canary)** | Medium–High (enterprise polish) | High | Medium–High | `~$0.50–$2/mo` |

*(If actively interviewing, pair this live project with **AWS Certified Solutions Architect – Associate (SAA-C03)** and practice explaining each of the 15 Q&As out loud without notes. Be transparent about using AI as an engineering multiplier while clearly owning every architecture decision, plan review, approval gate, and live verification.)*
