#!/usr/bin/env bash
# sync.sh — Install or refresh your portable AI agent setup on this machine.
# Works on macOS, Linux, and Windows (Git Bash / MSYS2).
# Run from the root of the djaunt-dot-agents repo:  bash scripts/sync.sh

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AGENTS_DIR="$HOME/.agents"

# ──────────────────────────────────────────────
# OS detection
# ──────────────────────────────────────────────
IS_WINDOWS=false
case "${OSTYPE:-}" in
    msys*|cygwin*|win32*) IS_WINDOWS=true ;;
esac
if ! $IS_WINDOWS; then
    case "$(uname -s 2>/dev/null || true)" in
        MINGW*|MSYS*|CYGWIN*) IS_WINDOWS=true ;;
    esac
fi

log()  { printf '\033[1;34m[sync]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m  !\033[0m %s\n' "$*"; }

$IS_WINDOWS && log "Windows detected — using junctions for dirs, copies for files"

# ──────────────────────────────────────────────
# DJAUNT_SRC_DIR — the folder that holds this repo and its companions. Required.
# ──────────────────────────────────────────────
if [ -z "${DJAUNT_SRC_DIR:-}" ]; then
    warn "DJAUNT_SRC_DIR is not set. It names the folder that holds this repo and its companions. Set it, open a new terminal, and rerun:"
    warn "  Windows (PowerShell, then restart open apps): [Environment]::SetEnvironmentVariable('DJAUNT_SRC_DIR', 'C:/src', 'User')"
    warn "  macOS (zsh):  echo 'export DJAUNT_SRC_DIR=\"\$HOME/src\"' >> ~/.zshrc"
    warn "  Linux (bash): echo 'export DJAUNT_SRC_DIR=\"\$HOME/src\"' >> ~/.bashrc"
    exit 1
fi
$IS_WINDOWS && DJAUNT_SRC_DIR="$(cygpath -u "$DJAUNT_SRC_DIR")"
mkdir -p "$DJAUNT_SRC_DIR"
log "Companion repos: $DJAUNT_SRC_DIR"

# ──────────────────────────────────────────────
# Prerequisites
#   ensure_prerequisite installs a missing command with the platform's package
#   manager. The recipes live in tools/prerequisites.txt.
# ──────────────────────────────────────────────
if $IS_WINDOWS; then PREREQUISITE_PLATFORM=windows
elif [ "$(uname -s)" = "Darwin" ]; then PREREQUISITE_PLATFORM=darwin
else PREREQUISITE_PLATFORM=linux
fi

# A fresh install updates the registry or a dotfile, not this shell's PATH.
refresh_path() {
    if $IS_WINDOWS; then
        local registry_path
        registry_path="$(powershell.exe -NoProfile -NonInteractive -Command \
            "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')" \
            | tr -d '\r')"
        PATH="$PATH:$(cygpath -u -p "$registry_path")"
    fi
    PATH="$PATH:$HOME/.bun/bin:$HOME/.local/bin"
    export PATH
}

# ensure_prerequisite <command> — returns 0 when the command is on PATH after the attempt
ensure_prerequisite() {
    local command_name="$1" recipe
    command -v "$command_name" >/dev/null 2>&1 && return 0
    # An earlier install may have landed after this shell started. Look again before installing.
    refresh_path
    command -v "$command_name" >/dev/null 2>&1 && return 0
    recipe="$(sed -n "s/^$command_name\.$PREREQUISITE_PLATFORM: *//p" "$REPO_ROOT/tools/prerequisites.txt" | head -n 1)"
    if [ -z "$recipe" ]; then
        warn "$command_name not found and no install recipe for $PREREQUISITE_PLATFORM (tools/prerequisites.txt)"
        return 1
    fi
    log "Installing $command_name …"
    if ! bash -c "$recipe" </dev/null; then
        warn "Could not install $command_name. Install it yourself, then re-run sync."
        return 1
    fi
    refresh_path
    if command -v "$command_name" >/dev/null 2>&1; then
        ok "Installed $command_name"
    else
        warn "$command_name installed but not on PATH yet. Open a new terminal and re-run sync."
        return 1
    fi
}

# gh_is_signed_in — gh refuses every call until the user signs in once (interactive, cannot be automated)
gh_is_signed_in() { command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; }

# ──────────────────────────────────────────────
# Link helpers
# ──────────────────────────────────────────────
# link_file <target> <link>  — symlink on Unix, file copy on Windows
link_file() {
    local target="$1" link="$2"
    rm -f "$link"
    if $IS_WINDOWS; then
        cp "$target" "$link"
    else
        ln -s "$target" "$link"
    fi
}

# link_dir <target> <link>  — symlink on Unix, NTFS junction on Windows
# Junctions don't require admin or Developer Mode and reflect live edits.
link_dir() {
    local target="$1" link="$2"
    if [ -L "$link" ]; then
        rm -f "$link"
    elif [ -d "$link" ]; then
        rm -rf "$link"
    fi
    if $IS_WINDOWS; then
        local win_link win_target
        win_link="$(cygpath -w "$link")"
        win_target="$(cygpath -w "$target")"
        # cmd /c mklink is unreliable in Git Bash; powershell.exe works correctly
        powershell.exe -NonInteractive -Command \
            "New-Item -ItemType Junction -Path '$win_link' -Target '$win_target'" > /dev/null
    else
        ln -s "$target" "$link"
    fi
}

