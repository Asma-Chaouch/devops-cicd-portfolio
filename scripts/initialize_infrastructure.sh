#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_scripts/common_directories.sh"

echo "[1/5] Provisioning Terraform infrastructure"
bash "$INFRA_SCRIPT_DIR/provision_infrastructure.sh"

echo "[2/5] Configuring local SSH aliases"
bash "$SCRIPT_DIR/configure_ssh.sh"

echo "[3/5] Bootstrapping Ansible"
bash "$INFRA_SCRIPT_DIR/bootstrap.sh"

echo "[4/5] Generating Ansible inventory"
bash "$INFRA_SCRIPT_DIR/generate_inventory.sh"

echo "[5/5] Transferring Ansible configuration"
bash "$INFRA_SCRIPT_DIR/sync_ansible.sh"

echo "Initialization completed successfully."