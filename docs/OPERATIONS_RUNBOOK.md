# Operations Runbook

All commands below match the actual deployed resource names in `us-west-1`. Account-specific values use placeholders (`<AWS_ACCOUNT_ID>`, `<TF_STATE_BUCKET>`, `<TARGET_GROUP_ARN>`, `<PREVIOUS_GIT_SHA>`).

> **Safety Rule:** Always verify your active AWS identity (`aws sts get-caller-identity`) before running write or destroy commands.

---

## 1. Check ECS Service & Task Health

```bash
# Confirm active AWS account & region
aws --no-cli-pager sts get-caller-identity

# Service desired/running/pending counts, active task definition & recent events
aws --no-cli-pager ecs describe-services \
  --region us-west-1 \
  --cluster it-tools-dev-cluster \
  --services it-tools-dev-frontend-service \
  --query 'services[0].{Status:status,Desired:desiredCount,Running:runningCount,Pending:pendingCount,TaskDef:taskDefinition,Events:events[:6].[createdAt,message]}'

# Expect: Status=ACTIVE, Desired=1, Running=1, Pending=0
```

Check ALB target group health (look up `<TARGET_GROUP_ARN>` first if needed):

```bash
TG_ARN="$(aws --no-cli-pager elbv2 describe-target-groups \
  --region us-west-1 \
  --names it-tools-dev-frontend-tg \
  --query 'TargetGroups[0].TargetGroupArn' \
  --output text)"

aws --no-cli-pager elbv2 describe-target-health \
  --region us-west-1 \
  --target-group-arn "$TG_ARN" \
  --query 'TargetHealthDescriptions[].{Target:Target.Id,Port:Target.Port,State:TargetHealth.State,Reason:TargetHealth.Reason}'

# Expect: State="healthy", Port=8080
```

Check the 5 CloudWatch alarms:

```bash
aws --no-cli-pager cloudwatch describe-alarms \
  --region us-west-1 \
  --alarm-name-prefix it-tools-dev- \
  --query 'MetricAlarms[].{Alarm:AlarmName,State:StateValue,Reason:StateReason}' \
  --output table
```

---

## 2. Inspect CloudWatch Logs

Both containers write to `/ecs/it-tools-dev-frontend` (stream prefixes `ecs/` for `it-tools-dev-frontend` and `tmp-init/` for the init container):

```bash
# Tail recent logs (last 15 minutes)
aws --no-cli-pager logs tail /ecs/it-tools-dev-frontend --region us-west-1 --since 15m

# Follow live logs
aws --no-cli-pager logs tail /ecs/it-tools-dev-frontend --region us-west-1 --follow

# Filter nginx errors/warnings only
aws --no-cli-pager logs tail /ecs/it-tools-dev-frontend \
  --region us-west-1 --since 1h --filter-pattern "emerg OR error OR warn"
```

*(Routine `/health` requests are silenced via `access_log off;` in `nginx.conf`, so logs stay clean and low-cost.)*

---

## 3. Verify Application, HTTPS & Root Domain Isolation

```bash
# 1. Health endpoint (expect HTTP/2 200 + {"status":"ok"})
curl -sS -i https://app.provisionglobal.org/health

# 2. Main page + security headers (expect HTTP/2 200, TLS verify 0)
curl -sS -D - -o /dev/null -w "\nFINAL: HTTP %{http_code} | TLS verify: %{ssl_verify_result}\n" \
  https://app.provisionglobal.org/

# 3. Missing static asset (expect HTTP 404, NOT 200 text/html)
curl -sS -o /dev/null -w "GET /assets/missing.js -> HTTP %{http_code}\n" \
  https://app.provisionglobal.org/assets/missing.js

# 4. HTTP -> HTTPS redirect (expect 301 -> https://app.provisionglobal.org:443/)
curl -sS -o /dev/null -w "HTTP / -> %{http_code} Location: %{redirect_url}\n" \
  http://app.provisionglobal.org/

# 5. DNS verification (confirm root provisionglobal.org A record is unchanged)
dig +short CNAME app.provisionglobal.org
dig +short A provisionglobal.org
```

