# Reverse Shell Maintenance Tool

Provisions a cheap, ephemeral cloud server (AWS EC2 t4g.nano, ~$0.004/hr) and optionally a DNS record, then outputs a single copy-paste command to establish a persistent reverse SSH tunnel from a remote machine. Useful for reaching machines behind NAT/firewalls for maintenance of a remote server. For example, perhaps you're about to edit tailscale configuration of a server in another country but you'd like a ephemeral and cheap, backup way to access said server if the configuration does not work!

## Architecture

```
 Your workstation                  EC2 tunnel server               Remote machine
 ──────────────               ──────────────────────            ──────────────────
                                                                 autossh -R 2222
  ssh -J server                    port 2222 ◄──────────────── localhost:22
       └──────────────────────►  port 22
```

1. OpenTofu provisions an EC2 instance and generates an ed25519 key pair
2. You paste the setup command on the remote machine -- it saves the key to `/dev/shm` (tmpfs, gone on reboot) and starts autossh
3. The remote machine opens a reverse tunnel: port 2222 on the server forwards to its own SSH
4. You connect from your workstation through the server to the remote machine

## Prerequisites

- [Nix](https://nixos.org/download) with flakes enabled
- AWS credentials configured (`~/.aws/credentials` or env vars)
- An SSH key pair at `~/.ssh/id_ed25519` (or override with `ssh_public_key_path`)
- For DNS mode: a Route53 hosted zone for `john.gg`

## Quick Start

```bash
cd reverseshellmaintenancetool
nix develop

tofu init
tofu apply -var='enable_server=true'

# Get the command to run on the remote machine:
tofu output -raw remote_setup_command

# Get the command to connect from your workstation:
tofu output ssh_command_admin

# When done:
tofu destroy
```

## Modes

### Server only

Provisions an EC2 instance. Outputs use the public IP directly.

```bash
tofu apply -var='enable_server=true'
```

### DNS only

Creates a Route53 A record for `maintenance.john.gg` pointing to an existing IP.

```bash
tofu apply -var='enable_dns=true' -var='dns_target_ip=1.2.3.4'
```

### Server + DNS

Provisions the instance and points `maintenance.john.gg` to it.

```bash
tofu apply -var='enable_server=true' -var='enable_dns=true'
```

## Variables

| Variable | Default | Description |
|---|---|---|
| `enable_server` | `false` | Provision EC2 instance |
| `enable_dns` | `false` | Create Route53 A record |
| `aws_region` | `us-east-1` | AWS region |
| `instance_type` | `t4g.nano` | EC2 instance type (~$0.004/hr) |
| `ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | Your SSH public key (for admin access) |
| `dns_zone_name` | `john.gg` | Route53 hosted zone |
| `dns_record_name` | `maintenance.john.gg` | DNS record to create |
| `dns_target_ip` | `""` | Override IP for DNS (auto-uses server IP if empty) |
| `tunnel_listen_port` | `2222` | Port on server forwarding to remote machine's SSH |
| `tunnel_user` | `ubuntu` | SSH user on the tunnel server |

## Outputs

| Output | Description |
|---|---|
| `server_ip` | Public IP of the EC2 instance |
| `remote_setup_command` | Single copy-paste block for the remote machine (sensitive) |
| `ssh_command_admin` | Commands to connect from your workstation |
| `ssh_config_snippet` | `~/.ssh/config` block for easy `ssh maintenance-remote` |
| `tunnel_private_key` | Raw private key PEM if needed separately (sensitive) |

## Teardown

```bash
tofu destroy
```

The private key on the remote machine is stored in `/dev/shm` (tmpfs) and will be automatically deleted on reboot. The tunnel dies when the EC2 instance is terminated.
