resource "aws_ecs_cluster" "main" {
  name = "it-tools-cluster"

  tags = {
    Name = "it-tools-ecs-cluster"
  }
}