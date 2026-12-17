---
name: djt-release
description: "Run a production release from a live command-center hub: room links, the work items in release order, one Now panel for every agent-human turn, phase plans, watchers, and a timeline. The agent prepares, deploys, and validates as much as it can; the user answers, approves, and does the hand steps. Use when asked to get ready for a release, set up the release hub, or run a release window. /djt-release [parent release ticket | release channel] | resume"
trigger: /djt-release
---

# /djt-release

Drive a release from setup to close-out on one live djt-hub page. The goal is the smoothest release the agent can run: it documents and does every step it can, and asks the user only for decisions, approvals, and hand steps.

## Usage

```
/djt-release PROJ-1234          # set up the hub for this parent release
/djt-release <channel link>     # find the parent and the room from the release channel
/djt-release resume             # reopen the hub and pick up where it left off
```

Files in this directory:
- `view.tsx`: the page. It renders whatever the hub state holds. Never fork it per release.
- `reference.md`: the state shape, the Now panel events, the watcher catalog, and the design rules. Read it before the first patch.

Before the first `djt-hub up` of a session, read `~/.agents/assets/djt-hub.md`.

## Terms

The skill is tool-neutral. Map each term to what the user's company uses.

| Term | Means |
|---|---|
| Release channel | The chat channel for this release window. |
| Video call | The meeting link for the window. |
| Parent release | The ticket that groups the whole window. |
| Deploy task | One child of the parent: one repo or system deployed, with steps, version, validation, and rollback. |
| Change | A ticket of the user's that ships inside a deploy task. |
| Readiness review | Whoever approves deploy tasks before the window. |

## Setup

1. **Gather.** Read the release channel: pinned call link, parent release, window time, and the latest readiness posts. Read the parent and every deploy task under it. Find the user's changes that ship (the "ready to ship" status or the release's version). Map each change to its repo, then to the deploy task that covers that repo.
   - List only the user's changes and deploy tasks. Another team's task shows up only when it deploys a repo holding one of the user's changes.
   - A change with no deploy task for its repo is a gap. Record it on the work item with a plain note. Never create the task on your own.
   - From each deploy task, take the steps, version pins (from → to), validation, rollback, and owner. The hub shows facts from these sources, never guesses.
   - Run the coverage proof below before you call any change covered.
2. **Start the hub.** Run `djt-hub up release-<yyyy-mm-dd> --title "<Release name>"` in the background. In the same turn, arm a `Monitor` on its output filtered to `"source":"user"`. A background task alone never wakes you, so without the monitor every click and message is lost. Re-arm the monitor each time it expires.
3. **Load the view.** Copy `view.tsx` over the hub's `view_path`. Patch the full state in one call (see `reference.md`). Check `djt-hub show` for `view_error: null`.
4. **Check it.** Screenshot the page at 1600px wide (Playwright or headless Chrome) and read the image. Fix layout problems before you show it.
5. **Plan gate.** The first Now ask is a `gate`: "Approve this plan". It lists the waves, the phases, and what the agent will do alone. Nothing runs before the user approves.
6. **Remember.** Save a memory with the hub id, the parent, the channel, and the restart command.
7. **Report** the URL and one line per gap.

## Coverage proof

A deploy task that names a change does not prove the change ships. Before you call a change covered, and again at every "are we ready" check:

1. **List fresh.** Re-list every child of the parent and run a text search for the change key. A task created after your last look still counts. Never answer from memory.
2. **Prove the commit is in the artifact.** Find every merge commit of the change, one per repo or PR. `git fetch` first. Check that the exact ref each task deploys contains it: the release branch, tag, or build SHA (`git merge-base --is-ancestor <commit> <ref>`). A release branch built by cherry-pick or rebase has new SHAs, so when the ancestor check fails, match by patch (`git cherry <ref> <commit>`) or by key (`git log <ref> --grep <key>`). Read the task's "not included" list too. A key that appears only there means the change does not ship.
3. **Follow riders.** When a change rides another team's task, its fate follows that task. Watch the task for cancel or rescope, and tell the user when it moves.
4. **Check the card.** Every shipping change has the release version and complete release notes. A non-shipping change that carries the release version is a finding: tell the user, and clear it only on their yes.
5. **Report per change:** ships (task, ref, commit) or does not ship (why). "Covered" with no ref is not an answer.

Pre-window readiness for each deploy task also means:
- The build exists and the exact version is pinned on the task. An empty version input that resolves to a different tag is a failed check.
- Each approval gate has an approver who is in the required group and is not the doer. Check group membership in the source system; never assume it.
- Release PRs are merged before the window when the process allows it. Check every merge requirement early (checks, approvals, resolved review threads).
- Each window step on the page carries the exact command or click path, so the window is buttons only.

## Drive

Each step is one loop:

1. Re-read live state before you act: the ticket, the deploy status, the channel. Read comment lists newest first, in full; a tool that returns one comment may return the oldest. After any pause, never repeat a side effect that already happened.
2. Update the page first: the plan item status, `now`, the monitors, and a timeline entry. Then act.
3. When the user is needed, set `now.turn: "you"` and one `ask`. Exactly one ask at a time.
4. On a click event, do the work it asks for, record the result, and move `now` to the next step.

The Now panel is never blank. It always says what the agent is doing, what is next, and whose turn it is.

## Phases

- **Pre-window:** close every gap; make each deploy task pass the readiness review (self-check with the rubric when one exists); set release versions on the changes; confirm the build for each version pin is green; write the validation steps.
- **Window:** follow the window lead's order. Deploy only on the user's go, one target at a time. After each deploy, confirm the landed version from the live system, not the deploy job's log. Then validate.
- **Post-window:** post proof (drafted first) to each deploy task; move tickets the way the user's process wants; watch the monitoring targets for the stated period.
- **Rollback:** stays on standby with the exact target per deploy task. Propose it on a failed validation; run it only on the user's go.

## Monitoring

Every watch is a visible background task and a row in `monitors`, with source, last checked, and poll interval. Watch at least:
- the readiness review for each of the user's deploy tasks;
- the release channel for "go", for order changes, and for other teams deploying a repo that holds the user's changes;
- each deploy until the live version matches the pin;
- each validation result.

Wake the user only for their turn, a failure, or a missed timeout. Put everything else in `signals` and the timeline.

## Rules

- The agent prepares gates and never approves them. Production deploys, rollbacks, and anything irreversible need the user's explicit go each time.
- Chat posts and ticket comments are drafts. Show the exact text in a `choice` ask and post only on yes.
- The timeline is the record. Write it first. Posts and comments are built from it.
- Show current facts only. Overwrite stale text. A change that is not shipping never appears on the page.
- No credentials, personal data, or customer details on the page.
- Never edit `view.tsx` for one release. A design change goes into this skill's `view.tsx`, then gets copied to the live hub.
