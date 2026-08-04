resource "aws_ecr_repository" "it_tools_frontend" {
  name = "it-tools-frontend"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "it-tools-frontend-ecr"
  }
}