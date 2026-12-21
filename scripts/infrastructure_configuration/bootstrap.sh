#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_outputs.sh"


# Install Ansible and generate automation SSH key
ssh -o HostName="$CICD_IP" devspace-cicd '

    set -euo pipefail

    sudo apt-get update
    sudo apt-get install -y ansible

    ansible --version

    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"

    if [[ ! -f "$HOME/.ssh/devspace-ansible" ]]; then
        ssh-keygen -q -t ed25519 \
            -f "$HOME/.ssh/devspace-ansible" \
            -N "" \
            -C "devspace-ansible-automation"
    fi

    chmod 600 "$HOME/.ssh/devspace-ansible"
'

# Retrieve Ansible public key
ANSIBLE_PUBLIC_KEY=$(ssh devspace-cicd 'cat "$HOME/.ssh/devspace-ansible.pub"')
copy_ansible_public_key() {

    local key_name="$1"
    local ip="$2"

    printf '%s\n' "$ANSIBLE_PUBLIC_KEY" | \
    ssh -i "$HOME/.ssh/$key_name" \
        -o IdentitiesOnly=yes \
        -o ProxyJump=devspace-cicd \
        ubuntu@"$ip" '

        set -euo pipefail

        mkdir -p "$HOME/.ssh"
        chmod 700 "$HOME/.ssh"

        touch "$HOME/.ssh/authorized_keys"
        chmod 600 "$HOME/.ssh/authorized_keys"

        IFS= read -r PUBLIC_KEY

        if ! grep -qxF -- "$PUBLIC_KEY" "$HOME/.ssh/authorized_keys"; then
            printf "%s\n" "$PUBLIC_KEY" >> "$HOME/.ssh/authorized_keys"
            echo "Ansible public key added."
        else
            echo "Ansible public key already exists."
        fi
    '
}


register_host_key() {

    local key_name="$1"
    local ip="$2"
    local HOST_PUBLIC_KEY

    HOST_PUBLIC_KEY=$(ssh \
        -i "$HOME/.ssh/$key_name" \
        -o IdentitiesOnly=yes \
        -o ProxyJump=devspace-cicd \
        ubuntu@"$ip" \
        'cat /etc/ssh/ssh_host_ed25519_key.pub')

    printf '%s %s\n' "$ip" "$HOST_PUBLIC_KEY" | \
    ssh devspace-cicd '

        set -euo pipefail

        mkdir -p "$HOME/.ssh"
        chmod 700 "$HOME/.ssh"

        touch "$HOME/.ssh/known_hosts"
        chmod 600 "$HOME/.ssh/known_hosts"

        IFS= read -r HOST_ENTRY

        HOST_IP="${HOST_ENTRY%% *}"

        if grep -qxF -- "$HOST_ENTRY" "$HOME/.ssh/known_hosts"; then
            echo "Host public key already exists."
        else
            if ssh-keygen -F "$HOST_IP" -f "$HOME/.ssh/known_hosts" >/dev/null; then
                ssh-keygen -R "$HOST_IP" -f "$HOME/.ssh/known_hosts" >/dev/null 2>&1
                echo "Old host key for $HOST_IP removed (instance rebuilt)."
            fi
            printf "%s\n" "$HOST_ENTRY" >> "$HOME/.ssh/known_hosts"
            echo "Host public key added."
        fi
    '
}

# Distribute public key to Web instances

WEB_IP_LIST=$(jq -r '.[]' <<< "$WEB_IPS")

for ip in $WEB_IP_LIST; do
    echo "Configuring Web instance: $ip"
    copy_ansible_public_key "devspace-web" "$ip"
    register_host_key "devspace-web" "$ip"

done


# Distribute public key to Monitoring
echo "Configuring Monitoring instance: $MONITORING_IP"
copy_ansible_public_key "devspace-monitoring" "$MONITORING_IP"
register_host_key "devspace-monitoring" "$MONITORING_IP"


# Distribute public key to Automation

echo "Configuring Automation instance: $AUTOMATION_IP"

copy_ansible_public_key "devspace-cicd" "$AUTOMATION_IP"

register_host_key "devspace-cicd" "$AUTOMATION_IP"

echo "Bootstrap completed successfully."




