# GitHub Setup & Push Guide *(NOT EXECUTED — Awaiting Approval)*

> **Status:** Preparation document only. **No GitHub plugin has been connected, no remote repository has been created, and zero commits have been pushed.** Execute these steps only after explicit Technical Lead approval.

---

## 1. Local Repositories Ready to Publish

| Local Path | Branch | Remotes | Purpose |
|---|---|---|---|
| `/home/antigravity/work/aws-ecs-starter-kit` | `main` | *none* | Clean commercial starter kit (Go stdlib + distroless, hardened Terraform, zero GPLv3/npm deps, zero root `LICENSE`/`NOTICE` until approved) |
| `/home/antigravity/work/it-tools-ecs-deployment` | `feat/phase4-starter-kit-s0-s2` | local `/home/antigravity/audit/it-tools-ecs-deployment` only | Preserved GPLv3 IT-Tools demo repo with Phase 4 S0–S3 hardening + docs |

---

## 2. Create & Push `aws-ecs-starter-kit` *(After Approval)*

1. **Approve and add licensing files first** (do not publish commercially beforehand):
   - Review `docs/licensing-drafts/LICENSE.proposed` and `docs/licensing-drafts/NOTICE.proposed` with legal counsel.
   - Replace `[LEGAL OWNER / ORGANIZATION NAME]` and copy approved files to root `LICENSE` and `NOTICE`.
2. **Create a new GitHub repository** named `aws-ecs-starter-kit` (start **Private** until legal/license approval and clean-account drill complete; **do not** initialize with a conflicting GitHub README or LICENSE).
3. **Inspect local staged diff before committing/pushing:**
   ```bash
   cd /home/antigravity/work/aws-ecs-starter-kit
   git status
   gitleaks dir . --redact --no-banner
   # Verify no .terraform/, *.tfstate*, *.tfvars, .env, or unapproved LICENSE exists
   ```
4. **Add remote & push (requires explicit approval):**
   ```bash
   git remote add origin https://github.com/<ORG_OR_USER>/aws-ecs-starter-kit.git
   git push -u origin main
   ```

---

## 3. Push `feat/phase4-starter-kit-s0-s2` on `it-tools-ecs-deployment` *(After Approval)*

1. **Confirm original remote URL** (do not push directly to `main` — push the feature branch and open a PR):
   ```bash
   cd /home/antigravity/work/it-tools-ecs-deployment
   git remote set-url origin https://github.com/AbdullahiWadi2025/it-tools-ecs-deployment.git
   git status
   git diff --stat main
   ```
2. **Push feature branch & open Draft PR:**
   ```bash
   git push -u origin feat/phase4-starter-kit-s0-s2
   # Open PR targeting main (using GitHub UI or `gh pr create --draft`)
   ```
3. **Verify PR checks:** `ci.yml` (`app` + `terraform`) and `terraform.yml` (`validate` job) should run **without AWS credentials**.

---

## 4. Required GitHub Repository Configuration (Before Any Live CI/CD)

### A. Repository Variables (`Settings → Secrets and variables → Actions → Variables`)
*Do not create static `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets — use OIDC only.*

| Variable | Example / Notes | Used By |
|---|---|---|
| `AWS_REGION` | `us-west-1` *(or `us-west-2` / `us-east-1` for new clients)* | All AWS workflows |
| `AWS_ROLE_ARN` *(or split per-role vars after bootstrap)* | Separate ARNs recommended: `AWS_ROLE_ECR_PUSH_ARN`, `AWS_ROLE_ECS_DEPLOY_ARN`, `AWS_ROLE_TF_PLAN_ARN`, `AWS_ROLE_TF_APPLY_ARN`, `AWS_ROLE_TF_DESTROY_ARN` | `build-push`, `deploy`, `terraform`, `terraform-destroy` |
| `ECR_REPOSITORY` | `<project>-app` *(required in `aws-ecs-starter-kit`)* | `build-push.yml`, `deploy.yml` |
| `ECS_CLUSTER` | `<name_prefix>-cluster` *(required in `aws-ecs-starter-kit`)* | `deploy.yml` |
| `ECS_SERVICE` | `<name_prefix>-service` *(required in `aws-ecs-starter-kit`)* | `deploy.yml` |
| `TASK_FAMILY` | `<name_prefix>-task` *(required in `aws-ecs-starter-kit`)* | `deploy.yml` |
| `CONTAINER_NAME` | `<name_prefix>-app` *(required in `aws-ecs-starter-kit`)* | `deploy.yml` |
| `HEALTH_URL` | `https://<domain>/health` *(required in `aws-ecs-starter-kit`)* | `deploy.yml` |

### B. GitHub Environments (`Settings → Environments`)
| Environment | Required Reviewers | Deployment Branches | Notes |
|---|---|---|---|
| `production` | **≥ 1 reviewer** | `main` only | Gates `terraform.yml` `apply` job (**note:** changes OIDC JWT `sub` claim to `repo:ORG/REPO:environment:production`!) |
| `destroy` | **≥ 1 reviewer** (separate owner if team) | `main` only | Gates `terraform-destroy.yml` (paired with typed `'DESTROY'` confirmation input) |

### C. Branch Protection Rules (`Settings → Rules → Rulesets` / `Branch protection`)
- Protect `main`:
  - Require pull request before merging (`≥ 1` approving review)
  - Require status checks to pass (`CI / Sample App Vet, Test & Build`, `CI / Terraform Format, Validate & Contract Tests`)
  - Block force pushes and branch deletions
  - Require signed commits (recommended for commercial starter kit)

---

## 5. Pre-Push Safety Verification Checklist
- [ ] `gitleaks` shows `0` real secrets in history/working tree
- [ ] No `.terraform/`, `*.tfstate*`, `*.tfvars`, `*.tfplan`, `.env*`, or `node_modules/` staged
- [ ] No unapproved `LICENSE` or `NOTICE` files committed
- [ ] Confirm repo visibility (**Private** initially for `aws-ecs-starter-kit`)
- [ ] Technical Lead written approval received for exact repo name & branch push
