---
name: djt-model-research
description: "Research which AI (Claude Code, Codex/GPT, Antigravity) and which model inside each does each job best, then propose dated, cited changes to the routing rules. Use when a routing row is due for a re-check (over 90 days old), when a new model ships, or when asked which AI or model to use for a job. /djt-model-research [job | ai | all]"
trigger: /djt-model-research
---

# /djt-model-research

Answer one question: **for each job, which AI and which model does it best, on the models this account actually has?**

The rules are two files: `model-routing.md` (job to AI and model) and `ai-roster.md` (role to subagent and model, per AI). Their source is `"$DJAUNT_SRC_DIR/djaunt-dot-agents/src/assets/"`. Sync copies them to `~/.agents/assets/`, and each sync overwrites those copies. Read and change the source files only. If `DJAUNT_SRC_DIR` is unset, stop and ask the user to set it. This skill proposes changes to both files. It never edits them without the user's yes.

## Arguments

- `job`: one job, a table row or a new job the user names ("PDF OCR", "SQL migrations").
- `ai`: `claude`, `codex`, or `antigravity`. Re-check every row that names it, plus its roster section.
- `all`: every row in both files. Default when no argument is given.
- Also add every job the user names in the request.

## Hard rules

- Never weaken a rule the user set. Routing never uses Claude models served through Antigravity. Claude work stays in Claude Code. A failed handoff falls back to the session doing the job itself. Wiring, tests, git, and verification stay with the session's own AI.
- Route only to models this account has (step 1). A strong model the account lacks goes in the report, never in a row.
- No invented numbers. Every score, date, and sample size comes from a source you opened this run. Every row cites a URL.
- Apply source rules from `reference.md` before you set a certainty.
- This repo is public. The report and the rows hold no company names, internal services, or account IDs.

## Workflow

1. **List the models this account has.** Commands per AI are in `reference.md` ("Model inventory"). Record each slug, and the date. If a CLI is missing, mark that AI "not installed" and skip its rows. Do not guess its models.
2. **Scope the jobs.** Read both rules files. Make the job list from the argument. For each row, note its Checked date. A row over 90 days old is in scope for `all` and for its AI.
3. **Research.** For each job, find the best AI, then the best model inside each AI. Compare within an AI too: Opus vs Sonnet vs Haiku, Astra vs Luna, each Hydrogen level. For each roster role, find the cheapest model that does the role well.
   - **Claude Code:** use the `deep-research` skill if it is installed. It coordinates research subagents. Give it the job list, the model inventory, and the source rules from `reference.md`. If it is not installed, spawn one `general-purpose` subagent per 3 to 4 jobs, each with web search and the same brief.
   - **Codex:** spawn research subagents with `spawn_agent`, on the researcher model from `ai-roster.md`. Each gets the same brief.
   - **Antigravity:** use the built-in `research` subagent with the same brief.
   - If you can't spawn subagents or the research tool fails, run the loop yourself: search, open each source, record the facts in the source table, then go to the next job. Never skip a job without saying so.
4. **Grade.** For each job, fill the source table (`reference.md`): URL, date, eval, sample size, whether the eval matches the job. Set certainty with the source rules. Two independent sources that agree are needed for Confirmed. A live test here counts as one.
5. **Draft the change.** Compare the findings to the current rows. Propose a change only when the evidence differs from the row, or the row is over 90 days old. A re-checked row with the same result gets a new Checked date and fresh evidence. Write the change as a unified diff against both files.
6. **Report.** Write the HTML report (Output). Show the diff in chat.
7. **Apply on yes.** Apply the diff only after the user says yes. Apply only the parts they approve. Apply it to the source files in `"$DJAUNT_SRC_DIR/djaunt-dot-agents/src/assets/"`, never to the `~/.agents/assets/` copies. Then, from `"$DJAUNT_SRC_DIR/djaunt-dot-agents"`, run `bash scripts/check-budget.sh`, then `bash scripts/sync.sh` to deploy the change.

Do not run a handoff or a benchmark of your own unless the user asks. A live test the user asks for counts as a source; record its prompt, date, and result.

## Output

Chat, 12 lines max:

1. One line per changed row: job, old AI and model, new AI and model, certainty.
2. Counts: `N jobs checked: c changed, s same, p left Possible. M models found.`
3. The unified diff for both files, in a fenced block.
4. One line: the report path, and "Apply? (yes / pick rows / no)".

Write the report to `.agents/output/research/model-routing-<YYYY-MM-DD>/report.html` under the current repo root. Use the home folder (`~/.agents/output/research/...`) when no repo is open. Before writing it, read `~/.agents/assets/html-output.md` and the report layout in `reference.md`.

## Re-check

`model-routing.md` tells the session to name this skill when a row's Checked date is over 90 days old. The row still routes until this skill runs and the user approves the change.
