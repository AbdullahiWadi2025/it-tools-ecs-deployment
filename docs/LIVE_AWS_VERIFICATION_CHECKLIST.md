# Live AWS Verification Checklist (Read-Only)

> **Status:** Future approved phase only. **Do NOT request, paste, or commit AWS credentials until written approval is granted.**  
> **Scope:** Read-only discovery against existing `it-tools-ecs-deployment` resources (`us-west-1`, `tm.awstutorpro.com`, `abdullahi-it-tools-terraform-state`) and real GitHub OIDC claim verification. Zero mutations permitted.

**Prerequisites:** AWS CLI v2, `jq`, `dig`, `curl`, Terraform `1.11.4`, `infracost` (optional), and a **read-only IAM role/session**.

---

## 1. Identity & Region Sanity Check
```bash
export AWS_REGION="us-west-1"
export STATE_BUCKET="abdullahi-it-tools-terraform-state"
export STATE_KEY="it-tools/terraform.tfstate"
export DOMAIN="tm.awstutorpro.com"

aws sts get-caller-identity
# Confirm expected account ID (e.g., 226732418423) and read-only role ARN.
```

---

## 2. Read-Only Resource Existence Inventory (`us-west-1`)
Run all checks below; record `EXISTS` / `EMPTY` / `ACCESS_DENIED` for each.

```bash
# Public DNS & HTTPS endpoint
dig +short "${DOMAIN}" A CNAME
curl -sS -I --max-time 10 "https://${DOMAIN}/health" || true

# Terraform state bucket & state object metadata (no state content printed)
aws s3api head-bucket --bucket "${STATE_BUCKET}"
aws s3api list-objects-v2 --bucket "${STATE_BUCKET}" --prefix "it-tools/" \
  --query 'Contents[].{Key:Key,Size:Size,LastModified:LastModified}' --output table

# ALBs & Target Groups
aws elbv2 describe-load-balancers --region "${AWS_REGION}" \
  --query 'LoadBalancers[].{Name:LoadBalancerName,DNS:DNSName,State:State.Code,Vpc:VpcId}' --output table

# ECS Clusters & Services
aws ecs list-clusters --region "${AWS_REGION}" --output table
aws ecs describe-services --cluster it-tools-cluster --services it-tools-frontend-service \
  --region "${AWS_REGION}" \
  --query 'services[].{Name:serviceName,Status:status,Desired:desiredCount,Running:runningCount,TaskDef:taskDefinition}' \
  --output table || true

# NAT Gateways & Elastic IPs (biggest silent bill drivers!)
aws ec2 describe-nat-gateways --region "${AWS_REGION}" \
  --query 'NatGateways[].{Id:NatGatewayId,State:State,Subnet:SubnetId,EIP:NatGatewayAddresses[0].PublicIp}' --output table
aws ec2 describe-addresses --region "${AWS_REGION}" \
  --query 'Addresses[].{AllocationId:AllocationId,PublicIp:PublicIp,AssociationId:AssociationId}' --output table

# ECR Repositories
aws ecr describe-repositories --region "${AWS_REGION}" \
  --query 'repositories[].{Name:repositoryName,URI:repositoryUri,Mutability:imageTagMutability}' --output table

# ACM Certificates & CloudWatch Log Groups
aws acm list-certificates --region "${AWS_REGION}" \
  --query 'CertificateSummaryList[].{Domain:DomainName,Status:Status,InUse:InUse}' --output table
aws logs describe-log-groups --region "${AWS_REGION}" --log-group-name-prefix "/ecs/" \
  --query 'logGroups[].{Name:logGroupName,RetentionDays:retentionInDays,StoredBytes:storedBytes}' --output table
```

---

## 3. Verify Live GitHub OIDC JWT `sub` Claim (Safely)
`it-tools-ecs-deployment/docs/github-oidc-trust-policy.json` shows `@<id>` suffixes in `sub`, and jobs setting `environment:` **override** `:ref:refs/heads/main` with `:environment:<name>`. Confirm exact claims emitted by **your** GitHub repository before applying `infra/bootstrap/`.

In a temporary branch or `workflow_dispatch` job with `permissions: { id-token: write }`, decode **only non-secret claims** — **never print `$ACTIONS_ID_TOKEN_REQUEST_TOKEN` or the raw JWT**:

```bash
RAW_JWT="$(curl -fsS \
  -H "Authorization: bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
  "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=sts.amazonaws.com" | jq -r '.value')"

echo "${RAW_JWT}" | cut -d'.' -f2 \
  | python3 -c 'import sys,base64,json; p=sys.stdin.read().strip(); p+="="*(-len(p)%4); d=json.loads(base64.urlsafe_b64decode(p)); print(json.dumps({k:d.get(k) for k in ["iss","aud","sub","ref","repository","repository_id","repository_owner","repository_owner_id","environment","job_workflow_ref"]}, indent=2))'
unset RAW_JWT
```

Run once **without** `environment:` (for `ecr-push` / `tf-plan` / `ecs-deploy`) and once **with** `environment: production` and `environment: destroy`. Map the exact prefix into `infra/bootstrap/`.

---

## 4. Read-Only `terraform plan -lock=false` (Drift Check)
```bash
terraform version # Confirm 1.11.4
terraform -chdir=infra init -backend-config=backend.hcl -lockfile=readonly
terraform -chdir=infra plan -lock=false -var-file=envs/dev.tfvars -out=readonly-check.tfplan
terraform -chdir=infra show -no-color readonly-check.tfplan | grep -E "Plan:|will be destroyed|must be replaced"
rm -f infra/readonly-check.tfplan
```

---

## 5. Real Cost Verification (`infracost`)
```bash
infracost breakdown --path infra --terraform-var-file infra/envs/dev.tfvars
infracost breakdown --path infra --terraform-var-file infra/envs/prod.tfvars
infracost breakdown --path infra --terraform-var-file infra/envs/prod.tfvars \
  --terraform-var aws_region=us-west-2 --terraform-var 'azs=["us-west-2a","us-west-2b"]'
```

---

## 6. Stop-Gate Criteria (Halt Immediately & Escalate)
Stop all further steps and notify the Technical Lead if **any** of the following occur:
- `aws sts get-caller-identity` returns an unexpected account ID or admin/write role.
- Unaccounted billing resources exist (orphaned NAT Gateways, unassociated EIPs, running ALBs/ECS services not tracked in state).
- `terraform plan -lock=false` reports **any** `will be destroyed` or `must be replaced` on stateful/network/ALB/ECR/state resources.
- Live GitHub OIDC `sub` claim does not match the configured `infra/bootstrap/` trust policy pattern.
- `infracost` monthly total exceeds the approved budget threshold by >10%.
- External DNS (`tm.awstutorpro.com`) points to an unknown IP/ALB or stale dangling target (subdomain takeover risk).
