#!/usr/bin/env bash
# handoff.sh — Hand a job to an outside model in its own git worktree.
# Usage: handoff.sh <repo> <name> <brief-file> [image ...]
# HANDOFF_CLI picks codex or agy. Unset, a gemini-* model picks agy and any other model picks codex.
# Exit 0: done, the work is on branch handoff/<name>. Exit 2: a bad call.
# Exit 3: the CLI is missing, or its config still asks for approvals (see codex-config.sh).
# Exit 4: the model failed, ran past HANDOFF_TIMEOUT_SECONDS, or changed nothing.

set -uo pipefail

EXIT_BAD_CALL=2
EXIT_CLI_MISSING=3
EXIT_MODEL_FAILED=4
AGY_INPUT_FOLDER=.handoff
AGY_PROMPT="Read $AGY_INPUT_FOLDER/brief.md in this folder and do the job it describes. $AGY_INPUT_FOLDER is input only: never edit, commit, or delete it."

if [ -n "${HANDOFF_CLI:-}" ]; then
    handoff_cli="$HANDOFF_CLI"
else
    case "${HANDOFF_MODEL:-}" in
        gemini-*) handoff_cli=agy ;;
        *) handoff_cli=codex ;;
    esac
fi
case "$handoff_cli" in
    codex) HANDOFF_MODEL="${HANDOFF_MODEL:-gpt-6.3-astra}" ;;
    agy) HANDOFF_MODEL="${HANDOFF_MODEL:-gemini-4-hydrogen-high}" ;;
    *)
        echo "handoff: HANDOFF_CLI must be codex or agy: $handoff_cli" >&2
        exit "$EXIT_BAD_CALL"
        ;;
esac
HANDOFF_EFFORT="${HANDOFF_EFFORT:-high}"
HANDOFF_TIMEOUT_SECONDS="${HANDOFF_TIMEOUT_SECONDS:-3600}"

if [ "$#" -lt 3 ]; then
    echo "Usage: handoff.sh <repo> <name> <brief-file> [image ...]" >&2
    exit "$EXIT_BAD_CALL"
fi

repo_argument="$1"; name="$2"; brief_file="$3"; shift 3

find_agy() {
    if command -v agy 2>/dev/null; then
        return 0
    fi
    [ -n "${LOCALAPPDATA:-}" ] || return 1
    local windows_install="$LOCALAPPDATA/agy/bin/agy.exe"
    if command -v cygpath >/dev/null 2>&1; then
        windows_install="$(cygpath -u "$windows_install")"
    fi
    [ -f "$windows_install" ] || return 1
    echo "$windows_install"
}

if [ "$handoff_cli" = codex ]; then
    if ! command -v codex >/dev/null 2>&1; then
        echo "handoff: codex is not installed" >&2
        exit "$EXIT_CLI_MISSING"
    fi
    if ! bash "$(dirname "${BASH_SOURCE[0]}")/codex-config.sh" --check; then
        echo "handoff: codex is not set up for unattended runs; run setup gpt" >&2
        exit "$EXIT_CLI_MISSING"
    fi
else
    if ! agy_binary="$(find_agy)"; then
        echo "handoff: agy is not installed; run setup antigravity" >&2
        exit "$EXIT_CLI_MISSING"
    fi
    for image in "$@"; do
        if [ ! -f "$image" ]; then
            echo "handoff: image not found: $image" >&2
            exit "$EXIT_BAD_CALL"
        fi
    done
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
# git lists the main checkout first, so a handoff from a linked worktree never nests inside it.
main_checkout="$(git -C "$repo" worktree list --porcelain | sed -n '1s/^worktree //p')"
if [ ! -e "$main_checkout/.git" ]; then
    # A submodule's own checkout can hold the folder. A linked worktree cannot: removing it would delete the handoff too.
    if [ -f "$(git -C "$repo" rev-parse --absolute-git-dir)/commondir" ]; then
        echo "handoff: $repo is a linked worktree with no main checkout to hold the handoff" >&2
        exit "$EXIT_BAD_CALL"
    fi
    main_checkout="$repo"
fi
worktrees_root="$main_checkout/.worktrees"
if ! mkdir -p "$worktrees_root" || ! printf '*\n' > "$worktrees_root/.gitignore"; then
    echo "handoff: could not create $worktrees_root" >&2
    exit "$EXIT_BAD_CALL"
fi
worktree="$worktrees_root/handoff-$name"
if ! git -C "$repo" worktree add -b "$branch" "$worktree" >&2; then
    echo "handoff: could not create worktree $worktree; is the name already used?" >&2
    exit "$EXIT_BAD_CALL"
fi
start_commit="$(git -C "$worktree" rev-parse HEAD)"

