# Manual Testing Guide

Test the full tunnel flow locally using a Docker container as the "remote machine" and your host as both the "tunnel server" and "admin workstation".

## Prerequisites

- Docker
- `autossh` and `ssh` (available via `nix develop`)
- An SSH key at `~/.ssh/id_ed25519`

## 1. Start the "remote machine" container

This starts an Ubuntu container with an SSH server, installs autossh, and injects your public key so you can exec into it:

```bash
cat "$HOME/.ssh/id_ed25519.pub" | docker run -i -d --name autossh-sshd \
  devdotnetorg/openssh-server:ubuntu \
  bash -lc '
    set -e
    apt-get update &&
    apt-get install -y autossh &&
    mkdir -p /root/.ssh &&
    cat > /root/.ssh/authorized_keys &&
    chmod 700 /root/.ssh &&
    chmod 600 /root/.ssh/authorized_keys &&
    echo "ready";
    tail -f /dev/null
  '
```

Wait for it to finish setup:

```bash
docker logs -f autossh-sshd
# Wait until you see "ready", then Ctrl-C
```

## 2. Deploy the tunnel server

```bash
nix develop
tofu init
tofu apply -var='enable_server=true'
```

Wait ~60 seconds for the EC2 instance to boot and run its user_data script.

## 3. Get the remote setup command

```bash
tofu output -raw remote_setup_command
```

## 4. Run the setup command in the container

Attach to the container and paste the output from step 3:

```bash
docker exec -it autossh-sshd bash
```

Inside the container, paste the entire `remote_setup_command` output. This will:
- Write the tunnel private key to `/dev/shm/maintenance_tunnel_key`
- Start autossh with the reverse tunnel

Verify autossh is running:

```bash
ps aux | grep autossh
```

You should see the autossh process. Type `exit` to leave the container (autossh keeps running in the background).

## 5. Connect through the tunnel

From your host machine, connect to the remote machine through the tunnel server:

```bash
# Get the connection commands
tofu output ssh_command_admin

# Use the ProxyJump approach:
SERVER_IP=$(tofu output -raw server_ip)
ssh -J ubuntu@$SERVER_IP -p 2222 root@localhost
```

If you set up the SSH config:

```bash
# Paste the config snippet into ~/.ssh/config
tofu output ssh_config_snippet

# Then just:
ssh maintenance-remote
```

You should get a root shell inside the container.

## 6. Verify the key is ephemeral

Inside the container:

```bash
docker exec autossh-sshd ls -la /dev/shm/maintenance_tunnel_key
# Should exist

docker exec autossh-sshd cat /dev/shm/maintenance_tunnel_key
# Should show the private key
```

`/dev/shm` is tmpfs -- this file will not survive a container restart or host reboot.

## 7. Clean up

```bash
# Destroy the EC2 instance
tofu destroy

# Remove the container
docker rm -f autossh-sshd
```

## Troubleshooting

**autossh exits immediately in the container:**
- Check if the EC2 instance has finished booting: `ssh ubuntu@<server_ip>` from your host
- The user_data script needs ~30-60s to configure sshd after first boot
- Check autossh is connecting to the right IP: `tofu output server_ip`

**"Connection refused" on port 2222:**
- The reverse tunnel may not be established yet. Wait a few seconds and retry.
- Verify from the tunnel server: `ss -tlnp | grep 2222`

**"Host key verification failed":**
- The setup command includes `-o StrictHostKeyChecking=accept-new` which should handle this. If you previously connected to the same IP with a different host key, remove the old entry: `ssh-keygen -R <server_ip>`

**Permission denied on the tunnel key:**
- Ensure the key file in `/dev/shm` has mode 600: `chmod 600 /dev/shm/maintenance_tunnel_key`
