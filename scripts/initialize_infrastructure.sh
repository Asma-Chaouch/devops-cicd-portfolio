#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_scripts/common_directories.sh"

echo "[1/8] Provisioning Terraform infrastructure"
bash "$INFRA_SCRIPT_DIR/provision_infrastructure.sh"

echo "[2/8] Configuring local SSH aliases"
bash "$SCRIPT_DIR/configure_ssh.sh"

echo "[3/8] Bootstrapping Ansible"
bash "$INFRA_SCRIPT_DIR/bootstrap.sh"

echo "[4/8] Generating Ansible inventory"
bash "$INFRA_SCRIPT_DIR/generate_inventory.sh"

echo "[5/8] Generating Monitoring Targets"
bash "$MONITORING_SCRIPT_DIR/generate_monitoring_targets.sh"

echo "[6/8] Generating Grafana Dashboards"
bash "$MONITORING_SCRIPT_DIR/generate_dashboards.sh"

echo "[7/8] Transferring Ansible configuration"
bash "$INFRA_SCRIPT_DIR/sync_ansible.sh"

echo "[8/8] Installing Ansible collections"
ssh devspace-cicd '
    set -euo pipefail

    cd /home/ubuntu/devspace/ansible
    ansible-galaxy collection install -r requirements.yaml
'

echo "Initialization completed successfully."