# inline_extension_imports — copy stdin to stdout with each "@<extension file>" line replaced by that file's text.
# Only Claude follows @ imports.
inline_extension_imports() {
    local line extension_file
    while IFS= read -r line || [ -n "$line" ]; do
        extension_file="${line#@}"
        case "$line" in
            "@$AGENTS_DIR/extensions/"*.md)
                if [ -f "$extension_file" ]; then
                    cat "$extension_file"
                    [ -z "$(tail -c 1 "$extension_file")" ] || printf '\n'
                    continue
                fi
                ;;
        esac
        printf '%s\n' "$line"
    done
}

# write_instructions <ai> <dest> — the AI's identity header from src/assets/ai-identity/, then ~/.agents/AGENTS.md
write_instructions() {
    local ai="$1" dest="$2"
    # dest may be a link into ~/.agents left by an older sync. Writing through it would truncate AGENTS.md.
    rm -f "$dest"
    {
        cat "$REPO_ROOT/src/assets/ai-identity/$ai.md"
        printf '\n---\n\n'
        if [ "$ai" = claude ]; then
            cat "$AGENTS_DIR/AGENTS.md"
        else
            inline_extension_imports < "$AGENTS_DIR/AGENTS.md"
        fi
    } > "$dest"
}

INSTRUCTIONS_WRITTEN_LIST="$AGENTS_DIR/instructions-written.txt"

# is_owned_instructions <dest> — true when sync wrote <dest>, or <dest> is a link into ~/.agents left by an older sync
is_owned_instructions() {
    local dest="$1"
    if [ -L "$dest" ]; then
        case "$(readlink "$dest")" in
            "$AGENTS_DIR/"*) return 0 ;;
        esac
    fi
    grep -qxF "$dest" "$INSTRUCTIONS_WRITTEN_LIST" 2>/dev/null
}

# write_owned_instructions <ai> <dest> — write_instructions, after moving aside a <dest> that sync did not write
write_owned_instructions() {
    local ai="$1" dest="$2" backup
    if { [ -e "$dest" ] || [ -L "$dest" ]; } && ! is_owned_instructions "$dest"; then
        backup="$dest.pre-djaunt-$(date +%Y%m%d-%H%M%S).bak"
        mv "$dest" "$backup"
        warn "$dest was not written by sync — moved it to $backup"
    fi
    write_instructions "$ai" "$dest"
    grep -qxF "$dest" "$INSTRUCTIONS_WRITTEN_LIST" 2>/dev/null || printf '%s\n' "$dest" >> "$INSTRUCTIONS_WRITTEN_LIST"
}

# ──────────────────────────────────────────────
# Agent helpers — turn src/agents/<name>/AGENT.md into each CLI's agent format
# ──────────────────────────────────────────────
# agent_field <file> <key> — the value of <key> in the frontmatter, without surrounding quotes
agent_field() {
    awk -v key="$2" '
        /^---[[:space:]]*$/ { fences++; if (fences == 2) exit; next }
        fences == 1 && index($0, key ":") == 1 {
            value = substr($0, length(key) + 2)
            sub(/^[[:space:]]+/, "", value)
            sub(/[[:space:]]+$/, "", value)
            if (value ~ /^".*"$/) value = substr(value, 2, length(value) - 2)
            print value
            exit
        }
    ' "$1"
}

# agent_body <file> — everything after the frontmatter
agent_body() {
    awk '/^---[[:space:]]*$/ && fences < 2 { fences++; next } fences >= 2 { print }' "$1"
}

# codex_model_for <claude model> — empty means the agent runs on the session's model
codex_model_for() {
    case "$1" in
        haiku|sonnet) echo "gpt-6-luna" ;;
        opus)         echo "gpt-6.3-astra" ;;
        *)            echo "" ;;
    esac
}

# render_codex_agent <AGENT.md> — Codex custom-agent TOML.
# Format: https://learn.chatgpt.com/docs/agent-configuration/subagents (name, description, developer_instructions required)
render_codex_agent() {
    local agent_file="$1" name description model body
    name="$(agent_field "$agent_file" name)"
    description="$(agent_field "$agent_file" description)"
    model="$(codex_model_for "$(agent_field "$agent_file" model)")"
    body="$(agent_body "$agent_file")"
    if [[ "$body" == *"'''"* ]]; then
        warn "$name has ''' in its body, which a TOML literal string cannot hold — skipping" >&2
        return 1
    fi
    description="${description//\\/\\\\}"
    printf 'name = "%s"\n' "$name"
    printf 'description = "%s"\n' "${description//\"/\\\"}"
    [ -z "$model" ] || printf 'model = "%s"\n' "$model"
    printf "developer_instructions = '''\n%s\n'''\n" "$body"
}

