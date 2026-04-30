# home-vpn

A browser-accessible HTTP/HTTPS forward proxy running Squid on AWS EC2 (t2.micro, free tier). Designed to be started on demand and stopped when not in use.

## Architecture

- **EC2 t2.micro** in `us-east-1` (free tier: 750 hrs/month for 12 months)
- **Squid** proxy on port 3128 with basic auth (username + password)
- **No Elastic IP** — public IP changes on each start; `start.sh` prints the current IP
- **Data transfer**: 1 GB/month free outbound; ~$0.09/GB beyond that

## Prerequisites

| Tool | Purpose |
|------|---------|
| [Terraform](https://developer.hashicorp.com/terraform/install) ≥ 1.5 | Provision AWS infrastructure |
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) v2 | Start/stop scripts |
| AWS account configured (`aws configure`) | Authentication |
| SSH key pair (`~/.ssh/id_rsa` + `~/.ssh/id_rsa.pub`) | Instance access |

Verify AWS CLI is configured:
```bash
aws sts get-caller-identity
```

## Initial Deployment (one-time)

### 1. Deploy infrastructure with Terraform

```bash
cd terraform
terraform init
terraform apply -var="public_key_path=~/.ssh/id_rsa.pub"
```

Terraform will output:
```
instance_id = "i-0xxxxxxxxxxxxxxxxx"
public_ip   = "x.x.x.x"
```

### 2. Create your `.env` file

```bash
cp .env.example .env
```

Edit `.env` and set `INSTANCE_ID` to the value from the Terraform output.

### 3. Install and configure Squid

The instance is already running after `terraform apply`. Get the IP from the output, then run:

```bash
chmod +x setup.sh start.sh stop.sh manage-users.sh
./setup.sh <public-ip-from-terraform-output>
```

`setup.sh` will:
- Install Squid and htpasswd tools
- Deploy `config/squid.conf`
- Prompt you to create the first proxy user
- Start and enable the Squid service

### 4. Stop the instance to avoid unnecessary charges

```bash
./stop.sh
```

## Daily Use

### Start the proxy

```bash
./start.sh
```

Output:
```
Starting instance i-0xxxxxxxxxxxxxxxxx...
Waiting for instance to be running...

Proxy ready → 54.12.34.56:3128

Browser config:
  HTTP Proxy:  54.12.34.56
  Port:        3128
  (Browser will prompt for username and password)
```

### Configure your browser

**Chrome / Edge** — go to system proxy settings:
- macOS: System Settings → Network → [interface] → Proxies → Web Proxy (HTTP): `<ip>:3128`
- Windows: Settings → Network → Proxy → Manual proxy setup

**Firefox** — Settings → Network Settings → Manual proxy:
- HTTP Proxy: `<ip>`, Port: `3128`
- Check "Use this proxy server for all protocols"

**System-wide (macOS):**
```bash
networksetup -setwebproxy Wi-Fi <ip> 3128
networksetup -setsecurewebproxy Wi-Fi <ip> 3128
```

**System-wide (Linux):**
```bash
export http_proxy=http://<ip>:3128
export https_proxy=http://<ip>:3128
```

The browser will prompt for a username and password on the first request.

### Verify it's working

Visit [http://ifconfig.me](http://ifconfig.me) — the IP shown should match the proxy IP from `start.sh`.

### Stop the proxy

```bash
./stop.sh
```

Remember to revert your browser proxy settings.

## Managing Users

The instance must be running when managing users.

### Add a user

```bash
./manage-users.sh add <username>
```

### Remove a user

```bash
./manage-users.sh remove <username>
```

Changes take effect immediately without restarting Squid.

## SSH Access

For direct access to the instance:

```bash
source .env
PUBLIC_IP=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --region "$AWS_REGION" \
  --query "Reservations[0].Instances[0].PublicIpAddress" \
  --output text)
ssh -i $KEY_PATH ec2-user@$PUBLIC_IP
```

View Squid access logs:
```bash
sudo journalctl -u squid -f
```

## Teardown

To destroy all AWS resources:

```bash
cd terraform
terraform destroy -var="public_key_path=~/.ssh/id_rsa.pub"
```

## Cost Reference

| Resource | Free tier | After free tier |
|----------|-----------|-----------------|
| EC2 t2.micro | 750 hrs/month for 12 months | ~$8.47/month (if always on) |
| EBS (8 GB gp3) | 30 GB/month included | ~$0.64/month |
| Data transfer out | 1 GB/month | ~$0.09/GB |

With start/stop usage, compute costs are minimal. Data transfer is the primary variable cost.

## Security Notes

- Squid enforces username/password authentication — no IP whitelisting needed for users
- Port 3128 is open to the internet; auth is the only gate — use strong passwords
- SSH (port 22) is open to the internet; consider restricting to your admin IP in `terraform/main.tf` if desired
- Squid is restricted to ports 80, 443, 8080 to prevent TCP tunneling abuse
