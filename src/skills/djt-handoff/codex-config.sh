#!/usr/bin/env bash
# codex-config.sh — Make sure Codex's config.toml lets handoffs run with no prompts and no sandbox.
# Usage: codex-config.sh [--check]
# Adds missing top-level keys at the top of the file and never changes a key already set.
# Exit 0: the config is ready. Exit 1: a key is missing (--check) or set to another value.

set -uo pipefail

CONFIG_FILE="${CODEX_HOME:-$HOME/.codex}/config.toml"
REQUIRED_SETTINGS=(
    'approval_policy="never"'
    'sandbox_mode="danger-full-access"'
)

top_level_value() {
    local key="$1"
    [ -f "$CONFIG_FILE" ] || return 0
    awk -v key="$key" '
        /^[[:space:]]*\[/ { exit }
        {
            line = $0
            sub(/[[:space:]]*#.*$/, "", line)
            if (match(line, "^[[:space:]]*" key "[[:space:]]*=")) {
                value = substr(line, RLENGTH + 1)
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
                print value
                exit
            }
        }' "$CONFIG_FILE"
}

is_check_only=no
[ "${1:-}" = "--check" ] && is_check_only=yes

missing_lines=()
has_conflict=no
for setting in "${REQUIRED_SETTINGS[@]}"; do
    key="${setting%%=*}"
    wanted_value="${setting#*=}"
    current_value="$(top_level_value "$key")"
    if [ -z "$current_value" ]; then
        missing_lines+=("$key = $wanted_value")
    elif [ "$current_value" != "$wanted_value" ]; then
        echo "codex-config: $key is $current_value in $CONFIG_FILE; handoffs need $wanted_value. Left as is." >&2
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
updated_file="$CONFIG_FILE.djt-tmp"
{
    printf '%s\n' "${missing_lines[@]}"
    [ -f "$CONFIG_FILE" ] && echo && cat "$CONFIG_FILE"
} > "$updated_file" && mv "$updated_file" "$CONFIG_FILE"
echo "codex-config: added ${missing_lines[*]} to $CONFIG_FILE"