# antigravity_tools_for <claude tools line> — agy tool names. No line means every tool.
antigravity_tools_for() {
    local claude_tools="$1" claude_tool mapped_tools=""
    if [ -z "$claude_tools" ]; then
        echo "read_file, edit_file, write_file, run_command, manage_task, search_web"
        return
    fi
    # Drop argument patterns such as Bash(git *): their spaces and globs would split or expand.
    claude_tools="$(printf '%s' "$claude_tools" | sed 's/([^)]*)//g')"
    set -f
    for claude_tool in ${claude_tools//,/ }; do
        case "$claude_tool" in
            Read|Glob|Grep)     mapped_tools="$mapped_tools read_file" ;;
            Edit|MultiEdit)     mapped_tools="$mapped_tools edit_file" ;;
            Write)              mapped_tools="$mapped_tools write_file" ;;
            Bash)               mapped_tools="$mapped_tools run_command manage_task" ;;
            WebSearch|WebFetch) mapped_tools="$mapped_tools search_web" ;;
        esac
    done
    set +f
    if [ -z "$mapped_tools" ]; then
        warn "no agy tool matches \"$1\" — the agent gets no tools" >&2
        return
    fi
    printf '%s\n' $mapped_tools | awk '!seen[$0]++' | paste -sd, - | sed 's/,/, /g'
}

# render_antigravity_agent <AGENT.md> — agy subagent markdown. The account has one model family, so every agent inherits it.
render_antigravity_agent() {
    local agent_file="$1" description
    description="$(agent_field "$agent_file" description)"
    printf -- '---\n'
    printf 'name: %s\n' "$(agent_field "$agent_file" name)"
    printf 'description: "%s"\n' "${description//\"/\\\"}"
    printf 'subagent: true\nmainAgent: false\n'
    printf 'tools: [%s]\n' "$(antigravity_tools_for "$(agent_field "$agent_file" tools)")"
    printf 'model: inherit\n'
    printf -- '---\n'
    agent_body "$agent_file"
}

