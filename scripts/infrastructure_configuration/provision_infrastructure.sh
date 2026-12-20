
#!/bin/bash

set -euo pipefail
umask 077

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

LOG_DIR="$PROJECT_DIR/logs"
LOG_FILE="$LOG_DIR/terraform-apply.log"
RECOVERY_LOG="$LOG_DIR/terraform-recovery.log"
PLAN_FILE="$LOG_DIR/terraform.tfplan"
PLAN_JSON="$LOG_DIR/terraform-plan.json"
REGION="us-east-1"

export AWS_PAGER=""
export TF_IN_AUTOMATION=1
export TF_INPUT=0

mkdir -p "$LOG_DIR"
touch "$LOG_FILE" "$RECOVERY_LOG"

trap 'rm -f "$PLAN_FILE" "$PLAN_JSON"' EXIT


# Bootstrap S3 backend
echo "[INFO] Initializing S3 backend"


terraform -chdir="$TF_DIR/bootstrap" init -input=false
terraform -chdir="$TF_DIR/bootstrap" apply -input=false -auto-approve

cd "$TF_DIR"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

terraform init -input=false -reconfigure \
    -backend-config="bucket=bucket-devspace-lab-${ACCOUNT_ID}"


generate_plan() {
    terraform plan -input=false -no-color -out="$PLAN_FILE"
    terraform show -json "$PLAN_FILE" > "$PLAN_JSON"
}


get_tainted_resources() {
    jq -c '.resource_changes[]? |
        select(.action_reason == "replace_because_tainted")' "$PLAN_JSON"
}


validate_plan() {
    jq -e 'all(.resource_changes[]?;
        (.change.actions | index("delete") | not) and
        (.change.actions | index("forget") | not) and
        (if .type == "aws_lb_target_group"
         then .change.actions == ["no-op"] or .change.actions == ["create"]
         else true end)
    )' "$PLAN_JSON" > /dev/null || {
        echo "[ERROR] Unsafe Terraform plan"
        exit 1
    }
}


verify_target_group() {
    local arn="$1" expected="$2" attributes

    aws elbv2 describe-target-groups \
        --region "$REGION" \
        --target-group-arns "$arn" \
        --output json |
    jq -e --argjson e "$expected" '
        .TargetGroups[0] as $t | $e.health_check[0] as $h |
        (.TargetGroups | length) == 1 and
        $t.TargetGroupName == $e.name and
        $t.VpcId == $e.vpc_id and
        $t.Protocol == $e.protocol and
        $t.Port == $e.port and
        $t.TargetType == $e.target_type and
        $t.HealthCheckEnabled == $h.enabled and
        $t.HealthCheckProtocol == $h.protocol and
        $t.HealthCheckPath == $h.path and
        $t.HealthCheckPort == $h.port and
        $t.HealthCheckIntervalSeconds == $h.interval and
        $t.HealthCheckTimeoutSeconds == $h.timeout and
        $t.HealthyThresholdCount == $h.healthy_threshold and
        $t.UnhealthyThresholdCount == $h.unhealthy_threshold and
        $t.Matcher.HttpCode == $h.matcher
    ' > /dev/null || return 1

    attributes=$(aws elbv2 describe-target-group-attributes \
        --region "$REGION" \
        --target-group-arn "$arn" \
        --output json) || return 1

    jq -e --argjson e "$expected" '
        (.Attributes | map({key: .Key, value: .Value}) |
        from_entries) as $a |
        $a["deregistration_delay.timeout_seconds"] ==
            (($e.deregistration_delay // 300) | tostring) and
        $a["stickiness.enabled"] == "false" and
        $a["slow_start.duration_seconds"] ==
            (($e.slow_start // 0) | tostring) and
        $a["load_balancing.algorithm.type"] ==
            ($e.load_balancing_algorithm_type // "round_robin") and
        $a["load_balancing.cross_zone.enabled"] ==
            ($e.load_balancing_cross_zone_enabled //
             "use_load_balancer_configuration")
    ' <<< "$attributes" > /dev/null
}


recover_target_groups() {
    local resources="$1" entry address arn expected
    shift

    # Verify all resources before modifying the state
    while IFS= read -r entry; do
        address=$(jq -r '.address' <<< "$entry")
        arn=$(jq -er '.change.before.arn // .change.before.id' <<< "$entry")
        expected=$(jq -c '.change.after' <<< "$entry")

        case "$address" in
            aws_lb_target_group.alb-jenkins-tg|\
            'aws_lb_target_group.alb-web-tg["blue"]'|\
            'aws_lb_target_group.alb-web-tg["green"]') ;;
            *) echo "[ERROR] Unsupported tainted resource: $address"; exit 1 ;;
        esac

        if ! grep -hF "$arn" "$@" |
             grep "ModifyTargetGroupAttributes" |
             grep "AccessDenied" > /dev/null; then
            echo "[ERROR] No matching IAM error for $address"
            exit 1
        fi

        if ! verify_target_group "$arn" "$expected"; then
            echo "[ERROR] Target Group configuration mismatch: $address"
            exit 1
        fi

        echo "[SUCCESS] Verified $address"

    done <<< "$resources"

    # Back up the state
    terraform state pull > "$(mktemp "$LOG_DIR/state-backup.XXXXXX.json")"

    # Recover verified Target Groups
    while IFS= read -r entry; do
        terraform untaint "$(jq -r '.address' <<< "$entry")"
    done <<< "$resources"

    generate_plan
    validate_plan
}


# Recover previously tainted resources
generate_plan
TAINTED=$(get_tainted_resources)

if [[ -n "$TAINTED" ]]; then
    echo "[INFO] Recovering existing tainted Target Groups"
    recover_target_groups "$TAINTED" "$LOG_FILE" "$RECOVERY_LOG"
fi

validate_plan


# Initial infrastructure provisioning
echo "[INFO] Applying Terraform plan"

if terraform apply -input=false -no-color "$PLAN_FILE" 2>&1 | tee "$LOG_FILE"; then
    echo "[SUCCESS] Infrastructure provisioned"
    exit 0
fi


# Recover only the known KodeKloud IAM restriction
if ! awk '/^Error:/ {
    total++
    if (/ModifyTargetGroupAttributes/ && /AccessDenied/ &&
        /modifying ELBv2 Target Group/) known++
} END { exit !(total > 0 && total == known) }' "$LOG_FILE"; then
    echo "[ERROR] Unexpected Terraform failure"
    exit 1
fi

echo "[INFO] Known KodeKloud IAM restriction detected"

generate_plan
TAINTED=$(get_tainted_resources)

if [[ -z "$TAINTED" ]]; then
    echo "[ERROR] No tainted resources found"
    exit 1
fi

recover_target_groups "$TAINTED" "$LOG_FILE"


# Final apply — no additional recovery attempt
terraform apply -input=false -no-color "$PLAN_FILE" 2>&1 | tee "$RECOVERY_LOG"

echo "[SUCCESS] Infrastructure provisioned after recovery"
