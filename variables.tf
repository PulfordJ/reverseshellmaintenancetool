# --- Mode toggles ---

variable "enable_server" {
  description = "Provision an EC2 instance with a public IP"
  type        = bool
  default     = false
}

variable "enable_dns" {
  description = "Create Route53 A record for maintenance.john.gg"
  type        = bool
  default     = false
}

# --- AWS ---

variable "aws_region" {
  description = "AWS region for the EC2 instance"
  type        = string
  default     = "us-east-1"
}

# --- Server configuration ---

variable "instance_type" {
  description = "EC2 instance type (t4g.nano is ~$0.004/hr)"
  type        = string
  default     = "t4g.nano"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key to install on the instance"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

# --- DNS configuration ---

variable "dns_zone_name" {
  description = "Route53 hosted zone domain name"
  type        = string
  default     = "john.gg"
}

variable "dns_record_name" {
  description = "Full DNS record to create"
  type        = string
  default     = "maintenance.john.gg"
}

variable "dns_target_ip" {
  description = "IP for DNS record. If empty and enable_server=true, uses the instance's public IP"
  type        = string
  default     = ""
}

# --- Tunnel configuration ---

variable "tunnel_listen_port" {
  description = "Port on the server that forwards to the remote machine's SSH"
  type        = number
  default     = 2222
}

variable "tunnel_user" {
  description = "SSH user on the tunnel server"
  type        = string
  default     = "ubuntu"
}