# sync_generated_agents <dest dir> <extension> <owned list> <render function>
#   Writes one file per agent. Removes files an earlier sync wrote whose agent is gone. Never touches files sync did not write.
sync_generated_agents() {
    local dest_dir="$1" extension="$2" owned_list="$3" render_agent="$4"
    local owned_name agent_file agent_name dest generated_names=""
    mkdir -p "$dest_dir"
    while IFS= read -r owned_name; do
        [ -n "$owned_name" ] || continue
        if [ ! -f "$AGENTS_DIR/agents/${owned_name%."$extension"}/AGENT.md" ]; then
            rm -f "$dest_dir/$owned_name"
            ok "Removed stale agent $dest_dir/$owned_name"
        fi
    done < <(cat "$owned_list" 2>/dev/null || true)

    for agent_file in "$AGENTS_DIR"/agents/*/AGENT.md; do
        [ -f "$agent_file" ] || continue
        agent_name="$(basename "$(dirname "$agent_file")")"
        dest="$dest_dir/$agent_name.$extension"
        if [ -e "$dest" ] && ! grep -qxF "$agent_name.$extension" "$owned_list" 2>/dev/null; then
            warn "$dest belongs to something else — skipping $agent_name"
            continue
        fi
        if ! "$render_agent" "$agent_file" > "$dest"; then
            rm -f "$dest"
            continue
        fi
        generated_names="${generated_names}${agent_name}.${extension}"$'\n'
        ok "  Agent: $agent_name → $dest"
    done
    printf '%s' "$generated_names" > "$owned_list"
}

# ──────────────────────────────────────────────
# Budget gate — refuse to deploy oversized instruction files
# ──────────────────────────────────────────────
bash "$REPO_ROOT/scripts/check-budget.sh" || { warn "Budget check failed — sync aborted"; exit 1; }

# ──────────────────────────────────────────────
# 0. Initialize counters
# ──────────────────────────────────────────────
COUNT_DOTAGENTS=0
COUNT_EXTENSIONS=0
COUNT_SKILLS=0
COUNT_AGENTS=0

# ──────────────────────────────────────────────
# 1. Create ~/.agents and populate it
# ──────────────────────────────────────────────
log "Setting up ~/.agents …"

mkdir -p "$AGENTS_DIR"
ok "~/.agents exists"

cp "$REPO_ROOT/src/AGENTS.md" "$AGENTS_DIR/AGENTS.md"
((++COUNT_DOTAGENTS))
ok "Copied src/AGENTS.md → ~/.agents/AGENTS.md"

mkdir -p "$AGENTS_DIR/assets"
cp "$REPO_ROOT/src/assets/style.css" "$AGENTS_DIR/assets/style.css"
ok "Copied src/assets/style.css → ~/.agents/assets/style.css"
for asset_file in "$REPO_ROOT"/src/assets/*.md; do
    cp "$asset_file" "$AGENTS_DIR/assets/$(basename "$asset_file")"
    ok "Copied src/assets/$(basename "$asset_file") → ~/.agents/assets/"
done

link_dir "$REPO_ROOT/src/skills" "$AGENTS_DIR/skills"
ok "Linked $REPO_ROOT/src/skills → ~/.agents/skills"

SKILLS_DIR="$REPO_ROOT/src/skills"
if [ -d "$SKILLS_DIR" ]; then
    for skill in "$SKILLS_DIR"/*/; do
        if [ -d "$skill" ]; then
            skill_name=$(basename "$skill")
            ok "  Skill: $skill_name"
            ((++COUNT_SKILLS))
        fi
    done
fi

link_dir "$REPO_ROOT/src/agents" "$AGENTS_DIR/agents"
ok "Linked $REPO_ROOT/src/agents → ~/.agents/agents"

AGENT_SOURCES_DIR="$REPO_ROOT/src/agents"
if [ -d "$AGENT_SOURCES_DIR" ]; then
    for agent in "$AGENT_SOURCES_DIR"/*/; do
        if [ -d "$agent" ]; then
            agent_name=$(basename "$agent")
            ok "  Agent: $agent_name"
            ((++COUNT_AGENTS))
        fi
    done
fi

# ──────────────────────────────────────────────
# 2. Inject extension references into AGENTS.md
# ──────────────────────────────────────────────
if [ -d "$AGENTS_DIR/extensions" ]; then
    EXT_FILES=("$AGENTS_DIR/extensions/"*.md)
    if [ -e "${EXT_FILES[0]}" ]; then
        log "Found extensions — injecting references into ~/.agents/AGENTS.md …"

        INJECTION=""
        for ext_file in "${EXT_FILES[@]}"; do
            INJECTION="${INJECTION}@${ext_file}"$'\n'
            ok "  Extension: $ext_file"
            ((++COUNT_EXTENSIONS))
        done

        # Pure-bash placeholder replacement (avoids perl/python dependency)
        TMP_FILE=$(mktemp)
        while IFS= read -r line; do
            if printf '%s' "$line" | grep -q 'PROJECT_EXTENSIONS_PLACEHOLDER'; then
                printf '%s' "$INJECTION"
            else
                printf '%s\n' "$line"
            fi
        done < "$AGENTS_DIR/AGENTS.md" > "$TMP_FILE"
        mv "$TMP_FILE" "$AGENTS_DIR/AGENTS.md"
        ok "Extensions injected"
    else
        warn "~/.agents/extensions/ exists but contains no .md files — skipping extension injection"
    fi
else
    ok "No ~/.agents/extensions/ folder — skipping extension injection (create it later for machine-specific config)"
fi

# ──────────────────────────────────────────────
# 3. Wire up ~/.claude (Claude Code)
# ──────────────────────────────────────────────
if [ -d "$HOME/.claude" ]; then
    log "~/.claude detected — configuring for Claude Code …"

    write_instructions claude "$HOME/.claude/CLAUDE.md"
    ok "Wrote the Claude header + ~/.agents/AGENTS.md → ~/.claude/CLAUDE.md"

    # ~/.claude/skills also holds other repos' skills, so link one skill at a time and never point the
    # directory into this repo: anything another installer writes there would land in this public repo.
    CLAUDE_SKILLS_DIR="$HOME/.claude/skills"
    LINKED_SKILLS_LIST="$AGENTS_DIR/claude-skills-linked.txt"
    if [ -L "$CLAUDE_SKILLS_DIR" ]; then
        rm -f "$CLAUDE_SKILLS_DIR"
        ok "Replaced the ~/.claude/skills directory link with a real directory"
    fi
    mkdir -p "$CLAUDE_SKILLS_DIR"

    # is_owned_skill_link <path> — true when sync created <path> from ~/.agents/skills
    is_owned_skill_link() {
        local path="$1"
        if $IS_WINDOWS; then
            grep -qxF "$(basename "$path")" "$LINKED_SKILLS_LIST" 2>/dev/null
        elif [ -L "$path" ]; then
            case "$(readlink "$path")" in
                "$AGENTS_DIR/skills/"*) return 0 ;;
                *) return 1 ;;
            esac
        else
            return 1
        fi
    }

    for skill_link in "$CLAUDE_SKILLS_DIR"/*; do
        { [ -e "$skill_link" ] || [ -L "$skill_link" ]; } || continue
        skill_name=$(basename "$skill_link")
        if is_owned_skill_link "$skill_link" && [ ! -d "$AGENTS_DIR/skills/$skill_name" ]; then
            rm -rf "$skill_link"
            ok "Removed stale skill ~/.claude/skills/$skill_name"
        fi
    done

    linked_skill_names=""
    for skill_dir in "$AGENTS_DIR"/skills/*/; do
        [ -f "$skill_dir/SKILL.md" ] || continue
        skill_name=$(basename "$skill_dir")
        skill_link="$CLAUDE_SKILLS_DIR/$skill_name"
        if { [ -e "$skill_link" ] || [ -L "$skill_link" ]; } && ! is_owned_skill_link "$skill_link"; then
            warn "~/.claude/skills/$skill_name belongs to something else — skipping $skill_name"
            continue
        fi
        link_dir "$AGENTS_DIR/skills/$skill_name" "$skill_link"
        linked_skill_names="${linked_skill_names}${skill_name}"$'\n'
    done
    printf '%s' "$linked_skill_names" > "$LINKED_SKILLS_LIST"
    ok "Linked each skill in ~/.agents/skills into ~/.claude/skills"

    # ~/.claude/agents also holds other repos' agents, so link one file at a time and never replace the directory.
    CLAUDE_AGENTS_DIR="$HOME/.claude/agents"
    # Windows copies files instead of linking, so this list of copied names stands in for the link target as proof of ownership.
    COPIED_AGENTS_LIST="$AGENTS_DIR/claude-agents-copied.txt"
    mkdir -p "$CLAUDE_AGENTS_DIR"

    # is_owned_agent_file <file> — true when sync created <file> from ~/.agents/agents
    is_owned_agent_file() {
        local file="$1"
        if $IS_WINDOWS; then
            grep -qxF "$(basename "$file")" "$COPIED_AGENTS_LIST" 2>/dev/null
        elif [ -L "$file" ]; then
            case "$(readlink "$file")" in
                "$AGENTS_DIR/agents/"*) return 0 ;;
                *) return 1 ;;
            esac
        else
            return 1
        fi
    }

    for agent_link in "$CLAUDE_AGENTS_DIR"/*.md; do
        agent_name=$(basename "$agent_link" .md)
        if is_owned_agent_file "$agent_link" && [ ! -f "$AGENTS_DIR/agents/$agent_name/AGENT.md" ]; then
            rm -f "$agent_link"
            ok "Removed stale agent ~/.claude/agents/$agent_name.md"
        fi
    done

    copied_agent_names=""
    for agent_file in "$AGENTS_DIR"/agents/*/AGENT.md; do
        [ -f "$agent_file" ] || continue
        agent_name=$(basename "$(dirname "$agent_file")")
        agent_link="$CLAUDE_AGENTS_DIR/$agent_name.md"
        if { [ -e "$agent_link" ] || [ -L "$agent_link" ]; } && ! is_owned_agent_file "$agent_link"; then
            warn "~/.claude/agents/$agent_name.md belongs to something else — skipping $agent_name"
            continue
        fi
        link_file "$agent_file" "$agent_link"
        copied_agent_names="${copied_agent_names}${agent_name}.md"$'\n'
        ok "Linked ~/.agents/agents/$agent_name/AGENT.md → ~/.claude/agents/$agent_name.md"
    done
    if $IS_WINDOWS; then
        printf '%s' "$copied_agent_names" > "$COPIED_AGENTS_LIST"
    fi

    install -m 755 "$REPO_ROOT/src/statusline-command.sh" "$HOME/.claude/statusline-command.sh"
    ok "Installed src/statusline-command.sh → ~/.claude/statusline-command.sh"

    # Merge owned keys from src/claude-settings.json into settings.json. The user's allow list is never touched.
    CLAUDE_SETTINGS="$HOME/.claude/settings.json"
    ensure_prerequisite jq || true
    settings_merge_result="$(bash "$REPO_ROOT/scripts/merge-claude-settings.sh" \
        "$CLAUDE_SETTINGS" "$REPO_ROOT/src/claude-settings.json" "$AGENTS_DIR/claude-permissions-owned.json")"
    case "$settings_merge_result" in
        invalid)   warn "$CLAUDE_SETTINGS is not valid JSON — skipping merge" ;;
        unchanged) ok "~/.claude/settings.json already up to date" ;;
        merged*)   ok "Merged src/claude-settings.json → ~/.claude/settings.json (${settings_merge_result#merged })" ;;
        no-tool)   warn "Neither jq nor node found — skipping ~/.claude/settings.json merge (see tools/README.md)" ;;
    esac
