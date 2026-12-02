variable "statement_ami_id" {
  type        = string
  description = "ID of the Statement AMI copied to Seoul."
}

locals {
  statement_port = 9093
}

resource "aws_security_group" "statement_alb" {
  provider = aws.korea
  name     = "statement-alb-sg"
  vpc_id   = module.statement_vpc.vpc_id

  ingress {
    description = "HTTP from Osaka Account VPC"
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["10.2.0.0/16"]
  }

  egress {
    description = "HTTP and health checks to Statement targets"
    protocol    = "tcp"
    from_port   = local.statement_port
    to_port     = local.statement_port
    cidr_blocks = ["10.3.0.0/16"]
  }
}

resource "aws_security_group" "statement_ec2" {
  provider = aws.korea
  name     = "statement-ec2-sg"
  vpc_id   = module.statement_vpc.vpc_id

  ingress {
    description     = "Fake Service traffic from Statement ALB"
    protocol        = "tcp"
    from_port       = local.statement_port
    to_port         = local.statement_port
    security_groups = [aws_security_group.statement_alb.id]
  }
}

resource "aws_instance" "statement" {
  provider                    = aws.korea
  ami                         = var.statement_ami_id
  instance_type               = "t3.micro"
  subnet_id                   = module.statement_vpc.private_subnets[0]
  vpc_security_group_ids      = [aws_security_group.statement_ec2.id]
  associate_public_ip_address = false

  tags = { Name = "statement-seoul" }
}

resource "aws_lb" "statement" {
  provider           = aws.korea
  name               = "statement-seoul-alb"
  internal           = true
  load_balancer_type = "application"
  subnets            = slice(module.statement_vpc.private_subnets, 0, 2)
  security_groups    = [aws_security_group.statement_alb.id]
}

resource "aws_lb_target_group" "statement" {
  provider    = aws.korea
  name        = "statement-tg"
  port        = local.statement_port
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = module.statement_vpc.vpc_id

  health_check {
    path    = "/"
    matcher = "200"
  }
}

resource "aws_lb_target_group_attachment" "statement" {
  provider         = aws.korea
  target_group_arn = aws_lb_target_group.statement.arn
  target_id        = aws_instance.statement.id
}

resource "aws_lb_listener" "statement" {
  provider          = aws.korea
  load_balancer_arn = aws_lb.statement.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.statement.arn
  }
}

output "statement_url" {
  value = "http://${aws_lb.statement.dns_name}"
}