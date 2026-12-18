#!/usr/bin/env bash
# move-repo.sh — Move a repo, or a folder of repos, and carry its agent state along.
# Carries Claude Code memory and session history, repairs git worktrees, rewrites venv paths,
# renames ~/.claude.json project entries, and lists other files that still name the old path.
# Dry run by default:  bash scripts/move-repo.sh <old-path> <new-path> [--apply]

set -euo pipefail

log()  { printf '\033[1;34m[move]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m  !\033[0m %s\n' "$*" >&2; }

if [ $# -lt 2 ]; then
    echo "Usage: bash scripts/move-repo.sh <old-path> <new-path> [--apply]"
    exit 1
fi

# Resolves symlinks and dot segments in the part of the path that exists; the rest must be plain names.
resolve_path() {
    local existing_part="$1" missing_part=""
    while [ ! -d "$existing_part" ]; do
        missing_part="/$(basename "$existing_part")$missing_part"
        existing_part="$(dirname "$existing_part")"
    done
    case "$missing_part/" in
        */./*|*/../*) warn "Use a path without . or .. in its new folders: $1"; exit 1 ;;
    esac
    printf '%s%s' "$(cd "$existing_part" && pwd -P)" "$missing_part"
}

OLD_PATH="$(cd "$1" && pwd -P)"
NEW_PATH="$(resolve_path "${2%/}")"
IS_APPLY=false
[ "${3:-}" = "--apply" ] && IS_APPLY=true

if [ -e "$NEW_PATH" ]; then
    warn "$NEW_PATH already exists. Pick a new path."
    exit 1
fi
case "$NEW_PATH/" in
    "$OLD_PATH"/*) warn "The new path is inside the old one."; exit 1 ;;
esac

PROJECTS_DIR="$HOME/.claude/projects"
CLAUDE_JSON="$HOME/.claude.json"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

# Claude Code names a project folder by replacing every non-alphanumeric character with '-'.
encode_project_name() { printf '%s' "$1" | sed 's/[^a-zA-Z0-9]/-/g'; }

to_new_path() { printf '%s' "$NEW_PATH${1#"$OLD_PATH"}"; }

is_under_old_path() {
    case "$1/" in
        "$OLD_PATH"/*) return 0 ;;
        *) return 1 ;;
    esac
}

escape_sed_pattern()     { printf '%s' "$1" | sed 's/[][\.*^$#]/\\&/g'; }
escape_sed_replacement() { printf '%s' "$1" | sed 's/[\&#]/\\&/g'; }
OLD_PATH_PATTERN="$(escape_sed_pattern "$OLD_PATH")"
NEW_PATH_REPLACEMENT="$(escape_sed_replacement "$NEW_PATH")"

# Rewrites the old path only where a path segment ends, so a sibling like <old>-lib stays untouched.
rewrite_old_path_in_file() {
    sed -i.move-repo-bak \
        -e "s#$OLD_PATH_PATTERN\([^A-Za-z0-9._-]\)#$NEW_PATH_REPLACEMENT\1#g" \
        -e "s#$OLD_PATH_PATTERN\$#$NEW_PATH_REPLACEMENT#" \
        "$1" && rm -f "$1.move-repo-bak"
}

$IS_APPLY && log "Moving $OLD_PATH → $NEW_PATH" || log "Dry run: $OLD_PATH → $NEW_PATH (add --apply to move)"

# ──────────────────────────────────────────────
# 1. Git repos and the worktree links that cross the move
# ──────────────────────────────────────────────
REPO_LIST="$WORK_DIR/repos"
WORKTREE_PAIRS="$WORK_DIR/worktree-pairs"
: > "$WORKTREE_PAIRS"
find "$OLD_PATH" -maxdepth 4 -name node_modules -prune -o -name .git -print 2>/dev/null \
    | sed 's#/\.git$##' | sort > "$REPO_LIST"

log "Git repos: $(wc -l < "$REPO_LIST" | tr -d ' ')"
while IFS= read -r repo; do
    git_common_dir="$(git -C "$repo" rev-parse --git-common-dir 2>/dev/null)" || {
        warn "Broken git link, repair by hand after the move: $repo"
        continue
    }
    main_repo="$(cd "$repo" && cd "$git_common_dir/.." && pwd -P)"
    git -C "$main_repo" worktree list --porcelain | sed -n 's/^worktree //p' | while IFS= read -r worktree; do
        [ "$worktree" = "$main_repo" ] && continue
        if is_under_old_path "$main_repo" || is_under_old_path "$worktree"; then
            printf '%s\t%s\n' "$main_repo" "$worktree"
        fi
    done
done < "$REPO_LIST" | sort -u > "$WORKTREE_PAIRS"
while IFS=$'\t' read -r main_repo worktree; do
    ok "Worktree link: $worktree → $main_repo"
done < "$WORKTREE_PAIRS"

# ──────────────────────────────────────────────
# 2. Claude Code project folders (memory + session history)
# ──────────────────────────────────────────────
PROJECT_MOVES="$WORK_DIR/project-moves"
: > "$PROJECT_MOVES"
OLD_PROJECT_PREFIX="$(encode_project_name "$OLD_PATH")"
if [ -d "$PROJECTS_DIR" ]; then
    for project_dir in "$PROJECTS_DIR"/*/; do
        project_name="$(basename "$project_dir")"
        session_cwd=""
        # Copied history can record another folder's cwd, so a path counts only if it encodes to this folder's name.
        while IFS= read -r known_path; do
            [ "$(encode_project_name "$known_path")" = "$project_name" ] && session_cwd="$known_path"
        done < <(
            grep -oh '"cwd":"[^"]*"' "$project_dir"*.jsonl 2>/dev/null | sed 's/^"cwd":"//; s/"$//' | sort -u || true
            printf '%s\n' "$OLD_PATH"
            cat "$REPO_LIST"
        )
        if [ -z "$session_cwd" ] || ! is_under_old_path "$session_cwd"; then
            case "$project_name" in
                "$OLD_PROJECT_PREFIX"|"$OLD_PROJECT_PREFIX"-*)
                    [ -z "$session_cwd" ] && warn "Claude project may belong to the old path, move by hand if so: $project_name" ;;
            esac
            continue
        fi
        new_project_name="$(encode_project_name "$(to_new_path "$session_cwd")")"
        printf '%s\t%s\n' "$project_name" "$new_project_name" >> "$PROJECT_MOVES"
        if [ -d "$PROJECTS_DIR/$new_project_name" ]; then
            ok "Claude project: $project_name → merge into existing $new_project_name"
        else
            ok "Claude project: $project_name → $new_project_name"
        fi
    done
fi

# ──────────────────────────────────────────────
# 3. Python venvs (their scripts hardcode absolute paths)
# ──────────────────────────────────────────────
VENV_LIST="$WORK_DIR/venvs"
find "$OLD_PATH" -maxdepth 5 -name node_modules -prune -o -name pyvenv.cfg -print 2>/dev/null \
    | sed 's#/pyvenv\.cfg$##' > "$VENV_LIST"
while IFS= read -r venv_dir; do
    ok "Venv paths to rewrite: $venv_dir"
done < "$VENV_LIST"

# ──────────────────────────────────────────────
# 4. Other files that name the old path
# ──────────────────────────────────────────────
REFERENCE_FILES=(
    "$HOME/.claude/settings.json"
    "$HOME/.claude/CLAUDE.md"
    "$HOME/.zshrc"
    "$HOME/.bashrc"
    "$HOME/Library/Application Support/Code/User/settings.json"
    "${DJAUNT_SRC_DIR:-/nonexistent}/CLAUDE.md"
)
for reference_file in "${REFERENCE_FILES[@]}"; do
    [ -f "$reference_file" ] && grep -qF "$OLD_PATH" "$reference_file" && warn "Names the old path, edit by hand: $reference_file"
done
crontab -l 2>/dev/null | grep -qF "$OLD_PATH" && warn "Names the old path, edit by hand: crontab"

$IS_APPLY || { log "Dry run done. Close sessions and editors open in $OLD_PATH, then rerun with --apply."; exit 0; }

# ──────────────────────────────────────────────
# Apply
# ──────────────────────────────────────────────
mkdir -p "$(dirname "$NEW_PATH")"
mv "$OLD_PATH" "$NEW_PATH"
ok "Moved $OLD_PATH → $NEW_PATH"

while IFS=$'\t' read -r main_repo worktree; do
    new_main_repo="$main_repo"; is_under_old_path "$main_repo" && new_main_repo="$(to_new_path "$main_repo")"
    new_worktree="$worktree"; is_under_old_path "$worktree" && new_worktree="$(to_new_path "$worktree")"
    if git -C "$new_main_repo" worktree repair "$new_worktree"; then
        ok "Repaired worktree $new_worktree"
    else
        warn "Worktree repair failed: $new_worktree"
    fi
done < "$WORKTREE_PAIRS"

while IFS=$'\t' read -r project_name new_project_name; do
    old_project_dir="$PROJECTS_DIR/$project_name"
    new_project_dir="$PROJECTS_DIR/$new_project_name"
    if [ -d "$new_project_dir" ]; then
        (cd "$old_project_dir" && find . -type f) | while IFS= read -r relative_file; do
            target_file="$new_project_dir/${relative_file#./}"
            mkdir -p "$(dirname "$target_file")"
            if [ ! -e "$target_file" ]; then
                mv "$old_project_dir/$relative_file" "$target_file"
            elif ! cmp -s "$old_project_dir/$relative_file" "$target_file"; then
                mv "$old_project_dir/$relative_file" "$target_file.from-$project_name"
                warn "Kept both copies, merge by hand: $target_file.from-$project_name"
            fi
        done
        rm -rf "${PROJECTS_DIR:?}/$project_name"
        ok "Merged Claude project into existing $new_project_name"
    else
        mv "$old_project_dir" "$new_project_dir"
        ok "Moved Claude project → $new_project_name"
    fi
    for transcript in "$new_project_dir"/*.jsonl; do
        [ -f "$transcript" ] && grep -qF "\"cwd\":\"$OLD_PATH" "$transcript" && rewrite_old_path_in_file "$transcript"
    done
done < "$PROJECT_MOVES"

if [ -f "$CLAUDE_JSON" ] && command -v jq >/dev/null; then
    MOVED_KEYS_JQ='def moved: if . == $old or startswith($old + "/") then $new + .[($old | length):] else . end;'
    colliding_keys="$(jq -r --arg old "$OLD_PATH" --arg new "$NEW_PATH" "$MOVED_KEYS_JQ"'
        (.projects // {}) | keys | map(moved) | group_by(.) | map(select(length > 1) | .[0]) | .[]
    ' "$CLAUDE_JSON")"
    if [ -n "$colliding_keys" ]; then
        warn "~/.claude.json already has entries for the new path, rename by hand: $colliding_keys"
    elif jq --arg old "$OLD_PATH" --arg new "$NEW_PATH" "$MOVED_KEYS_JQ"'
        if .projects then .projects |= with_entries(.key |= moved) else . end
        | if .githubRepoPaths then .githubRepoPaths |= map_values(map(moved)) else . end
    ' "$CLAUDE_JSON" > "$WORK_DIR/claude.json"; then
        # Writing in place keeps the file's mode, extended attributes, and any symlink.
        cat "$WORK_DIR/claude.json" > "$CLAUDE_JSON"
        ok "Renamed project entries in ~/.claude.json"
    else
        warn "Could not rewrite ~/.claude.json, rename its project entries by hand"
    fi
fi

while IFS= read -r venv_dir; do
    new_venv_dir="$(to_new_path "$venv_dir")"
    grep -rlIF "$OLD_PATH" "$new_venv_dir" 2>/dev/null | while IFS= read -r venv_file; do
        rewrite_old_path_in_file "$venv_file"
    done
    ok "Rewrote paths in $new_venv_dir"
done < "$VENV_LIST"

log "Done. Recheck any warnings above."
