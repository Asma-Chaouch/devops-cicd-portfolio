#!/bin/bash

# KodeKloud environment
#
# The lab IAM policy denies:
# elasticloadbalancing:ModifyTargetGroupAttributes
#
# Terraform creates the Target Groups, but fails when
# modifying their attributes and marks them as tainted.
#
# This script verifies the actual AWS configuration,
# safely removes the tainted markers and completes
# infrastructure provisioning.
#
# No retry loop.

set -euo pipefail
umask 077

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

LOG_DIR="$PROJECT_DIR/logs"
LOG_FILE="$LOG_DIR/terraform-apply.log"
RECOVERY_LOG="$LOG_DIR/terraform-recovery.log"

PLAN_FILE="$LOG_DIR/terraform.tfplan"
PLAN_JSON="$LOG_DIR/terraform-plan.json"

REGION="us-east-1"

mkdir -p "$LOG_DIR"

cd "$TF_DIR"

export AWS_PAGER=""
export TF_IN_AUTOMATION=1
export TF_INPUT=0


# Check that all Terraform errors match the known IAM restriction.

contains_only_known_iam_errors() {

    local file="$1"

    awk '
        /^Error:/ {
            total++

            if ($0 ~ /ModifyTargetGroupAttributes/ &&
                $0 ~ /AccessDenied/ &&
                $0 ~ /modifying ELBv2 Target Group/) {

                known++
            }
        }

        END {
            exit !(total > 0 && total == known)
        }
    ' "$file"
}


# Verify that the IAM error concerns this specific Target Group.

has_recovery_evidence() {

    local arn="$1"
    local file

    for file in "$LOG_FILE" "$RECOVERY_LOG"; do

        if [[ -f "$file" ]] &&
            grep -F "$arn" "$file" |
            grep "ModifyTargetGroupAttributes" |
            grep "AccessDenied" > /dev/null; then

            return 0

        fi

    done

    return 1
}


# Preserve previous apply logs.

archive_apply_log() {

    if [[ -s "$LOG_FILE" ]]; then

        cat "$LOG_FILE" >> "$RECOVERY_LOG"

        printf '\n' >> "$RECOVERY_LOG"

    fi
}


# Generate Terraform execution plan.

generate_plan() {

    echo "Generating Terraform plan..."

    terraform plan \
        -input=false \
        -no-color \
        -out="$PLAN_FILE"

    terraform show -json "$PLAN_FILE" > "$PLAN_JSON"
}


# Detect resources marked as tainted.

get_tainted_resources() {

    jq -c '
        .resource_changes[]?
        | select(.action_reason == "replace_because_tainted")
    ' "$PLAN_JSON"
}


# Verify the actual Target Group configuration in AWS.

