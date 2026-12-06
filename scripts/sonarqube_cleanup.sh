# Shared cleanup for SonarQube scripts (load with: source)

SECRET_VARS=()   # Each script adds its secret variable names here

cleanup() {
    # Remove temp token file if it exists
    if [[ -n "${TOKEN_TMP_FILE:-}" && -f "${TOKEN_TMP_FILE}" ]]; then
        rm -f -- "${TOKEN_TMP_FILE}"
    fi
    # Clear registered secrets
    unset "${SECRET_VARS[@]}" TOKEN_TMP_FILE
}

trap cleanup EXIT      # Always clean up
trap 'exit 130' INT    # Ctrl+C (128+2)
trap 'exit 143' TERM   # kill   (128+15)
trap 'exit 129' HUP    # Terminal closed (128+1)