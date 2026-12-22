# Terraform Bootstrap Stack

Provisions the foundational resources required before running the main workload stack in `infra/`:

1. **Remote State S3 Bucket** — encrypted (`AES256` default or optional KMS), versioned, public-access-blocked, TLS-only policy, noncurrent version retention lifecycle, and `prevent_destroy = true`.
2. **GitHub Actions OIDC Provider** — `token.actions.githubusercontent.com` (toggleable if the account already has one).
3. **Split Least-Privilege IAM Roles** —
   - `ecr-push`: auth + push/pull scoped to the target ECR repository.
   - `ecs-deploy`: update/wait scoped to the target ECS service + `PassRole` restricted to `ecs-tasks.amazonaws.com`.
   - `tf-plan`: read-only AWS describe/list/get + S3 state read + native `.tflock` write.
   - `tf-apply`: scoped to the `production` GitHub environment.
   - `tf-destroy` *(optional, `enable_destroy_role = true`)*: scoped to the `destroy` GitHub environment.
4. **Optional IAM Permissions Boundary** (`create_permissions_boundary = true`).

## IMPORTANT: Verify GitHub OIDC `sub` Claim Format Before Apply

Before running `terraform apply` on this stack, inspect a real GitHub Actions OIDC token `sub` claim from your repository:

- Standard branch claim: `repo:<owner>/<repo>:ref:refs/heads/main`
- Immutable ID claim (seen in some repos, including `docs/github-oidc-trust-policy.json`): `repo:<owner>@<id>/<repo>@<id>:ref:refs/heads/main` — set `github_oidc_sub_format = "custom"` and `github_oidc_repo_subject = "repo:<owner>@<id>/<repo>@<id>"`.
- **Environment override:** Whenever a GitHub Actions job declares `environment: <name>`, GitHub emits `:environment:<name>` **instead of** `:ref:refs/heads/main`. The `tf-apply` and `tf-destroy` trust policies match `:environment:<env_name>` directly.

## Local Validation (No AWS Credentials Required)

```bash
terraform fmt -check -recursive infra/bootstrap/
terraform -chdir=infra/bootstrap init -backend=false
terraform -chdir=infra/bootstrap validate
```

## First-Time Apply Flow (Requires Explicit Approval)

Run locally once with admin AWS credentials (using local state, then optionally migrate bootstrap state into the created bucket):

```bash
cp infra/bootstrap/terraform.tfvars.example infra/bootstrap/terraform.tfvars
terraform -chdir=infra/bootstrap init
terraform -chdir=infra/bootstrap plan
# After human review & written approval:
terraform -chdir=infra/bootstrap apply
```
