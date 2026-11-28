#!/bin/bash

set -euo pipefail


source "$(dirname "${BASH_SOURCE[0]}")/common_directories.sh"

CICD_IP=$(terraform -chdir="$TF_DIR" output -raw public_ip_vm_cicd)

WEB_IPS=$(terraform -chdir="$TF_DIR" output -json private_ip_vm_web)

MONITORING_IP=$(terraform -chdir="$TF_DIR" output -raw private_ip_vm_monitoring)



