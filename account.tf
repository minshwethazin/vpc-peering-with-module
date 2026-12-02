variable "account_ami_id" {
  type        = string
  description = "ID of the Account AMI copied to Osaka."
}

resource "aws_security_group" "account_alb" {
  provider = aws.osaka
  name     = "account-alb-sg"
  vpc_id   = module.account_vpc.vpc_id

  ingress {
    description = "HTTP from Tokyo Customer Profile"
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["10.0.0.0/16"]
  }

  egress {
    description = "Forward requests and health checks to Account"
    protocol    = "tcp"
    from_port   = 9092
    to_port     = 9092
    cidr_blocks = ["10.2.0.0/16"]
  }
}

resource "aws_security_group" "account_ec2" {
  provider = aws.osaka
  name     = "account-ec2-sg"
  vpc_id   = module.account_vpc.vpc_id

  ingress {
    description     = "Fake Service traffic from Account ALB"
    protocol        = "tcp"
    from_port       = 9092
    to_port         = 9092
    security_groups = [aws_security_group.account_alb.id]
  }

  egress {
    description = "Call Seoul Statement ALB"
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["10.3.0.0/16"]
  }
}

resource "aws_instance" "account" {
  provider                    = aws.osaka
  ami                         = var.account_ami_id
  instance_type               = "t3.micro"
  subnet_id                   = module.account_vpc.private_subnets[0]
  vpc_security_group_ids      = [aws_security_group.account_ec2.id]
  associate_public_ip_address = false
  user_data_replace_on_change = true

  user_data = <<-BASH
    #!/bin/bash
    set -euo pipefail

    systemctl enable --now docker
    image="nicholasjackson/fake-service:v0.26.2"
    docker image inspect "$image" >/dev/null

    # Replace the Fake Service container inherited from the lab AMI.
    docker ps -aq --filter "ancestor=$image" | xargs -r docker rm -f

    docker run -d --name account --restart unless-stopped \
      --pull=never \
      -p 9092:9092 \
      -e NAME=account \
      -e LISTEN_ADDR=0.0.0.0:9092 \
      -e UPSTREAM_URIS=http://${aws_lb.statement.dns_name} \
      "$image"
  BASH

  tags = { Name = "account-osaka" }
}

resource "aws_lb" "account" {
  provider           = aws.osaka
  name               = "account-osaka-alb"
  internal           = true
  load_balancer_type = "application"
  subnets            = slice(module.account_vpc.private_subnets, 0, 2)
  security_groups    = [aws_security_group.account_alb.id]
}

resource "aws_lb_target_group" "account" {
  provider    = aws.osaka
  name        = "account-tg"
  port        = 9092
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = module.account_vpc.vpc_id

  health_check {
    path    = "/"
    matcher = "200"
  }
}

resource "aws_lb_target_group_attachment" "account" {
  provider         = aws.osaka
  target_group_arn = aws_lb_target_group.account.arn
  target_id        = aws_instance.account.id
}

resource "aws_lb_listener" "account" {
  provider          = aws.osaka
  load_balancer_arn = aws_lb.account.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.account.arn
  }
}

output "account_url" {
  value = "http://${aws_lb.account.dns_name}"
}