else
    warn "~/.claude not found — skipping Claude Code setup (install Claude Code to enable)"
fi

# ──────────────────────────────────────────────
# 4. Wire up ~/.codex (Codex CLI)
#    Codex reads skills from ~/.agents/skills itself, so only instructions and agents are written.
# ──────────────────────────────────────────────
if [ -d "$HOME/.codex" ]; then
    log "~/.codex detected — configuring for Codex …"

    write_owned_instructions codex "$HOME/.codex/AGENTS.md"
    ok "Wrote the Codex header + ~/.agents/AGENTS.md → ~/.codex/AGENTS.md"

    sync_generated_agents "$HOME/.codex/agents" toml "$AGENTS_DIR/codex-agents-generated.txt" render_codex_agent
else
    warn "~/.codex not found — skipping Codex setup"
fi

# ──────────────────────────────────────────────
# 5. Wire up ~/.gemini (Antigravity CLI)
#    agy reads skills from ~/.agents/skills itself, so only instructions and agents are written.
# ──────────────────────────────────────────────
if [ -d "$HOME/.gemini" ]; then
    log "~/.gemini detected — configuring for Antigravity …"

    write_instructions antigravity "$HOME/.gemini/GEMINI.md"
    ok "Wrote the Antigravity header + ~/.agents/AGENTS.md → ~/.gemini/GEMINI.md"

    sync_generated_agents "$HOME/.gemini/config/agents" md "$AGENTS_DIR/antigravity-agents-generated.txt" render_antigravity_agent
else
    warn "~/.gemini not found — skipping Antigravity setup"
fi

# ──────────────────────────────────────────────
# 6. Companion tools (tools/*.md)
#    Each file in tools/ describes one repo outside this one: frontmatter
#    for sync, docs for humans. Format: tools/README.md. Each repo is cloned
#    under $DJAUNT_SRC_DIR, fast-forwarded to origin, and installed only
#    when something changed. Never aborts sync.
# ──────────────────────────────────────────────
DJAUNT_STAMP_DIR="$HOME/.local/share/djaunt-dot-agents"

