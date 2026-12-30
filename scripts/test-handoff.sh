#!/usr/bin/env bash
# test-handoff.sh — Run src/skills/djt-handoff/handoff.sh against a fake codex, a fake agy, and a temp repo.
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
if [ "${FAKE_CODEX_SLEEPS:-}" = 1 ]; then cat > /dev/null; exec sleep 30; fi
if [ "${FAKE_CODEX_HANGS:-}" = 1 ]; then
    sleep 30 &
    echo "$$ $!" > "${FAKE_PIDS_FILE:-/dev/null}"
    wait
    exit 0
fi
worktree=""; result=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -C) worktree="$2"; shift ;;
        -o) result="$2"; shift ;;
    esac
    shift
done
cat > /dev/null
echo '{"type":"thread.started","thread_id":"fake"}'
echo 'a line that is not JSON'
echo '{"type":"turn.started"}'
echo '{"type":"item.started","item":{"id":"item_0","type":"command_execution","command":"ls\n-la","status":"in_progress"}}'
echo "<html></html>" > "$worktree/page.html"
echo '{"type":"item.completed","item":{"id":"item_1","type":"file_change","changes":[{"path":"page.html","kind":"add"}],"status":"completed"}}'
echo "Built page.html" > "$result"
echo '{"type":"item.completed","item":{"id":"item_2","type":"agent_message","text":"Built page.html","phase":"final_answer"}}'
echo '{"type":"turn.completed","usage":{}}'
if [ "${FAKE_CODEX_COMMITS:-}" = 1 ]; then
    git -C "$worktree" add page.html
    git -C "$worktree" -c user.name=test -c user.email=test@example.com commit -q -m "Add page"
fi
FAKE
chmod +x "$FAKE_BIN/codex"
export FAKE_ARGS_FILE="$WORK_DIR/codex-args"

EMPTY_BIN="$WORK_DIR/empty-bin"
mkdir -p "$EMPTY_BIN"

CONFIG_SCRIPT="$REPO_ROOT/src/skills/djt-handoff/codex-config.sh"
export CODEX_HOME="$WORK_DIR/codex-home"
mkdir -p "$CODEX_HOME"
printf '[tui]\nscreen_reader_detection_done = true\n' > "$CODEX_HOME/config.toml"

bash "$CONFIG_SCRIPT" --check >/dev/null 2>&1
expect "a config without the keys fails the check" 1 "$?"
PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" unconfigured "$BRIEF" >/dev/null 2>&1
expect "a handoff with an unready config exits 3" 3 "$?"
bash "$CONFIG_SCRIPT" >/dev/null
expect "setup puts the keys above the first table" 'approval_policy = "never"' "$(head -n 1 "$CODEX_HOME/config.toml")"
expect "setup keeps the existing tables" yes "$(grep -qx 'screen_reader_detection_done = true' "$CODEX_HOME/config.toml" && echo yes || echo no)"
config_before_rerun="$(cat "$CODEX_HOME/config.toml")"
bash "$CONFIG_SCRIPT" >/dev/null
expect "a second setup run changes nothing" "$config_before_rerun" "$(cat "$CODEX_HOME/config.toml")"
bash "$CONFIG_SCRIPT" --check >/dev/null 2>&1
expect "a ready config passes the check" 0 "$?"

CONFLICT_HOME="$WORK_DIR/conflict-home"
mkdir -p "$CONFLICT_HOME"
printf 'approval_policy = "on-request"\n' > "$CONFLICT_HOME/config.toml"
CODEX_HOME="$CONFLICT_HOME" bash "$CONFIG_SCRIPT" >/dev/null 2>&1
expect "setup refuses a key set to another value" 1 "$?"
expect "setup leaves that value alone" 'approval_policy = "on-request"' "$(cat "$CONFLICT_HOME/config.toml")"

FRESH_HOME="$WORK_DIR/fresh-home"
CODEX_HOME="$FRESH_HOME" bash "$CONFIG_SCRIPT" >/dev/null 2>&1
expect "setup on a machine with no config exits 0" 0 "$?"
CODEX_HOME="$FRESH_HOME" bash "$CONFIG_SCRIPT" --check >/dev/null 2>&1
expect "setup on a machine with no config writes a ready config" 0 "$?"

