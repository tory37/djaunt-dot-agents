#!/usr/bin/env bash
# test-sync.sh — Run scripts/sync.sh against a temp HOME and check what it writes for Claude, Codex, and Antigravity.
# Usage: bash scripts/test-sync.sh   (set TMPDIR to choose where the temp HOME goes)
# Exit 1 if any assertion fails.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC_SCRIPT="$REPO_ROOT/scripts/sync.sh"
IDENTITY_DIR="$REPO_ROOT/src/assets/ai-identity"

RED='\033[0;31m'; GREEN='\033[0;32m'; NC='\033[0m'
FAILURE_COUNT=0

expect() {
    local description="$1" expected="$2" actual="$3"
    if [ "$expected" = "$actual" ]; then
        printf "${GREEN}PASS${NC}  %s\n" "$description"
    else
        printf "${RED}FAIL${NC}  %s (expected %s, got %s)\n" "$description" "$expected" "$actual"
        ((++FAILURE_COUNT))
    fi
}

yes_if() { "$@" && echo yes || echo no; }

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

# run_sync <home> [sync script] — sync into <home> with no companion tools; output goes to <home>/sync.log
run_sync() {
    HOME="$1" DJAUNT_SRC_DIR="$WORK_DIR/src" DJAUNT_SYNC_SKIP_TOOLS=1 \
        bash "${2:-$SYNC_SCRIPT}" > "$1/sync.log" 2>&1
}

# starts_with_header <file> <ai> — the file opens with the AI's whole identity header
starts_with_header() {
    [ "$(head -n "$(wc -l < "$IDENTITY_DIR/$2.md")" "$1")" = "$(cat "$IDENTITY_DIR/$2.md")" ]
}

# ends_with_shared_rules <file> <home> — the file ends with the whole ~/.agents/AGENTS.md
ends_with_shared_rules() {
    local shared_rules="$2/.agents/AGENTS.md"
    [ -s "$shared_rules" ] && [ "$(tail -n "$(wc -l < "$shared_rules")" "$1")" = "$(cat "$shared_rules")" ]
}

FULL_HOME="$WORK_DIR/full-home"
mkdir -p "$FULL_HOME/.claude" "$FULL_HOME/.codex" "$FULL_HOME/.gemini"
run_sync "$FULL_HOME"
expect "sync exits 0" 0 "$?"

CLAUDE_MD="$FULL_HOME/.claude/CLAUDE.md"
CODEX_MD="$FULL_HOME/.codex/AGENTS.md"
GEMINI_MD="$FULL_HOME/.gemini/GEMINI.md"
expect "CLAUDE.md starts with the Claude header" yes "$(yes_if starts_with_header "$CLAUDE_MD" claude)"
expect "CLAUDE.md holds the shared rules" yes "$(yes_if ends_with_shared_rules "$CLAUDE_MD" "$FULL_HOME")"
expect "Codex AGENTS.md starts with the Codex header" yes "$(yes_if starts_with_header "$CODEX_MD" codex)"
expect "Codex AGENTS.md holds the shared rules" yes "$(yes_if ends_with_shared_rules "$CODEX_MD" "$FULL_HOME")"
expect "GEMINI.md starts with the Antigravity header" yes "$(yes_if starts_with_header "$GEMINI_MD" antigravity)"
expect "GEMINI.md holds the shared rules" yes "$(yes_if ends_with_shared_rules "$GEMINI_MD" "$FULL_HOME")"

expect "GEMINI.md inlines no skills" 0 "$(grep -c -E '^(# SKILLS|## Skill: )' "$GEMINI_MD")"
some_skill_line="$(grep -m 1 -E '^[A-Z].{40,}' "$REPO_ROOT/src/skills/djt-work/SKILL.md")"
expect "GEMINI.md holds no skill body" 0 "$(grep -c -x -F -- "$some_skill_line" "$GEMINI_MD")"
expect "Codex gets no skill links" no "$(yes_if test -e "$FULL_HOME/.codex/skills")"

