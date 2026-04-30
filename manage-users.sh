#!/usr/bin/env bash
# Manage Squid proxy users on the EC2 instance.
# Usage:
#   ./manage-users.sh add <username>
#   ./manage-users.sh remove <username>
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/.env"

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 add|remove <username>"
  exit 1
fi

ACTION="$1"
USERNAME="$2"

# Get current public IP of the running instance
HOST=$(aws ec2 describe-instances \
  --instance-ids "$INSTANCE_ID" \
  --region "$AWS_REGION" \
  --query "Reservations[0].Instances[0].PublicIpAddress" \
  --output text)

if [[ "$HOST" == "None" || -z "$HOST" ]]; then
  echo "Instance is not running. Start it first with ./start.sh"
  exit 1
fi

SSH="ssh -i $KEY_PATH -o StrictHostKeyChecking=accept-new $SSH_USER@$HOST"

case "$ACTION" in
  add)
    read -rsp "Password for $USERNAME: " PASS
    echo ""
    $SSH "sudo htpasswd -b /etc/squid/passwd '$USERNAME' '$PASS'"
    $SSH "sudo squid -k reconfigure"
    echo "User '$USERNAME' added."
    ;;
  remove)
    $SSH "sudo htpasswd -D /etc/squid/passwd '$USERNAME'"
    $SSH "sudo squid -k reconfigure"
    echo "User '$USERNAME' removed."
    ;;
  *)
    echo "Unknown action: $ACTION. Use 'add' or 'remove'."
    exit 1
    ;;
esac
