variable "project" {
  description = "Project name used in resource naming and tags"
  type        = string
  default     = "it-tools"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project))
    error_message = "project must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "aws_region" {
  description = "AWS region for the remote state bucket"
  type        = string
  default     = "us-west-1"
}

variable "owner" {
  description = "Owner or team tag value"
  type        = string
  default     = "platform-team"
}

variable "cost_center" {
  description = "Cost center tag value"
  type        = string
  default     = "engineering"
}

variable "state_bucket_name" {
  description = "Globally unique name for the Terraform remote state S3 bucket"
  type        = string

  validation {
    condition     = length(var.state_bucket_name) >= 3 && length(var.state_bucket_name) <= 63 && can(regex("^[a-z0-9][a-z0-9.-]+[a-z0-9]$", var.state_bucket_name))
    error_message = "state_bucket_name must be a valid S3 bucket name (3-63 chars, lowercase, numbers, dots, hyphens)."
  }
}

variable "state_key_prefix" {
  description = "Key prefix inside the state bucket used for IAM scoping (normalized to end with '/')"
  type        = string
  default     = "it-tools/"

  validation {
    condition     = can(regex("^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*/?$", var.state_key_prefix)) && !strcontains(var.state_key_prefix, "..")
    error_message = "state_key_prefix must be a non-empty relative S3 key prefix without leading slashes or '..'."
  }
}

variable "enable_state_kms" {
  description = "Encrypt Terraform state bucket with a dedicated customer-managed KMS key instead of AES256"
  type        = bool
  default     = false
}

variable "enable_state_access_logging" {
  description = "Create a companion S3 access-log bucket for the Terraform state bucket"
  type        = bool
  default     = false
}

variable "state_noncurrent_retention_days" {
  description = "Days to retain noncurrent Terraform state object versions"
  type        = number
  default     = 90

  validation {
    condition     = var.state_noncurrent_retention_days >= 30 && var.state_noncurrent_retention_days <= 3650
    error_message = "state_noncurrent_retention_days must be between 30 and 3650."
  }
}

variable "github_repository" {
  description = "GitHub repository in 'owner/repo' format (used in OIDC sub claim)"
  type        = string

  validation {
    condition     = can(regex("^[^/\\s]+/[^/\\s]+$", var.github_repository))
    error_message = "github_repository must be formatted as 'owner/repo'."
  }
}

# IMPORTANT: Verify the EXACT `sub` claim emitted by a live GitHub Actions OIDC
# token before running `terraform apply`!
# - Standard branch claim:     "repo:<owner>/<repo>:ref:refs/heads/main"
# - Environment-scoped claim:  "repo:<owner>/<repo>:environment:<env_name>"
#   (NOTE: When a job sets `environment:`, GitHub OVERRIDES `ref:...` with `environment:...`!)
# - Immutable ID claim format: "repo:<owner>@<owner_id>/<repo>@<repo_id>:ref:refs/heads/main"
#   (Seen in existing docs/github-oidc-trust-policy.json — confirm against a real JWT `sub` claim!)
variable "github_oidc_sub_format" {
  description = "OIDC subject prefix format: 'standard' (repo:owner/repo) or 'custom' (use github_oidc_repo_subject verbatim)"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "custom"], var.github_oidc_sub_format)
    error_message = "github_oidc_sub_format must be 'standard' or 'custom'."
  }
}

variable "github_oidc_repo_subject" {
  description = "Custom repo prefix before ':ref:...' or ':environment:...' when github_oidc_sub_format = 'custom' (e.g., repo:org@123/repo@456)"
  type        = string
  default     = ""
}

variable "github_main_branch" {
  description = "Default branch allowed for branch-scoped OIDC roles"
  type        = string
  default     = "main"
}

variable "github_environment_apply" {
  description = "GitHub Environment name used by terraform apply job (overrides ref claim in OIDC sub!)"
  type        = string
  default     = "production"
}

variable "github_environment_destroy" {
  description = "GitHub Environment name used by terraform destroy job (overrides ref claim in OIDC sub!)"
  type        = string
  default     = "destroy"
}

variable "create_oidc_provider" {
  description = "Create the GitHub Actions OIDC IAM provider (set false if one already exists in the account)"
  type        = bool
  default     = true
}

variable "existing_oidc_provider_arn" {
  description = "ARN of an existing GitHub OIDC provider when create_oidc_provider = false"
  type        = string
  default     = ""
}

variable "ecr_repository_name" {
  description = "ECR repository name scoped for the ecr-push role"
  type        = string
  default     = "it-tools-frontend"
}

variable "ecs_cluster_name" {
  description = "ECS cluster name scoped for the ecs-deploy role"
  type        = string
  default     = "it-tools-cluster"
}

variable "ecs_service_name" {
  description = "ECS service name scoped for the ecs-deploy role"
  type        = string
  default     = "it-tools-frontend-service"
}

variable "ecs_execution_role_arn" {
  description = "Optional ECS task execution role ARN scoped for iam:PassRole (defaults to account pattern if empty)"
  type        = string
  default     = ""
}

variable "enable_destroy_role" {
  description = "Whether to create the separate tf-destroy IAM role scoped to github_environment_destroy"
  type        = bool
  default     = false
}

variable "create_permissions_boundary" {
  description = "Create an optional IAM Permissions Boundary policy and attach it to the generated GitHub CI/CD roles"
  type        = bool
  default     = false
}

variable "permissions_boundary_arn" {
  description = "Existing IAM Permissions Boundary policy ARN (used when create_permissions_boundary = false)"
  type        = string
  default     = ""
}
