#!/usr/bin/env bash
# test-settings-merge.sh — Run scripts/merge-claude-settings.sh on temp fixtures, once with jq and once with node.
# Usage: bash scripts/test-settings-merge.sh
# Needs jq and node. Exit 1 if any assertion fails.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MERGE_SCRIPT="$REPO_ROOT/scripts/merge-claude-settings.sh"
OWNED_SETTINGS="$REPO_ROOT/src/claude-settings.json"
USER_DENY_RULE="Bash(rm -rf /)"
REMOVED_OWNED_RULE="Bash(git add *.env*)"

RED='\033[0;31m'; GREEN='\033[0;32m'; NC='\033[0m'
FAILURE_COUNT=0

for required_command in jq node; do
    if ! command -v "$required_command" >/dev/null 2>&1; then
        printf "${RED}FAIL${NC}  %s not found — cannot run the test\n" "$required_command"
        exit 1
    fi
done

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

# A PATH with node but no jq sends the merge script down its node path.
NO_JQ_BIN="$WORK_DIR/no-jq-bin"
mkdir -p "$NO_JQ_BIN"
for tool in node mktemp cmp mv rm cat; do
    ln -s "$(command -v "$tool")" "$NO_JQ_BIN/$tool"
done
BASH_PATH="$(command -v bash)"

assert() {
    local description="$1"; shift
    if "$@"; then
        printf "${GREEN}PASS${NC}  %s\n" "$description"
    else
        printf "${RED}FAIL${NC}  %s\n" "$description"
        FAILURE_COUNT=$((FAILURE_COUNT + 1))
    fi
}

json_equals() { [ "$(jq -c "$2" "$1")" = "$3" ]; }

rule_count() { jq --arg rule "$3" "[.permissions.$2[] | select(. == \$rule)] | length" "$1"; }

# run_merge <tool> <settings> <owned> <state> — prints the status word
run_merge() {
    local tool="$1"; shift
    if [ "$tool" = "jq" ]; then
        "$BASH_PATH" "$MERGE_SCRIPT" "$@"
    else
        PATH="$NO_JQ_BIN" "$BASH_PATH" "$MERGE_SCRIPT" "$@"
    fi
}

write_fixture() {
    cat > "$1" <<EOF
{"theme":"dark","permissions":{"allow":["Bash(ls *)","Bash(git status)","Read(~/src/**)"],"deny":["$USER_DENY_RULE"],"defaultMode":"auto"},"model":"sonnet"}
EOF
}

run_scenario() {
    local tool="$1"
    local scenario_dir="$WORK_DIR/$tool"
    local settings="$scenario_dir/settings.json"
    local state="$scenario_dir/claude-permissions-owned.json"
    local trimmed_owned="$scenario_dir/claude-settings-trimmed.json"
    local original_allow first_status second_status rule kind
    mkdir -p "$scenario_dir"
    write_fixture "$settings"
    original_allow="$(jq -c '.permissions.allow' "$settings")"

    printf -- "-- %s path --\n" "$tool"
    first_status="$(run_merge "$tool" "$settings" "$OWNED_SETTINGS" "$state")"
    assert "[$tool] first run merges" [ "${first_status%% *}" = "merged" ]
    assert "[$tool] allow list unchanged" json_equals "$settings" '.permissions.allow' "$original_allow"
    assert "[$tool] user deny rule kept" [ "$(rule_count "$settings" deny "$USER_DENY_RULE")" = "1" ]
    for kind in ask deny; do
        while IFS= read -r rule; do
            assert "[$tool] $kind rule present once: $rule" [ "$(rule_count "$settings" "$kind" "$rule")" = "1" ]
        done < <(jq -r ".permissions.$kind[]" "$OWNED_SETTINGS")
    done
    assert "[$tool] defaultMode unchanged" json_equals "$settings" '.permissions.defaultMode' '"auto"'
    assert "[$tool] unrelated key unchanged" json_equals "$settings" '.theme' '"dark"'
    assert "[$tool] spinnerVerbs applied" json_equals "$settings" '.spinnerVerbs' "$(jq -c '.spinnerVerbs' "$OWNED_SETTINGS")"
    assert "[$tool] model applied" json_equals "$settings" '.model' "$(jq -c '.model' "$OWNED_SETTINGS")"
    assert "[$tool] state file records owned rules" json_equals "$state" '.' "$(jq -c '{ask: .permissions.ask, deny: .permissions.deny}' "$OWNED_SETTINGS")"
    cp "$settings" "$scenario_dir/after-first-run.json"

    second_status="$(run_merge "$tool" "$settings" "$OWNED_SETTINGS" "$state")"
    assert "[$tool] second run reports unchanged" [ "$second_status" = "unchanged" ]
    assert "[$tool] second run leaves bytes identical" cmp -s "$settings" "$scenario_dir/after-first-run.json"

    jq --arg rule "$REMOVED_OWNED_RULE" '.permissions.deny -= [$rule]' "$OWNED_SETTINGS" > "$trimmed_owned"
    run_merge "$tool" "$settings" "$trimmed_owned" "$state" >/dev/null
    assert "[$tool] rule removed from source is dropped" [ "$(rule_count "$settings" deny "$REMOVED_OWNED_RULE")" = "0" ]
    assert "[$tool] user deny rule survives removal" [ "$(rule_count "$settings" deny "$USER_DENY_RULE")" = "1" ]
    assert "[$tool] allow list unchanged after removal" json_equals "$settings" '.permissions.allow' "$original_allow"
    cp "$settings" "$scenario_dir/after-removal.json"
}

run_scenario jq
run_scenario node

printf -- "-- jq vs node --\n"
assert "jq and node give identical output after first run" cmp -s "$WORK_DIR/jq/after-first-run.json" "$WORK_DIR/node/after-first-run.json"
assert "jq and node give identical output after removal" cmp -s "$WORK_DIR/jq/after-removal.json" "$WORK_DIR/node/after-removal.json"
assert "jq and node write identical state files" cmp -s "$WORK_DIR/jq/claude-permissions-owned.json" "$WORK_DIR/node/claude-permissions-owned.json"

if [ "$FAILURE_COUNT" -gt 0 ]; then
    printf "${RED}%d assertion(s) failed${NC}\n" "$FAILURE_COUNT"
    exit 1
fi
printf "${GREEN}All assertions passed${NC}\n"
