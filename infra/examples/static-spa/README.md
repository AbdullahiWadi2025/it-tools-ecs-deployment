# Optional Companion Pattern: S3 + CloudFront Static SPA

For purely static frontend SPAs (such as IT-Tools, which executes 100% in the browser with no server-side APIs), **S3 + CloudFront** eliminates ECS Fargate, ALB, and NAT Gateway fixed hourly charges—typically costing **<$1–$3/month** for low-to-moderate traffic (often inside AWS Free Tier).

## Key Architecture Details
- **Private S3 origin** with public access blocked, versioning, SSE (`AES256`), and TLS-only bucket policy.
- **Origin Access Control (SigV4)** (`aws_cloudfront_origin_access_control`), replacing legacy OAI.
- **CloudFront Function (`cloudfront-js-2.0`)** returning synthetic `200 {"status":"ok"}` for `/health` and falling back extensionless routes to `/index.html` while preserving `404` responses under `/assets/*`.
- **Response Headers Policy** setting HSTS, CSP, `X-Content-Type-Options`, `X-Frame-Options`, and `Referrer-Policy`.
- **Regional ACM requirement:** CloudFront custom-domain certificates **must** be created in `us-east-1` via `provider "aws" { alias = "us_east_1" }` as demonstrated in `main.tf`.

## Local Validation (No AWS Credentials Required)

```bash
terraform fmt -check -recursive infra/examples/static-spa/
terraform -chdir=infra/examples/static-spa init -backend=false
terraform -chdir=infra/examples/static-spa validate
```
