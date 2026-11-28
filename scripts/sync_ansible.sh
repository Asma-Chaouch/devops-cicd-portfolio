#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/common_outputs.sh"


ssh -o HostName="$CICD_IP" devspace-cicd 'mkdir -p /home/ubuntu/devspace/'

scp -r -o HostName="$CICD_IP" "$ANSIBLE_DIR" ubuntu@devspace-cicd:/home/ubuntu/devspace/