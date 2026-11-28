#!/bin/bash
set -euo pipefail


SCRIPT_DIR="$(cd "$(dirname "${0}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

TF_DIR="$PROJECT_DIR/infrastructure/terraform"
ANSIBLE_DIR="$PROJECT_DIR/configuration/ansible"
