# Live AWS Verification Checklist — Account `009642155527` (Read-Only Gate 0)

> **Status:** Read-only Gate 0 discovery only. **Do NOT request, paste, or commit passwords, access keys, or MFA codes.**  
> **Target Account:** `009642155527` (Owner: **Abdullahi Wadi**, IAM User: **`abdullahi-hassan`**).  
> **Retired Account:** `226732418423` (and old bucket `abdullahi-it-tools-terraform-state`) — **do NOT reuse**.

**Prerequisites:** AWS CLI v2 authenticated locally as `arn:aws:iam::009642155527:user/abdullahi-hassan` (NOT root), `jq`, `dig`, `curl`, Terraform `1.11.4`, and `infracost` (optional).

---

## 1. Identity, IAM Security & Region Sanity Check
```bash
export TARGET_ACCOUNT="009642155527"
export IAM_USER="abdullahi-hassan"
export AWS_REGION="us-west-1" # Or confirm us-west-2 (~$5.50/mo lower fixed dev cost + 4 AZs)
export NEW_STATE_BUCKET="abdullahi-it-tools-009642155527-tfstate"

aws sts get-caller-identity
# STOP if Account != 009642155527 or Arn uses :root instead of :user/abdullahi-hassan!

aws iam list-mfa-devices --user-name "$IAM_USER" --query 'MFADevices[].{EnableDate:EnableDate,SerialPresent:SerialNumber!=null}' --output table
aws iam list-access-keys --user-name "$IAM_USER" --query 'AccessKeyMetadata[].{Status:Status,CreateDate:CreateDate}' --output table
aws iam list-attached-user-policies --user-name "$IAM_USER" --output table
aws iam list-groups-for-user --user-name "$IAM_USER" --query 'Groups[].GroupName' --output text
aws iam get-account-summary --query 'SummaryMap.{AccountMFAEnabled:AccountMFAEnabled,AccountAccessKeysPresent:AccountAccessKeysPresent,Users:Users,Roles:Roles,Policies:Policies}' --output table
aws iam get-account-password-policy --query 'PasswordPolicy.{MinLen:MinimumPasswordLength,Symbols:RequireSymbols,Numbers:RequireNumbers,Upper:RequireUppercaseCharacters,Lower:RequireLowercaseCharacters}' --output table 2>/dev/null || echo "No custom password policy set"
aws iam list-open-id-connect-providers --output table
aws iam list-roles --query 'Roles[?!starts_with(Path, `/aws-service-role/`)].{RoleName:RoleName,CreateDate:CreateDate}' --output table
aws ec2 describe-regions --query 'Regions[].RegionName' --output text
```

---

## 2. Existing Resources Inventory (Global + Primary Regions)
```bash
aws s3api list-buckets --query 'Buckets[].Name' --output table
for r in us-west-1 us-west-2 us-east-1; do
  echo "=== Region: $r ==="
  aws ec2 describe-vpcs --region "$r" --query 'Vpcs[].{VpcId:VpcId,Cidr:CidrBlock,IsDefault:IsDefault}' --output table
  aws ec2 describe-nat-gateways --region "$r" --query 'NatGateways[].{Id:NatGatewayId,State:State}' --output table
  aws ec2 describe-addresses --region "$r" --query 'Addresses[].{AllocationId:AllocationId,AssociationId:AssociationId}' --output table
  aws elbv2 describe-load-balancers --region "$r" --query 'LoadBalancers[].{Name:LoadBalancerName,State:State.Code}' --output table
  aws ecs list-clusters --region "$r" --output text
  aws ecr describe-repositories --region "$r" --query 'repositories[].repositoryName' --output text
  aws acm list-certificates --region "$r" --query 'CertificateSummaryList[].{Domain:DomainName,Status:Status}' --output table
  aws logs describe-log-groups --region "$r" --query 'logGroups[].logGroupName' --output text
done
```

---

## 3. Billing, Budgets & Free Tier Checks
```bash
aws budgets describe-budgets --account-id "$TARGET_ACCOUNT" --query 'Budgets[].{Name:BudgetName,Limit:BudgetLimit.Amount,Unit:BudgetLimit.Unit}' --output table
aws freetier get-free-tier-usage --max-items 10
aws ce get-cost-and-usage \
  --time-period Start=$(date -u -d '30 days ago' +%Y-%m-%d),End=$(date -u +%Y-%m-%d) \
  --granularity MONTHLY --metrics UnblendedCost \
  --query 'ResultsByTime[].Total.UnblendedCost' --output table
```
*(In the AWS Console, also confirm **Billing → Credits / Free Tier / Account Plan**, **IAM User and Role Access to Billing Information = Activated**, and **Root Account MFA = Enabled** with zero root access keys.)*

---

## 4. Verify Live GitHub OIDC JWT `sub` Claim (Before Applying `infra/bootstrap/`)
In a temporary branch or `workflow_dispatch` job with `permissions: { id-token: write }`, decode **only non-secret claims** — **never print `$ACTIONS_ID_TOKEN_REQUEST_TOKEN` or the raw JWT**:

```bash
RAW_JWT="$(curl -fsS \
  -H "Authorization: bearer ${ACTIONS_ID_TOKEN_REQUEST_TOKEN}" \
  "${ACTIONS_ID_TOKEN_REQUEST_URL}&audience=sts.amazonaws.com" | jq -r '.value')"

echo "${RAW_JWT}" | cut -d'.' -f2 \
  | python3 -c 'import sys,base64,json; p=sys.stdin.read().strip(); p+="="*(-len(p)%4); d=json.loads(base64.urlsafe_b64decode(p)); print(json.dumps({k:d.get(k) for k in ["iss","aud","sub","ref","repository","repository_id","repository_owner","repository_owner_id","environment","job_workflow_ref"]}, indent=2))'
unset RAW_JWT
```

Run once **without** `environment:` (for `ecr-push` / `tf-plan` / `ecs-deploy`) and once **with** `environment: production` and `environment: destroy`. Map the exact prefix into `infra/bootstrap/terraform.tfvars`.

---

## 5. Stop-Gate Criteria (Halt Immediately & Escalate)
- `aws sts get-caller-identity` returns an account other than `009642155527` or uses `:root`.
- `AccountMFAEnabled != 1` or `AccountAccessKeysPresent != 0` on root.
- Unexpected NAT Gateways, EIPs, ALBs, ECS clusters, or conflicting OIDC providers exist.
- Live GitHub OIDC `sub` claim does not match `infra/bootstrap/` trust policy.
- `infracost` monthly total exceeds the approved `monthly_budget_usd`.