---

## 4. Diagnose Failed Deployments

### A. Task Fails to Start (`Running: 0`, Circuit Breaker Rolls Back)
Inspect the most recently stopped tasks and exit codes:

```bash
STOPPED_TASKS="$(aws --no-cli-pager ecs list-tasks \
  --region us-west-1 \
  --cluster it-tools-dev-cluster \
  --desired-status STOPPED \
  --query 'taskArns[0:3]' \
  --output text)"

aws --no-cli-pager ecs describe-tasks \
  --region us-west-1 \
  --cluster it-tools-dev-cluster \
  --tasks $STOPPED_TASKS \
  --query 'tasks[].{Task:taskArn,LastStatus:lastStatus,StopCode:stopCode,StoppedReason:stoppedReason,Containers:containers[].{Name:name,ExitCode:exitCode,Reason:reason}}'
```

Common causes already verified in this project:

| Symptom | Root Cause | Fix |
| --- | --- | --- |
| `mkdir() "/tmp/client_temp" failed (13: Permission denied)` | Missing/broken `tmp-init` container on Fargate's `root:root 0755` ephemeral `/tmp` volume | Ensure task def includes `tmp-init` (`chown 101:101 /tmp && chmod 0700 /tmp`) and `dependsOn: SUCCESS` |
| `ClientException: CHOWN is not allowed on Fargate` | `capabilities.add` included `CHOWN` (Fargate allows only `SYS_PTRACE`) | Omit `linuxParameters.capabilities` on `tmp-init` only; keep `drop = ["ALL"]` on main container |
| `CannotPullContainerError` | Image tag missing in ECR, NAT/S3 endpoint broken, or exec role missing permissions | Verify tag exists in ECR (`aws ecr describe-images`), check NAT route table & `it-tools-dev-ecs-task-execution-role` |
| ALB `503 Service Temporarily Unavailable` | Target group has 0 healthy targets (task starting or failing `/health` on port `8080`) | Check `describe-target-health` + CloudWatch logs + SG rule `ALB SG -> ECS SG :8080` |

### B. GitHub Actions Workflow Failures
```bash
# Inspect latest runs & failed logs via GitHub CLI
gh run list --repo AbdullahiWadi2025/it-tools-ecs-deployment --limit 10
gh run view <RUN_ID> --repo AbdullahiWadi2025/it-tools-ecs-deployment --log-failed
```

Common CI causes already encountered:
- **`Not authorized to perform sts:AssumeRoleWithWebIdentity`:** Check whether GitHub's `sub` claim uses immutable IDs (`gh api repos/<OWNER>/<REPO>/actions/oidc/customization/sub`) and verify `:environment:dev` vs `:ref:refs/heads/main`.
- **`403 Forbidden` on ECR push:** Verify `ecr_repository_name` in `infra/bootstrap/terraform.tfvars` matches `it-tools-dev-frontend` (not `it-tools-frontend`).
- **Missing `aws_lb` / `aws_ecs_service` permissions on a brand-new account:** Create the ELB and ECS service-linked roles once via admin CLI (`aws iam create-service-linked-role`).

---

## 5. Roll Back to a Previous Working Container Image

Every pushed image uses an **immutable Git commit SHA** (never `:latest`).

### Option A — Roll Back via GitHub Actions (Recommended)
1. Find the previous working image tag in ECR:
   ```bash
   aws --no-cli-pager ecr describe-images \
     --region us-west-1 \
     --repository-name it-tools-dev-frontend \
     --query 'sort_by(imageDetails,&imagePushedAt)[*].{Tag:imageTags[0],Pushed:imagePushedAt}' \
     --output table
   ```