# tool_fields <file> <key> [max] — print each value of <key> in the frontmatter block
tool_fields() {
    awk -v key="$2" -v max="${3:-0}" '
        /^---[[:space:]]*$/ { fences++; if (fences == 2) exit; next }
        fences == 1 && index($0, key ":") == 1 {
            value = substr($0, length(key) + 2)
            sub(/^[[:space:]]+/, "", value)
            print value
            if (max > 0 && ++printed >= max) exit
        }
    ' "$1"
}
tool_field() { tool_fields "$1" "$2" 1; }

# tool_platform_fields <file> <key> — values of <key>-<platform> when the file has any, else of <key>
tool_platform_fields() {
    local platform_values
    platform_values="$(tool_fields "$1" "$2-$PREREQUISITE_PLATFORM")"
    if [ -n "$platform_values" ]; then
        printf '%s\n' "$platform_values"
    else
        tool_fields "$1" "$2"
    fi
}

# clone_repo <owner/name> <dir> — gh when installed (private repos), else plain https (public repos)
clone_repo() {
    if gh_is_signed_in; then
        gh repo clone "$1" "$2" -- --quiet
    else
        git clone --quiet "https://github.com/$1.git" "$2"
    fi
}

# ensure_djaunt_repo <owner/name> [dir] — clone if missing, else fast-forward. Sets DJAUNT_REPO_DIR.
ensure_djaunt_repo() {
    local repo="$1" name="${1#*/}"
    DJAUNT_REPO_DIR="${2:-$DJAUNT_SRC_DIR/$name}"
    if [ ! -d "$DJAUNT_REPO_DIR/.git" ]; then
        clone_repo "$repo" "$DJAUNT_REPO_DIR" \
            || { warn "Could not clone $repo to $DJAUNT_REPO_DIR — skipping"; return 1; }
        ok "Cloned $name → $DJAUNT_REPO_DIR"
    elif [ -n "$(git -C "$DJAUNT_REPO_DIR" status --porcelain)" ]; then
        warn "$name has local changes — using it as is"
    elif git -C "$DJAUNT_REPO_DIR" pull --ff-only --quiet; then
        ok "$name at $(git -C "$DJAUNT_REPO_DIR" rev-parse --short HEAD)"
    else
        warn "$name could not fast-forward — using it as is"
    fi
}

# stamp_matches <name> <value> / write_stamp <name> <value> — skip work when nothing changed
stamp_matches() { [ "$(cat "$DJAUNT_STAMP_DIR/$1" 2>/dev/null)" = "$2" ]; }
write_stamp()   { mkdir -p "$DJAUNT_STAMP_DIR"; printf '%s\n' "$2" > "$DJAUNT_STAMP_DIR/$1"; }

# editor_clis — print the VS Code CLI (PATH first, then the default install path on macOS or Windows)
editor_clis() {
    local bundled="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
    local windows_user_install="${LOCALAPPDATA:-}/Programs/Microsoft VS Code/bin/code"
    command -v code 2>/dev/null \
        || { [ -x "$bundled" ] && echo "$bundled"; } \
        || { [ -n "${LOCALAPPDATA:-}" ] && [ -f "$windows_user_install" ] && echo "$windows_user_install"; } \
        || true
}

# run_in_repo <command> — run a tool file's shell command inside the cloned repo
run_in_repo() { (cd "$DJAUNT_REPO_DIR" && bash -c "$1"); }

# sync_command_tool <file> <name> — kind: command
sync_command_tool() {
    local file="$1" name="$2" revision check requirement installs cmd output note
    revision="$(git -C "$DJAUNT_REPO_DIR" rev-parse HEAD 2>/dev/null || echo unknown)"
    check="$(tool_platform_fields "$file" check)"
    if stamp_matches "$name-rev" "$revision" && { [ -z "$check" ] || run_in_repo "$check" >/dev/null 2>&1; }; then
        ok "$name up to date (${revision:0:7})"
        return 0
    fi

    requirement="$(tool_platform_fields "$file" requires)"
    if [ -n "$requirement" ] && ! command -v "$requirement" >/dev/null 2>&1; then
        warn "$requirement not found — skipping $name install ($(tool_platform_fields "$file" requires-hint))"
        return 0
    fi

    installs="$(tool_platform_fields "$file" install)"
    [ -n "$installs" ] || { warn "$name has no install line — skipping"; return 0; }
    while IFS= read -r cmd; do
        [ -n "$cmd" ] || continue
        if ! output="$(run_in_repo "$cmd" 2>&1)"; then
            warn "$name install failed: $cmd"
            printf '%s\n' "$output" >&2
            return 0
        fi
    done <<< "$installs"

    write_stamp "$name-rev" "$revision"
    ok "$name installed (${revision:0:7})"
    note="$(tool_platform_fields "$file" note)"
    [ -z "$note" ] || ok "$note"
}