verify_target_group() {

    local arn="$1"
    local expected="$2"
    local actual
    local attributes

    echo "Verifying Target Group in AWS: $arn"

    actual=$(aws elbv2 describe-target-groups \
        --region "$REGION" \
        --target-group-arns "$arn" \
        --output json) || return 1


    # Compare the actual configuration with the desired plan.

    if ! jq -e --argjson expected "$expected" '

        .TargetGroups[0] as $tg |
        $expected.health_check[0] as $hc |

        (.TargetGroups | length) == 1 and

        $tg.TargetGroupName == $expected.name and
        $tg.VpcId == $expected.vpc_id and
        $tg.Protocol == $expected.protocol and
        $tg.Port == $expected.port and
        $tg.TargetType == $expected.target_type and

        $tg.HealthCheckEnabled == $hc.enabled and
        $tg.HealthCheckProtocol == $hc.protocol and
        $tg.HealthCheckPath == $hc.path and
        $tg.HealthCheckPort == $hc.port and
        $tg.HealthCheckIntervalSeconds == $hc.interval and
        $tg.HealthCheckTimeoutSeconds == $hc.timeout and
        $tg.HealthyThresholdCount == $hc.healthy_threshold and
        $tg.UnhealthyThresholdCount == $hc.unhealthy_threshold and
        $tg.Matcher.HttpCode == $hc.matcher

    ' <<< "$actual" > /dev/null; then

        echo "[ERROR] Target Group configuration mismatch."

        return 1

    fi


    # Verify attributes affected by ModifyTargetGroupAttributes.

    attributes=$(aws elbv2 describe-target-group-attributes \
        --region "$REGION" \
        --target-group-arn "$arn" \
        --output json) || return 1


    if ! jq -e --argjson expected "$expected" '

        (.Attributes | map({
            key: .Key,
            value: .Value
        }) | from_entries) as $attrs |

        $attrs["deregistration_delay.timeout_seconds"] ==
            (($expected.deregistration_delay // 300) | tostring)

        and

        $attrs["stickiness.enabled"] == "false"

        and

        $attrs["slow_start.duration_seconds"] ==
            (($expected.slow_start // 0) | tostring)

        and

        $attrs["load_balancing.algorithm.type"] ==
            ($expected.load_balancing_algorithm_type // "round_robin")

        and

        $attrs["load_balancing.cross_zone.enabled"] ==
            ($expected.load_balancing_cross_zone_enabled //
             "use_load_balancer_configuration")

    ' <<< "$attributes" > /dev/null; then

        echo "[ERROR] Target Group attributes mismatch."

        echo "Actual AWS attributes:"

        jq -r '
            .Attributes[]
            | "\(.Key) = \(.Value)"
        ' <<< "$attributes"

        return 1

    fi

    echo "Target Group configuration verified successfully."
}


# Recover all verified tainted Target Groups.

recover_tainted_target_groups() {

    local tainted_resources="$1"
    local entry
    local address
    local arn
    local expected
    local backup_file
    local recovered=0


    # Do nothing if no tainted resources exist.

    if [[ -z "$tainted_resources" ]]; then

        echo "No tainted resources detected."

        return 0

    fi


    # Verify every affected resource before modifying the state.

    while IFS= read -r entry; do

        address=$(jq -r '.address' <<< "$entry")

        arn=$(jq -r \
            '.change.before.arn // .change.before.id // empty' \
            <<< "$entry")

        expected=$(jq -c '.change.after' <<< "$entry")


        # Only recover Target Groups managed by DevSpace.

        case "$address" in

            aws_lb_target_group.alb-jenkins-tg|\
            aws_lb_target_group.alb-web-tg\[\"blue\"\]|\
            aws_lb_target_group.alb-web-tg\[\"green\"\])

                echo "Tainted Target Group detected: $address"
                ;;

            *)

                echo "[ERROR] Unsupported tainted resource: $address"

                exit 1
                ;;

        esac


        # Verify that the ARN exists.

        if [[ -z "$arn" ]]; then

            echo "[ERROR] Target Group ARN not found."

            exit 1

        fi


        # Do not recover unrelated tainted resources.

        if ! has_recovery_evidence "$arn"; then

            echo "[ERROR] No matching IAM error found for $address"

            exit 1

        fi


        # Verify the actual AWS configuration.

        if ! verify_target_group "$arn" "$expected"; then

            echo "[ERROR] Cannot safely recover $address"

            exit 1

        fi

    done <<< "$tainted_resources"


    # Back up Terraform state before removing tainted markers.

    backup_file=$(mktemp "$LOG_DIR/state-backup.XXXXXX.json")

    echo "Backing up Terraform state..."

    terraform state pull > "$backup_file"

    echo "State backup saved to: $backup_file"


    # Untaint only resources that passed all verification checks.

    while IFS= read -r entry; do

        address=$(jq -r '.address' <<< "$entry")

        echo "Recovering $address..."

        terraform untaint "$address"

        recovered=$((recovered + 1))

    done <<< "$tainted_resources"

    echo "Recovered Target Groups: $recovered"
}


# Validate the recovery plan.

validate_recovery_plan() {

    echo "Checking recovery plan for unsafe changes..."

    if ! jq -e '

        all(.resource_changes[]?;

            # Never destroy, replace or forget resources
            # during automatic recovery.

            (.change.actions | index("delete") | not)

            and

            (.change.actions | index("forget") | not)

            and

            (
                # Existing Target Groups must not be modified.
                # Missing Target Groups may still be created.

                if .type == "aws_lb_target_group"

                then

                    .change.actions == ["no-op"] or
                    .change.actions == ["create"]

                else

                    true

                end
            )
        )

    ' "$PLAN_JSON" > /dev/null; then

        echo "[ERROR] Recovery plan contains unexpected changes."

        echo "Detected changes:"

        jq -r '
            .resource_changes[]
            | select(.change.actions != ["no-op"])
            | [
                .address,
                (.change.actions | join(" + ")),
                (.action_reason // "-")
              ]
            | @tsv
        ' "$PLAN_JSON"

        exit 1

    fi

    echo "Recovery plan validated successfully."
}


# ============================================================
# Main workflow
# ============================================================


# Initialize Terraform.

echo "Initializing Terraform..."

terraform init -input=false


# Validate Terraform configuration.

echo "Validating Terraform configuration..."

terraform validate


# Generate the initial execution plan.

generate_plan


# Detect previously tainted resources.

TAINTED_RESOURCES=$(get_tainted_resources)


# Recover previously tainted Target Groups if necessary.

if [[ -n "$TAINTED_RESOURCES" ]]; then

    echo "Starting existing Target Group recovery..."

    recover_tainted_target_groups "$TAINTED_RESOURCES"


    # Untaint modifies the state.
    # Generate a new execution plan.

    generate_plan

    validate_recovery_plan

else

    echo "No existing tainted resources detected."

fi


# Preserve previous apply logs.

archive_apply_log


# Initial Terraform apply.

echo "Applying Terraform plan..."

if terraform apply \
    -input=false \
    -no-color \
    "$PLAN_FILE" 2>&1 | tee "$LOG_FILE"; then

    echo "Infrastructure provisioned successfully!"

    exit 0

else

    APPLY_STATUS=$?

fi


# Stop if the failure is unrelated to the known IAM restriction.

if ! contains_only_known_iam_errors "$LOG_FILE"; then

    echo "[ERROR] Unexpected Terraform apply failure."

    echo "[INFO] Check the apply log: $LOG_FILE"

    exit "$APPLY_STATUS"

fi


# ============================================================
# Automatic Target Group recovery
# ============================================================

echo "[INFO] Known KodeKloud IAM restriction detected."

echo "[INFO] Starting automatic Target Group recovery..."


# Generate a fresh plan after the failed apply.

generate_plan


# Detect newly tainted resources.

TAINTED_RESOURCES=$(get_tainted_resources)


# Stop if no tainted resources were found.

if [[ -z "$TAINTED_RESOURCES" ]]; then

    echo "[ERROR] IAM restriction detected but no tainted resources found."

    exit 1

fi


# Verify that every tainted resource is associated with
# the current apply failure.

while IFS= read -r entry; do

    arn=$(jq -r \
        '.change.before.arn // .change.before.id // empty' \
        <<< "$entry")

    if [[ -z "$arn" ]] ||
        ! grep -F "$arn" "$LOG_FILE" |
          grep "ModifyTargetGroupAttributes" |
          grep "AccessDenied" > /dev/null; then

        echo "[ERROR] No matching IAM error in current apply log."

        exit 1

    fi

done <<< "$TAINTED_RESOURCES"


# Verify AWS resources, back up state and remove tainted markers.

recover_tainted_target_groups "$TAINTED_RESOURCES"


# Generate a new execution plan after modifying the state.

generate_plan


# Ensure the recovery plan is safe.

validate_recovery_plan


# Preserve IAM error evidence before the final apply.

archive_apply_log


# ============================================================
# Final Terraform apply
# ============================================================

echo "[INFO] Target Group recovery completed."

echo "[INFO] Applying recovery plan..."

if terraform apply \
    -input=false \
    -no-color \
    "$PLAN_FILE" 2>&1 | tee "$LOG_FILE"; then

    echo "Infrastructure provisioned successfully!"

    exit 0

else

    APPLY_STATUS=$?

    echo "[ERROR] Recovery apply failed."

    echo "[INFO] No additional recovery attempt will be performed."

    echo "[INFO] Check the apply log: $LOG_FILE"

    exit "$APPLY_STATUS"

fi