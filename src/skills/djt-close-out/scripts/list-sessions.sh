#!/usr/bin/env bash
# list-sessions.sh — List Claude Code sessions not yet in the ledger, oldest first.
# Usage: bash list-sessions.sh [--all]

set -euo pipefail

PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
LEDGER="${DJAUNT_SRC_DIR:?DJAUNT_SRC_DIR is not set}/djaunt-work-main/people/tory/resume/career-ledger.md"
SHOW_INGESTED=false
[ "${1:-}" = "--all" ] && SHOW_INGESTED=true

find "$PROJECTS_DIR" -mindepth 2 -maxdepth 2 -name '*.jsonl' | while read -r transcript; do
    session_id="$(basename "$transcript" .jsonl)"
    is_ingested=false
    grep -q "| $session_id |" "$LEDGER" 2>/dev/null && is_ingested=true
    [ "$is_ingested" = true ] && [ "$SHOW_INGESTED" = false ] && continue

    size_mb="$(du -m "$transcript" | cut -f1)"
    summary="$(head -n 400 "$transcript" | jq -rs '
        (map(select(.timestamp)) | first | .timestamp[0:10]) as $date
        | (map(select(.cwd)) | first | .cwd | split("/") | last) as $project
        | (map(select(.type == "user" and .isMeta != true and (.message.content | type) == "string"
              and (.message.content | startswith("<") | not)))
           | first | .message.content // "" | gsub("\\s+"; " ") | .[0:90]) as $prompt
        | "\($date // "?")\t\($project // "?")\t\($prompt)"' 2>/dev/null || printf '?\t?\t(unreadable)')"
    title="$(grep -m1 '"type":"custom-title"' "$transcript" | jq -r '.customTitle // .title // empty' 2>/dev/null || true)"
    marker=""
    [ "$is_ingested" = true ] && marker=" [ingested]"
    printf '%s\t%sMB\t%s%s\t%s\n' "$(cut -f1-2 <<<"$summary")" "$size_mb" "$session_id" "$marker" "${title:-$(cut -f3 <<<"$summary")}"
done | sort
