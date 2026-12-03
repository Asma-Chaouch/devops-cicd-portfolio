#!/bin/bash
set -euo pipefail


SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

TF_DIR="$PROJECT_DIR/infrastructure/terraform"
ANSIBLE_DIR="$PROJECT_DIR/configuration/ansible"
CONTROLLER_DIR="$ANSIBLE_DIR/../../cicd/controller"
AGENT_DIR="$ANSIBLE_DIR/../../cicd/agent"
