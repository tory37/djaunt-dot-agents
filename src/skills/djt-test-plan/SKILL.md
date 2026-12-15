---
name: djt-test-plan
description: "Write and run the author's local, change-scoped test plan as an interactive artifact, with mitmweb fault-injection scripts when needed. The agent runs every row it can; the author does only the hand checks. Never posted. Use for 'how do I test this', local test steps, or checks before review. For the ticket's QA plan, test steps for QA, or posting a plan, use /djt-qa-plan. /djt-test-plan [target]"
trigger: /djt-test-plan
---

# /djt-test-plan

Write the **local test plan** for **one change**, then run it before review. The agent runs every row it can. The author does only the hand checks. Generate mitmweb (mitmproxy) scripts for the hard-to-reach cases.

**Read `reference.md` (same directory) before Step 1.** It holds the principles, all steps in detail, the artifact spec, the table rules, and the script conventions. This file holds only the routing and the gates.

This plan stays with the author. It is never posted. The ticket's QA plan (the Doer Test Plan field) is a separate plan: `/djt-qa-plan`. The two are independent. Neither waits on the other.

## Usage

```
/djt-test-plan                       # local plan for the current branch/diff
/djt-test-plan PROJ-1615             # from a ticket
/djt-test-plan origin/develop..HEAD  # from a diff range
/djt-test-plan @path/to/spec.md      # from a spec/notes file
```

Work on whatever input is given. State what you could not determine. Never guess.

## Output

An interactive artifact: links, copy buttons, local run commands, Pass / Fail / Skip tracking, and **Copy results**. Source file: `.agents/output/<type>/<slug>/local-test-plan.html`. Your own test accounts, student IDs, and org IDs are fine here.

## Gates

- Step 4 (environments and hosts) blocks Steps 5 and 6 when any case needs injection. Skip it when none does.
- Step 7 runs every agent-run row and records the result in the artifact. Stop for the author only when hand checks remain, or when a row fails with no clear fix.
- Under `/djt-work`, the hand checks join the phase's hand checks list. Do not stop per phase.
- Scripts ship as heredoc blocks inside the plan. Never as repo files.
- If the user asks for the ticket's QA plan, or to post a plan, run `/djt-qa-plan` instead.
