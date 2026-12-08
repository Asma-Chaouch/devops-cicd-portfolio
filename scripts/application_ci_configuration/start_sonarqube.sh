#!/bin/bash

set -euo pipefail


source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

cd "$CICD_DIR/sonarqube"

VOLUMES=(logs extensions data)



for i in "${VOLUMES[@]}"; do
    if docker volume inspect tests_sonarqube_$i >/dev/null 2>&1; then
        echo "volume tests_sonarqube_$i existe"
    else
        docker volume create tests_sonarqube_$i
    fi
done

if docker network inspect devspace-ci >/dev/null 2>&1; then
        echo "network devspace-ci existe"
    else
        docker network create devspace-ci

fi


docker compose up -d --wait --wait-timeout 300

if curl -fsS http://127.0.0.1:9000/api/system/status |
    jq -e '.status == "UP"' >/dev/null; then
    echo "SonarQube is ready"
else
    echo "ERROR: SonarQube is not ready" >&2
    exit 1
fi

