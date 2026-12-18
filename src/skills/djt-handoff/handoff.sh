#!/usr/bin/env bash
# handoff.sh — Hand a job to an outside model in its own git worktree.
# Usage: handoff.sh <repo> <name> <brief-file> [image ...]
# Exit 0: done, the work is on branch handoff/<name>. Exit 3: the CLI is missing. Exit 4: the model failed.

set -uo pipefail

HANDOFF_MODEL="${HANDOFF_MODEL:-gpt-6.3-astra}"
HANDOFF_EFFORT="${HANDOFF_EFFORT:-high}"
EXIT_CLI_MISSING=3
EXIT_MODEL_FAILED=4

if [ "$#" -lt 3 ]; then
    echo "Usage: handoff.sh <repo> <name> <brief-file> [image ...]" >&2
    exit 2
fi

repo="$1"; name="$2"; brief_file="$3"; shift 3

if ! command -v codex >/dev/null 2>&1; then
    echo "handoff: codex is not installed" >&2
    exit "$EXIT_CLI_MISSING"
fi
if [ ! -f "$brief_file" ]; then
    echo "handoff: brief not found: $brief_file" >&2
    exit 2
fi

branch="handoff/$name"
worktree="$(dirname "$repo")/$(basename "$repo")-handoff-$name"
if ! git -C "$repo" worktree add -b "$branch" "$worktree" >&2; then
    echo "handoff: could not create worktree $worktree" >&2
    exit 2
fi

image_args=()
for image in "$@"; do
    image_args+=(-i "$image")
done
result_file="$worktree.result.md"

if ! codex exec -m "$HANDOFF_MODEL" -C "$worktree" --dangerously-bypass-approvals-and-sandbox \
        -c model_reasoning_effort="$HANDOFF_EFFORT" "${image_args[@]}" \
        -o "$result_file" - < "$brief_file" >&2; then
    echo "handoff: $HANDOFF_MODEL failed; worktree kept at $worktree" >&2
    exit "$EXIT_MODEL_FAILED"
fi
if [ -z "$(git -C "$worktree" status --porcelain)" ]; then
    echo "handoff: $HANDOFF_MODEL changed nothing; see $result_file" >&2
    exit "$EXIT_MODEL_FAILED"
fi

echo "worktree: $worktree"
echo "branch: $branch"
echo "result: $result_file"
