#!/bin/bash

set +a
set +x
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/common_directories.sh"
source "$(dirname "${BASH_SOURCE[0]}")/sonarqube_cleanup.sh"
SECRET_VARS+=(SONAR_TOKEN ENCRYPTED_TOKEN)   # Register secrets for cleanup

ENCRYPTED_TOKEN="$(yq -r '.sonar_analysis_token' "${SONAR_TOKEN_FILE}")"

SONAR_TOKEN="$(printf '%s\n' "${ENCRYPTED_TOKEN}" |
    ansible-vault decrypt --ask-vault-pass --output - - 2>/dev/null)" || {
    echo "ERROR: Failed to decrypt SonarQube token (wrong Vault password?)" >&2
    exit 1
}
echo "SonarQube token loaded successfully"

if [[ "$SONAR_TOKEN" =~ ^sqp_[a-f0-9]{40}$ ]]; then
    echo "Token format: VALID"
else
    echo "ERROR: Token format: INVALID" >&2
    exit 1
fi

#Run analysis
COMPOSE_FILE="tests/compose.yaml"
SCANNER_SERVICE="sonar-scanner-test"

cd "${APP_DIR}"
echo "Starting SonarQube analysis..."

if ! SONAR_TOKEN="${SONAR_TOKEN}" docker compose -f "${COMPOSE_FILE}" \
        run --rm -e SONAR_TOKEN "${SCANNER_SERVICE}"; then
    echo "ERROR: SonarQube analysis failed" >&2
    exit 1
fi

echo "SonarQube analysis completed successfully"