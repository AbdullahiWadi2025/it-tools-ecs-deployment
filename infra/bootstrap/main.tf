data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region
  partition  = data.aws_partition.current.partition

  # IMPORTANT: Verify the live GitHub Actions OIDC JWT `sub` claim before apply!
  # GitHub supports standard (`repo:owner/repo`) and immutable ID formats
  # (`repo:owner@<id>/repo@<id>`). Also remember that jobs specifying
  # `environment: <name>` emit `:environment:<name>` INSTEAD of `:ref:refs/heads/...`.
  oidc_repo_prefix = var.github_oidc_sub_format == "custom" && var.github_oidc_repo_subject != "" ? var.github_oidc_repo_subject : "repo:${var.github_repository}"

  sub_main_branch   = "${local.oidc_repo_prefix}:ref:refs/heads/${var.github_main_branch}"
  sub_apply_env     = "${local.oidc_repo_prefix}:environment:${var.github_environment_apply}"
  sub_destroy_env   = "${local.oidc_repo_prefix}:environment:${var.github_environment_destroy}"
  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : var.existing_oidc_provider_arn

  effective_boundary_arn = var.create_permissions_boundary ? aws_iam_policy.ci_boundary[0].arn : (
    var.permissions_boundary_arn != "" ? var.permissions_boundary_arn : null
  )

  ecs_exec_role_scope         = var.ecs_execution_role_arn != "" ? var.ecs_execution_role_arn : "arn:${local.partition}:iam::${local.account_id}:role/${var.project}-*ecs*execution*"
  state_key_prefix_normalized = "${trimsuffix(var.state_key_prefix, "/")}/"
}

# ------------------------------------------------------------------------------
# Optional KMS Key for Terraform State
# ------------------------------------------------------------------------------
resource "aws_kms_key" "state" {
  count = var.enable_state_kms ? 1 : 0

  description             = "${var.project} Terraform remote state encryption key"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_kms_alias" "state" {
  count = var.enable_state_kms ? 1 : 0

  name          = "alias/${var.project}-tfstate"
  target_key_id = aws_kms_key.state[0].key_id
}

# ------------------------------------------------------------------------------
# Optional Access Log Bucket for Terraform State Bucket
# ------------------------------------------------------------------------------
resource "aws_s3_bucket" "state_logs" {
  count = var.enable_state_access_logging ? 1 : 0

  bucket = "${var.state_bucket_name}-logs"

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_public_access_block" "state_logs" {
  count = var.enable_state_access_logging ? 1 : 0

  bucket                  = aws_s3_bucket.state_logs[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state_logs" {
  count = var.enable_state_access_logging ? 1 : 0

  bucket = aws_s3_bucket.state_logs[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "state_logs" {
  count = var.enable_state_access_logging ? 1 : 0

  bucket = aws_s3_bucket.state_logs[0].id

  rule {
    id     = "expire-state-access-logs"
    status = "Enabled"

    filter {}

    expiration {
      days = 90
    }
  }
}

# ------------------------------------------------------------------------------
# S3 Remote State Bucket (Encrypted, Versioned, Private, TLS-only)
# ------------------------------------------------------------------------------
resource "aws_s3_bucket" "tfstate" {
  bucket = var.state_bucket_name

  # Protect remote state from accidental teardown.
  # To intentionally delete, remove this block in a reviewed PR first.
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = var.enable_state_kms ? "aws:kms" : "AES256"
      kms_master_key_id = var.enable_state_kms ? aws_kms_key.state[0].arn : null
    }
    bucket_key_enabled = var.enable_state_kms
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket                  = aws_s3_bucket.tfstate.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    id     = "tfstate-retention"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.state_noncurrent_retention_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_s3_bucket_logging" "tfstate" {
  count = var.enable_state_access_logging ? 1 : 0

  bucket        = aws_s3_bucket.tfstate.id
  target_bucket = aws_s3_bucket.state_logs[0].id
  target_prefix = "tfstate-access/"
}

data "aws_iam_policy_document" "tfstate_tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      aws_s3_bucket.tfstate.arn,
      "${aws_s3_bucket.tfstate.arn}/*"
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  policy = data.aws_iam_policy_document.tfstate_tls_only.json
}

# ------------------------------------------------------------------------------
# GitHub Actions OIDC Identity Provider
# ------------------------------------------------------------------------------
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]
}

