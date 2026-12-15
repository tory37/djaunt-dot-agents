---
name: djt-qa-plan
description: "Write the ticket's QA plan (the Doer Test Plan field) for a tester who did not build the change but knows the systems: what changed, where it lives, how to trigger it, the data it needs, and the cases to check. Posts only on an explicit yes. Use at PR time, or for 'write the QA plan', 'doer test plan', 'QA steps for the ticket', or 'post the plan'. /djt-qa-plan [ticket | PR | diff range]"
trigger: /djt-qa-plan
---

# /djt-qa-plan

Write the **QA plan** for **one change**. It goes on the ticket's **Doer Test Plan** field.

**Read `reference.md` (same directory) before Step 1.** It holds the plan format, a worked example, and the posting mechanics. This file holds the routing and the gates.

The reader did not write the change. They know the systems: how to log in, how to use the AWS console and CLI and the admin tools, how to find a user with given properties. The plan tells them what changed, where it lives, how to trigger it, and what data to set up. It does not teach logins.

This plan is independent of the local plan (`/djt-test-plan`). Never wait on local testing to write or post it. Never copy the local artifact into it.

## Usage

```
/djt-qa-plan                         # current branch: its ticket and PR
/djt-qa-plan PROJ-1615               # from a ticket
/djt-qa-plan 1234                    # from a PR number or URL
/djt-qa-plan origin/develop..HEAD    # from a diff range
```

State what you could not determine. Never guess a host, table, log group, or screen name.

## Steps

1. **Gather.** Read the ticket (description, acceptance criteria, comments, and the current Doer Test Plan field) and the diff or PR. The ticket gives intent. The diff gives the services, Lambdas, tables, queues, log groups, and screens the change touches, and the conditions it keys off.
2. **Derive cases.** Change-scoped only: a case belongs if its outcome could change because of this change. Apply the scope, sequencing, and table rules in `~/.agents/skills/djt-test-plan/reference.md` (**Principles 1-3**, **Test plan table rules**).
3. **Draft** per **Plan format** in `reference.md`. Markdown, Tory's voice. Read `~/.agents/assets/handoff-documents.md` and `~/.agents/assets/voice.md` first.
4. **Show Tory the exact text.** One line names the destination: "Plan going to PROJ-1615, Doer Test Plan field." If the field has content, show it too and say the draft replaces it. One yes covers the text and the replacement. Stop and wait.
5. **Post only on an explicit yes.** Post per **Posting** in `reference.md`. If there is no ticket, or the post fails, use the fallback there.
6. **Summary.** One or two lines: where it landed, case count, any setup the tester may not be able to make.

## Rules

- **Setup is properties, never identities.** Write "a PILOT assignment with an activity in status `scoring`". Never a student, org, or user ID, a username, or a password.
- **Observable expectations.** Each `Expect` cell names what the tester sees: a screen state, a log line, a field value. When a command is the clearest check, put it in its own fenced block with the exact expected line or value.
- **No internals.** No root cause, repo paths, function names, or stack traces. Name services, Lambdas, log groups, tables, queues, and screens: those are where the tester looks.
- **Fault injection only as a last resort.** Add a mitmweb script only when a case cannot be reached any other way. Follow **Scripts section** and **mitmproxy script conventions** in `~/.agents/skills/djt-test-plan/reference.md`. Script hosts come from its **Step 4** (Principle 5): confirmed by the user or seen in the repo, never a guess. Each script is a self-contained heredoc in its own fenced block.
- **Ticket-posting rule applies.** Nothing goes on the ticket without Tory's yes on that exact text. Subagents never post.