# sync_vsix_tool <file> <name> <owner/name> — kind: vsix (latest GitHub release into each editor CLI)
sync_vsix_tool() {
    local file="$1" name="$2" repo="$3" extension asset latest cli installed tmp_dir vsix_file=""
    extension="$(tool_field "$file" vsix-extension)"
    asset="$(tool_field "$file" vsix-asset)"
    [ -n "$extension" ] && [ -n "$asset" ] || { warn "$name needs vsix-extension and vsix-asset — skipping"; return 0; }
    gh_is_signed_in || { warn "gh missing or not signed in (gh auth login) — skipping $name release check"; return 0; }

    latest="$(gh release view -R "$repo" --json tagName -q .tagName 2>/dev/null | sed 's/^v//' || true)"
    [ -n "$latest" ] || { warn "Could not read latest $name release — skipping"; return 0; }

    tmp_dir="$(mktemp -d)"
    while IFS= read -r cli; do
        [ -n "$cli" ] || continue
        installed="$("$cli" --list-extensions --show-versions 2>/dev/null | awk -F@ -v ext="$extension" '$1 == ext { print $2 }')"
        if [ "$installed" = "$latest" ]; then
            ok "$name $latest already installed in $(basename "$cli")"
            continue
        fi
        if [ -z "$vsix_file" ]; then
            gh release download "v$latest" -R "$repo" -p "$asset" -D "$tmp_dir" --clobber \
                || { warn "Could not download $name v$latest"; break; }
            vsix_file="$(find "$tmp_dir" -maxdepth 1 -type f | head -n 1)"
        fi
        if "$cli" --install-extension "$vsix_file" --force >/dev/null; then
            ok "$name ${installed:-none} → $latest in $(basename "$cli")"
        else
            warn "$name install failed in $(basename "$cli")"
        fi
    done < <(editor_clis)
    rm -rf "$tmp_dir"
    [ -n "$(editor_clis)" ] || warn "No VS Code CLI found — $name not installed"
}

# sync_agent_doc <file> <name> — write the tool's agent guide into ~/.agents/
sync_agent_doc() {
    local file="$1" name="$2" dest cmd fallback output
    dest="$(tool_field "$file" agent-doc-dest)"
    [ -n "$dest" ] || return 0
    cmd="$(tool_field "$file" agent-doc-cmd)"
    fallback="$(tool_field "$file" agent-doc-fallback)"
    if [ -n "$cmd" ] && output="$(run_in_repo "$cmd" 2>/dev/null)"; then
        printf '%s\n' "$output" > "$AGENTS_DIR/$dest"
        ok "Wrote $name agent guide → ~/.agents/$dest"
    elif [ -n "$fallback" ] && cp "$DJAUNT_REPO_DIR/$fallback" "$AGENTS_DIR/$dest" 2>/dev/null; then
        ok "Copied $name agent guide → ~/.agents/$dest"
    else
        warn "No $name agent guide found — ~/.agents/$dest not written"
    fi
}

# sync_after_hook <file> <name> — run the tool's after-sync lines in its repo, on every sync
sync_after_hook() {
    local file="$1" name="$2" hooks cmd output
    hooks="$(tool_platform_fields "$file" after-sync)"
    [ -n "$hooks" ] || return 0
    while IFS= read -r cmd; do
        [ -n "$cmd" ] || continue
        if output="$(run_in_repo "$cmd" 2>&1)"; then
            [ -z "$output" ] || ok "$name: $output"
        else
            warn "$name after-sync failed: $cmd"
            printf '%s\n' "$output" >&2
        fi
    done <<< "$hooks"
}

# has_unsaved_work <dir> <upstream> — true when <dir> has local changes or commits not on <upstream>
has_unsaved_work() {
    [ -n "$(git -C "$1" status --porcelain)" ] && return 0
    git -C "$1" rev-parse --verify --quiet "$2" >/dev/null || return 0
    [ -n "$(git -C "$1" rev-list "$2..HEAD")" ]
}

# move_aside <dir> <reason> — renames <dir> to <dir>.<reason>-<timestamp> so nothing in it is lost. Prints the new path.
move_aside() {
    local aside_dir="$1.$2-$(date +%Y%m%d-%H%M%S)"
    mv "$1" "$aside_dir" || { warn "Could not move $1 aside"; return 1; }
    printf '%s' "$aside_dir"
}