# ------------------------------------------------------------------------------
# Optional IAM Permissions Boundary (Template)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "ci_boundary" {
  count = var.create_permissions_boundary ? 1 : 0

  statement {
    sid    = "AllowScopedWorkloadServices"
    effect = "Allow"
    actions = [
      "acm:*",
      "budgets:*",
      "cloudfront:*",
      "cloudwatch:*",
      "ec2:*",
      "ecr:*",
      "ecs:*",
      "elasticloadbalancing:*",
      "iam:AttachRolePolicy",
      "iam:CreateRole",
      "iam:DeleteRole",
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:Get*",
      "iam:List*",
      "iam:PassRole",
      "iam:PutRolePolicy",
      "iam:TagRole",
      "iam:UntagRole",
      "kms:*",
      "logs:*",
      "s3:*",
      "sns:*",
      "sts:GetCallerIdentity",
      "wafv2:*"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "DenyPrivilegeEscalationAndLongLivedKeys"
    effect = "Deny"
    actions = [
      "iam:CreateAccessKey",
      "iam:CreateUser",
      "iam:DeleteRolePermissionsBoundary",
      "iam:PutRolePermissionsBoundary",
      "organizations:*",
      "cloudtrail:StopLogging",
      "cloudtrail:DeleteTrail"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "ci_boundary" {
  count = var.create_permissions_boundary ? 1 : 0

  name        = "${var.project}-github-ci-boundary"
  description = "Optional permissions boundary for GitHub Actions OIDC roles"
  policy      = data.aws_iam_policy_document.ci_boundary[0].json
}

# ------------------------------------------------------------------------------
# Trust Policies (Split per Role)
# ------------------------------------------------------------------------------
data "aws_iam_policy_document" "trust_main" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.sub_main_branch]
    }
  }
}

data "aws_iam_policy_document" "trust_apply" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.sub_apply_env]
    }
  }
}

data "aws_iam_policy_document" "trust_destroy" {
  count = var.enable_destroy_role ? 1 : 0

  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.sub_destroy_env]
    }
  }
}

# ------------------------------------------------------------------------------
# Role 1: ecr-push
# ------------------------------------------------------------------------------
resource "aws_iam_role" "ecr_push" {
  name                 = "${var.project}-github-ecr-push"
  assume_role_policy   = data.aws_iam_policy_document.trust_main.json
  permissions_boundary = local.effective_boundary_arn
}

data "aws_iam_policy_document" "ecr_push" {
  statement {
    sid       = "ECRAuth"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "ECRPushPull"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart"
    ]
    resources = ["arn:${local.partition}:ecr:${local.region}:${local.account_id}:repository/${var.ecr_repository_name}"]
  }
}

resource "aws_iam_role_policy" "ecr_push" {
  name   = "ecr-push"
  role   = aws_iam_role.ecr_push.id
  policy = data.aws_iam_policy_document.ecr_push.json
}

# ------------------------------------------------------------------------------
# Role 2: ecs-deploy
# ------------------------------------------------------------------------------
resource "aws_iam_role" "ecs_deploy" {
  name                 = "${var.project}-github-ecs-deploy"
  assume_role_policy   = data.aws_iam_policy_document.trust_main.json
  permissions_boundary = local.effective_boundary_arn
}

