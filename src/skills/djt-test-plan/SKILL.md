---
name: djt-test-plan
description: "Write a change-scoped manual test plan, with mitmweb fault-injection scripts when needed. Use for any request for test steps, QA steps, 'how do I test this', or a doer test plan. /djt-test-plan [target]"
trigger: /djt-test-plan
---

# /djt-test-plan

Write a manual test plan for **one change**. Generate mitmweb (mitmproxy) scripts for the hard-to-reach cases.

**Read `reference.md` (same directory) before Step 1.** It holds the principles, all 9 steps in detail, the artifact spec, the ticket plan format, the table rules, and the script conventions. This file holds only the routing and the gates.

**One plan, two forms.**

| Form | Reader | When | Lands in |
|---|---|---|---|
| **Artifact** | The author | Before review | An interactive artifact (links, copy buttons, result tracking) |
| **Markdown** | QA, no repo access | After the author confirms local testing | The ticket's Doer Test Plan field (else the PR or request source) |

The posted markdown is a handoff document. Before writing it, read `~/.agents/assets/handoff-documents.md`.

## Usage

```
/djt-test-plan                       # doer plan for the current branch/diff
/djt-test-plan PROJ-1615             # from a ticket
/djt-test-plan origin/develop..HEAD  # from a diff range
/djt-test-plan @path/to/spec.md      # from a spec/notes file
/djt-test-plan post                  # post the plan, after local testing is done
```

Work on whatever input is given. State what you could not determine. Never guess.

## Which step?

- **Write the artifact** — the default. Any ask to test the change yourself, "before review", or a bare `/djt-test-plan`.
- **Post the plan** — only when the user says local testing is done, or runs `/djt-test-plan post`.
- **Never both in one pass.** After the artifact, stop and wait.
- If unclear which step, ask.

## Gates

- Step 4 (environments and hosts) blocks Steps 5 and 6 when any case needs injection. Skip it when none does.
- Step 6 ends by publishing the artifact and stopping. Step 7 waits for the doer's result.
- Step 8 runs only after the doer confirms local validation.
- Scripts ship as heredoc blocks inside the plan. Never as repo files.
