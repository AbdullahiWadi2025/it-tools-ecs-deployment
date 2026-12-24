# Case Study: Migrating & Deploying a Containerized Web Application on AWS ECS Fargate

**Prepared for:** Provision Global  
**Live Demonstration:** [https://app.provisionglobal.org](https://app.provisionglobal.org)  
**Environment:** AWS (`us-west-1`) · **IaC:** Terraform · **CI/CD:** GitHub Actions (OIDC)

---

## Executive Summary

Provision Global deployed a live, HTTPS-secured web application (`it-tools`, a browser-based suite of developer utilities) onto a fresh AWS account using **Amazon ECS Fargate**, **Terraform**, and **passwordless GitHub Actions CI/CD** — **without interrupting the existing root business website (`provisionglobal.org`)**.

This deployment serves as a transparent reference architecture demonstrating how small and mid-sized businesses can move applications to AWS safely, repeatably, and with clear visibility into security and ongoing cloud costs.

---

## The Problem

Small businesses and growing engineering teams often run into the same hurdles when moving an application to AWS:

1. **Risk of breaking an existing website or domain** during cloud cutover.
2. **Manual, error-prone console setups** that no one can reproduce or audit six months later.
3. **Weak CI/CD security practices** — such as storing long-lived AWS administrator keys in GitHub secrets or pushing mutable `:latest` container tags.
4. **Unexpected cloud bills** caused by running always-on networking and compute without cost estimates or alerts.
5. **"Works on my laptop" failures** when hardened containers meet real cloud runtime behavior.

---

## The Solution

Provision Global implemented an automated, Infrastructure-as-Code deployment isolated on a dedicated subdomain (`app.provisionglobal.org`):

- **Zero-disruption subdomain architecture:** Scoped the HTTPS certificate and DNS `CNAME` record strictly to `app.provisionglobal.org`, leaving the root business site (`provisionglobal.org`) and existing wildcard DNS untouched.
- **Repeatable Terraform modules:** Organized VPC networking, ECR container registry, ACM TLS, Application Load Balancer, ECS Fargate compute, and CloudWatch/SNS observability into modular Terraform code with remote encrypted S3 state and native locking.
- **Passwordless, least-privilege CI/CD:** Connected GitHub Actions to AWS via OpenID Connect (OIDC) using four separated IAM roles (`tf-plan`, `tf-apply`, `ecr-push`, `ecs-deploy`) pinned to immutable repository IDs — zero static AWS keys stored in GitHub.
- **Hardened container runtime:** Multi-stage Docker build on digest-pinned `nginx:1.28-alpine`, non-root user (`101:101`), read-only root filesystem, dropped Linux capabilities on the application container, strict HTTP security headers (HSTS, CSP, `X-Frame-Options`, `nosniff`), and proper `404` responses for missing assets.
- **Operational visibility & budget guardrails:** Five CloudWatch alarms (unhealthy targets, ALB 5xx, target 5xx, CPU >80%, memory >80%) wired to SNS email alerts, plus a $90/month AWS Budget alert (alert-only, not a spending cap).

---

## Architecture Overview

```text
Browser ──HTTPS 443──► External DNS (app CNAME only; root A untouched)
                            │
                            ▼
                 Application Load Balancer (TLS 1.3, HTTP -> HTTPS 301)
                            │  port 8080 (ALB SG -> ECS SG only)
                            ▼
                 ECS Fargate Task (Private Subnets, 256 CPU / 512 MiB)
                   ├─ tmp-init (1s ephemeral setup, exits)
                   └─ nginx (non-root 101:101, read-only rootfs, cap-drop ALL)
                            │
                            ▼
                 CloudWatch Logs (7d) + 5 Alarms + $90 Budget ──► SNS Email
```

CI/CD runs entirely through GitHub Actions → OIDC → Amazon ECR (immutable Git SHA image tags) → ECS Fargate rolling update with automatic deployment circuit breaker rollback.

---

## Implementation Highlights (Real Engineering Issues Solved)

During live deployment to a brand-new AWS account, the engineering workflow caught and resolved several real-world issues rather than bypassing controls:

- **Immutable OIDC identity enforcement:** Discovered the GitHub repository emits immutable numeric subject claims (`use_immutable_subject: true`) and updated all four AWS IAM trust policies in place to preserve that stronger protection.
- **Eliminated unnecessary IAM permissions:** When the ECS deploy workflow requested `ecr:GetAuthorizationToken`, root-cause analysis showed the step wasn't needed at all — removing `amazon-ecr-login` fixed deployment while keeping IAM strictly least-privilege.
- **Resolved Fargate read-only filesystem behavior:** Local Docker `--read-only` tests passed, but real Fargate tasks exited because empty ephemeral volumes are created as `root:root` (`0755`) and Fargate disallows adding `CHOWN`. Solved with a 1-second `tmp-init` container reusing the pinned image, keeping the running web container locked down.
- **Clean separation of infrastructure vs. app deployments:** Configured Terraform `ignore_changes` on task definition and desired count so routine infrastructure runs never revert live application releases.

---

## Verified Results

All checks below were executed directly against the live endpoint after deployment (no synthetic or projected metrics):

- **Application live over HTTPS:** `https://app.provisionglobal.org/` returns `HTTP/2 200` with a valid AWS ACM TLS certificate and full security headers.
- **Health endpoint verified:** `https://app.provisionglobal.org/health` returns `HTTP/2 200` with `{"status":"ok"}`.
- **Static asset handling fixed:** Missing files under `/assets/*` return `HTTP 404` instead of fallback HTML.
- **HTTP redirected to HTTPS:** `http://app.provisionglobal.org/` returns `301` to `https://app.provisionglobal.org:443/`.
- **Existing business website protected:** `provisionglobal.org` kept its original DNS `A` record and remained reachable throughout deployment.
- **Automated deploy proven:** `Deploy to ECS` rolled out the updated task definition, waited for ECS service stability, and passed its automated live health check in `1m12s` (`run 51505562268`).
- **Monitoring confirmed:** SNS email subscription confirmed for CloudWatch alarm and AWS Budget notifications.

---

## Business Value for Small Businesses

How this approach helps a small business migrating an application to AWS:

| Client Concern | How This Pattern Addresses It |
| --- | --- |
| *"Don't break my current website."* | Subdomain isolation (`app.<domain>`) + scoped TLS certificate + verified root DNS checks. |
| *"Avoid vendor lock-in or mystery console clicks."* | Entire cloud footprint is documented in modular Terraform code the client owns. |
| *"Don't leave admin passwords sitting around."* | Short-lived OIDC federation + 4 role-scoped CI identities. |
| *"Tell me if it goes down or gets expensive."* | Automated CloudWatch health/error/resource alarms + budget threshold emails. |
| *"Give me the right architecture for my budget."* | Provision Global evaluates container hosting (ECS Fargate) *against* simpler serverless/static hosting (S3 + CloudFront) before recommending spend. |

### Honest Cost & Fit Reflection
The live `dev` ECS Fargate demo costs roughly **`~$73–$77/month`** when running 24/7 in `us-west-1` (driven primarily by the NAT Gateway and Application Load Balancer). For a **purely static web app** with no server-side API, **S3 + CloudFront (`~$0–$2/month` at low traffic)** is usually the smarter client recommendation — and this repository includes an optional `infra/modules/static_spa/` module for exactly that case. ECS Fargate shines when a client needs dynamic backend APIs, private VPC connectivity, custom server runtimes, or consistent container portability.

---

## Production Readiness Note (Scope Boundaries)

This live deployment is intentionally configured as a **cost-conscious `dev` demonstration** (`1` task, `1` NAT Gateway, WAF/Flow Logs/ALB access logs/CMK KMS off). Before onboarding a high-availability or regulated client production workload, Provision Global enables the pre-built production toggles (`prod.tfvars.example`), runs dependency/base-image vulnerability remediation, adds automated CI security scanning gates, completes third-party licensing review, and executes a clean-account deploy/rollback/teardown drill.

---

*Interested in migrating or automating an application on AWS with clear security, cost transparency, and full ownership? Connect with Provision Global to scope an assessment tailored to your workload.*
