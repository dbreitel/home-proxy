terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_key_pair" "proxy" {
  key_name   = var.key_name
  public_key = file(var.public_key_path)
}

resource "aws_security_group" "proxy" {
  name        = "home-vpn-proxy"
  description = "Squid proxy access"

  ingress {
    description = "Squid proxy"
    from_port   = 3128
    to_port     = 3128
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH admin"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "home-vpn-proxy"
  }
}

resource "aws_instance" "proxy" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  key_name               = aws_key_pair.proxy.key_name
  vpc_security_group_ids = [aws_security_group.proxy.id]

  # Minimal root volume — Squid uses no disk cache
  root_block_device {
    volume_size = 8
    volume_type = "gp3"
  }

  tags = {
    Name = "home-vpn-proxy"
  }
}
