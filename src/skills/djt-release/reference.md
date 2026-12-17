# /djt-release — reference

## State shape

`view.tsx` reads only these keys. Patch with `djt-hub patch <hub> --json @file`. The body is a list of `{path, value}`. Give every list item an `id` so later patches can address it (`plan.pre.items.p1.status`). A path segment can also be an array index (`plan.0.items.1.status`), but prefer ids: setting an item to `null` removes it and shifts every later index. A "path not found" on an id path means no item has that `id`; check `djt-hub show`.

| Key | Shape | Notes |
|---|---|---|
| `release` | `{name, phase, updated_at, window: {start, label}}` | `phase` is a `plan` id. `window.start` is ISO UTC; the header shows a T-minus countdown. Bump `updated_at` on every patch. |
| `room` | `[{kind, label, href, detail}]` | `kind`: `call`, `chat`, `ticket`, `doc`. Real names: the channel's name, the parent's key. |
| `roles` | `[{role, who}]` | Window lead, readiness reviewer, doer, validator, agent. |
| `work.parent` | `{key, href, title, state, note}` | |
| `work.waves` | `[{id, label, note, tasks: [Task]}]` | Wave order is release order. The view numbers tasks by wave (`2.1`); keep numbers out of titles. |
| `now` | `{turn, since, agent, next, waiting_on, last, ask}` | `turn`: `agent`, `you`, `external`. `ask` only when `turn` is `you`. |
| `plan` | `[{id, label, when, items: [PlanItem]}]` | Ids `pre`, `window`, `post`, `rollback`. |
| `monitors` | `[{id, label, source, status, value, expect, checked, interval_s, note, href}]` | `checked` older than 2× `interval_s` shows stale. |
| `signals` | `[{at, source, text, href, flag}]` | Newest first. `flag: true` for anything that touches the user's work. |
| `timeline` | `[{at, actor, text, tone}]` | Newest first. `actor`: `agent`, `you`, `external`. `tone`: `bad` or omitted. The view also lists the user's clicks from the hub's event history. |

**Task:** `{id, key, href, title, repo, env, from, to, owner, status, state, waits_on, gap, changes: [{key, href, title, state}]}`. `key` empty with a `gap` renders the missing-task row. `state` is the ticket's own status.

**PlanItem:** `{id, label, owner, status, detail, task}`. `owner`: `agent`, `you`, `external`. `task` is the deploy task key it belongs to.

**Status** (tasks, plan items, monitors): `pending`, `running`, `waiting` (user's turn), `blocked`, `done`, `failed`, `missing`, `skipped`. Rollback items stay `skipped` until used. Use `running` on one plan item at a time.

## Now panel asks

One ask at a time. After a click the panel locks until the ask changes. If the same ask id arrives twice, act on the first and ignore the rest. Every ask has `id`, `kind`, `title`, and optional `detail`, `steps` (list), `command` (copyable).

| `kind` | Extra fields | Emits | Agent does |
|---|---|---|---|
| `confirm` | `confirm_label` | `now.done {ask}` | Read-do hand step. Verify it yourself where possible, then advance. |
| `result` | | `now.result {ask, outcome, evidence, note}` | `outcome`: `pass`, `fail`, `skipped`. Check the evidence. If it contradicts the outcome, ask again. Echo what you recorded in `now.last`. Fail opens retry, rollback proposal, or stop. |
| `gate` | `approve_label`, `reject_label` | `now.gate {ask, decision, note}` | `approve` lets the named action run once. `reject` holds; ask what to change. |
| `choice` | `options` | `now.choice {ask, choice}` | Draft approvals, gap decisions, order questions. Put a draft's exact text in `detail`; line breaks are kept. |

The panel always has a free-text box: `now.message {text}`. Treat it as the user talking in chat.

Labels name the exact action: "Deploy web 2.4.1 to production", never "OK".

## Watcher catalog

Each watcher is a background poll the user can see, plus a `monitors` row. Pick intervals by how fast the thing changes.

| Watch | Source | Done when | Interval |
|---|---|---|---|
| Readiness review | Release channel posts, deploy task comments | Task approved | 30 min |
| Gap closed | Parent's children | A deploy task covers the repo | 30 min |
| Go signal | Release channel | Window lead calls go or names the next task | 1 min in the window |
| Shared repo deploys | Release channel, parent's children | Another team's deploy of a repo with the user's change finishes | 5 min in the window |
| Deploy landed | Live system version (stack tags, health endpoint, build info) | Live version equals the pin | 30 s |
| Validation | The check itself | Pass or fail recorded | per check |
| Post-release errors | Error tracker, logs, alerts channel | Monitoring period ends clean | 1 h |

A deploy job's success is not proof. Read the version from the running system.

## Design rules

The view follows a calm ops-dashboard brief. Keep these when changing it:

- Grey by default. Color appears only for abnormal states. `warn` (amber) means "the user must act" and nothing else. `info` (blue) means running or "affects your work". `bad` means failed, missing, or a stale watcher. `blocked` stays grey. `ok` is an icon or outline, never a fill.
- Every state has an icon and a text label. Color is never the only signal.
- The view sets `data-dj-theme="stone"` on its root, so the theme accent never matches `warn`.
- One animated element at most: the first running item in the current phase. Everything else is static.
- Mono only for keys, versions, SHAs, and commands. `tabular-nums` on the root.
- 1px borders, no shadows, 4px radii, Tailwind spacing scale only.
- Layout from `lg` up: header across the top; work items (8 cols) beside the sticky Now panel (4); plan (8) beside monitoring (4); timeline full width.
