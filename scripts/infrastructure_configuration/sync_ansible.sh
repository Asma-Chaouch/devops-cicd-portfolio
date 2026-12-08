#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

# Create remote workspace
ssh devspace-cicd 'mkdir -p /home/ubuntu/devspace/'

# Synchronize Ansible files
scp -r "$ANSIBLE_DIR" \
    devspace-cicd:/home/ubuntu/devspace/

# Create Jenkins role files directory
ssh devspace-cicd \
    'mkdir -p /home/ubuntu/devspace/ansible/roles/jenkins/jenkins_controller/files/ \
              /home/ubuntu/devspace/ansible/roles/jenkins/jenkins_agent/files/'

# Synchronize Jenkins controller configuration files
scp -r "$CONTROLLER_DIR/compose.yaml" \
    "$CONTROLLER_DIR/jenkins_jcasc.yaml" \
    "$CONTROLLER_DIR/jobs" \
    devspace-cicd:/home/ubuntu/devspace/ansible/roles/jenkins/jenkins_controller/files/

# Synchronize Jenkins agent files
scp "$AGENT_DIR/compose.yaml" \
    devspace-cicd:/home/ubuntu/devspace/ansible/roles/jenkins/jenkins_agent/files/
    