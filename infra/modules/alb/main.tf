resource "aws_security_group" "alb" {
  name        = "it-tools-alb-sg"
  description = "Allow HTTP traffic to ALB"

  vpc_id = var.vpc_id

  ingress {
    description = "Allow HTTP from internet"

    from_port = 80
    to_port   = 80
    protocol  = "tcp"

    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow outbound traffic"

    from_port = 0
    to_port   = 0
    protocol  = "-1"

    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "it-tools-alb-sg"
  }
}

resource "aws_lb" "main" {
  name = "it-tools-alb"

  load_balancer_type = "application"

  internal = false

  security_groups = [
    aws_security_group.alb.id
  ]

  subnets = var.subnet_ids

  tags = {
    Name = "it-tools-alb"
  }
}

resource "aws_lb_target_group" "frontend" {
  name = "it-tools-frontend-tg"

  port = var.container_port

  protocol = "HTTP"

  vpc_id = var.vpc_id

  target_type = "ip"

  health_check {
    enabled = true

    path = "/health"

    port = "traffic-port"

    protocol = "HTTP"

    healthy_threshold = 2

    unhealthy_threshold = 3

    timeout = 5

    interval = 30

    matcher = "200"
  }

  tags = {
    Name = "it-tools-frontend-tg"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn

  port = 80

  protocol = "HTTP"

  default_action {
    type = "forward"

    target_group_arn = aws_lb_target_group.frontend.arn
  }

  tags = {
    Name = "it-tools-alb-listener"
  }
}