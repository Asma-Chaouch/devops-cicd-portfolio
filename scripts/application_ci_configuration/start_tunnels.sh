#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_outputs.sh"

SOCKET_DIR="$HOME/.ssh/devspace"

mkdir -p "$SOCKET_DIR"
chmod 700 "$SOCKET_DIR"

JENKINS_SOCKET="$SOCKET_DIR/jenkins.sock"
SONAR_SOCKET="$SOCKET_DIR/sonarqube.sock"
MONITORING_SOCKET="$SOCKET_DIR/monitoring.sock"


# Jenkins local forwarding
if ssh -S "$JENKINS_SOCKET" -O check devspace-cicd \
    >/dev/null 2>&1; then

    echo "Jenkins tunnel already running"

else

    ssh -f -N -T -M \
        -S "$JENKINS_SOCKET" \
        -o ExitOnForwardFailure=yes \
        -o ServerAliveInterval=30 \
        -o ServerAliveCountMax=3 \
        -o ConnectTimeout=30 \
        -L "127.0.0.1:8080:${CICD_PRIVATE_IP}:8080" \
        devspace-cicd

    echo "Jenkins tunnel started"

fi


# SonarQube remote forwarding
if ssh -S "$SONAR_SOCKET" -O check devspace-automation \
    >/dev/null 2>&1; then

    echo "SonarQube tunnel already running"

else

    ssh -f -N -T -M \
        -S "$SONAR_SOCKET" \
        -o ExitOnForwardFailure=yes \
        -o ServerAliveInterval=30 \
        -o ServerAliveCountMax=3 \
        -o ConnectTimeout=30 \
        -R "127.0.0.1:9000:127.0.0.1:9000" \
        devspace-automation

    echo "SonarQube tunnel started"

fi


# Monitoring local forwarding
if ssh -S "$MONITORING_SOCKET" -O check devspace-monitoring \
    >/dev/null 2>&1; then

    echo "Monitoring tunnel already running"

else

    ssh -f -N -T -M \
        -S "$MONITORING_SOCKET" \
        -o ExitOnForwardFailure=yes \
        -o ServerAliveInterval=30 \
        -o ServerAliveCountMax=3 \
        -o ConnectTimeout=30 \
        -L "127.0.0.1:3000:127.0.0.1:3000" \
        -L "127.0.0.1:9090:127.0.0.1:9090" \
        devspace-monitoring

    echo "Monitoring tunnel started"

fi

echo "SSH tunnels initialized successfully"