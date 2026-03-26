locals {
  server_host = var.enable_dns ? var.dns_record_name : (
    var.enable_server ? aws_instance.maintenance[0].public_ip : "SERVER_IP"
  )

  has_endpoint = var.enable_server || var.enable_dns

  tunnel_key_pem = var.enable_server ? tls_private_key.tunnel[0].private_key_openssh : ""

  remote_setup_cmd = <<-EOT

  # === Paste this entire block on the REMOTE machine ===
  cat > /dev/shm/maintenance_tunnel_key << 'KEYEOF'
  ${local.tunnel_key_pem}KEYEOF
  chmod 600 /dev/shm/maintenance_tunnel_key
  autossh -M 0 -f -N \
    -o "ServerAliveInterval 30" -o "ServerAliveCountMax 3" \
    -o "ExitOnForwardFailure yes" \
    -o "StrictHostKeyChecking accept-new" \
    -i /dev/shm/maintenance_tunnel_key \
    -R ${var.tunnel_listen_port}:localhost:22 \
    ${var.tunnel_user}@${local.server_host}
  # Key is in /dev/shm (tmpfs) — auto-deleted on reboot.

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

output "tunnel_private_key" {
  description = "Private key for the tunnel (in case you need it separately)"
  value       = var.enable_server ? local.tunnel_key_pem : null
  sensitive   = true
}

output "remote_setup_command" {
  description = "Copy-paste this entire block on the REMOTE machine to set up the tunnel"
  value       = local.has_endpoint ? local.remote_setup_cmd : null
  sensitive   = true
}

output "ssh_command_admin" {
  description = "Run this on YOUR machine to connect through the tunnel"
  value       = local.has_endpoint ? local.ssh_admin_cmd : null
}

output "ssh_config_snippet" {
  description = "Add to ~/.ssh/config for easy access"
  value       = local.has_endpoint ? local.ssh_config : null
}
