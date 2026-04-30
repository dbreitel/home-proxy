#!/usr/bin/env bash
# One-time setup: installs and configures Squid on the EC2 instance.
# Run after `terraform apply` and `./start.sh`.
# Usage: ./setup.sh <public-ip>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/.env"

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <public-ip>"
  echo "  Get the IP from ./start.sh output"
  exit 1
fi

HOST="$1"
SSH="ssh -i $KEY_PATH -o StrictHostKeyChecking=accept-new $SSH_USER@$HOST"

echo "==> Installing Squid on $HOST..."
$SSH "sudo dnf install -y squid httpd-tools"

echo "==> Deploying squid.conf..."
scp -i "$KEY_PATH" -o StrictHostKeyChecking=accept-new \
  "$SCRIPT_DIR/config/squid.conf" \
  "$SSH_USER@$HOST:/tmp/squid.conf"
$SSH "sudo mv /tmp/squid.conf /etc/squid/squid.conf && sudo chown root:squid /etc/squid/squid.conf"

echo "==> Creating initial proxy user..."
read -rp "Username: " PROXY_USER
read -rsp "Password: " PROXY_PASS
echo ""
$SSH "sudo htpasswd -bc /etc/squid/passwd '$PROXY_USER' '$PROXY_PASS'"
$SSH "sudo chmod 640 /etc/squid/passwd && sudo chown root:squid /etc/squid/passwd"

echo "==> Enabling and starting Squid..."
$SSH "sudo systemctl enable squid && sudo systemctl restart squid"

echo ""
echo "Setup complete. Proxy is ready at $HOST:3128"
echo "Use ./manage-users.sh to add or remove users."
