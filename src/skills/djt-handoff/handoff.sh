#!/usr/bin/env bash
# handoff.sh — Hand a job to an outside model in its own git worktree.
# Usage: handoff.sh <repo> <name> <brief-file> [image ...]
# Exit 0: done, the work is on branch handoff/<name>. Exit 2: a bad call.
# Exit 3: the CLI is missing, or its config still asks for approvals (see codex-config.sh).
# Exit 4: the model failed, ran past HANDOFF_TIMEOUT_SECONDS, or changed nothing.

set -uo pipefail

HANDOFF_MODEL="${HANDOFF_MODEL:-gpt-6.3-astra}"
HANDOFF_EFFORT="${HANDOFF_EFFORT:-high}"
HANDOFF_TIMEOUT_SECONDS="${HANDOFF_TIMEOUT_SECONDS:-3600}"
EXIT_BAD_CALL=2
EXIT_CLI_MISSING=3
EXIT_MODEL_FAILED=4

if [ "$#" -lt 3 ]; then
    echo "Usage: handoff.sh <repo> <name> <brief-file> [image ...]" >&2
    exit "$EXIT_BAD_CALL"
fi

repo_argument="$1"; name="$2"; brief_file="$3"; shift 3

if ! command -v codex >/dev/null 2>&1; then
    echo "handoff: codex is not installed" >&2
    exit "$EXIT_CLI_MISSING"
fi
if ! bash "$(dirname "${BASH_SOURCE[0]}")/codex-config.sh" --check; then
    echo "handoff: codex is not set up for unattended runs; run setup gpt" >&2
    exit "$EXIT_CLI_MISSING"
fi
if [[ ! "$name" =~ ^[A-Za-z0-9._-]+$ ]] || [[ "$name" == *..* ]]; then
    echo "handoff: the name may hold only letters, digits, '.', '_' and '-': $name" >&2
    exit "$EXIT_BAD_CALL"
fi
if [ ! -f "$brief_file" ]; then
    echo "handoff: brief not found: $brief_file" >&2
    exit "$EXIT_BAD_CALL"
fi
if ! repo="$(git -C "$repo_argument" rev-parse --show-toplevel 2>/dev/null)"; then
    echo "handoff: not a git repo: $repo_argument" >&2
    exit "$EXIT_BAD_CALL"
fi
if command -v cygpath >/dev/null 2>&1; then
    repo="$(cygpath -m "$repo")"
fi

branch="handoff/$name"
worktree="$(dirname "$repo")/$(basename "$repo")-handoff-$name"
if ! git -C "$repo" worktree add -b "$branch" "$worktree" >&2; then
    echo "handoff: could not create worktree $worktree; is the name already used?" >&2
    exit "$EXIT_BAD_CALL"
fi
start_commit="$(git -C "$worktree" rev-parse HEAD)"

image_args=()
for image in "$@"; do
    image_args+=(-i "$image")
done
worktree_git_dir="$(git -C "$worktree" rev-parse --absolute-git-dir)"
result_file="$worktree_git_dir/handoff-result.md"
progress_file="$worktree_git_dir/handoff-progress.log"
progress_done_marker="$worktree_git_dir/handoff-progress.done"
rm -f "$progress_done_marker"

watchdog_fired_marker="$worktree_git_dir/handoff-watchdog.fired"
run_with_timeout=()
for timeout_command in ${HANDOFF_TIMEOUT_COMMANDS:-timeout gtimeout}; do
    if command -v "$timeout_command" >/dev/null 2>&1; then
        run_with_timeout=("$timeout_command" "$HANDOFF_TIMEOUT_SECONDS")
        break
    fi
done