2. Dispatch `deploy.yml` on `main` with that known-good commit SHA:
   ```bash
   gh workflow run deploy.yml \
     --repo AbdullahiWadi2025/it-tools-ecs-deployment \
     --ref main \
     -f image_tag=<PREVIOUS_GIT_SHA>
   ```
   `deploy.yml` registers a new task-definition revision pointing to `<PREVIOUS_GIT_SHA>`, updates the service, waits for `services-stable`, and verifies `https://app.provisionglobal.org/health`.

### Option B — Emergency Direct Task Definition Rollback (CLI)
```bash
# List recent task definition revisions
aws --no-cli-pager ecs list-task-definitions \
  --region us-west-1 \
  --family-prefix it-tools-dev-frontend-task \
  --sort DESC

# Point the service directly to a previous ACTIVE revision number
aws --no-cli-pager ecs update-service \
  --region us-west-1 \
  --cluster it-tools-dev-cluster \
  --service it-tools-dev-frontend-service \
  --task-definition it-tools-dev-frontend-task:<GOOD_REVISION>

aws --no-cli-pager ecs wait services-stable \
  --region us-west-1 \
  --cluster it-tools-dev-cluster \
  --services it-tools-dev-frontend-service
```

*(Because `infra/modules/ecs/main.tf` sets `lifecycle { ignore_changes = [task_definition, desired_count] }`, subsequent Terraform runs will not revert your rollback.)*

---

## 6. Safely Destroy Development Infrastructure (Pause Costs)

> **Warning:** Scaling ECS `desired_count` to `0` stops Fargate compute charges (~`$10/mo`), **not** NAT Gateway (`~$33–$35/mo`), ALB (`~$18–$19/mo`), or Public IPv4 (`$10.95/mo`) charges. To pause dev costs, run a full destroy.

### Prerequisites & Precautions
- Ensure `ecr_force_delete = false` if you want to retain ECR images (if you want ECR deleted too, empty images manually or confirm before enabling `force_delete`).
- Do **not** destroy `infra/bootstrap/` unless permanently retiring the project — keeping the S3 state bucket and OIDC roles makes redeploying later fast.
- Do **not** delete your root `provisionglobal.org` DNS `A` record. Only remove the `app` `CNAME` record if taking `app.provisionglobal.org` offline (or keep the ACM validation `CNAME` if redeploying soon).

### Option A — Via Local Admin CLI
```bash
# Initialize against the dev remote state (no backend.hcl committed)
terraform -chdir=infra init -reconfigure \
  -backend-config="bucket=<TF_STATE_BUCKET>" \
  -backend-config="key=it-tools/dev/terraform.tfstate" \
  -backend-config="region=us-west-1" \
  -backend-config="encrypt=true" \
  -backend-config="use_lockfile=true"

# Always review the destroy plan first!
terraform -chdir=infra plan -destroy -var-file=envs/dev.tfvars -out=tfdestroy

# Only after confirming every resource in tfdestroy belongs to dev:
terraform -chdir=infra apply tfdestroy
rm -f infra/tfdestroy
```

### Option B — Via GitHub Actions (`terraform-destroy.yml`)
Currently **`enable_destroy_role = false`** in `infra/bootstrap/terraform.tfvars`, so the automated destroy role is intentionally disabled. To use `terraform-destroy.yml`, first enable `enable_destroy_role = true` in bootstrap, set `AWS_ROLE_TF_DESTROY_ARN`, configure the `destroy` GitHub Environment (with required reviewer), then dispatch with `environment=dev` and `confirm=DESTROY`.

### Post-Destroy Cost Verification
Confirm in the AWS Console (`us-west-1`) that:
- `it-tools-dev-alb` is gone
- NAT Gateway is `deleted` (takes a few minutes) and its Elastic IP is released
- ECS cluster has 0 running tasks
- Check AWS Cost Explorer 24–48 hours later to confirm hourly charges dropped near `$0` (only tiny S3 state / retained ECR image storage persists).
