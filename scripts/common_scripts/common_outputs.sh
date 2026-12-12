#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_directories.sh"

CICD_PUBLIC_IPS=$(terraform -chdir="$TF_DIR" output -json public_ip_vm_cicd)

CICD_PRIVATE_IPS=$(terraform -chdir="$TF_DIR" output -json private_ip_vm_cicd)

CICD_IP=$(jq -r '.cicd' <<< "$CICD_PUBLIC_IPS")

CICD_PRIVATE_IP=$(jq -r '.cicd' <<< "$CICD_PRIVATE_IPS")

AUTOMATION_IP=$(jq -r '.automation' <<< "$CICD_PRIVATE_IPS")

WEB_IPS=$(terraform -chdir="$TF_DIR" output -json private_ip_vm_web)

MONITORING_IP=$(terraform -chdir="$TF_DIR" output -raw private_ip_vm_monitoring)

ALB_DNS=$(terraform -chdir="$TF_DIR" output -raw alb_dns_name)