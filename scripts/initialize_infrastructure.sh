#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_scripts/common_directories.sh"

echo "[1/5] Provisioning Terraform infrastructure"
bash "$SCRIPT_DIR/infrastructure_configuration/provision_infrastructure.sh"

echo "[2/5] Configuring local SSH aliases"
bash "$SCRIPT_DIR/configure_ssh.sh"

echo "[3/5] Bootstrapping Ansible"
bash "$SCRIPT_DIR/infrastructure_configuration/bootstrap.sh"

echo "[4/5] Generating Ansible inventory"
bash "$SCRIPT_DIR/infrastructure_configuration/generate_inventory.sh"

echo "[5/5] Transferring Ansible configuration"
bash "$SCRIPT_DIR/infrastructure_configuration/sync_ansible.sh"

echo "Initialization completed successfully."