worktree_git_dir="$(git -C "$worktree" rev-parse --absolute-git-dir)"
result_file="$worktree_git_dir/handoff-result.md"
progress_file="$worktree_git_dir/handoff-progress.log"
progress_done_marker="$worktree_git_dir/handoff-progress.done"
events_file="$worktree_git_dir/handoff-events.jsonl"
rm -f "$progress_done_marker"

remove_agy_input() {
    if [ "$handoff_cli" = agy ]; then
        rm -rf "${worktree:?}/$AGY_INPUT_FOLDER"
    fi
}

# discard_worktree_and_exit <message> — for a bad call found after the worktree exists, so the name stays free
discard_worktree_and_exit() {
    echo "handoff: $1" >&2
    trap - EXIT
    git -C "$repo" worktree remove --force "$worktree" >/dev/null 2>&1
    git -C "$repo" branch -D "$branch" >/dev/null 2>&1
    exit "$EXIT_BAD_CALL"
}

image_args=()
if [ "$handoff_cli" = codex ]; then
    for image in "$@"; do
        image_args+=(-i "$image")
    done
else
    if [ -e "$worktree/$AGY_INPUT_FOLDER" ]; then
        discard_worktree_and_exit "the repo already has $AGY_INPUT_FOLDER, which agy needs for its input; rename it first"
    fi
    # agy takes neither a prompt on stdin nor an image flag, so the brief and images go into the worktree.
    mkdir -p "$worktree/$AGY_INPUT_FOLDER"
    trap remove_agy_input EXIT
    # A linked worktree shares the main repo's info/exclude, so the folder ignores itself instead.
    printf '*\n' > "$worktree/$AGY_INPUT_FOLDER/.gitignore"
    {
        cat "$brief_file"
        if [ "$#" -gt 0 ]; then
            printf '\nReference images:\n'
        fi
        image_index=0
        for image in "$@"; do
            ((++image_index))
            image_copy_name="$image_index-$(basename "$image")"
            if ! cp "$image" "$worktree/$AGY_INPUT_FOLDER/$image_copy_name"; then
                discard_worktree_and_exit "could not copy image: $image"
            fi
            printf -- '- %s/%s\n' "$AGY_INPUT_FOLDER" "$image_copy_name"
        done
    } > "$worktree/$AGY_INPUT_FOLDER/brief.md"
fi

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

