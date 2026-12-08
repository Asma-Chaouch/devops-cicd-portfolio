#!/bin/bash

set +x 
set +a
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../" && pwd)"
source "$PROJECT_DIR/scripts/common_scripts/common_directories.sh"

source "$PROJECT_DIR/scripts/application_ci_configuration/sonarqube_cleanup.sh"
SECRET_VARS+=(SONAR_ADMIN_PASSWORD)   # Register secrets for cleanup


SONAR_HOST_URL="${SONAR_HOST_URL:-http://localhost:9000}"
# Allow localhost only (password sent over plain HTTP)
case $SONAR_HOST_URL in
http://localhost:9000 | http://127.0.0.1:9000);;
*) echo "ERROR: Only local SonarQube access is allowed"
    exit 1;;
esac

# Password must come from Vault only
unset SONAR_ADMIN_PASSWORD

# verify sonarQube readiness
CODE_HTTP=$(curl -q --noproxy '*' -o /dev/null -w "%{http_code}" "$SONAR_HOST_URL/api/system/status") || {
    echo "ERROR: Cannot connect to SonarQube"
    exit 1; }

if [ "$CODE_HTTP" != "200" ]; then
    echo "HTTP test failed: $CODE_HTTP"
    exit 1
fi

STATUS=$(curl -q --noproxy '*' -f "$SONAR_HOST_URL/api/system/status" | jq -r '.status' 2>/dev/null)

if [ "$STATUS" != "UP" ]; then
    echo "SonarQube status test failed"
    echo "Expected status: UP"
    exit 1
fi

echo "SonarQube is ready"

#Load password from vault
chmod 600 "$VAULT_FILE"
echo "Unlocking Ansible Vault"

SONAR_ADMIN_PASSWORD=$(ANSIBLE_DEBUG=False ANSIBLE_LOG_PATH=/dev/null \
                       ansible-vault decrypt --ask-vault-pass --output - "$VAULT_FILE" 2>/dev/null | yq -r '.sonarqube_admin_password // ""') || {
                        echo "ERROR: Unable to read SonarQube credentials from Vault"
                        exit 1; }

if [ -z "$SONAR_ADMIN_PASSWORD" ]||
   [ "$SONAR_ADMIN_PASSWORD" = "admin" ]; then
    echo "ERROR: Configure a personal password in Vault"
    exit 1
fi

echo "SonarQube password loaded from Vault"

# Check admin:<password> -> returns 0 if valid, 1 otherwise
function check_auth() {
    local RESPONSE

    # Auth header via stdin (password hidden from ps)
    RESPONSE=$(
        printf 'Authorization: Basic %s\n' "$(printf 'admin:%s' "$1" | base64 -w0)" |
        curl -q --noproxy '*' -sS --header @- \
            "$SONAR_HOST_URL/api/authentication/validate" |
        jq -r '.valid' 2>/dev/null
    ) || RESPONSE="false"   # Any failure = not authenticated

    [ "$RESPONSE" = "true" ]   # Exit status of the function
}

#Configure admin password
if check_auth "$SONAR_ADMIN_PASSWORD"; then
    echo "Administrator password already configured"

elif check_auth "admin"; then
    # Default password
    CODE_HTTP=$(printf '%s' "$SONAR_ADMIN_PASSWORD" |
        curl -q --noproxy '*' -sS \
            -o /dev/null -w "%{http_code}" \
            -u admin:admin \
            -X POST \
            --data-urlencode "login=admin" \
            --data-urlencode "previousPassword=admin" \
            --data-urlencode "password@-" \
            "$SONAR_HOST_URL/api/users/change_password")

    if [ "$CODE_HTTP" != "204" ]; then
        echo "Password configuration failed: $CODE_HTTP"
        exit 1
    fi
    echo "SonarQube admin password configured"

else
    echo "ERROR: Vault password does not match SonarQube"
    exit 1
fi

#Validate admin credentials
if ! check_auth "$SONAR_ADMIN_PASSWORD"; then
    echo "ERROR: Invalid administrator credentials"
    exit 1
fi

echo "Administrator authentication validated"

#CREATE SONAR PROJECT
SONAR_PROJECT_KEY="${SONAR_PROJECT_KEY:-devspace-app}"
SONAR_PROJECT_NAME="${SONAR_PROJECT_NAME:-DevSpace Application}"

# Authenticated API call (auth header via stdin, fails on HTTP errors)
function sonar_api() {
    printf 'Authorization: Basic %s\n' \
        "$(printf 'admin:%s' "$SONAR_ADMIN_PASSWORD" | base64 -w0)" |
    curl -q --noproxy '*' -fsS --max-time 30 --header @- "$@"
}

# --- Create project if missing ---
PROJECT_EXISTS=$(sonar_api --get \
    --data-urlencode "projects=$SONAR_PROJECT_KEY" \
    "$SONAR_HOST_URL/api/projects/search" |
    jq -er '.components | length' 2>/dev/null)

if [ "$PROJECT_EXISTS" = "0" ]; then
    sonar_api -X POST \
        --data-urlencode "project=$SONAR_PROJECT_KEY" \
        --data-urlencode "name=$SONAR_PROJECT_NAME" \
        --data-urlencode "visibility=private" \
        "$SONAR_HOST_URL/api/projects/create" -o /dev/null
    echo "SonarQube project created successfully"
else
    echo "SonarQube project already exists"
    echo "Skipping project creation"
fi

# --- Analysis token ---

unset SONAR_TOKEN
SECRET_VARS+=(SONAR_TOKEN)

VALID=false

if [ -s "$SONAR_TOKEN_FILE" ]; then

    SONAR_TOKEN=$(
        yq -er '.sonar_analysis_token' "$SONAR_TOKEN_FILE" |
        ansible-vault decrypt --ask-vault-pass --output - -
    )

    VALID=$(
        printf 'Authorization: Bearer %s\n' "$SONAR_TOKEN" |
        curl -q --noproxy '*' -fsS --max-time 10 \
            --header @- \
            "$SONAR_HOST_URL/api/authentication/validate" |
        jq -r '.valid'
    )

fi

if [ "$VALID" = "true" ]; then

    echo "Analysis token already exists and is valid"

elif [ "$VALID" = "false" ]; then

    echo "Generating new SonarQube analysis token..."

    SONAR_TOKEN_NAME="${SONAR_PROJECT_KEY}-ci-$(date +%Y%m%d%H%M%S)"

    umask 077

    TOKEN_TMP_FILE=$(mktemp "${SONAR_TOKEN_FILE}.tmp.XXXXXX")

    sonar_api -X POST \
        --data-urlencode "name=$SONAR_TOKEN_NAME" \
        --data-urlencode "type=PROJECT_ANALYSIS_TOKEN" \
        --data-urlencode "projectKey=$SONAR_PROJECT_KEY" \
        "$SONAR_HOST_URL/api/user_tokens/generate" |
        jq -erj '.token' |
        ANSIBLE_DEBUG=False ANSIBLE_LOG_PATH=/dev/null \
        ansible-vault encrypt_string --ask-vault-pass \
            --stdin-name sonar_analysis_token > "$TOKEN_TMP_FILE"

    mv "$TOKEN_TMP_FILE" "$SONAR_TOKEN_FILE"

    echo "Analysis token generated and encrypted"

else

    echo "ERROR: Unexpected API response" >&2
    exit 1

fi

echo "SonarQube initialization completed successfully"