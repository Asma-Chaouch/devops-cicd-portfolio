#!/bin/bash
set -euo pipefail


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

TF_DIR="$PROJECT_DIR/infrastructure/terraform"
ANSIBLE_DIR="$PROJECT_DIR/configuration/ansible"
CICD_DIR="$PROJECT_DIR/cicd"

CONTROLLER_DIR="$ANSIBLE_DIR/../../cicd/controller"
AGENT_DIR="$ANSIBLE_DIR/../../cicd/agent"


VAULT_FILE="$ANSIBLE_DIR/vars/vault.yaml"

SONAR_TOKEN_FILE="$ANSIBLE_DIR/vars/sonar_token.yaml"

APP_DIR="${APP_DIR:-$HOME/devspace-app}"

APP_CI_DIR="$SCRIPT_DIR/application_ci_configuration"
INFRA_SCRIPT_DIR="$SCRIPT_DIR/infrastructure_configuration"
