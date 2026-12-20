#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_outputs.sh"

TARGETS_DIR="$PROMETHEUS_DIR/targets"

mkdir -p "$TARGETS_DIR"

# Generate cAdvisor targets
jq 'to_entries | map({
    targets: [(.value + ":8081")],
    labels: {
        hostname: .key
    }
})' <<< "$WEB_IPS" > "$TARGETS_DIR/cadvisor.json"

# Generate node_exporter targets
# Generate Node Exporter targets
jq -n \
    --arg cicd "$CICD_PRIVATE_IP" \
    --arg automation "$AUTOMATION_IP" \
    --arg monitoring "$MONITORING_IP" \
    --argjson web "$WEB_IPS" \
    '({
        "vm-cicd": $cicd,
        "vm-automation": $automation,
        "vm-monitoring": $monitoring
    } + $web) | to_entries | map({
        targets: [(.value + ":9100")],
        labels: {
            hostname: .key
        }
    })' > "$TARGETS_DIR/node_exporter.json"