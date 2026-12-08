#!/bin/bash

set -euo pipefail


SOCKET_DIR="$HOME/.ssh/devspace"

JENKINS_SOCKET="$SOCKET_DIR/jenkins.sock"
SONAR_SOCKET="$SOCKET_DIR/sonarqube.sock"

if ssh -S "$JENKINS_SOCKET" -O check devspace-cicd \
    >/dev/null 2>&1; then
    ssh -S "$JENKINS_SOCKET" -O exit devspace-cicd
    echo "Jenkins tunnel stopped"
else 
    echo "Jenkins tunnel already stopped"
fi

if ssh -S "$SONAR_SOCKET" -O check devspace-automation \
    >/dev/null 2>&1; then
    
    ssh -S "$SONAR_SOCKET" -O exit devspace-automation
    echo "SonarQube tunnel stopped"
else
    echo "SonarQube tunnel already stopped"
fi
    