missing_skill_count=0
for skill_file in "$REPO_ROOT"/src/skills/*/SKILL.md; do
    skill_name="$(basename "$(dirname "$skill_file")")"
    [ -f "$FULL_HOME/.agents/skills/$skill_name/SKILL.md" ] || ((++missing_skill_count))
    [ -f "$FULL_HOME/.claude/skills/$skill_name/SKILL.md" ] || ((++missing_skill_count))
done
expect "every skill reaches ~/.agents/skills and ~/.claude/skills" 0 "$missing_skill_count"
expect "djt-model-research reaches Claude" yes "$(yes_if test -f "$FULL_HOME/.claude/skills/djt-model-research/SKILL.md")"

agent_count="$(find "$REPO_ROOT/src/agents" -mindepth 2 -maxdepth 2 -name AGENT.md | wc -l | tr -d ' ')"
expect "one Codex TOML per agent" "$agent_count" "$(find "$FULL_HOME/.codex/agents" -name '*.toml' | wc -l | tr -d ' ')"
expect "one Antigravity agent per agent" "$agent_count" "$(find "$FULL_HOME/.gemini/config/agents" -name '*.md' | wc -l | tr -d ' ')"

RUNNER_TOML="$FULL_HOME/.codex/agents/djt-runner.toml"
REVIEWER_TOML="$FULL_HOME/.codex/agents/djt-code-reviewer.toml"
expect "the Codex agent keeps its name" 'name = "djt-runner"' "$(head -n 1 "$RUNNER_TOML")"
expect "a sonnet agent runs on the cheap Codex model" 'model = "gpt-6-luna"' "$(grep '^model = ' "$RUNNER_TOML")"
expect "an agent with no model inherits the Codex session's" 0 "$(grep -c '^model = ' "$REVIEWER_TOML")"
expect "the Codex agent carries its instructions" yes "$(yes_if grep -q "^developer_instructions = '''" "$REVIEWER_TOML")"
expect "the Codex description is one TOML string" yes "$(yes_if grep -q '^description = ".*"$' "$REVIEWER_TOML")"

RUNNER_AGY="$FULL_HOME/.gemini/config/agents/djt-runner.md"
REVIEWER_AGY="$FULL_HOME/.gemini/config/agents/djt-code-reviewer.md"
expect "the Antigravity agent opens with frontmatter" "---" "$(head -n 1 "$REVIEWER_AGY")"
expect "the Antigravity agent inherits the model" "model: inherit" "$(grep '^model:' "$RUNNER_AGY")"
expect "Claude tools map to agy tools" "tools: [read_file, run_command, manage_task]" "$(grep '^tools:' "$REVIEWER_AGY")"
expect "an agent with no tools gets every agy tool" \
    "tools: [read_file, edit_file, write_file, run_command, manage_task, search_web]" "$(grep '^tools:' "$RUNNER_AGY")"
expect "the Antigravity agent stays a subagent" yes "$(yes_if grep -qx 'subagent: true' "$REVIEWER_AGY")"

printf 'name = "mine"\n' > "$FULL_HOME/.codex/agents/mine.toml"
printf 'djt-gone.toml\n' >> "$FULL_HOME/.agents/codex-agents-generated.txt"
printf 'old\n' > "$FULL_HOME/.codex/agents/djt-gone.toml"
run_sync "$FULL_HOME"
expect "a second sync exits 0" 0 "$?"
expect "sync removes an agent it wrote whose source is gone" no "$(yes_if test -e "$FULL_HOME/.codex/agents/djt-gone.toml")"
expect "sync leaves an agent it did not write" 'name = "mine"' "$(cat "$FULL_HOME/.codex/agents/mine.toml")"

FOREIGN_HOME="$WORK_DIR/foreign-home"
mkdir -p "$FOREIGN_HOME/.gemini/config/agents"
printf 'my own runner\n' > "$FOREIGN_HOME/.gemini/config/agents/djt-runner.md"
run_sync "$FOREIGN_HOME"
expect "sync never overwrites a same-named agent it did not write" "my own runner" "$(cat "$FOREIGN_HOME/.gemini/config/agents/djt-runner.md")"

SEEDED_HOME="$WORK_DIR/seeded-home"
SEEDED_CODEX_MD="$SEEDED_HOME/.codex/AGENTS.md"
mkdir -p "$SEEDED_HOME/.codex"
printf 'my own codex rules\n' > "$SEEDED_CODEX_MD"
codex_backups() { find "$SEEDED_HOME/.codex" -maxdepth 1 -name 'AGENTS.md.pre-djaunt-*.bak'; }
run_sync "$SEEDED_HOME"
seeded_backup="$(codex_backups | head -n 1)"
expect "sync backs up a Codex AGENTS.md it did not write" 1 "$(codex_backups | wc -l | tr -d ' ')"
expect "the backup holds the user's text" "my own codex rules" "$(cat "$seeded_backup" 2>/dev/null)"
expect "sync warns with the backup path" yes "$(yes_if grep -qF "$seeded_backup" "$SEEDED_HOME/sync.log")"
expect "sync writes the Codex AGENTS.md after the backup" yes "$(yes_if starts_with_header "$SEEDED_CODEX_MD" codex)"
cp "$SEEDED_CODEX_MD" "$WORK_DIR/codex-agents-first-sync.md"
run_sync "$SEEDED_HOME"
expect "a second sync makes no second backup" 1 "$(codex_backups | wc -l | tr -d ' ')"
expect "a second sync writes the same bytes" yes "$(yes_if cmp -s "$WORK_DIR/codex-agents-first-sync.md" "$SEEDED_CODEX_MD")"

# Extensions: a repo copy whose AGENTS.md holds the placeholder that sync replaces with imports.
EXTENSION_REPO="$WORK_DIR/extension-repo"
mkdir -p "$EXTENSION_REPO/tools"
cp -R "$REPO_ROOT/src" "$REPO_ROOT/scripts" "$EXTENSION_REPO/"
printf '\nPROJECT_EXTENSIONS_PLACEHOLDER\n' >> "$EXTENSION_REPO/src/AGENTS.md"
EXTENSION_HOME="$WORK_DIR/extension-home"
EXTENSION_FILE="$EXTENSION_HOME/.agents/extensions/team.md"
EXTENSION_RULE="Extension rule: use the blue widget."
mkdir -p "$EXTENSION_HOME/.claude" "$EXTENSION_HOME/.codex" "$EXTENSION_HOME/.gemini" "$(dirname "$EXTENSION_FILE")"
printf '%s' "$EXTENSION_RULE" > "$EXTENSION_FILE"
run_sync "$EXTENSION_HOME" "$EXTENSION_REPO/scripts/sync.sh"
expect "sync with an extension exits 0" 0 "$?"
expect "Claude imports the extension with @" 1 "$(grep -c -x -F "@$EXTENSION_FILE" "$EXTENSION_HOME/.claude/CLAUDE.md")"
for inlined_file in "$EXTENSION_HOME/.codex/AGENTS.md" "$EXTENSION_HOME/.gemini/GEMINI.md"; do
    expect "$(basename "$inlined_file") inlines the extension text" 1 "$(grep -c -x -F "$EXTENSION_RULE" "$inlined_file")"
    expect "$(basename "$inlined_file") holds no @ import" 0 "$(grep -c -F "@$EXTENSION_FILE" "$inlined_file")"
done

CLAUDE_ONLY_HOME="$WORK_DIR/claude-only-home"
mkdir -p "$CLAUDE_ONLY_HOME/.claude"
run_sync "$CLAUDE_ONLY_HOME"
expect "sync with only ~/.claude exits 0" 0 "$?"
expect "no ~/.codex means nothing written there" no "$(yes_if test -e "$CLAUDE_ONLY_HOME/.codex")"
expect "no ~/.gemini means nothing written there" no "$(yes_if test -e "$CLAUDE_ONLY_HOME/.gemini")"

if [ "$FAILURE_COUNT" -gt 0 ]; then
    printf "${RED}%d failed${NC}\n" "$FAILURE_COUNT"
    exit 1
fi
printf "${GREEN}All passed${NC}\n"
