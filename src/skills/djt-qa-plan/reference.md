# /djt-qa-plan — Reference

Full rules for `SKILL.md`. Read this before Step 1.

The case table, scope, and script rules live in `~/.agents/skills/djt-test-plan/reference.md`. This file adds only what differs for the ticket plan.

---

## Reader

A tester or agent who did not build the change. Assume they:

- know the systems and the environments (for example staging and production),
- can log in, use the AWS console and CLI, and use the admin tools,
- can find or set up a user, assignment, or org with given properties.

Assume they do not know the change, the code, or which part of the platform it touches. The plan fills that gap and nothing else.

---

## Plan format

A **handoff document**: markdown, never HTML. Tory's voice: blunt, plain, no fluff. Sections in this order, nothing else:

1. **Heading** — one line: the change under test, linked to the ticket or PR.
2. **What changed** — one to three plain sentences: the behavior a tester can see now, and what it was before when that helps. No root cause.
3. **Where it lives** — a short bullet list. The services, Lambdas, log groups, tables, queues, and UI screens the change touches, and the environment(s) to test in. Name each the way it shows up in the AWS console or the app. Only names you can see in the diff, the repo's infra config, or the ticket (Principle 5 of the local plan). Ask when a name is not discoverable.
4. **Setup** — the data and config the cases need, stated as properties. One bullet per precondition. Say which env. Say if a proxy is needed.
5. **Cases** — the `# | Do | Expect` table, per **Test plan table rules** in the local plan reference. The `Do` cell says how to trigger the behavior: the click path, the API call, the job to run, the message to send. The `Expect` cell is observable.
6. **Verify commands** — only when a command is the clearest check. One fenced block per command, titled with its case number, followed by the exact expected line or value.
7. **Notes** — short bullets: known behavior that looks like a bug ("expected, tracked on `<TICKET>`, not a regression"), rows that need setup the tester may not have (skippable), and what is out of scope (for example, "the report side ships in PROJ-1620; don't test it here").
8. **Scripts** — only when a case needs fault injection. Self-contained heredocs per the local plan reference.

Length budget: shorter than the change deserves. A small diff gets a heading, two sentences, a few location bullets, a setup list, one table, and a few notes.

### Setup: properties, not identities

| Write | Never write |
|---|---|
| A student in a school with a PILOT license, grade 2 | `student 8f3c…`, `test-student-14` |
| A PILOT assignment with an activity in status `scoring` | `assignment 1b2e…` |
| A district with a given license flag set to true | `org 4411`, the district's name |
| Admin access to the license tool | usernames, passwords, tokens |

Activity, story, and item IDs are not personal, but they are tied to one tester's data. Leave them out. State the property that makes a record fit.

### Verify commands

Use a command when the result is not visible in a UI, or the UI is slower to reach. Write it fully, with real names (log group, table, queue). Leave only the tester's own record ID as a named variable, set once at the top of the block. State the exact expected output.

**Case 3 — check the stored status**
```bash
ACTIVITY_ID=<the activity from case 2>
aws dynamodb get-item --table-name <real table name> \
  --key "{\"activityId\":{\"S\":\"$ACTIVITY_ID\"}}" \
  --query 'Item.status.S' --output text
```
Expect: `scored`

A record ID the tester picks is the one allowed placeholder. Every other value is filled in.

---

## Worked example

A backend change: the scoring Lambda now skips activities on PILOT assignments instead of failing them.

> ## QA plan — [PROJ-1615](https://example.invalid/browse/PROJ-1615)
>
> PILOT activities no longer go to the scoring worker. Before, they failed there and sat in `scoring`. Now they finish as `completed` with no score, which is correct for PILOT.
>
> **Where it lives**
>
> - Scoring worker Lambda: `staging-scoring-worker`, log group `/aws/lambda/staging-scoring-worker`
> - Activity status: the student's activity list in the admin tool
> - Env: staging
>
> **Setup**
>
> - A student with a PILOT assignment they have not started
> - A student with a STANDARD assignment they have not started (control)
>
> | # | Do | Expect |
> |---|---|---|
> | 1 | Complete the PILOT assignment as the student. | Within a few minutes, each activity shows `completed`, no score. Nothing stuck in `scoring`. |
> | 2 | Find case 1's activity in the Lambda log group. | One line `Skipping PILOT activity`, no error. |
> | 3 | Complete the STANDARD assignment. | Activities score as before. |
>
> Notes
>
> - The educator dashboard still shows PILOT as "in progress". Expected, tracked on PROJ-3170, not a regression.
> - Out of scope: PILOT activities already stuck in `scoring`. A data fixer on PROJ-3171 handles those.

No root cause, no repo paths, no IDs. The tester knows where to look and what to set up.

---

## Posting

Destination, strongest signal first:

1. A ticket the user named, or the ticket in the branch name (`PROJ-####`).
2. The ticket linked from the PR.
3. No ticket: a PR comment (`gh pr comment`).
4. Neither: write `.agents/output/<type>/<slug>/qa-test-plan.md` and say so.

When two candidates disagree, ask. Post to exactly one place.

Jira mechanics:

- The field is **Doer Test Plan**. Look the field up by name in the issue's edit metadata.
- Read the field before writing. If it has content, show it and ask before replacing.
- Set it with the Jira tool available (MCP or CLI). Pass the markdown string; the tool converts it to ADF. Write links as `[text](url)`.
- Read the field back once. Check that links, the table, and code blocks rendered. If they did not, say what broke.
- If the post fails, write the fallback file above and say why. Do not retry silently.

The posted plan is the only copy. No local copy unless the post failed or there is no ticket or PR.