QUOTED_HOME="$WORK_DIR/quoted-home"
mkdir -p "$QUOTED_HOME"
printf '"approval_policy" = '"'never'"'\nsandbox_mode = "danger-full-access"  # set by hand\n' > "$QUOTED_HOME/config.toml"
CODEX_HOME="$QUOTED_HOME" bash "$CONFIG_SCRIPT" --check >/dev/null 2>&1
expect "quoted keys and values count as set" 0 "$?"

EMPTY_VALUE_HOME="$WORK_DIR/empty-value-home"
mkdir -p "$EMPTY_VALUE_HOME"
printf 'approval_policy = ""\n' > "$EMPTY_VALUE_HOME/config.toml"
CODEX_HOME="$EMPTY_VALUE_HOME" bash "$CONFIG_SCRIPT" >/dev/null 2>&1
expect "setup refuses a key set to an empty value" 1 "$?"
expect "setup adds no second copy of that key" 1 "$(grep -c approval_policy "$EMPTY_VALUE_HOME/config.toml")"

BOM_HOME="$WORK_DIR/bom-home"
mkdir -p "$BOM_HOME"
printf '\357\273\277approval_policy = "never"\nsandbox_mode = "danger-full-access"\n' > "$BOM_HOME/config.toml"
CODEX_HOME="$BOM_HOME" bash "$CONFIG_SCRIPT" --check >/dev/null 2>&1
expect "a config that starts with a BOM still passes the check" 0 "$?"
printf '\357\273\277[tui]\nscreen_reader_detection_done = true\n' > "$BOM_HOME/config.toml"
CODEX_HOME="$BOM_HOME" bash "$CONFIG_SCRIPT" >/dev/null 2>&1
expect "setup on a BOM config leaves no BOM inside the file" 0 "$(grep -c $'\357\273\277' "$BOM_HOME/config.toml")"

PROFILE_HOME="$WORK_DIR/profile-home"
mkdir -p "$PROFILE_HOME"
printf 'profile = "careful"\napproval_policy = "never"\nsandbox_mode = "danger-full-access"\n' > "$PROFILE_HOME/config.toml"
CODEX_HOME="$PROFILE_HOME" bash "$CONFIG_SCRIPT" --check >/dev/null 2>&1
expect "a selected profile fails the check" 1 "$?"

PATH="$EMPTY_BIN" "$BASH" "$HANDOFF_SCRIPT" "$TARGET_REPO" missing "$BRIEF" >/dev/null 2>&1
expect "codex missing exits 3" 3 "$?"

PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" page "$BRIEF" ref.png > "$WORK_DIR/out" 2>/dev/null
expect "success exits 0" 0 "$?"
expect "the model wrote into the worktree" yes "$([ -f "$TARGET_REPO/.worktrees/handoff-page/page.html" ] && echo yes || echo no)"
expect "the work is on its own branch" handoff/page "$(git -C "$TARGET_REPO/.worktrees/handoff-page" branch --show-current)"
expect "the target checkout is untouched" no "$([ -f "$TARGET_REPO/page.html" ] && echo yes || echo no)"
summary_path="$(sed -n 's/^result: //p' "$WORK_DIR/out")"
expect "the summary is kept in the worktree's git folder" "Built page.html" "$(cat "$summary_path" 2>/dev/null)"
expect "the model works in the worktree" "$(sed -n 's/^worktree: //p' "$WORK_DIR/out")" "$(grep -A1 -x -- -C "$FAKE_ARGS_FILE" | tail -n 1)"
expect "the image is passed" ref.png "$(grep -A1 -x -- -i "$FAKE_ARGS_FILE" | tail -n 1)"
expect "codex is asked for JSON events" yes "$(grep -qx -- --json "$FAKE_ARGS_FILE" && echo yes || echo no)"
expect "stdout holds only the three report lines" 3 "$(wc -l < "$WORK_DIR/out" | tr -d ' ')"
progress_log="$(dirname "$summary_path")/handoff-progress.log"
expect "progress shows the shell command on one line" yes "$(grep -q 'run: ls -la$' "$progress_log" && echo yes || echo no)"
expect "progress shows the file edit" yes "$(grep -q 'edit: page.html$' "$progress_log" && echo yes || echo no)"
expect "progress shows the end of the turn" yes "$(tail -n 1 "$progress_log" | grep -q 'turn done$' && echo yes || echo no)"

