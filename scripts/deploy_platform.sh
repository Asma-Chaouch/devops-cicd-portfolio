#!/bin/bash

set -euo pipefail

ssh -t \
    -o BatchMode=yes \
    -o ConnectTimeout=300 \
    devspace-cicd '

    set -euo pipefail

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

    echo "Deploying Jenkins platform..."

    ansible-playbook jenkins.yaml --ask-vault-pass

    echo "Platform deployment completed"

'