#!/bin/bash

set -euo pipefail
umask 077

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

TF_DIR="$PROJECT_DIR/infrastructure/terraform"
LOG_DIR="$PROJECT_DIR/logs"
LOG_FILE="$LOG_DIR/terraform-apply.log"

REGION="us-east-1"
NAME_PREFIX="devspace-lab"

mkdir -p "$LOG_DIR"

cd "$TF_DIR"

export AWS_PAGER=""

echo "Initializing Terraform..."
terraform init

echo "Validating Terraform configuration..."
terraform validate

echo "Generating Terraform plan..."
terraform plan -out=tfplan

echo "Provisioning infrastructure..."

if terraform apply -auto-approve tfplan > "$LOG_FILE" 2>&1; then

    echo "Infrastructure provisioned successfully."

elif grep -q "ModifyTargetGroupAttributes" "$LOG_FILE" &&
     grep -q "AccessDenied" "$LOG_FILE"; then

    echo "Possible KodeKloud IAM restriction detected."


    echo "Backing up Terraform state..."
    terraform state pull > "$LOG_DIR/state-backup.json"

    for ENV in blue green; do

        ADDRESS="aws_lb_target_group.alb-tg[\"$ENV\"]"

        echo "Recovering $ENV Target Group..."

        terraform untaint "$ADDRESS"

        echo "$ENV Target Group recovered."

    done

    echo "Generating recovery plan..."
    terraform plan -out=recoveryplan

    terraform apply -auto-approve recoveryplan

else

    echo "[ERROR] Unexpected Terraform error."
    cat "$LOG_FILE"
    exit 1

fi

echo "Infrastructure provisioned successfully!"

terraform output