#!/bin/bash

set -euo pipefail

ssh -t \
    -o BatchMode=yes \
    -o ConnectTimeout=300 \
    devspace-cicd '

    set -euo pipefail
    set +x
    umask 077

    if [ -d "$HOME/devspace/ansible" ]; then
        cd "$HOME/devspace/ansible"
    else
        echo "ERROR: Ansible directory missing" >&2
        exit 1
    fi

    echo "Checking Ansible connectivity..."

    if OUTPUT=$(ansible all -m ping 2>&1); then
        echo "All hosts reachable"
    else
        echo "ERROR: Ansible connectivity check failed" >&2
        printf "%s\n" "$OUTPUT" >&2
        exit 1
    fi

    echo "Configuring servers..."

    ansible-playbook site.yaml


    # Request Ansible Vault password.

    read -rsp "Ansible Vault password: " DEVSPACE_VAULT_PASSWORD
    echo

    if [[ -z "$DEVSPACE_VAULT_PASSWORD" ]]; then
        echo "ERROR: Ansible Vault password cannot be empty" >&2
        exit 1
    fi

    export DEVSPACE_VAULT_PASSWORD


    # Create a temporary Vault password file.

    VAULT_PASSWORD_FILE=$(mktemp)

    cleanup() {
        rm -f -- "$VAULT_PASSWORD_FILE"
        unset DEVSPACE_VAULT_PASSWORD
    }

    trap cleanup EXIT

    chmod 600 "$VAULT_PASSWORD_FILE"

    printf "%s\n" "$DEVSPACE_VAULT_PASSWORD" > "$VAULT_PASSWORD_FILE"


    # Deploy Jenkins platform.

    echo "Deploying Jenkins platform"

    ansible-playbook jenkins.yaml \
        --vault-password-file "$VAULT_PASSWORD_FILE"

    # Deploy Monitoring Stack.

    echo "Deploying Monitoring Stack"

    ansible-playbook monitoring.yaml \
        --vault-password-file "$VAULT_PASSWORD_FILE"

    

    echo "Platform deployment completed"

'