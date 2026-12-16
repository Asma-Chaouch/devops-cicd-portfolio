
#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

CONFIG_FILE="${TF_DIR}/deployment.tfvars.json"

# Retrieve deployment configuration
if ! DEPLOYMENT_CONFIG=$(terraform -chdir="$TF_DIR" output -json deployment_config); then
    echo "Unable to retrieve deployment configuration." >&2
    exit 1
fi

if [[ -z "$DEPLOYMENT_CONFIG" ]]; then
    echo "Empty deployment configuration." >&2
    exit 1
fi

# Extract deployment configuration
PROVISIONED_INSTANCES=$(jq -c '.provisioned_instances' <<< "$DEPLOYMENT_CONFIG")
TARGET_GROUP_INSTANCES=$(jq -c '.target_group_instances' <<< "$DEPLOYMENT_CONFIG")
TRAFFIC_WEIGHT=$(jq -r '.traffic_weight' <<< "$DEPLOYMENT_CONFIG")
BLUE_TRAFFIC_WEIGHT=$(jq -r '.blue' <<< "$TRAFFIC_WEIGHT")
GREEN_TRAFFIC_WEIGHT=$(jq -r '.green' <<< "$TRAFFIC_WEIGHT")

# Validate deployment configuration
if [[ "$PROVISIONED_INSTANCES" == "null" ||
      "$PROVISIONED_INSTANCES" == "[]" ||
      "$TARGET_GROUP_INSTANCES" == "null" ||
      "$TARGET_GROUP_INSTANCES" == "{}" ||
      "$BLUE_TRAFFIC_WEIGHT" == "null" ||
      "$GREEN_TRAFFIC_WEIGHT" == "null" ]]; then
    echo "Invalid deployment configuration." >&2
    exit 1
fi

# Optional environment detection
if [[ "${1:-}" == "--detect" ]]; then

    # Validate initial traffic distribution
    if [[ "$BLUE_TRAFFIC_WEIGHT" != "100" ||
          "$GREEN_TRAFFIC_WEIGHT" != "0" ||
          "$(jq -r '.green' <<< "$TARGET_GROUP_INSTANCES")" != "null" ]]; then
        echo "Deployment is not in a stable state." >&2
        exit 1
    fi

    ACTIVE_TG="blue"
    INACTIVE_TG="green"

    # Detect active instance
    ACTIVE_INSTANCE=$(jq -r '.blue' <<< "$TARGET_GROUP_INSTANCES")

    # Verify initial provisioned instances
    if ! jq -e --arg instance "$ACTIVE_INSTANCE" \
        '. == [$instance]' <<< "$PROVISIONED_INSTANCES" > /dev/null; then

        echo "Invalid initial instance configuration." >&2
        exit 1
    fi

    # Determine inactive instance
    if [[ "$ACTIVE_INSTANCE" == "web_instance_a" ]]; then

        INACTIVE_INSTANCE="web_instance_b"

    elif [[ "$ACTIVE_INSTANCE" == "web_instance_b" ]]; then

        INACTIVE_INSTANCE="web_instance_a"

    else
        echo "Unsupported application instance." >&2
        exit 1
    fi
fi

# Save deployment configuration
printf '%s\n' "$DEPLOYMENT_CONFIG" > "$CONFIG_FILE"

# Return detection results
if [[ "${1:-}" == "--detect" ]]; then
    printf 'ACTIVE_TG=%s\nINACTIVE_TG=%s\nACTIVE_INSTANCE=%s\nINACTIVE_INSTANCE=%s\n' \
        "$ACTIVE_TG" "$INACTIVE_TG" \
        "$ACTIVE_INSTANCE" "$INACTIVE_INSTANCE"
fi

echo "Deployment configuration loaded successfully." >&2
