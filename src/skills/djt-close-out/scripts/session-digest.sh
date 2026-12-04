#!/usr/bin/env bash
# session-digest.sh — Reduce a Claude Code transcript to the user's prompts and the assistant's prose.
# Tool calls, tool output, and thinking are dropped. Usage: bash session-digest.sh <session-id|path.jsonl>

set -euo pipefail

PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
MAX_MESSAGE_CHARS="${MAX_MESSAGE_CHARS:-3000}"

transcript="$1"
if [ ! -f "$transcript" ]; then
    transcript="$(find "$PROJECTS_DIR" -mindepth 2 -maxdepth 2 -name "$1.jsonl" | head -n 1)"
fi
[ -n "$transcript" ] && [ -f "$transcript" ] || { echo "session not found: $1" >&2; exit 1; }

jq -c '
    def text_of: if type == "string" then .
        else map(select(.type == "text") | .text) | join("\n") end;
    select((.type == "user" or .type == "assistant") and .isMeta != true)
    | (.message.content | text_of) as $text
    | select($text != "" and ($text | startswith("<") | not))
    | {type, timestamp, gitBranch, text: $text}
' "$transcript" | jq -rs --argjson max "$MAX_MESSAGE_CHARS" '
    # The opening prompt often carries a long handoff that frames the whole session, so it is never cut.
    to_entries[]
    | .value as $m
    | (if .key == 0 then $m.text else $m.text[0:$max] end) as $body
    | "## \($m.type) \($m.timestamp[0:16]) \($m.gitBranch // "")\n\($body)\n"
' 
