# Fresh Server Deployment Guide

Use the packaged installer on a clean Ubuntu VM. The current package provisions a real local Postgres database by default, so the dashboard comes up with persistent backend storage.

## Requirements
- Ubuntu 22.04 or 24.04
- Root or `sudo` access
- 16 GB RAM minimum, 32 GB preferred
- 4 CPU cores minimum
- 100 GB disk minimum, 500 GB preferred

## 1. Prepare The Host

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget tar unzip
```

## 2. Install Docker

```bash
curl -fsSL https://get.docker.com | sudo sh
sudo systemctl enable --now docker
docker --version
docker compose version
```

## 3. Transfer The Installer

Copy the tarball to the server:

```bash
scp cybersoc-platform-installer-*.tar.gz user@your-vm-ip:~
```

On the server:

```bash
cd ~
tar -xzf cybersoc-platform-installer-*.tar.gz
cd cybersoc-platform
```

## 4. Install

```bash
sudo ./deploy.sh
```

The installer will:
- Generate Wazuh certificates
- Create a secure `.env`
- Generate the initial CyberSOC admin password in `.env` as `INITIAL_ADMIN_PASSWORD`
- Preserve existing JWT/session/database secrets on redeploy so active logins do not break
- Build and start the Docker stack
- Bind the dashboard to `80/443`
- Keep backend and tool ports local-only by default

## 5. Verify

```bash
curl http://<vm-ip>/health
curl http://<vm-ip>/api/dashboard/stats
docker ps
```

## 6. Access

- Frontend: `http://<vm-ip>`
- Backend health: `http://<vm-ip>/health`
- Backend API: `http://<vm-ip>/api`
- Wazuh Dashboard: `http://127.0.0.1:5601` from the server only
- CyberSOC login: `admin@cybersoc.local` with `INITIAL_ADMIN_PASSWORD` from `.env`

## 7. Firewall

```bash
sudo apt install -y ufw
sudo ufw allow 22/tcp
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw enable
```

Do not expose `3001`, `5601`, `8443`, `9000`, `9001`, or `55000` publicly unless you have a specific reason.

For Sangfor EDR syslog, allow `5514/tcp` and `5514/udp` only from the EDR sender IP or CIDR. With the installer, set:

```bash
sudo SYSLOG_ALLOWED_FROM=<SANGFOR_EDR_IP_OR_CIDR> ./deploy.sh
```

## 8. Common Operations

```bash
docker compose -f docker-compose.production.yml ps
docker compose -f docker-compose.production.yml logs -f backend
docker compose -f docker-compose.production.yml restart
docker compose -f docker-compose.production.yml down
```

## 9. Production Cutover

For final production:
- Replace the generated secrets
- Change the initial CyberSOC admin password immediately
- If you use an external Postgres instance, override `DATABASE_URL`
- Move the stack to the final production VM
- Keep only the dashboard public unless you explicitly need other services exposed
