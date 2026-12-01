---
name: djt-epic-tracker
description: "Start or update a live tracker page for a long feature or epic: one numbered card per ticket with what it does, how it's built, a stage track, PRs, who it waits on, and the next step. Use when asked for a tracker, status board, or 'where is everything' view of an epic. /djt-epic-tracker <EPIC-KEY> | update"
trigger: /djt-epic-tracker
---

# /djt-epic-tracker

Build a tracker page for an epic, then keep it current. The page is an Artifact. Its status lives in the Artifact's database, so an update changes rows and never republishes the page.

## Usage

```
/djt-epic-tracker PROJ-2922     # start a tracker for this epic
/djt-epic-tracker update        # refresh every row from tickets and PRs
```

Files in this directory:
- `template.html`: the page. It renders whatever the database holds. Never fork it per epic.

## Start

1. **Gather.** Read the epic. List only the user's own tickets in it, plus every PR for each one: number, repo, state, review state, and who it waits on. A teammate's PR shows up only as a prereq chip on the ticket that needs it.
2. **Ask** in one message only what you can't find: the one-line goal, and the implementation order if history doesn't show it.
3. **Page.** Copy `template.html` to `~/.agents/output/trackers/<epic-slug>.html`. Fill in the four placeholders: `{{EPIC_NAME}}`, `{{EPIC_KEY}}`, `{{EPIC_URL}}` and `{{EPIC_GOAL}}`. Change nothing else.
4. **Publish** with the Artifact tool: `capabilities: {db: {}}`, `icon: "checklist"`, and a one-sentence description. Load the `artifact-capabilities` skill first if this session hasn't.
5. **Seed** with one `ArtifactData` batch: every `items` row, plus `meta/page`.
6. **Verify** with one `ArtifactData` list of `items`. Check the count and the order.
7. **Remember.** Save a reference memory: the URL, the source path, the epic, and the rule "update the rows when a PR or ticket moves."
8. **Report** the link and one line per ticket. Say the page can't be rendered from here, so the user should flag anything that looks off.

## Data

`meta/page` holds `epicKey`, `epicUrl`, `epicName`, `epicGoal` and `updatedAt` (for example "Dec 1, 2026, afternoon").

Each row is `items/<ticket number>`:

| Field | Content |
|---|---|
| `order` | Implementation order, 1 to N. A new ticket goes at the end. |
| `key`, `jiraUrl` | Ticket key and its link. |
| `title` | Says what the ticket does, in plain words: "Switch a whole district to a new norm set", not the Jira summary. |
| `summary` | What it does: the feature, 1 to 2 sentences, for someone new to the epic. |
| `how` | How it's built: 2 to 3 sentences naming the real pieces (services, tables, scripts). |
| `stage` | 0 to 5: Plan, Build, Review, Merged, QA, Done. |
| `tone` | `you` (Tory's move), `wait` (someone else), `block` (stuck), `done`. Sets the color. |
| `pill` | The exact state: "Waiting on peer review", "Waiting on re-approval", "Blocked: stack not created", "Ready for QA". Never just "Waiting". |
| `status` | One line on where it stands now. |
| `prs` | `[{label, url, state}]`, for example `{label: "svc #645", state: "open · mergeable"}`. |
| `waitingOn` | Who, and for what. |
| `next` | The next concrete step. |
| `jiraStatus` | The ticket's status, as shown in Jira. |

Each `summary` and `how` reads standalone, in the house voice: short sentences, active voice, no hedging.

## Update

- After any push, review, merge, or ticket move on a tracked ticket, update its row in the same turn: one pinned `ArtifactData` `update` (or a `batch` for several), plus `meta/page.updatedAt`.
- `/djt-epic-tracker update` re-reads every ticket and PR, then writes one batch.
- Show current facts only. Overwrite stale text. Never append history.
- A design change goes into `template.html` here, then gets republished to each live tracker. Never edit one tracker's page by hand.

## Rules

- No student data, credentials, or customer details. Tickets and PRs only.
- The page is private until the user shares it. Say so if it's meant for others.
- Never move a ticket or merge a PR to make the tracker look better. The tracker reports. It does not act.
