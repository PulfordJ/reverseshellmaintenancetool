terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# --- Server Mode ---

# Latest Ubuntu 24.04 ARM64 AMI
data "aws_ami" "ubuntu" {
  count       = var.enable_server ? 1 : 0
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-arm64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "architecture"
    values = ["arm64"]
  }
}

# Key pair for the REMOTE machine to authenticate to the tunnel server
resource "tls_private_key" "tunnel" {
  count     = var.enable_server ? 1 : 0
  algorithm = "ED25519"
}

resource "aws_key_pair" "maintenance" {
  count      = var.enable_server ? 1 : 0
  key_name   = "maintenance-tunnel-key"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_security_group" "maintenance" {
  count       = var.enable_server ? 1 : 0
  name        = "maintenance-tunnel-sg"
  description = "Allow SSH inbound only"

  ingress {
    description = "SSH"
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
    Name = "maintenance-tunnel"
  }
}

resource "aws_instance" "maintenance" {
  count                       = var.enable_server ? 1 : 0
  ami                         = data.aws_ami.ubuntu[0].id
  instance_type               = var.instance_type
  key_name                    = aws_key_pair.maintenance[0].key_name
  vpc_security_group_ids      = [aws_security_group.maintenance[0].id]
  associate_public_ip_address = true

  user_data = <<-EOF
    #!/bin/bash
    # Enable GatewayPorts for reverse SSH tunnels
    sed -i 's/^#\?GatewayPorts.*/GatewayPorts yes/' /etc/ssh/sshd_config
    grep -q '^GatewayPorts yes' /etc/ssh/sshd_config || echo 'GatewayPorts yes' >> /etc/ssh/sshd_config
    systemctl restart sshd

    # Install tunnel key for the remote machine
    echo '${tls_private_key.tunnel[0].public_key_openssh}' >> /home/ubuntu/.ssh/authorized_keys
  EOF

  tags = {
    Name = "maintenance-tunnel"
  }
}

# --- DNS Mode ---

data "aws_route53_zone" "zone" {
  count = var.enable_dns ? 1 : 0
  name  = var.dns_zone_name
}

locals {
  dns_ip = var.dns_target_ip != "" ? var.dns_target_ip : (
    var.enable_server ? aws_instance.maintenance[0].public_ip : ""
  )
}

resource "aws_route53_record" "maintenance" {
  count   = var.enable_dns ? 1 : 0
  zone_id = data.aws_route53_zone.zone[0].zone_id
  name    = var.dns_record_name
  type    = "A"
  ttl     = 300
  records = [local.dns_ip]
}
