#!/usr/bin/env bash
# codex-config.sh — Make sure Codex's config.toml lets handoffs run with no prompts and no sandbox.
# Usage: codex-config.sh [--check]
# Adds missing top-level keys at the top of the file and never changes a key already set.
# Exit 0: the config is ready. Exit 1: a key is missing (--check), set to another value, or a profile is selected.

set -uo pipefail

CONFIG_FILE="${CODEX_HOME:-$HOME/.codex}/config.toml"
REQUIRED_SETTINGS=(
    'approval_policy=never'
    'sandbox_mode=danger-full-access'
)

top_level_value() {
    local key="$1"
    [ -f "$CONFIG_FILE" ] || return 0
    # Prints "=<value>", so a key set to "" still reads as present. [ \t\r], not [[:space:]]: old mawk lacks classes.
    awk -v key="$key" '
        NR == 1 { sub(/^\357\273\277/, "") }
        /^[ \t\r]*\[/ { exit }
        {
            line = $0
            sub(/[ \t\r]*#.*$/, "", line)
            if (match(line, "^[ \t]*[\"'\'']?" key "[\"'\'']?[ \t]*=")) {
                value = substr(line, RLENGTH + 1)
                gsub(/^[ \t\r"'\'']+|[ \t\r"'\'']+$/, "", value)
                print "=" value
                exit
            }
        }' "$CONFIG_FILE"
}

is_check_only=no
[ "${1:-}" = "--check" ] && is_check_only=yes

selected_profile="$(top_level_value profile)"
if [ -n "$selected_profile" ]; then
    echo "codex-config: $CONFIG_FILE sets profile = \"${selected_profile#=}\", which can override these keys. Check it by hand." >&2
    exit 1
fi

missing_lines=()
has_conflict=no
for setting in "${REQUIRED_SETTINGS[@]}"; do
    key="${setting%%=*}"
    wanted_value="${setting#*=}"
    found_setting="$(top_level_value "$key")"
    current_value="${found_setting#=}"
    if [ -z "$found_setting" ]; then
        missing_lines+=("$key = \"$wanted_value\"")
    elif [ "$current_value" != "$wanted_value" ]; then
        echo "codex-config: $key is \"$current_value\" in $CONFIG_FILE; handoffs need \"$wanted_value\". Left as is." >&2
        has_conflict=yes
    fi
done

if [ "$has_conflict" = yes ]; then
    exit 1
fi
if [ "${#missing_lines[@]}" -eq 0 ]; then
    [ "$is_check_only" = no ] && echo "codex-config: already set in $CONFIG_FILE"
    exit 0
fi
if [ "$is_check_only" = yes ]; then
    echo "codex-config: $CONFIG_FILE lacks: ${missing_lines[*]}" >&2
    exit 1
fi

mkdir -p "$(dirname "$CONFIG_FILE")"
updated_content="$(printf '%s\n' "${missing_lines[@]}")"
if [ -f "$CONFIG_FILE" ]; then
    existing_content="$(cat "$CONFIG_FILE")"
    existing_content="${existing_content#$'\357\273\277'}"
    updated_content="$updated_content"$'\n\n'"$existing_content"
fi
# Write through the path, not mv over it, so a symlinked config stays a link.
if ! printf '%s\n' "$updated_content" > "$CONFIG_FILE"; then
    echo "codex-config: could not write $CONFIG_FILE" >&2
    exit 1
fi
echo "codex-config: added ${missing_lines[*]} to $CONFIG_FILE"
