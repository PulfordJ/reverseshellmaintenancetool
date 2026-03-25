locals {
  server_host = var.enable_dns ? var.dns_record_name : (
    var.enable_server ? aws_instance.maintenance[0].public_ip : "SERVER_IP"
  )

  has_endpoint = var.enable_server || var.enable_dns

  autossh_cmd = <<-EOT

  # Run on the REMOTE machine (the one you want to access later).
  # Port ${var.tunnel_listen_port} on the server will forward to this machine's SSH.

  autossh -M 0 -f -N \
    -o "ServerAliveInterval 30" -o "ServerAliveCountMax 3" \
    -o "ExitOnForwardFailure yes" \
    -o "StrictHostKeyChecking accept-new" \
    -R ${var.tunnel_listen_port}:localhost:22 \
    ${var.tunnel_user}@${local.server_host}

  EOT

  ssh_admin_cmd = <<-EOT

  # SSH to the tunnel server:
  ssh ${var.tunnel_user}@${local.server_host}

  # From the tunnel server, reach the remote machine:
  ssh -p ${var.tunnel_listen_port} localhost

  # Or as a single ProxyJump command:
  ssh -o ProxyCommand="ssh -W localhost:${var.tunnel_listen_port} ${var.tunnel_user}@${local.server_host}" localhost

  EOT

  ssh_config = <<-EOT

  # Add to ~/.ssh/config:
  Host maintenance-server
    HostName ${local.server_host}
    User ${var.tunnel_user}

  Host maintenance-remote
    HostName localhost
    Port ${var.tunnel_listen_port}
    ProxyJump maintenance-server

  # Then: ssh maintenance-remote

  EOT
}

output "server_ip" {
  description = "Public IP of the EC2 instance"
  value       = var.enable_server ? aws_instance.maintenance[0].public_ip : null
}

output "dns_record" {
  description = "DNS record created"
  value       = var.enable_dns ? "${var.dns_record_name} -> ${local.dns_ip}" : null
}

output "autossh_command_remote_machine" {
  description = "Run this on the REMOTE machine to establish a persistent reverse tunnel"
  value       = local.has_endpoint ? local.autossh_cmd : null
}

output "ssh_command_admin" {
  description = "Run this on YOUR machine to connect through the tunnel"
  value       = local.has_endpoint ? local.ssh_admin_cmd : null
}

output "ssh_config_snippet" {
  description = "Add to ~/.ssh/config for easy access"
  value       = local.has_endpoint ? local.ssh_config : null
}
