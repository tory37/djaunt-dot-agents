# djaunt-dot-agents

Your portable AI agent setup. Clone this repo on any machine, run one script, and your AI tools (Claude Code, Gemini CLI) are configured with a shared system prompt, shared skills, shared subagents, and machine-specific extensions.

## Supported agents

| Agent | Status |
|-------|--------|
| [Claude Code](https://claude.ai/code) | Supported |
| [Gemini CLI](https://github.com/google-gemini/gemini-cli) | Supported |

Other AI tools are not supported.

## What's in this repo

```
CLAUDE.md          — Context for Claude Code when working in this repo
AGENTS.md          — Context for other agents (Codex, etc.) when working in this repo
GEMINI.md          — Context for Gemini CLI when working in this repo
src/
  AGENTS.md        — The shared system prompt / global instructions (deployed to all tools)
  assets/          — Reference files the instructions point to (copied to ~/.agents/assets/)
  claude-settings.json — Owned keys merged into ~/.claude/settings.json by sync
  statusline-command.sh — Claude Code status line (installed to ~/.claude/)
  skills/          — Shared skills (slash commands for Claude, inlined into Gemini)
    djt-work/
      SKILL.md     — Claude Code loads this
      gemini.meta  — Gemini-specific trigger/notes (invisible to Claude)
    djt-harness/   — Shared layer for djt-work and djt-work-deep (not a slash command)
  agents/          — Subagents that skills spawn (Claude subagents, inlined into Gemini)
    djt-code-reviewer/
      AGENT.md     — Claude Code loads this as ~/.claude/agents/djt-code-reviewer.md
      gemini.meta  — Gemini-specific trigger/notes (invisible to Claude)
scripts/
  sync.sh          — The install/refresh script
  check-budget.sh  — Token budget check for AGENTS.md, each SKILL.md, and each AGENT.md (sync runs it)
  move-repo.sh     — Moves a repo and carries its Claude memory, history, worktrees, and venvs (dry run by default)
tools/             — One file per outside dependency. sync.sh reads these to install them.
```

## Skills

| Skill | What it does |
|---|---|
| [`djt-work`](src/skills/djt-work/) | Workflow for a feature, bug, or refactor. Phases, tests, user gate, commit. |
| [`djt-work-deep`](src/skills/djt-work-deep/) | The `djt-work` flow with a teaching layer. |
| [`djt-test-plan`](src/skills/djt-test-plan/) | Local, change-scoped test plan, run before review. The agent runs every row it can; the author does only the hand checks. Interactive artifact with result tracking. Generates mitmweb fault-injection scripts. |
| [`djt-qa-plan`](src/skills/djt-qa-plan/) | The ticket's QA plan (Doer Test Plan field) for a tester who did not build the change: what changed, where it lives, how to trigger it, setup as properties. Written at PR time. Posts only on an explicit yes. |
| [`djt-frontend-design`](src/skills/djt-frontend-design/) | UI design and build. Declares design reasoning before code. Bans the default AI look. |
| [`djt-handoff`](src/skills/djt-handoff/) | Sends a job another model does better (UI, visual design, 3D) to that model in its own worktree, then reviews the draft. Falls back to the agent when the model is not available. Routing table: `src/assets/model-routing.md`. |
| [`djt-code-review`](src/skills/djt-code-review/) | Code review of a diff, branch, range, or PR. Finder agent, then a fresh verifier agent. SHIP / SHIP WITH NITS / CHANGES REQUESTED / BLOCK. Never posts. |
| [`djt-confidence`](src/skills/djt-confidence/) | Does a change meet its ticket. Maps each requirement to evidence. Yes or no, plus open questions. |
| [`djt-epic-tracker`](src/skills/djt-epic-tracker/) | Live tracker page for an epic. One card per ticket: what it does, how it's built, stage, PRs, who it waits on. Status lives in the page's database. |
| [`djt-release`](src/skills/djt-release/) | Runs a production release from a live djt-hub command center: room links, work items in release order, one Now panel for every agent-user turn, phase plans, watchers, timeline. The agent does every step it can; the user approves and does the hand steps. |
| [`djt-connect`](src/skills/djt-connect/) | Connects this session to a peer session that has needed context. Sends a self-contained brief, wakes the peer, and trades messages until done. No round cap; stops on stalls, loops, drift, deadlock, or a needed human. Native messaging for Claude, a file inbox for Gemini. |
| [`djt-ai-news`](src/skills/djt-ai-news/) | Quick morning brief of AI news since the last workday. At most 8 dated, linked one-liners. Prints in chat. |
| [`djt-close-out`](src/skills/djt-close-out/) | Updates the private career ledger from a finished session: new skills, level changes, sanitized evidence. Most runs end in no change. Runs only when typed. |

## Agents

A skill runs in the main session. It talks to you and holds the gates. An agent is an isolated job that returns a report. A skill or the Orchestrator spawns it.

| Agent | What it does | Used by |
|---|---|---|
| [`djt-code-reviewer`](src/agents/djt-code-reviewer/) | Finder pass. Reads the diff and its callers. Returns cited candidate findings. | `djt-code-review` |
| [`djt-review-verifier`](src/agents/djt-review-verifier/) | Verify pass, fresh context. Re-opens each cited line. Keeps, drops, or re-tags each finding. | `djt-code-review` |
| [`djt-confidence-auditor`](src/agents/djt-confidence-auditor/) | Grades every ticket requirement with cited evidence. Returns the table, not the verdict. | `djt-confidence` |
| [`djt-runner`](src/agents/djt-runner/) | Runs installs, tests, builds, logs, deploy status, and data queries on Sonnet. Returns commands, result, and counts. Never edits code. | `AGENTS.md` Orchestrator |

### djt-work vs djt-work-deep

Both skills run the same flow and the same gates. Both hold the same correctness bar: the repo's own lints pass, and each design choice cites an official source.

`djt-work-deep` adds a learning layer:

- **Recon** — a first pass over the codebase before the plan.
- **Micro-phases** — smaller phases than `djt-work`.
- **A cited brief per phase** — an HTML page that teaches what changed and why.

A change to the flow, gates, or step numbers goes into both skills in the same commit.

### The harness

[`src/skills/djt-harness/`](src/skills/djt-harness/) is a shared layer for both work skills. It has no `SKILL.md`, so it is not a slash command.

- [`citations.md`](src/skills/djt-harness/citations.md) — evidence rules. Every design choice cites a source.
- [`stacks/`](src/skills/djt-harness/stacks/) — one file per stack (`react`, `js-ts`, `python`, `html-css`, `aws`). Each says how to detect the stack and find the repo's lint commands.
- [`scripts/docs-mcp`](src/skills/djt-harness/scripts/docs-mcp) — queries a remote MCP docs server (AWS, MDN) without registering it. No accounts needed.

The skills load each file just in time: `citations.md` before the plan, a stack file only at the step that names it.

## Outside dependencies

[`tools/README.md`](tools/README.md) lists every dependency outside this repo: companion repos that sync installs, and rule packs that sync only clones. It also gives the tool file format.

## How it works

```
djaunt-dot-agents/
  src/AGENTS.md  ──(copy)──▶  ~/.agents/AGENTS.md  ──(symlink)──▶  ~/.claude/CLAUDE.md
  src/skills/    ──(symlink)─▶ ~/.agents/skills/   ──(symlink)──▶  ~/.claude/skills/
  src/agents/    ──(symlink)─▶ ~/.agents/agents/   ──(per-file)──▶  ~/.claude/agents/<name>.md
                                    │
                                    └──(assembled)──▶  ~/.gemini/GEMINI.md
                                                       (AGENTS.md + all skills and agents inlined)
  src/assets/    ──(copy)──▶  ~/.agents/assets/
  tools/*.md     ──(clone/install)──▶  companion repos under $DJAUNT_SRC_DIR
```

**Claude Code** gets skills natively — `~/.claude/skills/` is a symlink chain back to the repo, so edits are live immediately.

**Claude Code agents** — `~/.claude/agents/` also holds other repos' agents, so sync links one file per agent (`<name>/AGENT.md` → `<name>.md`). It skips a name it does not own and prunes only its own stale links. Re-run sync after adding or removing an agent; edits to an existing `AGENT.md` are live.

**Gemini CLI** has no native skill system. Instead, `sync.sh` assembles `~/.gemini/GEMINI.md` by taking `AGENTS.md` and inlining every skill after it, with natural-language trigger instructions. When you type `/djt-work` in Gemini, it reads the trigger from the inlined skill and follows the workflow. Re-run `sync.sh` after adding or editing skills to rebuild `GEMINI.md`.

Gemini has no subagents either. Agents inline after the skills under a `# AGENTS` header, and a skill's `gemini.meta` tells Gemini to run the agent's steps itself. The header is written only when at least one agent qualifies.

Gemini gets only folders that have both `SKILL.md` (or `AGENT.md`) and `gemini.meta`. A `reference.md` beside it is appended after the body.

Before it deploys anything, `sync.sh` runs `scripts/check-budget.sh`. It aborts if `src/AGENTS.md`, a `SKILL.md`, or an `AGENT.md` is over budget.

### The gemini.meta file

Each skill and agent folder contains a `gemini.meta` file with Gemini-specific metadata that `sync.sh` uses when assembling `GEMINI.md`. Claude Code never loads this file, so it costs zero context.

```
trigger: When the user types /djt-work or asks to build a feature, fix a bug, or refactor, ...
notes:   File argument: instead of @path syntax, provide the path as plain text.
```

- `trigger` — the natural-language "when to use this" line prepended before the skill body in GEMINI.md
- `notes` — optional Gemini-specific caveat rendered as a blockquote (omit the line if not needed)

### Company-specific content stays out of this repo

This repo is public. Nothing tied to an employer goes in it: no company, coworker, or customer names, no internal service, ticket, or environment names, no field IDs, and no company skills or agents. Examples use generic names. Company material goes in `~/.agents/extensions/` (below) or in the company's own repo. `sync.sh` links each skill into `~/.claude/skills` one at a time, so a company installer that writes there never writes into this repo.

### Machine-specific extensions

Drop `.md` files in `~/.agents/extensions/` on any machine. The script detects them and injects `@<path>` references into the local `~/.agents/AGENTS.md`, replacing the `PROJECT_EXTENSIONS_PLACEHOLDER` comment.

Example: `~/.agents/extensions/work.md` might contain your company's coding standards, internal tool references, or anything else that belongs on your work laptop but not your personal machine.

## Getting started on a new machine

`DJAUNT_SRC_DIR` names the folder that holds this repo and its companions, side by side. It is required. Sync stops before it deploys anything when it is unset. Pick any folder on any drive. Other repos live in kebab-case category folders beside it, such as `src/web-apps` and `src/games` next to `src/djaunt-projects`. To move a repo into a category, run `scripts/move-repo.sh`. It carries the repo's agent state along.

```bash
# 1. Set DJAUNT_SRC_DIR to any folder, then open a new terminal
echo 'export DJAUNT_SRC_DIR="$HOME/src"' >> ~/.zshrc    # macOS (zsh)
echo 'export DJAUNT_SRC_DIR="$HOME/src"' >> ~/.bashrc   # Linux (bash)
# Windows: run this in PowerShell, restart open apps (terminal, VS Code), then run the rest in Git Bash:
#   [Environment]::SetEnvironmentVariable('DJAUNT_SRC_DIR', 'C:/src', 'User')

# 2. Clone the repo into it
git clone https://github.com/tory37/djaunt-dot-agents.git "$DJAUNT_SRC_DIR/djaunt-dot-agents"
cd "$DJAUNT_SRC_DIR/djaunt-dot-agents"

# 3. (Optional) Add machine-specific extensions before syncing
mkdir -p ~/.agents/extensions
# e.g.: cp ~/my-work-context.md ~/.agents/extensions/work.md

# 4. Run the sync script
bash scripts/sync.sh
```

For scheduled syncs, cron does not load your shell profile. Set the variable in the crontab line:

```
0 * * * * DJAUNT_SRC_DIR=/path/to/src bash /path/to/src/djaunt-dot-agents/scripts/cron-sync.sh
```

The script creates `~/.agents/`, wires up Claude Code and Gemini CLI, injects extensions, and installs the tools in `tools/`. It skips Claude Code or Gemini CLI when its config folder (`~/.claude`, `~/.gemini`) is missing.

## Keeping it up to date

```bash
cd "$DJAUNT_SRC_DIR/djaunt-dot-agents"
git pull
bash scripts/sync.sh
```

## Editing your setup

| What you want to change | Where to edit | Needs re-sync? |
|---|---|---|
| Global AI instructions | `src/AGENTS.md` | Yes |
| Skill workflow (all tools) | `src/skills/<name>/SKILL.md` | Claude: no — Gemini: yes |
| Gemini trigger / notes for a skill | `src/skills/<name>/gemini.meta` | Yes |
| Agent (add or edit) | `src/agents/<name>/AGENT.md` + `gemini.meta` | Add: yes — Edit: Claude no, Gemini yes |
| Shared layer for the work skills | `src/skills/djt-harness/` | No (symlinked) |
| Reference assets | `src/assets/<name>.md` | Yes |
| Claude Code settings keys | `src/claude-settings.json` | Yes |
| Outside dependency | `tools/<name>.md` | Yes |
| Machine-specific context | `~/.agents/extensions/<name>.md` | Yes |

## Context compaction

Claude's `/compact` and Gemini's `/compress` take free-text steering, but neither auto-applies a saved rule. Paste this as the argument each time:

```text
Compact aggressively. Drop: file contents, code snippets, resolved debugging steps, dead-end exploration, prior conversational turns. Keep: a 1-2 sentence summary of the overarching feature/mission, what phase just finished and the specific objective for the next phase, file paths as pointers only (do not re-summarize their contents), and any open question blocking the next step.
```

## Extensions folder structure

```
~/.agents/
  extensions/
    work.md        ─ injected on your work laptop
    personal.md    ─ injected on your personal machine
    homelab.md     ─ injected on your home server
```

These files live only on the machine where they're relevant and are never committed to this repo.
