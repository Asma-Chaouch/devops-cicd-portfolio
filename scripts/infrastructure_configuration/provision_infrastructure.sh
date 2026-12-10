#!/bin/bash

# KodeKloud environment
# The lab IAM policy denies elasticloadbalancing:ModifyTargetGroupAttributes.
# Terraform creates the Target Groups, then fails on that call and marks them as "tainted".
# so this script after verifying in AWS that each Target Group already matches the desired configuration,
# this script untaints it and continues.
set -euo pipefail
umask 077

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

LOG_DIR="$PROJECT_DIR/logs"
LOG_FILE="$LOG_DIR/terraform-apply.log"
RECOVERY_LOG="$LOG_DIR/terraform-recovery.log"

PLAN_FILE="$LOG_DIR/terraform.tfplan"
PLAN_JSON="$LOG_DIR/terraform-plan.json"

REGION="us-east-1"
MAX_ATTEMPTS=4

RECOVERY_MODE=0

mkdir -p "$LOG_DIR"

cd "$TF_DIR"

export AWS_PAGER=""
export TF_IN_AUTOMATION=1
export TF_INPUT=0


# Detect the known KodeKloud IAM restriction

is_known_iam_error() {

    local file="$1"

    [[ -f "$file" ]] &&
        grep -q "ModifyTargetGroupAttributes" "$file" &&
        grep -q "AccessDenied" "$file"
}



has_recovery_evidence() {

    local arn="$1"
    local file

    for file in "$LOG_FILE" "$RECOVERY_LOG"; do

        if is_known_iam_error "$file" &&
           grep -Fq "$arn" "$file"; then

            return 0

        fi

    done

    return 1
}


generate_plan() {

    echo "Generating Terraform plan..."

    terraform plan \
        -input=false \
        -no-color \
        -out="$PLAN_FILE"

    terraform show -json "$PLAN_FILE" > "$PLAN_JSON"
}


# Verify the actual Target Group configuration in AWS

check_field() {
    local label="$1" actual_path="$2" expected_path="$3"
    local a e

    a=$(jq -r "$actual_path"   <<< "$actual")
    e=$(jq -r "$expected_path" <<< "$expected")

    if [[ "$a" != "$e" ]]; then
        echo "ERROR: $label mismatch (expected=$e, actual=$a)"
        return 1
    fi
}() {

    local arn="$1"
    local expected="$2"
    local actual
    local attributes

    echo "Verifying Target Group in AWS: $arn"

    actual=$(aws elbv2 describe-target-groups \
        --region "$REGION" \
        --target-group-arns "$arn" \
        --output json) || return 1

    # Compare the real configuration with the desired plan.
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

        echo "ERROR: Target Group configuration mismatch."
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

        echo "ERROR Target Group attributes mismatch."
        return 1

    fi

    echo "Target Group configuration verified successfully."
}


# Recover all verified tainted Target Groups

recover_tainted_target_groups() {

    local tainted_resources="$1"
    local entry
    local address
    local arn
    local expected
    local backup_file
    local recovered=0

    # Verify every affected resource before modifying the state.
    while IFS= read -r entry; do

        address=$(jq -r '.address' <<< "$entry")
        arn=$(jq -r '.change.before.arn // .change.before.id // empty' \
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

        if [[ -z "$arn" ]]; then

            echo "[ERROR] Target Group ARN not found."
            exit 1

        fi

        # Do not recover unrelated tainted resources.
        if ! has_recovery_evidence "$arn"; then

            echo "[ERROR] No matching IAM error found for $address"
            exit 1

        fi

        # Automatically verify the AWS resource.
        if ! verify_target_group "$arn" "$expected"; then

            echo "[ERROR] Cannot safely recover $address"
            exit 1

        fi

    done <<< "$tainted_resources"


    # Back up the state before removing tainted markers.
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


# Validate the recovery plan

validate_recovery_plan() {

    echo "Checking recovery plan for unsafe changes..."

    if ! jq -e '

        all(.resource_changes[]?;

            # Never destroy or replace resources during recovery.
            (.change.actions | index("delete") | not)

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


# Initialize and validate Terraform

echo "Initializing Terraform..."

terraform init -input=false

echo "Validating Terraform configuration..."

terraform validate


# Provision infrastructure


generate_plan

# Detect resources that Terraform plans to replace
TAINTED_RESOURCES=$(jq -c '
    .resource_changes[]
    | select(.action_reason == "replace_because_tainted")
' "$PLAN_JSON")


# Recover existing tainted resources before applying.
recover_tainted_target_groups "$TAINTED_RESOURCES"

# Untaint changes the state, so the previous plan
generate_plan

echo "Applying Terraform plan..."

terraform apply "$PLAN_FILE" > "$CURRENT_LOG" 2>&1

echo "Infrastructure provisioned successfully!"
