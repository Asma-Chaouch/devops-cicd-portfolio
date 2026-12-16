#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_outputs.sh"

source "$TF_DIR/deployment.env"

BLUE_IP=$(jq -er --arg instance "$INACTIVE_INSTANCE" \
    '.[$instance]' <<< "$WEB_IPS")

echo "Candidate instance: $INACTIVE_INSTANCE"
echo "Candidate IP: $BLUE_IP"

# Prepare SSH known_hosts
KNOWN_HOSTS_FILE="$ANSIBLE_DIR/blue_known_hosts"

> "$KNOWN_HOSTS_FILE"
chmod 600 "$KNOWN_HOSTS_FILE"

# Generate updated Ansible inventory
bash "$INFRA_SCRIPT_DIR/generate_inventory.sh"

echo "Blue instance preparation completed successfully."