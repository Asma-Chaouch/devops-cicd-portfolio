#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../common_scripts/common_directories.sh"

TEMPLATES_DIR="$DASHBOARD_CONFIG_DIR/templates"
PANELS_DIR="$DASHBOARD_CONFIG_DIR/panels"
DEFINITIONS_DIR="$DASHBOARD_CONFIG_DIR/definitions"

mkdir -p "$DASHBOARD_DIR"


# Build a panel from its source and specific overrides
build_panel() {

    local panel_file="$1"
    local panel_definition="$2"
    local panel_type template

    if ! panel_type=$(jq -er \
        '.type | select(IN("stat", "timeseries"))' \
        "$panel_file"); then

        echo "Error: invalid panel type or JSON in $panel_file" >&2
        return 1
    fi

    template="$TEMPLATES_DIR/$panel_type.json"

    if [[ ! -f "$template" ]]; then
        echo "Error: missing template $template" >&2
        return 1
    fi

    jq -s --argjson definition "$panel_definition" '

        ($definition.targetOverrides // {}) as $overrides

        | (.[0] * .[1] * .[2] * ($definition.config // {}))

        | if (($overrides | keys) - [.targets[].refId] | length) > 0
          then error("Unknown target override")
          else .
          end

        | .targets |= map(
            . as $target
            | $target * ($overrides[$target.refId] // {})
          )

        | delpaths($definition.remove // [])

    ' "$TEMPLATES_DIR/common.json" \
      "$template" \
      "$panel_file"
}


# Validate the generated JSON structure
validate_dashboard() {

    local file="$1"
    local expected_panels="$2"

    jq -e --argjson expected "$expected_panels" '

        type == "object" and

        (.uid | type == "string" and length > 0) and

        (.title | type == "string" and length > 0) and

        (.panels | type == "array" and length == $expected) and

        all(.panels[];

            (.id | type == "number" and . > 0 and floor == .) and

            (.type | IN("stat", "timeseries")) and

            (.title | type == "string" and length > 0) and

            (.datasource.uid == "prometheus") and

            (.gridPos |
                [.x, .y, .w, .h] |
                all(.[]; type == "number")
            ) and

            (.gridPos |
                .x >= 0 and .y >= 0 and
                .w > 0 and .h > 0 and
                (.x + .w <= 24)
            ) and

            (.targets |
                type == "array" and
                length > 0 and
                all(.[];
                    (.refId | type == "string" and length > 0) and
                    (.expr | type == "string" and length > 0)
                ) and
                ([.[].refId] | length == (unique | length))
            )
        ) and

        ([.panels[].id] | length == (unique | length))

    ' "$file" > /dev/null
}


# Build one dashboard in a subshell
build_dashboard() (

    definition_file="$1"

    dashboard_name=$(basename "$definition_file" .json)


    # Merge base configuration and dashboard metadata
    base_config=$(jq -s '.[0] * (.[1] | del(.panels))' \
        "$DASHBOARD_CONFIG_DIR/base.json" \
        "$definition_file")


    # Retrieve expected number of panels
    expected_panels=$(jq -er '
        .panels |
        select(type == "array" and length > 0) |
        length
    ' "$definition_file")


    # Generate the selected panels
    panels=$(
        jq -c '.panels[]' "$definition_file" |

        while IFS= read -r panel_definition; do

            panel_name=$(jq -er '
                .template |
                strings |
                select(test("^[a-z][a-z0-9_-]*$"))
            ' <<< "$panel_definition") || exit 1

            build_panel \
                "$PANELS_DIR/$panel_name.json" \
                "$panel_definition" || exit 1

        done | jq -s 'sort_by(.id)'
    )


    # Generate temporary dashboard
    out="$DASHBOARD_DIR/$dashboard_name.json"

    tmp=$(mktemp "${out}.XXXXXX")

    trap 'rm -f -- "$tmp"' EXIT

    jq --argjson panels "$panels" \
        '.panels = $panels' <<< "$base_config" > "$tmp"


    # Validate before replacing the output file
    if ! validate_dashboard "$tmp" "$expected_panels"; then
        echo "Error: invalid dashboard $dashboard_name" >&2
        exit 1
    fi

    mv -- "$tmp" "$out"

    echo "Dashboard $dashboard_name generated successfully."
)


# Generate all dashboard definitions
for definition_file in "$DEFINITIONS_DIR"/*.json; do

    build_dashboard "$definition_file"

done