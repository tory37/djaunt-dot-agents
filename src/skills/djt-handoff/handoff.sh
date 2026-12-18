#!/usr/bin/env bash
# handoff.sh — Hand a job to an outside model in its own git worktree.
# Usage: handoff.sh <repo> <name> <brief-file> [image ...]
# Exit 0: done, the work is on branch handoff/<name>. Exit 2: a bad call. Exit 3: the CLI is missing.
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
result_file="$(git -C "$worktree" rev-parse --absolute-git-dir)/handoff-result.md"

run_with_timeout=()
if command -v timeout >/dev/null 2>&1; then
    run_with_timeout=(timeout "$HANDOFF_TIMEOUT_SECONDS")
fi

${run_with_timeout[@]+"${run_with_timeout[@]}"} codex exec -m "$HANDOFF_MODEL" -C "$worktree" \
    --dangerously-bypass-approvals-and-sandbox -c model_reasoning_effort="$HANDOFF_EFFORT" \
    ${image_args[@]+"${image_args[@]}"} -o "$result_file" - < "$brief_file" >&2 &
codex_pid=$!
# timeout passes TERM to its whole process group, and Git Bash ends a native child's Windows tree with it.
trap 'kill -TERM "$codex_pid" 2>/dev/null; echo "handoff: interrupted; worktree kept at $worktree" >&2; exit "$EXIT_MODEL_FAILED"' INT TERM
if ! wait "$codex_pid"; then
    echo "handoff: $HANDOFF_MODEL failed or timed out; worktree kept at $worktree" >&2
    exit "$EXIT_MODEL_FAILED"
fi
trap - INT TERM
has_uncommitted_changes="$(git -C "$worktree" status --porcelain)"
if [ -z "$has_uncommitted_changes" ] && [ "$(git -C "$worktree" rev-parse HEAD)" = "$start_commit" ]; then
    echo "handoff: $HANDOFF_MODEL changed nothing; see $result_file" >&2
    exit "$EXIT_MODEL_FAILED"
fi

echo "worktree: $worktree"
echo "branch: $branch"
echo "result: $result_file"
