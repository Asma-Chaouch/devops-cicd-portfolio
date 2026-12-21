#!/bin/bash

set -euo pipefail

SOCKET_DIR="$HOME/.ssh/devspace"

JENKINS_SOCKET="$SOCKET_DIR/jenkins.sock"
SONAR_SOCKET="$SOCKET_DIR/sonarqube.sock"
MONITORING_SOCKET="$SOCKET_DIR/monitoring.sock"


# Stop Jenkins tunnel
if ssh -S "$JENKINS_SOCKET" -O check devspace-cicd \
    >/dev/null 2>&1; then

    ssh -S "$JENKINS_SOCKET" -O exit devspace-cicd
    echo "Jenkins tunnel stopped"

else

    echo "Jenkins tunnel already stopped"

fi


# Stop SonarQube tunnel
if ssh -S "$SONAR_SOCKET" -O check devspace-automation \
    >/dev/null 2>&1; then

    ssh -S "$SONAR_SOCKET" -O exit devspace-automation
    echo "SonarQube tunnel stopped"

else

    echo "SonarQube tunnel already stopped"

fi


# Stop Monitoring tunnel
if ssh -S "$MONITORING_SOCKET" -O check devspace-monitoring \
    >/dev/null 2>&1; then

    ssh -S "$MONITORING_SOCKET" -O exit devspace-monitoring
    echo "Monitoring tunnel stopped"

else

    echo "Monitoring tunnel already stopped"

fi

echo "All SSH tunnels stopped successfully"