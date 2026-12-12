#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_outputs.sh"



WEB_HOSTS=$(jq -r 'to_entries[] | "vm-\(.key) ansible_host=\(.value)"' <<< "$WEB_IPS")

MONITORING_HOST="vm-monitoring ansible_host=$MONITORING_IP"

AUTOMATION_HOST="vm-automation ansible_host=$AUTOMATION_IP"

cat > "$ANSIBLE_DIR/inventory.ini" <<EOF
[cicd]
localhost ansible_connection=local

[automation]
$AUTOMATION_HOST

[web]
$WEB_HOSTS

[monitoring]
$MONITORING_HOST

[servers:children]
automation
web
monitoring

[docker_hosts:children]
cicd
automation
web
monitoring

[swap_hosts:children]
cicd
automation
monitoring

[all:vars]
alb_dns_name=${ALB_DNS}
EOF
