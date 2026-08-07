resource "aws_ecr_repository" "it_tools_frontend" {
  name = var.repository_name
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "it-tools-frontend-ecr"
  }
}