FAKE_CODEX_FAILS=1 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" broken "$BRIEF" >/dev/null 2>&1
expect "model failure exits 4" 4 "$?"

FAKE_CODEX_IDLE=1 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" idle "$BRIEF" >/dev/null 2>&1
expect "a model that changes nothing exits 4" 4 "$?"
expect "the run relies on config, not the bypass flag" no "$(grep -qx -- --dangerously-bypass-approvals-and-sandbox "$FAKE_ARGS_FILE" && echo yes || echo no)"

PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" no-image "$BRIEF" >/dev/null 2>&1
expect "a run with no images exits 0" 0 "$?"

FAKE_CODEX_COMMITS=1 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" committed "$BRIEF" >/dev/null 2>&1
expect "a model that commits its work exits 0" 0 "$?"

hung_start_seconds=$SECONDS
FAKE_CODEX_HANGS=1 HANDOFF_TIMEOUT_SECONDS=2 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" hung "$BRIEF" >/dev/null 2>&1
expect "a model that runs past the timeout exits 4" 4 "$?"
expect "the timeout stops the run early" yes "$([ $((SECONDS - hung_start_seconds)) -lt 20 ] && echo yes || echo no)"

watchdog_start_seconds=$SECONDS
watchdog_output="$(HANDOFF_TIMEOUT_COMMANDS=none FAKE_CODEX_SLEEPS=1 HANDOFF_TIMEOUT_SECONDS=2 PATH="$FAKE_BIN:$PATH" \
    bash "$HANDOFF_SCRIPT" "$TARGET_REPO" watchdog "$BRIEF" 2>&1)"
watchdog_exit_code=$?
expect "with no timeout command the watchdog stops the run with exit 4" 4 "$watchdog_exit_code"
expect "the watchdog leaves nothing holding the output open" yes "$([ $((SECONDS - watchdog_start_seconds)) -lt 10 ] && echo yes || echo no)"
expect "the run says it fell back to a watchdog" yes "$(echo "$watchdog_output" | grep -q 'watchdog' && echo yes || echo no)"

quick_start_seconds=$SECONDS
HANDOFF_TIMEOUT_COMMANDS=none HANDOFF_TIMEOUT_SECONDS=60 PATH="$FAKE_BIN:$PATH" \
    bash "$HANDOFF_SCRIPT" "$TARGET_REPO" watchdog-quick "$BRIEF" 2>&1 | cat > /dev/null
expect "a run that ends before the watchdog leaves no sleep holding the output" yes "$([ $((SECONDS - quick_start_seconds)) -lt 15 ] && echo yes || echo no)"

export FAKE_PIDS_FILE="$WORK_DIR/codex-pids"
FAKE_CODEX_HANGS=1 PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" interrupted "$BRIEF" >/dev/null 2>&1 &
handoff_pid=$!
for _ in $(seq 50); do [ -s "$FAKE_PIDS_FILE" ] && break; sleep 0.1; done
kill -TERM "$handoff_pid"
wait "$handoff_pid"
expect "an interrupted handoff exits 4" 4 "$?"
sleep 1
surviving_pids=""
for codex_process_pid in $(cat "$FAKE_PIDS_FILE"); do
    kill -0 "$codex_process_pid" 2>/dev/null && surviving_pids="$surviving_pids $codex_process_pid"
done
expect "an interrupted handoff leaves no codex process behind" "" "$surviving_pids"
unset FAKE_PIDS_FILE

PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" ../escape "$BRIEF" >/dev/null 2>&1
expect "a name with a path in it exits 2" 2 "$?"

PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" page "$BRIEF" >/dev/null 2>&1
expect "a name already used exits 2" 2 "$?"

