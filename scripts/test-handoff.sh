#!/usr/bin/env bash
# test-handoff.sh — Run src/skills/djt-handoff/handoff.sh against a fake codex and a temp repo.
# Usage: bash scripts/test-handoff.sh
# Exit 1 if any assertion fails.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HANDOFF_SCRIPT="$REPO_ROOT/src/skills/djt-handoff/handoff.sh"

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

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

TARGET_REPO="$WORK_DIR/target"
git init -q "$TARGET_REPO"
git -C "$TARGET_REPO" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m "Start"
BRIEF="$WORK_DIR/brief.md"
echo "Make page.html" > "$BRIEF"

FAKE_BIN="$WORK_DIR/fake-bin"
mkdir -p "$FAKE_BIN"
cat > "$FAKE_BIN/codex" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_ARGS_FILE"
if [ "${FAKE_CODEX_FAILS:-}" = 1 ]; then exit 1; fi
if [ "${FAKE_CODEX_IDLE:-}" = 1 ]; then exit 0; fi
worktree=""; result=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -C) worktree="$2"; shift ;;
        -o) result="$2"; shift ;;
    esac
    shift
done
cat > /dev/null
echo "<html></html>" > "$worktree/page.html"
echo "Built page.html" > "$result"
FAKE
chmod +x "$FAKE_BIN/codex"
export FAKE_ARGS_FILE="$WORK_DIR/codex-args"

EMPTY_BIN="$WORK_DIR/empty-bin"
mkdir -p "$EMPTY_BIN"

PATH="$EMPTY_BIN" "$BASH" "$HANDOFF_SCRIPT" "$TARGET_REPO" missing "$BRIEF" >/dev/null 2>&1
expect "codex missing exits 3" 3 "$?"

PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" page "$BRIEF" ref.png > "$WORK_DIR/out" 2>/dev/null
expect "success exits 0" 0 "$?"
expect "the model wrote into the worktree" yes "$([ -f "$TARGET_REPO-handoff-page/page.html" ] && echo yes || echo no)"
expect "the work is on its own branch" handoff/page "$(git -C "$TARGET_REPO-handoff-page" branch --show-current)"
expect "the target checkout is untouched" no "$([ -f "$TARGET_REPO/page.html" ] && echo yes || echo no)"
expect "the summary path is printed" "result: $TARGET_REPO-handoff-page.result.md" "$(grep '^result:' "$WORK_DIR/out")"
expect "the model works in the worktree" "$TARGET_REPO-handoff-page" "$(grep -A1 -x -- -C "$FAKE_ARGS_FILE" | tail -n 1)"
expect "the image is passed" ref.png "$(grep -A1 -x -- -i "$FAKE_ARGS_FILE" | tail -n 1)"

FAKE_CODEX_FAILS=1 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" broken "$BRIEF" >/dev/null 2>&1
expect "model failure exits 4" 4 "$?"

FAKE_CODEX_IDLE=1 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" idle "$BRIEF" >/dev/null 2>&1
expect "a model that changes nothing exits 4" 4 "$?"
expect "approvals never block the run" yes "$(grep -qx -- --dangerously-bypass-approvals-and-sandbox "$FAKE_ARGS_FILE" && echo yes || echo no)"

bash "$HANDOFF_SCRIPT" "$TARGET_REPO" >/dev/null 2>&1
expect "a bad call exits 2" 2 "$?"

if [ "$FAILURE_COUNT" -gt 0 ]; then
    printf "${RED}%d failed${NC}\n" "$FAILURE_COUNT"
    exit 1
fi
printf "${GREEN}All passed${NC}\n"
