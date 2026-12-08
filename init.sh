#!/bin/bash

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$PROJECT_DIR/scripts/common_scripts/common_directories.sh"

APP_CI_DIR="$SCRIPT_DIR/application_ci_configuration"

function run_step() {
    local MESSAGE="$1"
    shift

    echo "[INFO] $MESSAGE"

    "$@"

    echo "[SUCCESS] $MESSAGE"
    echo
}

run_step "Validating AWS credentials" \
    aws sts get-caller-identity

run_step "Stopping previous SSH tunnels" \
    bash "$APP_CI_DIR/stop_tunnels.sh"

run_step "Starting SonarQube" \
    bash "$APP_CI_DIR/start_sonarqube.sh"

run_step "Initializing SonarQube" \
    bash "$CICD_DIR/sonarqube/init.sh"

run_step "Initializing AWS infrastructure" \
    bash "$SCRIPT_DIR/initialize_infrastructure.sh"

run_step "Deploying CI/CD platform" \
    bash "$SCRIPT_DIR/deploy_platform.sh"

run_step "Starting SSH tunnels" \
    bash "$APP_CI_DIR/start_tunnels.sh"

run_step "Checking platform readiness" \
    bash "$SCRIPT_DIR/check_platform.sh"

echo "[SUCCESS] DevSpace CI/CD platform is ready"
echo "Jenkins:   http://localhost:8080"
echo "SonarQube: http://localhost:9000"