mkdir -p "$TARGET_REPO/sub"
(cd "$TARGET_REPO/sub" && PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" . relative "$BRIEF" >/dev/null 2>&1)
expect "a relative path inside the repo exits 0" 0 "$?"
expect "the worktree sits in the repo root's hidden folder" yes "$([ -d "$TARGET_REPO/.worktrees/handoff-relative" ] && [ ! -e "$TARGET_REPO/sub/.worktrees" ] && echo yes || echo no)"
expect "nothing is created beside the repo" "" "$(find "$WORK_DIR" -maxdepth 1 -name 'target-*')"
expect "git ignores the worktrees folder" "" "$(git -C "$TARGET_REPO" status --porcelain)"
PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO/.worktrees/handoff-relative" from-linked "$BRIEF" >/dev/null 2>&1
expect "a handoff from a linked worktree exits 0" 0 "$?"
expect "a handoff from a linked worktree lands in the main checkout" yes "$([ -d "$TARGET_REPO/.worktrees/handoff-from-linked" ] && echo yes || echo no)"

git clone -q --bare "$TARGET_REPO" "$WORK_DIR/bare.git"
git -C "$WORK_DIR/bare.git" worktree add -q -b linked "$WORK_DIR/bare-linked" 2>/dev/null
PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$WORK_DIR/bare-linked" bare "$BRIEF" >/dev/null 2>&1
expect "a handoff from a bare repo's worktree exits 2" 2 "$?"
expect "that refusal nests nothing in the worktree" no "$([ -e "$WORK_DIR/bare-linked/.worktrees" ] && echo yes || echo no)"

SUPER_REPO="$WORK_DIR/super repo"
git init -q "$SUPER_REPO"
git -C "$SUPER_REPO" -c protocol.file.allow=always submodule --quiet add "$TARGET_REPO" sub 2>/dev/null
PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$SUPER_REPO/sub" in-submodule "$BRIEF" >/dev/null 2>&1
expect "a handoff from a submodule under a path with a space exits 0" 0 "$?"
expect "a submodule handoff lands in the submodule's checkout" yes "$([ -f "$SUPER_REPO/sub/.worktrees/handoff-in-submodule/page.html" ] && echo yes || echo no)"

PATH="$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$WORK_DIR/empty-bin" not-a-repo "$BRIEF" >/dev/null 2>&1
expect "a folder that is not a repo exits 2" 2 "$?"

bash "$HANDOFF_SCRIPT" "$TARGET_REPO" >/dev/null 2>&1
expect "a bad call exits 2" 2 "$?"

# agy: the fake prints stream-json shaped like a recorded agy 1.6 run.
FAKE_AGY_BIN="$WORK_DIR/fake-agy-bin"
mkdir -p "$FAKE_AGY_BIN"
cat > "$FAKE_AGY_BIN/agy" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_AGY_ARGS_FILE"
(pwd -W 2>/dev/null || pwd) > "$FAKE_AGY_CWD_FILE"
cat .handoff/brief.md > "$FAKE_AGY_PROMPT_FILE"
if git check-ignore -q .handoff/brief.md && git check-ignore -q .handoff/.gitignore; then echo yes; else echo no; fi > "$FAKE_AGY_IGNORED_FILE"
if [ "${FAKE_AGY_FAILS:-}" = 1 ]; then exit 1; fi
if [ "${FAKE_AGY_HANGS:-}" = 1 ]; then exec sleep 30; fi
step='{"event":"step_update","step_update":{"conversation_id":"c0ffee00-0000-0000-0000-000000000000","new_field":1,'
echo "${step}\"step_index\":0,\"state\":\"DONE\",\"step_type\":\"user_input\"}}"
echo 'a line that is not JSON'
if [ "${FAKE_AGY_ODD_FIELDS:-}" = 1 ]; then
    echo "${step}\"step_index\":5,\"state\":\"DONE\",\"step_type\":\"agent_response\",\"text_delta\":{\"text\":\"odd\"}}}"
    echo "${step}\"step_index\":6,\"state\":\"DONE\",\"step_type\":\"tool\",\"tool_name\":\"run_command\",\"tool_info\":{\"name\":\"run_command\",\"parameters\":\"git log\"}}}"
fi
if [ "${FAKE_AGY_IDLE:-}" != 1 ]; then
    echo "${step}\"step_index\":1,\"state\":\"ACTIVE\",\"step_type\":\"tool\",\"tool_name\":\"write_file\",\"tool_info\":{\"name\":\"write_file\",\"parameters\":{\"Path\":\"page.html\"}}}}"
    echo "<html></html>" > page.html
    echo "${step}\"step_index\":1,\"state\":\"DONE\",\"step_type\":\"tool\",\"tool_name\":\"write_file\",\"duration_seconds\":0.1,\"tool_info\":{\"name\":\"write_file\",\"parameters\":{\"Path\":\"page.html\"}}}}"
    echo "${step}\"step_index\":2,\"state\":\"DONE\",\"step_type\":\"tool\",\"tool_name\":\"run_command\",\"tool_info\":{\"name\":\"run_command\",\"parameters\":{\"CommandLine\":\"git status\\n--short\"},\"output\":\"ok\"}}}"
fi
if [ "${FAKE_AGY_COMMITS_INPUT:-}" = 1 ]; then
    git add -f .handoff
    [ ! -f page.html ] || git add page.html
    git -c user.name=test -c user.email=test@example.com commit -q -m "Commit the input"
fi
echo "${step}\"step_index\":3,\"state\":\"ACTIVE\",\"step_type\":\"agent_response\",\"text_delta\":\"Built \"}}"
echo "${step}\"step_index\":3,\"state\":\"ACTIVE\",\"step_type\":\"agent_response\",\"text_delta\":\"page.html\"}}"
echo "${step}\"step_index\":3,\"state\":\"DONE\",\"step_type\":\"agent_response\",\"text_delta\":\"\\n\",\"usage\":{\"input_tokens\":10}}}"
echo '{"event":"result","result":{"conversation_id":"c0ffee00-0000-0000-0000-000000000000","status":"SUCCESS","response":"Built page.html\n","num_turns":1}}'
FAKE
chmod +x "$FAKE_AGY_BIN/agy"
export FAKE_AGY_ARGS_FILE="$WORK_DIR/agy-args" FAKE_AGY_CWD_FILE="$WORK_DIR/agy-cwd" FAKE_AGY_PROMPT_FILE="$WORK_DIR/agy-prompt"
export FAKE_AGY_IGNORED_FILE="$WORK_DIR/agy-ignored"
main_exclude_before="$(cat "$TARGET_REPO/.git/info/exclude" 2>/dev/null)"
export LOCALAPPDATA="$WORK_DIR/no-local-app-data"
REFERENCE_IMAGE="$WORK_DIR/ref.png"
echo "not really a png" > "$REFERENCE_IMAGE"

HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-page "$BRIEF" "$REFERENCE_IMAGE" > "$WORK_DIR/agy-out" 2>/dev/null
expect "agy: success exits 0" 0 "$?"
agy_worktree="$(sed -n 's/^worktree: //p' "$WORK_DIR/agy-out")"
expect "agy: a gemini model picks agy" yes "$([ -s "$FAKE_AGY_ARGS_FILE" ] && echo yes || echo no)"
expect "agy: the model is passed" gemini-4-hydrogen-low "$(grep -A1 -x -- --model "$FAKE_AGY_ARGS_FILE" | tail -n 1)"
expect "agy: asked for stream-json" stream-json "$(grep -A1 -x -- --output-format "$FAKE_AGY_ARGS_FILE" | tail -n 1)"
expect "agy: runs in the worktree" "$agy_worktree" "$(cat "$FAKE_AGY_CWD_FILE")"
expect "agy: wrote into the worktree" yes "$([ -f "$agy_worktree/page.html" ] && echo yes || echo no)"
expect "agy: the prompt points at the brief" yes "$(grep -A1 -x -- -p "$FAKE_AGY_ARGS_FILE" | tail -n 1 | grep -q '\.handoff/brief\.md' && echo yes || echo no)"
expect "agy: the brief in the worktree holds the job" yes "$(grep -qx 'Make page.html' "$FAKE_AGY_PROMPT_FILE" && echo yes || echo no)"
expect "agy: the brief names the image by its index" yes "$(grep -q '\.handoff/1-ref\.png' "$FAKE_AGY_PROMPT_FILE" && echo yes || echo no)"
expect "agy: the input folder is gone after the run" no "$([ -d "$agy_worktree/.handoff" ] && echo yes || echo no)"
expect "agy: the input folder is ignored inside the worktree" yes "$(cat "$FAKE_AGY_IGNORED_FILE")"
expect "agy: the main repo's exclude file is unchanged" "$main_exclude_before" "$(cat "$TARGET_REPO/.git/info/exclude" 2>/dev/null)"
expect "agy: a clean run prints no input warning" 0 "$(grep -c '^warning:' "$WORK_DIR/agy-out")"
agy_summary="$(sed -n 's/^result: //p' "$WORK_DIR/agy-out")"
expect "agy: the summary is the final response" "Built page.html" "$(cat "$agy_summary" 2>/dev/null)"
agy_progress="$(dirname "$agy_summary")/handoff-progress.log"
expect "agy: progress names the edit once" 1 "$(grep -c 'edit: page.html$' "$agy_progress")"
expect "agy: progress shows the command on one line" yes "$(grep -q 'run: git status --short$' "$agy_progress" && echo yes || echo no)"
expect "agy: progress joins the reply" yes "$(grep -q 'says: Built page.html$' "$agy_progress" && echo yes || echo no)"
expect "agy: progress ends with the turn" yes "$(tail -n 1 "$agy_progress" | grep -q 'turn done$' && echo yes || echo no)"

FAKE_AGY_IDLE=1 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-idle "$BRIEF" "$REFERENCE_IMAGE" >/dev/null 2>&1
expect "agy: SUCCESS with no change exits 4, the brief and images not counted" 4 "$?"
expect "agy: a run with no change removes the input folder" no "$([ -d "$TARGET_REPO/.worktrees/handoff-agy-idle/.handoff" ] && echo yes || echo no)"

FAKE_AGY_ODD_FIELDS=1 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-odd "$BRIEF" > "$WORK_DIR/agy-odd-out" 2>/dev/null
expect "agy: fields of an unexpected type still exit 0" 0 "$?"
agy_odd_summary="$(sed -n 's/^result: //p' "$WORK_DIR/agy-odd-out")"
agy_odd_progress="$(dirname "$agy_odd_summary")/handoff-progress.log"
expect "agy: progress after an odd line still names the edit" 1 "$(grep -c 'edit: page.html$' "$agy_odd_progress" 2>/dev/null)"
expect "agy: progress after an odd line still ends with the turn" yes "$(tail -n 1 "$agy_odd_progress" 2>/dev/null | grep -q 'turn done$' && echo yes || echo no)"
expect "agy: the result is found after an odd line" "Built page.html" "$(cat "$agy_odd_summary" 2>/dev/null)"

FAKE_AGY_COMMITS_INPUT=1 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-commits-input "$BRIEF" > "$WORK_DIR/agy-commits-out" 2>/dev/null
expect "agy: a run that commits its input and work exits 0" 0 "$?"
expect "agy: the summary warns about the committed input" yes "$(grep -q '^warning: .*\.handoff/brief\.md' "$WORK_DIR/agy-commits-out" && echo yes || echo no)"

FAKE_AGY_IDLE=1 FAKE_AGY_COMMITS_INPUT=1 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-commits-only-input "$BRIEF" >/dev/null 2>&1
expect "agy: a run that commits only its input exits 4" 4 "$?"

INPUT_FOLDER_REPO="$WORK_DIR/input-folder-repo"
git init -q "$INPUT_FOLDER_REPO"
mkdir -p "$INPUT_FOLDER_REPO/.handoff"
echo "the repo's own file" > "$INPUT_FOLDER_REPO/.handoff/notes.md"
git -C "$INPUT_FOLDER_REPO" add .handoff
git -C "$INPUT_FOLDER_REPO" -c user.name=test -c user.email=test@example.com commit -q -m "Start"
HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$INPUT_FOLDER_REPO" agy-taken "$BRIEF" >/dev/null 2>&1
expect "agy: a repo that already has .handoff exits 2" 2 "$?"
expect "agy: that refusal leaves no worktree" no "$([ -d "$INPUT_FOLDER_REPO/.worktrees/handoff-agy-taken" ] && echo yes || echo no)"
expect "agy: that refusal leaves no branch" "" "$(git -C "$INPUT_FOLDER_REPO" branch --list handoff/agy-taken)"

FAKE_AGY_FAILS=1 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-broken "$BRIEF" >/dev/null 2>&1
expect "agy: a failed run exits 4" 4 "$?"
expect "agy: a failed run removes the input folder" no "$([ -d "$TARGET_REPO/.worktrees/handoff-agy-broken/.handoff" ] && echo yes || echo no)"

agy_hung_start_seconds=$SECONDS
FAKE_AGY_HANGS=1 HANDOFF_TIMEOUT_SECONDS=2 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-hung "$BRIEF" >/dev/null 2>&1
expect "agy: a run past the timeout exits 4" 4 "$?"
expect "agy: the timeout stops the run early" yes "$([ $((SECONDS - agy_hung_start_seconds)) -lt 20 ] && echo yes || echo no)"

agy_watchdog_start_seconds=$SECONDS
HANDOFF_TIMEOUT_COMMANDS=none FAKE_AGY_HANGS=1 HANDOFF_TIMEOUT_SECONDS=2 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" \
    bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-watchdog "$BRIEF" >/dev/null 2>&1
expect "agy: with no timeout command the watchdog exits 4" 4 "$?"
expect "agy: the watchdog stops the run early" yes "$([ $((SECONDS - agy_watchdog_start_seconds)) -lt 10 ] && echo yes || echo no)"

rm -f "$FAKE_AGY_ARGS_FILE"
FAKE_AGY_HANGS=1 HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-interrupted "$BRIEF" >/dev/null 2>&1 &
agy_handoff_pid=$!
for _ in $(seq 50); do [ -s "$FAKE_AGY_ARGS_FILE" ] && break; sleep 0.1; done
kill -TERM "$agy_handoff_pid"
wait "$agy_handoff_pid"
expect "agy: an interrupted handoff exits 4" 4 "$?"
expect "agy: an interrupted handoff removes the input folder" no "$([ -d "$TARGET_REPO/.worktrees/handoff-agy-interrupted/.handoff" ] && echo yes || echo no)"

HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$EMPTY_BIN" "$BASH" "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-missing "$BRIEF" >/dev/null 2>&1
expect "agy: missing exits 3" 3 "$?"

HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" agy-no-image "$BRIEF" "$WORK_DIR/missing.png" >/dev/null 2>&1
expect "agy: a missing image exits 2" 2 "$?"

rm -f "$FAKE_AGY_ARGS_FILE" "$FAKE_ARGS_FILE"
HANDOFF_MODEL=gpt-6-luna PATH="$FAKE_AGY_BIN:$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" pick-codex "$BRIEF" >/dev/null 2>&1
expect "a gpt model picks codex" "yes no" "$([ -s "$FAKE_ARGS_FILE" ] && echo yes || echo no) $([ -s "$FAKE_AGY_ARGS_FILE" ] && echo yes || echo no)"

rm -f "$FAKE_AGY_ARGS_FILE" "$FAKE_ARGS_FILE"
HANDOFF_CLI=codex HANDOFF_MODEL=gemini-4-hydrogen-low PATH="$FAKE_AGY_BIN:$FAKE_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" pick-explicit "$BRIEF" >/dev/null 2>&1
expect "an explicit HANDOFF_CLI wins over the model" "yes no" "$([ -s "$FAKE_ARGS_FILE" ] && echo yes || echo no) $([ -s "$FAKE_AGY_ARGS_FILE" ] && echo yes || echo no)"

rm -f "$FAKE_AGY_ARGS_FILE"
HANDOFF_CLI=agy PATH="$FAKE_AGY_BIN:$PATH" bash "$HANDOFF_SCRIPT" "$TARGET_REPO" pick-agy-default "$BRIEF" >/dev/null 2>&1
expect "HANDOFF_CLI=agy with no model runs a gemini model" gemini-4-hydrogen-high "$(grep -A1 -x -- --model "$FAKE_AGY_ARGS_FILE" | tail -n 1)"

HANDOFF_CLI=claude bash "$HANDOFF_SCRIPT" "$TARGET_REPO" pick-unknown "$BRIEF" >/dev/null 2>&1
expect "an unknown HANDOFF_CLI exits 2" 2 "$?"

if [ "$FAILURE_COUNT" -gt 0 ]; then
    printf "${RED}%d failed${NC}\n" "$FAILURE_COUNT"
    exit 1
fi
printf "${GREEN}All passed${NC}\n"
