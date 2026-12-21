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

CICD_INSTANCE_IDS=$(terraform -chdir="$TF_DIR" output -json cicd_instance_ids)

CICD_INSTANCE_ID=$(jq -er '.cicd' <<< "$CICD_INSTANCE_IDS")

AUTOMATION_INSTANCE_ID=$(jq -er '.automation' <<< "$CICD_INSTANCE_IDS")

MONITORING_INSTANCE_ID=$(terraform -chdir="$TF_DIR" output -raw monitoring_instance_id)

WEB_INSTANCE_IDS=$(terraform -chdir="$TF_DIR" output -json web_instance_ids)