describe_codex_events() {
    if ! command -v jq >/dev/null 2>&1; then
        sed -un 's/^{"type":"\([a-z._]*\)".*/\1/p'
        return
    fi
    jq -rR --unbuffered '
        def short: tostring | gsub("\\s+"; " ") | .[0:120];
        fromjson? |
        if .type == "turn.started" then "turn started"
        elif .type == "item.started" and .item.type == "command_execution" then "run: \(.item.command | short)"
        elif .type == "item.completed" and .item.type == "file_change" then "edit: \([.item.changes[].path] | join(", ") | short)"
        elif .type == "item.completed" and .item.type == "agent_message" then "says: \(.item.text | short)"
        elif .type == "turn.completed" then "turn done"
        elif .type == "turn.failed" then "turn failed: \(.error.message | short)"
        elif .type == "error" then "error: \(.message | short)"
        else empty end' 2>/dev/null
}

stamp_progress_lines() {
    local line
    while IFS= read -r line; do
        printf 'handoff %s %s\n' "$(date +%H:%M:%S)" "$line"
    done | tee -a "$progress_file" >&2
}

echo "handoff: progress in $progress_file" >&2
# Fd 3 carries Codex's events. A fixed fd and a done marker, not {var}> or a wait on the writer: macOS ships bash 3.2.
exec 3> >(describe_codex_events | stamp_progress_lines; touch "$progress_done_marker")

codex_pid=""
watchdog_pid=""
# timeout passes TERM to its whole process group, and Git Bash ends a native child's Windows tree with it.
trap '[ -n "$watchdog_pid" ] && kill "$watchdog_pid" 2>/dev/null; [ -n "$codex_pid" ] && kill -TERM "$codex_pid" 2>/dev/null; echo "handoff: interrupted; worktree kept at $worktree" >&2; exit "$EXIT_MODEL_FAILED"' INT TERM
${run_with_timeout[@]+"${run_with_timeout[@]}"} codex exec --json -m "$HANDOFF_MODEL" -C "$worktree" -c model_reasoning_effort="$HANDOFF_EFFORT" \
    ${image_args[@]+"${image_args[@]}"} -o "$result_file" - < "$brief_file" >&3 &
codex_pid=$!
if [ "${#run_with_timeout[@]}" -eq 0 ]; then
    echo "handoff: no timeout command; a watchdog stops codex after $HANDOFF_TIMEOUT_SECONDS s but may miss its children. Install coreutils for gtimeout." >&2
    # The watchdog drops stdio and fd 3 and kills its own sleep, so nothing outlives the script holding a pipe.
    (
        exec 3>&- </dev/null >/dev/null 2>&1
        sleep_pid=""
        trap '[ -n "$sleep_pid" ] && kill "$sleep_pid" 2>/dev/null; exit 0' TERM
        sleep "$HANDOFF_TIMEOUT_SECONDS" &
        sleep_pid=$!
        wait "$sleep_pid"
        touch "$watchdog_fired_marker"
        kill -TERM "$codex_pid" 2>/dev/null
    ) &
    watchdog_pid=$!
fi
wait "$codex_pid"
codex_exit_code=$?
trap - INT TERM
[ -n "$watchdog_pid" ] && kill "$watchdog_pid" 2>/dev/null
exec 3>&-
for _ in $(seq 50); do
    [ -f "$progress_done_marker" ] && break
    sleep 0.1
done
if [ "$codex_exit_code" -ne 0 ] || [ -f "$watchdog_fired_marker" ]; then
    echo "handoff: $HANDOFF_MODEL failed or timed out; worktree kept at $worktree" >&2
    exit "$EXIT_MODEL_FAILED"
fi
has_uncommitted_changes="$(git -C "$worktree" status --porcelain)"
if [ -z "$has_uncommitted_changes" ] && [ "$(git -C "$worktree" rev-parse HEAD)" = "$start_commit" ]; then
    echo "handoff: $HANDOFF_MODEL changed nothing; see $result_file" >&2
    exit "$EXIT_MODEL_FAILED"
fi

echo "worktree: $worktree"
echo "branch: $branch"
echo "result: $result_file"
