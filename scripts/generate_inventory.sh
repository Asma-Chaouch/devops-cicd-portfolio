#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/common_outputs.sh"



WEB_HOSTS=$(jq -r 'to_entries[] | "vm-\(.key) ansible_host=\(.value)"' <<< "$WEB_IPS")

ANSIBLE_HOST="vm-monitoring ansible_host=$MONITORING_IP"

cat > "$ANSIBLE_DIR/inventory.ini" <<EOF
[cicd]
localhost ansible_connection=local

[web]
$WEB_HOSTS

[monitoring]
$ANSIBLE_HOST

[servers:children]
web
monitoring
EOF