# sync_worktree_tool <file> <name> <owner/name> <dir> — kind: worktree. Sets DJAUNT_REPO_DIR.
# The worktree stays detached at origin/main, so it never holds the main branch its parent clone may have checked out.
sync_worktree_tool() {
    local file="$1" name="$2" repo="$3" worktree_dir="$4" parent_name parent_dir aside_dir
    parent_name="$(tool_field "$file" worktree-of)"
    [ -n "$parent_name" ] || { warn "$name needs worktree-of — skipping"; return 1; }
    ensure_djaunt_repo "$repo" "$DJAUNT_SRC_DIR/$parent_name" || return 1
    parent_dir="$DJAUNT_REPO_DIR"
    git -C "$parent_dir" fetch --quiet origin || warn "$parent_name could not fetch — using its last origin/main"

    if [ -d "$worktree_dir/.git" ]; then
        git -C "$worktree_dir" fetch --quiet origin || true
        if has_unsaved_work "$worktree_dir" "origin/main" \
            || [ -n "$(git -C "$worktree_dir" log --branches --not --remotes --oneline)" ]; then
            warn "$name is a separate clone with unpushed or uncommitted work — push it, then rerun sync to make it a worktree"
            DJAUNT_REPO_DIR="$worktree_dir"
            return 0
        fi
        aside_dir="$(move_aside "$worktree_dir" old-clone)" || return 1
        ok "Moved the separate $name clone to $aside_dir to replace it with a worktree. Delete it once you are sure."
    fi

    # A recloned parent leaves the worktree pointing at a gitdir that no longer exists.
    if [ -f "$worktree_dir/.git" ] && ! git -C "$worktree_dir" rev-parse --git-dir >/dev/null 2>&1; then
        aside_dir="$(move_aside "$worktree_dir" orphaned)" || return 1
        warn "$name lost its link to $parent_name. Moved it to $aside_dir; copy any ledger edits from there, then delete it."
    fi

    if [ -f "$worktree_dir/.git" ]; then
        if has_unsaved_work "$worktree_dir" "origin/main"; then
            warn "$name has unpushed or uncommitted ledger work — leaving it as is"
        elif git -C "$worktree_dir" checkout --quiet --detach origin/main; then
            ok "$name at $(git -C "$worktree_dir" rev-parse --short HEAD) (detached worktree of $parent_name)"
        else
            warn "$name could not move to origin/main — using it as is"
        fi
    elif [ -e "$worktree_dir" ] && [ -n "$(ls -A "$worktree_dir")" ]; then
        warn "$worktree_dir exists but is not a git checkout — skipping $name"
        return 1
    else
        git -C "$parent_dir" worktree prune
        git -C "$parent_dir" worktree add --quiet --detach "$worktree_dir" origin/main \
            || { warn "Could not add the $name worktree — skipping"; return 1; }
        ok "Added $name as a detached worktree of $parent_name"
    fi
    DJAUNT_REPO_DIR="$worktree_dir"
}

# sync_tool <file> — read one tools/*.md file and install what it describes
sync_tool() {
    local file="$1" name repo platforms kind clone_name dir="" platform requirement
    name="$(tool_field "$file" name)"
    repo="$(tool_field "$file" repo)"
    platforms="$(tool_field "$file" platforms)"
    kind="$(tool_field "$file" kind)"
    clone_name="$(tool_field "$file" clone-name)"
    if [ -z "$name" ] || [ -z "$repo" ] || [ -z "$platforms" ] || [ -z "$kind" ]; then
        warn "$(basename "$file") is missing name, repo, platforms, or kind — skipping"
        return 0
    fi

    log "Setting up $name …"
    platform="$(uname -s | tr '[:upper:]' '[:lower:]')"
    ! $IS_WINDOWS || platform="windows"
    case " $platforms " in
        *" $platform "*) ;;
        *) warn "$name supports $platforms only — skipping"; return 0 ;;
    esac

    requirement="$(tool_platform_fields "$file" requires)"
    if [ -n "$requirement" ]; then
        ensure_prerequisite "$requirement" || true
        [ "$requirement" != "gh" ] || gh_is_signed_in || warn "gh is not signed in. Run: gh auth login"
    fi

    [ -z "$clone_name" ] || dir="$DJAUNT_SRC_DIR/$clone_name"
    if [ "$kind" = "worktree" ]; then
        sync_worktree_tool "$file" "$name" "$repo" "${dir:-$DJAUNT_SRC_DIR/$name}" || return 0
    else
        ensure_djaunt_repo "$repo" "$dir" || return 0
    fi
    case "$kind" in
        command) sync_command_tool "$file" "$name" ;;
        clone|worktree) ;;
        vsix)    sync_vsix_tool "$file" "$name" "$repo" ;;
        *)       warn "$name has unknown kind '$kind' — skipping" ;;
    esac
    sync_after_hook "$file" "$name"
    sync_agent_doc "$file" "$name"
}

# scripts/test-sync.sh sets DJAUNT_SYNC_SKIP_TOOLS=1 so a test run clones and installs nothing.
if [ "${DJAUNT_SYNC_SKIP_TOOLS:-}" = 1 ]; then
    warn "DJAUNT_SYNC_SKIP_TOOLS=1 — skipping companion tools"
else
    for tool_file in "$REPO_ROOT"/tools/*.md; do
        if [ -f "$tool_file" ] && [ "$(basename "$tool_file")" != "README.md" ]; then
            sync_tool "$tool_file"
        fi
    done
fi

echo ""
log "Summary: $COUNT_DOTAGENTS dotagents, $COUNT_EXTENSIONS extensions, $COUNT_SKILLS skills, $COUNT_AGENTS agents"
echo ""
log "Done. Your portable AI setup is live on this machine."
echo ""
echo "  Edit your config:    $REPO_ROOT/src/AGENTS.md"
echo "  Add/edit skills:     $REPO_ROOT/src/skills/djt-<name>/SKILL.md"
echo "  Add/edit agents:     $REPO_ROOT/src/agents/djt-<name>/AGENT.md"
echo "  Machine extensions:  $AGENTS_DIR/extensions/<name>.md"
echo ""
if $IS_WINDOWS; then
    echo "  Windows notes:"
    echo "    - Config files are copied (re-run sync after editing src/AGENTS.md)"
    echo "    - Skill dirs use NTFS junctions — edits to src/skills/ reflect live"
    echo ""
fi
echo "  Re-run sync.sh after pulling or making changes to this repo"
echo ""
echo "  Companion tools:     $REPO_ROOT/tools/README.md"
echo "    (share with an agent to install your preferred CLI tools)"
