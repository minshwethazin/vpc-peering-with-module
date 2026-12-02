variable "customer_profile_ami_id" {
  type        = string
  description = "Tokyo AMI containing the Customer Profile fake-service image."
}

resource "aws_security_group" "customer_profile_alb" {
  provider = aws.tokyo
  name     = "customer-profile-alb-sg"
  vpc_id   = module.customer_profile_vpc.vpc_id

  ingress {
    description = "Public HTTP listener"
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Forward requests and health checks to Customer Profile"
    protocol    = "tcp"
    from_port   = 9091
    to_port     = 9091
    cidr_blocks = module.customer_profile_vpc.private_subnets_cidr_blocks
  }
}

resource "aws_security_group" "customer_profile_ec2" {
  provider = aws.tokyo
  name     = "customer-profile-ec2-sg"
  vpc_id   = module.customer_profile_vpc.vpc_id

  ingress {
    description     = "Fake Service requests from the Tokyo ALB"
    protocol        = "tcp"
    from_port       = 9091
    to_port         = 9091
    security_groups = [aws_security_group.customer_profile_alb.id]
  }

  egress {
    description = "Call the Osaka Account ALB"
    protocol    = "tcp"
    from_port   = 80
    to_port     = 80
    cidr_blocks = ["10.2.0.0/16"]
  }
}

resource "aws_instance" "customer_profile" {
  provider                    = aws.tokyo
  ami                         = var.customer_profile_ami_id
  instance_type               = "t3.micro"
  subnet_id                   = module.customer_profile_vpc.private_subnets[0]
  vpc_security_group_ids      = [aws_security_group.customer_profile_ec2.id]
  associate_public_ip_address = false
  user_data_replace_on_change = true

  user_data = <<-BASH
    #!/bin/bash
    set -euo pipefail

    systemctl enable --now docker
    image="nicholasjackson/fake-service:v0.26.2"
    docker image inspect "$image" >/dev/null

    # Replace the baked lab container with the current Osaka upstream.
    docker ps -aq --filter "ancestor=$image" | xargs -r docker rm -f

    docker run -d --name customer-profile --restart unless-stopped \
      --pull=never \
      -p 9091:9091 \
      -e NAME=customer-profile \
      -e LISTEN_ADDR=0.0.0.0:9091 \
      -e UPSTREAM_URIS=http://${aws_lb.account.dns_name} \
      "$image"
  BASH

  tags = { Name = "customer-profile-tokyo" }
}

resource "aws_lb" "customer_profile" {
  provider           = aws.tokyo
  name               = "customer-profile-tokyo-alb"
  internal           = false
  load_balancer_type = "application"
  subnets            = module.customer_profile_vpc.public_subnets
  security_groups    = [aws_security_group.customer_profile_alb.id]
}

resource "aws_lb_target_group" "customer_profile" {
  provider    = aws.tokyo
  name        = "customer-profile-tg"
  port        = 9091
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = module.customer_profile_vpc.vpc_id

  health_check {
    path    = "/"
    matcher = "200"
  }
}

resource "aws_lb_target_group_attachment" "customer_profile" {
  provider         = aws.tokyo
  target_group_arn = aws_lb_target_group.customer_profile.arn
  target_id        = aws_instance.customer_profile.id
}

resource "aws_lb_listener" "customer_profile" {
  provider          = aws.tokyo
  load_balancer_arn = aws_lb.customer_profile.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.customer_profile.arn
  }
}

output "customer_profile_url" {
  value = "http://${aws_lb.customer_profile.dns_name}"
}