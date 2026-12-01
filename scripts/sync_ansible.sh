#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_directories.sh"

# Create remote workspace
ssh devspace-cicd 'mkdir -p /home/ubuntu/devspace/'

# Synchronize Ansible files
scp -r "$ANSIBLE_DIR" \
    devspace-cicd:/home/ubuntu/devspace/

# Create Jenkins role files directory
ssh devspace-cicd \
    'mkdir -p /home/ubuntu/devspace/ansible/roles/jenkins_controller/files/'

# Synchronize Jenkins configuration files
scp "$CONTROLLER_DIR/compose.yaml" \
    "$CONTROLLER_DIR/jenkins.yaml" \
    devspace-cicd:/home/ubuntu/devspace/ansible/roles/jenkins_controller/files/
    