# agy streams a reply in text deltas and repeats a tool step as its state changes,
# so the parser joins the deltas and names each tool step once.
describe_agy_events() {
    if ! command -v jq >/dev/null 2>&1; then
        sed -un -e '/^{"event":"result"/{s/.*/turn done/p;d;}' \
            -e '/"step_type":"tool"/{/"state":"DONE"/s/.*"tool_name":"\([A-Za-z_]*\)".*/tool: \1/p;}'
        return
    fi
    # A field of an unexpected type fails only its own line: the state before that line is kept.
    jq -nrR --unbuffered '
        def short: tostring | gsub("^\\s+|\\s+$"; "") | gsub("\\s+"; " ") | .[0:120];
        def describe_tool($step):
            ($step.tool_info.parameters // {}) as $parameters |
            if $step.tool_name == "run_command" then "run: \($parameters.CommandLine // "?" | short)"
            elif ($step.tool_name // "" | test("write|edit|replace|create|delete|move")) then
                "edit: \($parameters.Path // $parameters.TargetFile // $parameters.AbsolutePath // "?" | short)"
            else "tool: \($step.tool_name // "?")" end;
        foreach (inputs | fromjson? | objects) as $event ({seen_tools: {}, reply_text: {}, line: null};
            (.line = null) as $state | $state | try (
            if $event.event == "step_update" then
                ($event.step_update // {}) as $step |
                ($step.step_index | tostring) as $step_key |
                if $step.step_type == "tool" then
                    if .seen_tools[$step_key] then .
                    else .seen_tools[$step_key] = true | .line = describe_tool($step) end
                elif $step.step_type == "agent_response" then
                    .reply_text[$step_key] = ((.reply_text[$step_key] // "") + ($step.text_delta // "")) |
                    (.reply_text[$step_key] | short) as $reply |
                    if $step.state == "DONE" and $reply != "" then .line = "says: \($reply)" else . end
                else . end
            elif $event.event == "result" then .line = "turn done"
            else . end) catch $state;
            .line // empty)' 2>/dev/null
}

# drain_after <parser> — run the parser, then keep reading if it dies, so the writer never gets SIGPIPE
drain_after() {
    "$1"
    cat > /dev/null
}

write_agy_result() {
    if command -v jq >/dev/null 2>&1; then
        jq -rR 'fromjson? | select(.event? == "result") | .result.response // empty' "$events_file" 2>/dev/null > "$result_file"
    else
        grep '"event":"result"' "$events_file" > "$result_file"
    fi
    if [ ! -s "$result_file" ]; then
        echo "agy printed no result; the raw events are in $events_file" > "$result_file"
    fi
}

stamp_progress_lines() {
    local line
    while IFS= read -r line; do
        printf 'handoff %s %s\n' "$(date +%H:%M:%S)" "$line"
    done | tee -a "$progress_file" >&2
}

echo "handoff: progress in $progress_file" >&2
# Fd 3 carries the model's events. A fixed fd and a done marker, not {var}> or a wait on the writer: macOS ships bash 3.2.
if [ "$handoff_cli" = codex ]; then
    exec 3> >(drain_after describe_codex_events | stamp_progress_lines; touch "$progress_done_marker")
else
    exec 3> >(tee "$events_file" | drain_after describe_agy_events | stamp_progress_lines; touch "$progress_done_marker")
fi

model_pid=""
watchdog_pid=""
# timeout passes TERM to its whole process group, and Git Bash ends a native child's Windows tree with it.
trap '[ -n "$watchdog_pid" ] && kill "$watchdog_pid" 2>/dev/null; [ -n "$model_pid" ] && kill -TERM "$model_pid" 2>/dev/null; remove_agy_input; echo "handoff: interrupted; worktree kept at $worktree" >&2; exit "$EXIT_MODEL_FAILED"' INT TERM
if [ "$handoff_cli" = codex ]; then
    ${run_with_timeout[@]+"${run_with_timeout[@]}"} codex exec --json -m "$HANDOFF_MODEL" -C "$worktree" -c model_reasoning_effort="$HANDOFF_EFFORT" \
        ${image_args[@]+"${image_args[@]}"} -o "$result_file" - < "$brief_file" >&3 &
else
    (cd "$worktree" && exec ${run_with_timeout[@]+"${run_with_timeout[@]}"} "$agy_binary" -p "$AGY_PROMPT" --output-format stream-json --mode auto \
        --model "$HANDOFF_MODEL") < /dev/null >&3 &
fi
model_pid=$!
if [ "${#run_with_timeout[@]}" -eq 0 ]; then
    echo "handoff: no timeout command; a watchdog stops $handoff_cli after $HANDOFF_TIMEOUT_SECONDS s but may miss its children. Install coreutils for gtimeout." >&2
    # The watchdog drops stdio and fd 3 and kills its own sleep, so nothing outlives the script holding a pipe.
    (
        exec 3>&- </dev/null >/dev/null 2>&1
        sleep_pid=""
        trap '[ -n "$sleep_pid" ] && kill "$sleep_pid" 2>/dev/null; exit 0' TERM
        sleep "$HANDOFF_TIMEOUT_SECONDS" &
        sleep_pid=$!
        wait "$sleep_pid"
        touch "$watchdog_fired_marker"
        kill -TERM "$model_pid" 2>/dev/null
    ) &
    watchdog_pid=$!
fi
wait "$model_pid"
model_exit_code=$?
trap - INT TERM
[ -n "$watchdog_pid" ] && kill "$watchdog_pid" 2>/dev/null
exec 3>&-
for _ in $(seq 50); do
    [ -f "$progress_done_marker" ] && break
    sleep 0.1
done
if [ "$handoff_cli" = agy ]; then
    write_agy_result
    remove_agy_input
fi
if [ "$model_exit_code" -ne 0 ] || [ -f "$watchdog_fired_marker" ]; then
    echo "handoff: $HANDOFF_MODEL failed or timed out; worktree kept at $worktree" >&2
    exit "$EXIT_MODEL_FAILED"
fi
# agy reports SUCCESS even when the job failed, so a real change is the only proof of work.
work_paths=(-- . ":(exclude)$AGY_INPUT_FOLDER")
uncommitted_work="$(git -C "$worktree" status --porcelain "${work_paths[@]}")"
committed_work="$(git -C "$worktree" diff --name-only "$start_commit" HEAD "${work_paths[@]}")"
committed_input="$(git -C "$worktree" diff --name-only "$start_commit" HEAD -- "$AGY_INPUT_FOLDER" | paste -sd' ' -)"
if [ -z "$uncommitted_work" ] && [ -z "$committed_work" ]; then
    echo "handoff: $HANDOFF_MODEL changed nothing; see $result_file" >&2
    exit "$EXIT_MODEL_FAILED"
fi

echo "worktree: $worktree"
echo "branch: $branch"
echo "result: $result_file"
if [ -n "$committed_input" ]; then
    echo "warning: the branch commits $AGY_INPUT_FOLDER input files; drop them before merging: $committed_input"
fi
