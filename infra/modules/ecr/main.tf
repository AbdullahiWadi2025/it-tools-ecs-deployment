resource "aws_ecr_repository" "it_tools_frontend" {
  name                 = var.repository_name
  image_tag_mutability = "IMMUTABLE"
  force_delete         = var.force_delete

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = var.enable_kms_encryption && var.kms_key_arn != null ? "KMS" : "AES256"
    kms_key         = var.enable_kms_encryption && var.kms_key_arn != null ? var.kms_key_arn : null
  }

  tags = {
    Name = "${var.name_prefix}-frontend-ecr"
  }
}

resource "aws_ecr_lifecycle_policy" "it_tools_frontend" {
  repository = aws_ecr_repository.it_tools_frontend.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after ${var.untagged_expiration_days} days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = var.untagged_expiration_days
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep last ${var.keep_last_images} images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.keep_last_images
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}