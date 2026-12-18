# djaunt-dot-agents — Working in This Repo

This is the portable AI agent config repo. It is **not** a product project — it is the source of truth for the global AI instructions and skills deployed to all AI tools on this machine. Edit here; sync to propagate.

## Public repo — scrub before every commit and push

This repo is public on GitHub. Nothing company-specific goes in it: no employer, coworker, or customer names, no internal service, ticket, environment, or field names, no account IDs, and no company skills, agents, or examples. Examples use generic names (`PROJ-1234`, `staging`, `production`, "a teammate"). Company material lives in `~/.agents/extensions/` or the company's own repo.

Before every commit, and again before every push:

1. `git status --short` — no untracked company files in the tree. Never `git add -A` here; add files by name.
2. Read the outgoing change in full: `git diff --cached` before a commit, `git log -p origin/main..HEAD` before a push. Commit messages count.
3. Run the term check. It must print nothing:
   ```bash
   git log -p origin/main..HEAD | grep -n -i -w -F -f ~/.agents/private-terms.txt
   ```
   `~/.agents/private-terms.txt` is a local list, one term per line, kept outside this repo. Never commit it. If it is missing, stop and ask for it.
4. A match means rewrite and re-check before pushing. If company content was already pushed, tell the user, then scrub the whole history (`git filter-repo --replace-text`) and force-push, on their go.

## Directory structure

```
src/
  AGENTS.md        — Global AI instructions (deployed → ~/.agents/AGENTS.md, then with a per-AI header from assets/ai-identity/ → ~/.claude/CLAUDE.md, ~/.codex/AGENTS.md, ~/.gemini/GEMINI.md)
  skills/          — Shared skills (deployed → ~/.agents/skills/ → ~/.claude/skills/; Codex and Antigravity read ~/.agents/skills)
  agents/          — Subagents (deployed → ~/.claude/agents/<name>.md, ~/.codex/agents/<name>.toml, ~/.gemini/config/agents/<name>.md)
  claude-settings.json — Owned keys (e.g. spinnerVerbs) merged into ~/.claude/settings.json by sync; other keys untouched
scripts/
  sync.sh          — Deploys src/ to the active toolchain on this machine
tools/             — One file per outside dependency (companion repos, CLI tools). sync.sh reads these to install.
README.md          — Human-facing docs
```

## How to make changes

- **Edit global AI instructions:** `src/AGENTS.md` — re-run sync after saving
- **Edit a skill:** `src/skills/<name>/SKILL.md` — live for every AI immediately
- **Edit an agent:** `src/agents/<name>/AGENT.md` — live for Claude Code; re-run sync for Codex and Antigravity
- **Add a skill:** create `src/skills/<name>/SKILL.md` — re-run sync
- **Add an agent:** create `src/agents/<name>/AGENT.md` — re-run sync
- **Skill or agent?** Skill = runs in the main session, talks to the user, holds the gates. Agent = isolated, read-heavy job that returns a report; a skill spawns it.

```bash
bash scripts/sync.sh
```

## Budgets

`src/AGENTS.md` max 5,000 tokens. Each `SKILL.md` and `AGENT.md` max 2,500. Overflow goes in `reference.md` beside it. `bash scripts/check-budget.sh` checks; `sync.sh` runs it and aborts on failure.

## Output

Files produced while working on this repo (plans, analysis, session snapshots) go in `.agents/output/` with the appropriate subfolder:

```
.agents/output/
  features/<name>/plan.md
  bugs/<name>/fix-plan.md
  techdebt/<name>/plan.md
  research/<topic>-<date>.md
  sessions/<slug>.md
```

## Rules

- Never manually edit deployed files in `~/.claude/`, `~/.codex/`, `~/.gemini/` — always edit `src/` and sync
- Never commit machine-specific extensions (those live in `~/.agents/extensions/` only)
- Skills in `src/skills/` and agents in `src/agents/` are loaded by all supported tools — keep them tool-agnostic
- `djt-work` and `djt-work-deep` share one flow. `djt-work-deep` adds only the teaching layer and points at `djt-work` steps by number. A change to the flow, gates, or step numbers in either skill must be made in both in the same commit. Then reread both and confirm every "djt-work step N" still names the right step.
