#!/bin/bash

set -euo pipefail

SOCKET_DIR="$HOME/.ssh/devspace"

JENKINS_SOCKET="$SOCKET_DIR/jenkins.sock"
SONAR_SOCKET="$SOCKET_DIR/sonarqube.sock"

SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=300)

# Generic check function
function check() {
    local MESSAGE="$1"
    shift

    if "$@" >/dev/null; then
        echo "PASS: $MESSAGE"
    else
        echo "FAIL: $MESSAGE" >&2
        exit 1
    fi
}

# Check SonarQube API status
function sonar_ready() {
    "$@" | jq -e '.status == "UP"' >/dev/null
}

# Check remote Docker container status
function container_running() {
    local RUNNING

    RUNNING=$(ssh "${SSH_OPTS[@]}" "$1" \
        "sudo -n docker inspect -f '{{.State.Running}}' '$2'") ||
        return 1

    [[ "$RUNNING" == "true" ]]
}

#Local SonarQube
check "Local SonarQube readiness" \
    sonar_ready curl -fsS --max-time 300 \
    http://127.0.0.1:9000/api/system/status

#SonarQube tunnel
check "SonarQube tunnel" \
    ssh -S "$SONAR_SOCKET" -O check devspace-automation

# Jenkins tunnel
check "Jenkins tunnel" \
    ssh -S "$JENKINS_SOCKET" -O check devspace-cicd

# Jenkins HTTP endpoint
check "Jenkins HTTP accessibility" \
    curl -fsS --max-time 300 http://127.0.0.1:8080/login

# Jenkins Controller
check "Jenkins Controller running" \
    container_running devspace-cicd jenkins-controller

# Jenkins Agent
check "Jenkins Agent container running" \
    container_running devspace-automation jenkins-agent

# Remote SonarQube
check "Remote SonarQube connectivity" \
    sonar_ready ssh "${SSH_OPTS[@]}" devspace-automation \
    'curl -fsS --max-time 30 http://127.0.0.1:9000/api/system/status'

# Docker network
check "Docker network exists" \
    ssh "${SSH_OPTS[@]}" devspace-automation \
    'sudo -n docker network inspect devspace-ci'

echo "[SUCCESS] Platform basic readiness checks passed"