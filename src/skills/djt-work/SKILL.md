---
name: djt-work
description: "Run the phased engineering workflow (plan, implement, verify, commit gates) for a feature, bug, or refactor. Use for any non-trivial build or fix. /djt-work [feature|bug|refactor] [@path/to/spec.md]"
trigger: /djt-work
---

# /djt-work

One workflow for features, bugs, and refactors. Phases, tests, user gate, commit.

## Usage

```
/djt-work                           # agent asks what the work is
/djt-work bug @path/to/issue.md     # type + context file
/djt-work @path/to/spec.md          # agent infers the type
```

## Setup

- State a tool-call budget per phase before starting it. Max 2 subagents at once. See **Budgets** in AGENTS.md.
- Before writing code, read `~/.agents/assets/code-clarity.md`.
- Harness: `~/.agents/skills/djt-harness/`. Read `citations.md` before the plan. Load a stack file only at the step that names it.
- Bug: before the problem statement, read `~/.agents/assets/problem-statement.md`. Before any diagnosis, read `~/.agents/assets/root-cause.md`.

## Type differences

| | feature | bug | refactor |
|---|---|---|---|
| Output dir | `features/<name>/plan.html` | `bugs/<name>/fix-plan.html` | `techdebt/<name>/plan.html` |
| Badge | `badge-feature` | `badge-bug` | `badge-techdebt` |
| Branch | `feat/` | `fix/` | `refactor/` |
| Plan opens with | Problem / Goal | Original Problem, then Findings | Rationale (`.callout.info`) |
| First test | Failing test for phase 1 | Failing test that reproduces the bug | Existing tests pass (parity baseline) |
| Extra gates | none | Gate A before investigating, Gate B before fixing | none |

## Two test plans

Both run in every normal flow that has behavior a person can check. They are separate plans.

| | Local test plan | QA plan |
|---|---|---|
| Skill | `/djt-test-plan` | `/djt-qa-plan` |
| Job | Prove the change works, before review | Let someone who did not build it verify it |
| Reader | This agent runs it. The author does only the hand checks | QA or an agent with no repo access |
| When | Written in step 6, per phase. The agent runs it in step 7 | Written in step 8, right after the PR opens |
| Lands | `<output dir>/local-test-plan.html` | The ticket's Doer Test Plan field, on the user's yes |
| Gate | None | Never waits on the local plan |

- Run every local plan row you can (CLI, AWS, MCP, curl, a local app, scripts, test data setup). Do the setup for the rest. Only rows that need a person (a UI click-through, a visual judgment) go on the hand checks list.
- Run one case per record shape the change can meet (each type, status, or locale) against the real environment. Mocks do not prove that a live API accepts the data.
- Skip both only when the change has no behavior a person can check (pure logic, a refactor with no behavior change). Say so in one line.

## Steps

Do not skip a gate without user confirmation.

### 1. Explore

Read the spec or issue file first. Then read the affected code and existing patterns. For a refactor, name the debt, its impact, and the target state. For a bug, take a light pass only. Do not investigate deeply yet.

Detect the stacks from the manifests: `react`, `js-ts`, `python`, `html-css`, `aws`. Read the **Detect** and **Lint discovery** sections of each matching `djt-harness/stacks/<stack>.md`. Record the repo's lint, type, and format commands. Never add a linter the repo lacks.

### 2. Clarify

Ask every open question in one message. Wait for answers.

### 3. Bug only — Gate A: problem statement

Report in chat, short:

1. The problem in your words: what happens, what should happen, where, for whom. Say so if the code contradicts the user's framing.
2. Ranked theories with certainty level and evidence. "No theory yet" is a valid answer.
3. The first concrete investigation moves.

**STOP.** Wait for approval.

### 4. Bug only — investigate, then Gate B: diagnosis

Trace the code paths. Write a minimal failing test. Run it. Confirm it fails for the right reason.

Report in chat:

1. The issue, restated. Say if the framing changed.
2. Root cause with certainty level and evidence. Not "Confirmed" without a repro, an isolating test, or a pinpointing trace.
3. The minimal fix, by file and function.
4. The causal chain: bad behavior happens because X, the change fixes X, so behavior is right. A gap means go back to investigate.
5. Side effects and risk.

**STOP.** Wait for approval.

### 5. Plan

Write the plan to disk now. Use the HTML shell from **HTML Output Convention** in AGENTS.md (depth-2 stylesheet path `../../assets/style.css`). Bootstrap the stylesheet if missing. Point the user to the file.

- Open with the section in the table, in a `.section.accent` block. Write for a cold reader. Never lead with the approach.
- One `.phase-card` per phase: `.phase-number`, `.phase-title`, `.phase-steps`, `.test-criteria`.
- Phases are small and testable. Root cause goes in a `.finding-card.critical`. Risks go in a `.callout.warning`.
- Add brief rationale for key decisions.
- Each design choice gets one line: the choice, then its source, per `citations.md`. Flag a choice with no source as **unproven**. Build it only after the user approves.

Wait for explicit approval of the phases.

### 6. Branch and tests

1. Create the branch before any code.
2. Write the first test from the table (feature: failing tests for phase 1 only).
3. Run it. Report the real output.
4. Write the phase's local test plan with `/djt-test-plan` (see **Two test plans**). Skip it per that section, in one line. Do not ask.
5. If the phase touches UI, invoke `/djt-frontend-design` before writing it. Its build step tries `/djt-handoff` first.

### 7. Implement, phase by phase

1. Load the stack file's rule-pack rows that match this phase. Read only those files.
2. Implement the phase.
3. Run the lint commands from step 1, then the project's tests. Run the phase's local test plan per **Two test plans**. Report the real results in one or two lines. Add its hand checks to the hand checks list for the end of the plan. Do not stop for them.
4. Stop only if a **blocker** occurs (below). Otherwise commit, using the phase description for the message, and go to the next phase.
5. After the last phase, run `/djt-code-review` on the branch. Fix the kept findings the change introduced, rerun lint and tests, commit, and run the review once more. Report every phase's results, the final verdict, and the hand checks list. A verdict still at CHANGES REQUESTED or BLOCK is a blocker. **STOP.** Wait for the user's go before the PR.

Blockers:
- Lint or tests fail and the fix is not clear and inside the phase.
- The work needs a change the approved plan does not cover.
- A choice only the user can make, or a destructive action.
- The real behavior contradicts the plan or the diagnosis.

### 8. PR

Never open a PR without a `/djt-code-review` verdict on the branch's final commit. If commits landed after the step 7 rerun, run it again first.

Open a PR per git conventions in AGENTS.md. Link the issue. Request review.

Then write the QA plan with `/djt-qa-plan` (see **Two test plans**), unless the skip rule there applies. Show the user the exact text. Post it to the ticket on a yes.

- Commit body: why. Feature: why built this way. Bug: why it occurred and why the fix is correct. Refactor: why it was needed and what improves.
- PR description: problem or goal for a cold reader, then (root cause for bugs), then approach.
