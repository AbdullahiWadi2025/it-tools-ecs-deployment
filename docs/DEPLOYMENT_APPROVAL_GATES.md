# Deployment Approval Gates & Pre-Apply Evidence Packet

> **Policy:** No `terraform apply`, AWS resource creation, or recurring cloud spend may execute without an **explicit, written, gate-specific approval** recorded below. Approval for one gate **never** carries over to the next gate.

---

## Gate Summary

| Gate | Target Stack / Config | Prerequisites | Required Approver | GitHub Environment |
|---|---|---|---|---|
| **Gate 1** | `infra/bootstrap/` (S3 state bucket, GitHub OIDC provider, least-privilege IAM roles, optional KMS & Permissions Boundary) | `LIVE_AWS_VERIFICATION_CHECKLIST.md` complete; live OIDC `sub` claim verified; `terraform validate` & `tflint` pass | Technical Lead / AWS Account Owner | Manual CLI / reviewed PR (`bootstrap`) |
| **Gate 2** | **`dev`** (`infra/envs/dev.tfvars`) — `nat_gateway_count = 1`, `cpu = 256`, `memory = 512`, `desired_count = 1`, `enable_budget_alerts = true` | **Gate 1 approved & applied**; `backend.hcl` pointing to isolated `dev` state key; sample image pushed with immutable `${GITHUB_SHA}`; `infracost` reviewed | Technical Lead | `dev` (or dedicated pre-prod env) |
| **Gate 3** | **`prod`** (`infra/envs/prod.tfvars`) — `nat_gateway_count = 2`, `enable_alb_deletion_protection = true`, `enable_vpc_flow_logs = true`, `enable_alb_access_logs = true`, `enable_waf = true`, `enable_kms_encryption = true`, `log_retention_days = 30`, `enable_budget_alerts = true`, `desired_count >= 2`, `enable_autoscaling = true` | **Gate 2 (`dev`) deployed, smoke-tested, rollback-drilled, and signed off**; prod DNS & `alert_email` confirmed; separate `prod` state key; prod `infracost` & budget threshold approved | Technical Lead **+** Client Stakeholder (for client accounts) | `production` (required reviewers enabled) |

*Note:* For the Go distroless `aws-ecs-starter-kit` sample app, explicitly set `container_user = "65532:65532"` and `container_healthcheck_cmd = ["CMD", "/app/server", "-healthcheck"]` in `tfvars`.

---

## Mandatory Gate Controls

### Gate 1 — `infra/bootstrap/`
- [ ] Confirm `create_oidc_provider` (`true` only if no GitHub OIDC provider exists in the target account).
- [ ] Confirm `github_oidc_sub_format` matches live JWT output.
- [ ] Confirm `state_bucket_name` is globally unique, encrypted, versioned, public-access-blocked, and TLS-only.
- [ ] Confirm `enable_destroy_role = false` unless a temporary drill/dev account explicitly requires it.
- [ ] Confirm Permissions Boundary decision (`create_permissions_boundary` or `permissions_boundary_arn`).
- [ ] Confirm where bootstrap state itself is stored (encrypted backup or migrated to the created S3 bucket).

### Gate 2 — `dev` (`infra/envs/dev.tfvars`)
- [ ] Confirm Gate 1 complete and GitHub Actions variables configured (`AWS_ROLE_ARN` split per workflow, `AWS_REGION`, `ECR_REPOSITORY`, `ECS_CLUSTER`, `ECS_SERVICE`, `TASK_FAMILY`, `CONTAINER_NAME`, `HEALTH_URL`).
- [ ] Confirm `ecr_force_delete = false` (only flip temporarily for explicit teardown drills).
- [ ] Confirm `monthly_budget_usd` and `alert_email` set so AWS Budgets alerts trigger at 50/80/100% actual & 100% forecasted.
- [ ] Confirm post-apply validation plan: `/health`, `/ready`, structured JSON logs, HTTPS/TLS, security headers, and rollback drill.

### Gate 3 — `prod` (`infra/envs/prod.tfvars`)
- [ ] Confirm **written sign-off from Gate 2 (`dev`)** including completed rollback drill RTO.
- [ ] Confirm all mandatory prod flags are enabled (`nat_gateway_count = 2` [or `0` + 3 Interface VPCEs for zero-internet apps], `enable_alb_deletion_protection = true`, `enable_vpc_flow_logs = true`, `enable_alb_access_logs = true`, `enable_waf = true`, `enable_kms_encryption = true`, `log_retention_days = 30`, `enable_budget_alerts = true`, `enable_container_insights = true`, `enable_autoscaling = true`, `desired_count >= 2`).
- [ ] Confirm `cpu`/`memory` validated against load testing (do not use placeholder `512/1024` blindly).
- [ ] Confirm license obligations reviewed (`THIRD_PARTY_LICENSES.md` / `LICENSES.md`).

---

## Pre-Apply Evidence Packet Template (Attach to PR / Approval Issue)

```markdown
### Pre-Apply Evidence Packet — Gate [1 | 2 | 3] (`<env>`)
- **AWS Account ID / Region / Environment:** `<account_id>` / `<region>` / `<env>`
- **State Backend Key:** `s3://<bucket>/<key>`
- **Git Commit SHA / Immutable Image Tag:** `<sha>`
- **Terraform Version:** `1.11.4`

#### 1. Exact Terraform Plan Diff Summary
- Resources to **add / change / destroy / replace:** `+<add> / ~<chg> / -<del>`
- Any destructive or replacing actions? `[ ] None  [ ] Yes (justified below)`
- Saved plan artifact hash / CI run URL: `<link>`

#### 2. Estimated Monthly Cost & Idle-Bill List
- **`infracost` estimate:** `$<amount>/mo` (region: `<region>`)
- **24x7 idle-bill items:** ALB (`~$18–$25`), NAT GW × N (`~$36–$78`), Fargate (`$<x>`), Public IPv4s (`$3.65` ea), WAF (`~$8+` if enabled), KMS CMK (`$1/key`), Flow/ALB/CW Logs, ECR storage
- **Budget alert configured?** `[ ] Yes ($<limit>/mo -> <email>)`

#### 3. Security & IAM Implications
- IAM roles/policies created or modified: `<list>`
- Public exposure changes (SG ingress, ALB, WAF, S3 policies): `<summary>`
- Static scan results (`trivy`, `tflint`, `hadolint`): `<pass/exceptions>`

#### 4. Rollback Strategy
- App rollback target: previous immutable task definition (`PREV_TASK_DEF_ARN`) / `deployment_circuit_breaker` auto-rollback
- Infra rollback plan: `<git revert + reviewed plan/apply | state backup version ID>`

#### 5. Teardown / Destroy Path
- Can environment be cleanly destroyed? `[ ] Yes  [ ] Protected (requires disabling deletion protection / prevent_destroy first)`
- Residual billable items if destroyed (state bucket, KMS 7–30d window, external DNS): `<list>`

#### 6. Written Approval
- **Approver Name & Role:** `<name / role>`
- **Decision:** `[ ] APPROVED  [ ] REJECTED  [ ] CHANGES REQUESTED`
- **Date (UTC):** `YYYY-MM-DD`
- **Notes / Conditions:** `<notes>`
```