data "aws_iam_policy_document" "ecs_deploy" {
  statement {
    sid    = "ECSUpdateAndWait"
    effect = "Allow"
    actions = [
      "ecs:DescribeServices",
      "ecs:UpdateService"
    ]
    resources = [
      "arn:${local.partition}:ecs:${local.region}:${local.account_id}:service/${var.ecs_cluster_name}/${var.ecs_service_name}"
    ]
  }

  statement {
    sid    = "ECSTaskDefinition"
    effect = "Allow"
    actions = [
      "ecs:DescribeTaskDefinition",
      "ecs:DescribeTasks",
      "ecs:ListTasks",
      "ecs:RegisterTaskDefinition"
    ]
    resources = ["*"]
  }

  statement {
    sid       = "PassExecutionRole"
    effect    = "Allow"
    actions   = ["iam:PassRole"]
    resources = [local.ecs_exec_role_scope]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "ecs_deploy" {
  name   = "ecs-deploy"
  role   = aws_iam_role.ecs_deploy.id
  policy = data.aws_iam_policy_document.ecs_deploy.json
}

# ------------------------------------------------------------------------------
# Role 3: tf-plan (read-only infra + S3 state lockfile)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "tf_plan" {
  name                 = "${var.project}-github-tf-plan"
  assume_role_policy   = data.aws_iam_policy_document.trust_main.json
  permissions_boundary = local.effective_boundary_arn
}

data "aws_iam_policy_document" "tf_plan" {
  statement {
    sid       = "StateBucketList"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.tfstate.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.state_key_prefix_normalized}*"]
    }
  }

  statement {
    sid       = "StateReadAndLock"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.state_key_prefix_normalized}*"]
  }

  statement {
    sid       = "NativeS3Lockfile"
    effect    = "Allow"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.state_key_prefix_normalized}*.tflock"]
  }

  statement {
    sid    = "ReadOnlyInfraDescribe"
    effect = "Allow"
    actions = [
      "acm:Describe*",
      "acm:Get*",
      "acm:List*",
      "application-autoscaling:Describe*",
      "budgets:ViewBudget",
      "budgets:Describe*",
      "cloudwatch:Describe*",
      "cloudwatch:Get*",
      "cloudwatch:List*",
      "ec2:Describe*",
      "ecr:Describe*",
      "ecr:Get*",
      "ecr:List*",
      "ecs:Describe*",
      "ecs:List*",
      "elasticloadbalancing:Describe*",
      "iam:Get*",
      "iam:List*",
      "kms:Describe*",
      "kms:Get*",
      "kms:List*",
      "logs:Describe*",
      "logs:List*",
      "s3:Get*",
      "s3:List*",
      "sns:Get*",
      "sns:List*",
      "sts:GetCallerIdentity",
      "wafv2:Get*",
      "wafv2:List*"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "tf_plan" {
  name   = "tf-plan"
  role   = aws_iam_role.tf_plan.id
  policy = data.aws_iam_policy_document.tf_plan.json
}

# ------------------------------------------------------------------------------
# Role 4: tf-apply (scoped to github_environment_apply)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "tf_apply" {
  name                 = "${var.project}-github-tf-apply"
  assume_role_policy   = data.aws_iam_policy_document.trust_apply.json
  permissions_boundary = local.effective_boundary_arn
}

data "aws_iam_policy_document" "tf_apply" {
  statement {
    sid       = "StateBucketAccess"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.tfstate.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.state_key_prefix_normalized}*"]
    }
  }

  statement {
    sid       = "StateReadWrite"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.state_key_prefix_normalized}*"]
  }

  # Explicit Deny prevents tf-apply from deleting or modifying bucket policies
  # on the Terraform state bucket, state log bucket, or any non-project bucket.
  statement {
    sid    = "DenyProtectedBucketPolicyTampering"
    effect = "Deny"
    actions = [
      "s3:DeleteBucket",
      "s3:DeleteBucketPolicy",
      "s3:PutBucketPolicy"
    ]
    resources = compact([
      aws_s3_bucket.tfstate.arn,
      "${aws_s3_bucket.tfstate.arn}/*",
      var.enable_state_access_logging ? aws_s3_bucket.state_logs[0].arn : "",
      var.enable_state_access_logging ? "${aws_s3_bucket.state_logs[0].arn}/*" : ""
    ])
  }

  statement {
    sid    = "DenyNonProjectBucketPolicyTampering"
    effect = "Deny"
    actions = [
      "s3:DeleteBucket",
      "s3:DeleteBucketPolicy",
      "s3:PutBucketPolicy"
    ]
    not_resources = [
      "arn:${local.partition}:s3:::${var.project}-*",
      "arn:${local.partition}:s3:::${var.project}-*/*"
    ]
  }

  statement {
    sid    = "ManageProjectS3Buckets"
    effect = "Allow"
    actions = [
      "s3:CreateBucket",
      "s3:DeleteBucket",
      "s3:DeleteBucketPolicy",
      "s3:DeleteObject",
      "s3:GetAccelerateConfiguration",
      "s3:GetBucketAcl",
      "s3:GetBucketCORS",
      "s3:GetBucketLocation",
      "s3:GetBucketLogging",
      "s3:GetBucketObjectLockConfiguration",
      "s3:GetBucketPolicy",
      "s3:GetBucketPublicAccessBlock",
      "s3:GetBucketRequestPayment",
      "s3:GetBucketTagging",
      "s3:GetBucketVersioning",
      "s3:GetBucketWebsite",
      "s3:GetEncryptionConfiguration",
      "s3:GetLifecycleConfiguration",
      "s3:GetObject",
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
      "s3:PutBucketAcl",
      "s3:PutBucketLogging",
      "s3:PutBucketPolicy",
      "s3:PutBucketPublicAccessBlock",
      "s3:PutBucketTagging",
      "s3:PutBucketVersioning",
      "s3:PutEncryptionConfiguration",
      "s3:PutLifecycleConfiguration",
      "s3:PutObject"
    ]
    resources = [
      "arn:${local.partition}:s3:::${var.project}-*",
      "arn:${local.partition}:s3:::${var.project}-*/*"
    ]
  }

  statement {
    sid    = "ManageProjectKMS"
    effect = "Allow"
    actions = [
      "kms:CancelKeyDeletion",
      "kms:CreateAlias",
      "kms:CreateKey",
      "kms:Decrypt",
      "kms:DeleteAlias",
      "kms:DescribeKey",
      "kms:DisableKey",
      "kms:EnableKey",
      "kms:EnableKeyRotation",
      "kms:Encrypt",
      "kms:GenerateDataKey*",
      "kms:GetKeyPolicy",
      "kms:GetKeyRotationStatus",
      "kms:ListAliases",
      "kms:ListKeys",
      "kms:ListResourceTags",
      "kms:PutKeyPolicy",
      "kms:ScheduleKeyDeletion",
      "kms:TagResource",
      "kms:UntagResource",
      "kms:UpdateAlias",
      "kms:UpdateKeyDescription"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ManageNetworkingEC2"
    effect = "Allow"
    actions = [
      "ec2:AllocateAddress",
      "ec2:AssociateAddress",
      "ec2:AssociateRouteTable",
      "ec2:AttachInternetGateway",
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:CreateFlowLogs",
      "ec2:CreateInternetGateway",
      "ec2:CreateNatGateway",
      "ec2:CreateRoute",
      "ec2:CreateRouteTable",
      "ec2:CreateSecurityGroup",
      "ec2:CreateSubnet",
      "ec2:CreateTags",
      "ec2:CreateVpc",
      "ec2:CreateVpcEndpoint",
      "ec2:DeleteFlowLogs",
      "ec2:DeleteInternetGateway",
      "ec2:DeleteNatGateway",
      "ec2:DeleteRoute",
      "ec2:DeleteRouteTable",
      "ec2:DeleteSecurityGroup",
      "ec2:DeleteSubnet",
      "ec2:DeleteTags",
      "ec2:DeleteVpc",
      "ec2:DeleteVpcEndpoints",
      "ec2:Describe*",
      "ec2:DetachInternetGateway",
      "ec2:DisassociateAddress",
      "ec2:DisassociateRouteTable",
      "ec2:ModifySubnetAttribute",
      "ec2:ModifyVpcAttribute",
      "ec2:ModifyVpcEndpoint",
      "ec2:ReleaseAddress",
      "ec2:ReplaceRoute",
      "ec2:RevokeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress",
      "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
      "ec2:UpdateSecurityGroupRuleDescriptionsIngress"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ManageECS"
    effect = "Allow"
    actions = [
      "ecs:CreateCluster",
      "ecs:CreateService",
      "ecs:DeleteCluster",
      "ecs:DeleteService",
      "ecs:DeregisterTaskDefinition",
      "ecs:Describe*",
      "ecs:List*",
      "ecs:PutClusterCapacityProviders",
      "ecs:RegisterTaskDefinition",
      "ecs:TagResource",
      "ecs:UntagResource",
      "ecs:UpdateCluster",
      "ecs:UpdateClusterSettings",
      "ecs:UpdateService"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ManageSupportingServices"
    effect = "Allow"
    actions = [
      "acm:AddTagsToCertificate",
      "acm:DeleteCertificate",
      "acm:DescribeCertificate",
      "acm:GetCertificate",
      "acm:ListCertificates",
      "acm:ListTagsForCertificate",
      "acm:RequestCertificate",
      "application-autoscaling:DeleteScalingPolicy",
      "application-autoscaling:DeregisterScalableTarget",
      "application-autoscaling:Describe*",
      "application-autoscaling:PutScalingPolicy",
      "application-autoscaling:RegisterScalableTarget",
      "budgets:CreateBudget",
      "budgets:DeleteBudget",
      "budgets:Describe*",
      "budgets:ListTagsForResource",
      "budgets:ModifyBudget",
      "budgets:TagResource",
      "budgets:UntagResource",
      "budgets:ViewBudget",
      "cloudfront:CreateDistribution",
      "cloudfront:CreateFunction",
      "cloudfront:CreateOriginAccessControl",
      "cloudfront:CreateResponseHeadersPolicy",
      "cloudfront:DeleteDistribution",
      "cloudfront:DeleteFunction",
      "cloudfront:DeleteOriginAccessControl",
      "cloudfront:DeleteResponseHeadersPolicy",
      "cloudfront:DescribeFunction",
      "cloudfront:Get*",
      "cloudfront:List*",
      "cloudfront:PublishFunction",
      "cloudfront:TagResource",
      "cloudfront:UntagResource",
      "cloudfront:UpdateDistribution",
      "cloudfront:UpdateFunction",
      "cloudfront:UpdateOriginAccessControl",
      "cloudfront:UpdateResponseHeadersPolicy",
      "cloudwatch:DeleteAlarms",
      "cloudwatch:Describe*",
      "cloudwatch:Get*",
      "cloudwatch:List*",
      "cloudwatch:PutMetricAlarm",
      "cloudwatch:TagResource",
      "cloudwatch:UntagResource",
      "ecr:CreateRepository",
      "ecr:DeleteLifecyclePolicy",
      "ecr:DeleteRepository",
      "ecr:Describe*",
      "ecr:Get*",
      "ecr:List*",
      "ecr:PutImageScanningConfiguration",
      "ecr:PutImageTagMutability",
      "ecr:PutLifecyclePolicy",
      "ecr:TagResource",
      "ecr:UntagResource",
      "elasticloadbalancing:AddTags",
      "elasticloadbalancing:CreateListener",
      "elasticloadbalancing:CreateLoadBalancer",
      "elasticloadbalancing:CreateTargetGroup",
      "elasticloadbalancing:DeleteListener",
      "elasticloadbalancing:DeleteLoadBalancer",
      "elasticloadbalancing:DeleteTargetGroup",
      "elasticloadbalancing:Describe*",
      "elasticloadbalancing:ModifyListener",
      "elasticloadbalancing:ModifyLoadBalancerAttributes",
      "elasticloadbalancing:ModifyTargetGroup",
      "elasticloadbalancing:ModifyTargetGroupAttributes",
      "elasticloadbalancing:RemoveTags",
      "logs:AssociateKmsKey",
      "logs:CreateLogGroup",
      "logs:DeleteLogGroup",
      "logs:Describe*",
      "logs:DisassociateKmsKey",
      "logs:ListTagsForResource",
      "logs:ListTagsLogGroup",
      "logs:PutRetentionPolicy",
      "logs:TagLogGroup",
      "logs:TagResource",
      "logs:UntagLogGroup",
      "logs:UntagResource",
      "sns:CreateTopic",
      "sns:DeleteTopic",
      "sns:GetSubscriptionAttributes",
      "sns:GetTopicAttributes",
      "sns:SetSubscriptionAttributes",
      "sns:List*",
      "sns:SetTopicAttributes",
      "sns:Subscribe",
      "sns:TagResource",
      "sns:Unsubscribe",
      "sns:UntagResource",
      "sts:GetCallerIdentity",
      "wafv2:AssociateWebACL",
      "wafv2:CreateWebACL",
      "wafv2:DeleteWebACL",
      "wafv2:DisassociateWebACL",
      "wafv2:Get*",
      "wafv2:List*",
      "wafv2:TagResource",
      "wafv2:UntagResource",
      "wafv2:UpdateWebACL"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ManageProjectIAMRolesWithBoundary"
    effect = "Allow"
    actions = [
      "iam:AttachRolePolicy",
      "iam:CreateRole",
      "iam:PutRolePolicy"
    ]
    resources = [
      "arn:${local.partition}:iam::${local.account_id}:role/${var.project}-*"
    ]

    dynamic "condition" {
      for_each = local.effective_boundary_arn != null ? [local.effective_boundary_arn] : []
      content {
        test     = "StringEquals"
        variable = "iam:PermissionsBoundary"
        values   = [condition.value]
      }
    }
  }

  statement {
    sid    = "ManageProjectIAMRoleMetadata"
    effect = "Allow"
    actions = [
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListAttachedRolePolicies",
      "iam:ListRolePolicies",
      "iam:ListRoleTags",
      "iam:TagRole",
      "iam:UntagRole"
    ]
    resources = [
      "arn:${local.partition}:iam::${local.account_id}:role/${var.project}-*",
      "arn:${local.partition}:iam::${local.account_id}:policy/${var.project}-*"
    ]
  }

  statement {
    sid     = "PassProjectServiceRoles"
    effect  = "Allow"
    actions = ["iam:PassRole"]
    resources = [
      "arn:${local.partition}:iam::${local.account_id}:role/${var.project}-*"
    ]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com", "vpc-flow-logs.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "tf_apply" {
  name   = "tf-apply"
  role   = aws_iam_role.tf_apply.id
  policy = data.aws_iam_policy_document.tf_apply.json
}

# ------------------------------------------------------------------------------
# Role 5: tf-destroy (optional, scoped to github_environment_destroy)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "tf_destroy" {
  count = var.enable_destroy_role ? 1 : 0

  name                 = "${var.project}-github-tf-destroy"
  assume_role_policy   = data.aws_iam_policy_document.trust_destroy[0].json
  permissions_boundary = local.effective_boundary_arn
}

data "aws_iam_policy_document" "tf_destroy" {
  count = var.enable_destroy_role ? 1 : 0

  statement {
    sid       = "StateBucketAccess"
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.tfstate.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["${local.state_key_prefix_normalized}*"]
    }
  }

  statement {
    sid       = "StateReadWrite"
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.tfstate.arn}/${local.state_key_prefix_normalized}*"]
  }

  # Explicit Deny prevents tf-destroy from deleting or modifying bucket policies
  # on the Terraform state bucket, state log bucket, or any non-project bucket.
  statement {
    sid    = "DenyProtectedBucketPolicyTampering"
    effect = "Deny"
    actions = [
      "s3:DeleteBucket",
      "s3:DeleteBucketPolicy",
      "s3:PutBucketPolicy"
    ]
    resources = compact([
      aws_s3_bucket.tfstate.arn,
      "${aws_s3_bucket.tfstate.arn}/*",
      var.enable_state_access_logging ? aws_s3_bucket.state_logs[0].arn : "",
      var.enable_state_access_logging ? "${aws_s3_bucket.state_logs[0].arn}/*" : ""
    ])
  }

  statement {
    sid    = "DenyNonProjectBucketPolicyTampering"
    effect = "Deny"
    actions = [
      "s3:DeleteBucket",
      "s3:DeleteBucketPolicy",
      "s3:PutBucketPolicy"
    ]
    not_resources = [
      "arn:${local.partition}:s3:::${var.project}-*",
      "arn:${local.partition}:s3:::${var.project}-*/*"
    ]
  }

  statement {
    sid    = "DestroyWorkloadInfrastructure"
    effect = "Allow"
    actions = [
      "acm:*",
      "application-autoscaling:*",
      "budgets:*",
      "cloudfront:*",
      "cloudwatch:*",
      "ec2:*",
      "ecr:*",
      "ecs:*",
      "elasticloadbalancing:*",
      "iam:DeleteRole",
      "iam:DeleteRolePolicy",
      "iam:DetachRolePolicy",
      "iam:Get*",
      "iam:List*",
      "kms:DisableKey",
      "kms:ScheduleKeyDeletion",
      "kms:DeleteAlias",
      "kms:Describe*",
      "kms:List*",
      "logs:*",
      "s3:*",
      "sns:*",
      "sts:GetCallerIdentity",
      "wafv2:*"
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "tf_destroy" {
  count = var.enable_destroy_role ? 1 : 0

  name   = "tf-destroy"
  role   = aws_iam_role.tf_destroy[0].id
  policy = data.aws_iam_policy_document.tf_destroy[0].json
}
