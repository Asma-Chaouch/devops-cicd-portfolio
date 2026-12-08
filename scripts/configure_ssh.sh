#!/bin/bash

set -euo pipefail
umask 077

source "$(dirname "${BASH_SOURCE[0]}")/common_scripts/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/common_scripts/common_outputs.sh"

# SSH directories and files

SSH_DIR="$HOME/.ssh"
SSH_CONFIG_DIR="$SSH_DIR/config.d"
SSH_CONFIG_FILE="$SSH_CONFIG_DIR/devspace.conf"
SSH_MAIN_CONFIG="$SSH_DIR/config"

mkdir -p "$SSH_CONFIG_DIR"
chmod 700 "$SSH_DIR" "$SSH_CONFIG_DIR"
cat > "$SSH_CONFIG_FILE" <<EOF
Host 10.20.*.*
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
    LogLevel ERROR
# Generate CI/CD SSH configuration

EOF

cat >> "$SSH_CONFIG_FILE" <<EOF
Host devspace-cicd
    HostName $CICD_IP
    User ubuntu
    IdentityFile ~/.ssh/devspace-cicd
    IdentitiesOnly yes
    StrictHostKeyChecking accept-new

EOF

cat >> "$SSH_CONFIG_FILE" <<EOF
Host devspace-automation
    HostName $AUTOMATION_IP
    User ubuntu
    IdentityFile ~/.ssh/devspace-cicd
    IdentitiesOnly yes
    ProxyJump devspace-cicd
    StrictHostKeyChecking accept-new

EOF


# Generate dynamic Web SSH configuration

WEB_HOSTS=$(jq -r 'to_entries[] | "\(.key) \(.value)"' <<< "$WEB_IPS")

while read -r name ip; do

    cat >> "$SSH_CONFIG_FILE" <<EOF
Host devspace-$name
    HostName $ip
    User ubuntu
    IdentityFile ~/.ssh/devspace-web
    IdentitiesOnly yes
    ProxyJump devspace-cicd
    StrictHostKeyChecking accept-new

EOF

done <<< "$WEB_HOSTS"


# Generate Monitoring SSH configuration

cat >> "$SSH_CONFIG_FILE" <<EOF
Host devspace-monitoring
    HostName $MONITORING_IP
    User ubuntu
    IdentityFile ~/.ssh/devspace-monitoring
    IdentitiesOnly yes
    ProxyJump devspace-cicd
    StrictHostKeyChecking accept-new

EOF

chmod 600 "$SSH_CONFIG_FILE"


# Configure main SSH config

touch "$SSH_MAIN_CONFIG"
chmod 600 "$SSH_MAIN_CONFIG"

INCLUDE_LINE="Include ~/.ssh/config.d/devspace.conf"

if ! grep -qxF -- "$INCLUDE_LINE" "$SSH_MAIN_CONFIG"; then

    cp "$SSH_MAIN_CONFIG" "$SSH_MAIN_CONFIG.backup"

    TEMP_FILE=$(mktemp "$SSH_DIR/config.XXXXXX")

    {
        printf '%s\n\n' "$INCLUDE_LINE"
        cat "$SSH_MAIN_CONFIG"
    } > "$TEMP_FILE"

    chmod 600 "$TEMP_FILE"
    mv "$TEMP_FILE" "$SSH_MAIN_CONFIG"

fi

echo "SSH configuration generated successfully."
echo "Configuration file: $SSH_CONFIG_FILE"