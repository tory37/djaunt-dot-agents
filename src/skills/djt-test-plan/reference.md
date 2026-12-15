# /djt-test-plan — Reference

Full rules for `SKILL.md`. Read this before Step 1. Section numbers match `SKILL.md`.

This is the author's local plan. It is never posted. The ticket's QA plan is `/djt-qa-plan`, which reuses the **Test plan table rules**, **Scripts section**, and **mitmproxy script conventions** below.

## Principles (non-negotiable)

1. **Tight, change-driven scope.** A case belongs in the plan only if its outcome *could change because of this change* — it hits a path the diff touched, a branch whose condition moved, or behavior the source explicitly claims. Everything else is out of scope. Do not list or explain what is out of scope — the plan's silence is the answer.
2. **Sequential efficiency first, importance second.** Order cases to minimize configuration changes — proxy script swaps, account switches, feature flag toggles. Group cases that share the same setup together and run them back-to-back. Within a setup group, order by `likelihood-of-breakage × impact`. **Never force the tester to return to a previous configuration to cover a higher-ranked case** — a test plan that requires backtracking is worse than one that doesn't, regardless of importance order. Importance informs which group runs first, not individual case position within the sequence.
3. **One case per behavior, not one case per environment.** Write test cases that describe the behavior being validated. Environment-specific details (URLs, mitmweb commands, config values) live in the Scripts section and Notes, not as separate cases. Never write "TC2: test X on staging" and "TC3: test X on production" — that is always wrong. If two environments test the same thing, it is one case with two env command blocks.
4. **Real API when the contract changed; injection when the pathway is unchanged.** Ask first: *does this change touch how the app calls the API — a new operation, a new request field, a new expected response shape, or a newly consumed field?* If yes, a mitmproxy-injected response **cannot verify that contract** — it bypasses the real network entirely. Those cases must hit the live endpoint directly. Use fault injection only when the behavior under test uses **existing, verified API pathways** and the goal is to simulate a specific network condition or response variant that is hard to produce by clicking alone. Mislabeling an API-contract case as "use injection" hides real integration failures.
5. **See-it-or-ask URL resolution.** Bake in only values you can directly observe in the repo or the source. If a target host or link is not discoverable, **ask the user** — never guess, synthesize, or pattern-match a production endpoint.
6. **Terse case rows.** One line of intent + terse steps + inline expected result per case. Setup stated once, never repeated per case. Scripts referenced by name, never embedded in a row.
7. **Honest about confidence.** Flag speculative cases vs. certain ones, and list gaps.
8. **Executable as written.** Anything the reader must type, paste, or run has a **copy button**. Anything the reader must open is a **link**. The reader should never retype a value or hunt for a URL.
9. **No secrets.** Never put passwords, tokens, or API keys in the plan. Test account emails and student/org IDs are fine. For credentials, say where to find them.

---

## Workflow

### Step 1 — Gather context, and spot the source

Determine **what changed**, **why**, and **where the request came from**.

- If a diff/branch/PR is given (or inferable from the current branch), read the changed files. Identify the network responses, state branches, and edge conditions the change keys off — these are the candidate test points and fault-injection sites.
- If a ticket/spec/prose is given, read it for intent and acceptance criteria.
- Use both when both are available: the diff supplies the *mechanism* (where to inject faults), the ticket supplies the *intent* (what to assert).
- If you have neither a diff nor a description, say so and ask the user what changed before continuing.
- Collect the links the author will need: ticket, PR, app URLs per environment, log/dashboard links, design links. Only collect what you can see (Principle 5).

### Step 2 — Derive the change-driven test cases

Apply the scope discriminator (Principle 1). For each candidate behavior, decide **in-scope** (could break *because of this change*) or **out-of-scope regression** (pre-existing behavior the change doesn't touch). Keep only in-scope cases.

Apply two additional filters before finalizing the case list:

1. **Condition reachability gate.** When the fix is gated on a compound boolean condition (e.g. `A && B`), trace each candidate case's preconditions against that gate. If the proposed test conditions make one or more branches of the gate permanently false — meaning the new code path cannot fire regardless of what the tester does — discard the case. It is structurally unreachable and cannot validate the change.
2. **Setup-step deduplication.** Before keeping a pure happy-path case, check whether its core assertion is already an implicit checkpoint in the setup or early steps of a higher-priority in-scope case. If the happy path must succeed for another case to even begin, it is already covered. Discard the duplicate.

For each case capture: a one-line **intent**, terse **steps**, the **expected result**, and what setup it requires (proxy script, account state, feature flag, etc.).

Then sequence the cases (Principle 2): group by shared setup, order groups by importance, order within each group by importance. The final sequence must be executable top-to-bottom with no backtracking.

### Step 3 — Identify fault-injection points

**Before assigning injection to any case, apply Principle 4:** if the change alters the API contract (new operation called, new field sent or consumed, changed response shape expected), that case must hit the real API — label it `[real API]`, not a fault script. Injection is only valid when the pathway is established and you are simulating a condition that is hard to reach by clicking alone.

For each case that cannot be reached by clicks alone (network failure, empty/odd payloads, latency races), map it to the fault vocabulary:

| Fault | Reproduces | mitmweb mechanism |
|---|---|---|
| **Drop / fail** | "network blocked", request rejected, `undefined`/thrown responses | Python script intercepts the flow and overwrites `flow.response` with a non-2xx status + error body so the client's error path fires |
| **Empty / malformed** | no-data edges, parse failures, empty-state UI | Python script overwrites `flow.response.text` with an empty/garbled body |
| **Mutate** | "has X but not Y" permutations (e.g. assess but no spanish) | Python script parses JSON response body, rewrites specific fields, and re-encodes |
| **Latency** | loading-state flashes, race conditions, debounce/cancel bugs | Python script calls `time.sleep()` before allowing the flow to continue |

Only the cases that earn a fault get a script. Most cases are plain interaction steps.

**If any case is marked for injection**: do not proceed to Step 5 or Step 6 until the Step 4 environment gate is satisfied. The gate is blocking.

### Step 4 — Resolve environments and target URLs (blocking gate when injection is in play)

**Gate trigger:** If zero cases require injection, skip this gate — no URLs are needed for a plain-interaction plan and you may proceed directly to Step 6.

**If any case requires injection**, stop and ask the user before writing anything further:

1. "Which environments do you need this tested against? (e.g. staging, production, local)"
2. For each fault-injection case, list the specific host you need: "For TC{n} ({fault} `{OperationName}`), I need the GraphQL host for each environment above."
3. If you found a candidate URL in the repo (env config, build profiles, `process.env.*_URL`, etc.), present it for confirmation — do **not** silently assume it is correct: "I found `<URL>` in `<file>` — does that map to `<env>`?"

Do not generate scripts or the final plan until all needed hosts are confirmed by the user.

Once confirmed, map each environment's host to its mitmweb command in the Scripts section (Principle 3).

### Step 5 — Generate the mitmweb scripts

See **mitmproxy script conventions** below. Generate host-agnostic, operation-matched Python scripts (so the fault logic is portable across environments), one per case, with each environment's host supplied for the CLI `--allow-hosts` scope and any URL-based cases.

Scripts always ship as **heredoc blocks inside the plan** — never as files in the repo. Hold them in memory until the plan is written.

### Step 6 — Write the plan

Write every row as what the author sees and does. Keep rows free of root cause and stack traces; local run commands, branch, and accounts go in Setup. Environment-specific values (local vs deployed) go in Setup and Notes (Principle 3). Mark each row **agent** (the agent can run it: CLI, AWS, MCP, curl, local app, scripts, test data setup) or **hand check** (it needs a person: a UI click-through, or a visual judgment such as exact pixels). Follow the **Local plan artifact** spec below. Publish it, then go to Step 7.

### Step 7 — Run the plan

The agent runs the plan. The author takes over only where a person must.

1. Do all setup first: branch, local app, test data, flags, proxy. Hand checks start with setup already done.
2. Run every **agent** row in order. Record Pass / Fail and a short note in the artifact. Re-publish it.
3. Handle each outcome:
   - **Agent row fails, fix is clear and inside the change** — fix, re-run, update the same artifact (the case list may change).
   - **Agent row fails, no clear fix** — stop and report it.
   - **Row is blocked on setup** (account, flag, test data) — set it up and run it.
   - **Agent cannot set it up, or it needs a person or a device** — make it a hand check and name what is missing. Never skip a row: every row in the plan proves the change works.
   - **Setup needs access the agent must not use** (prod writes, another team's config) — stop and report it.
4. If **hand check** rows remain, give the author the list with the artifact link, and stop. Under `/djt-work`, add them to the phase's hand checks list instead, and do not stop. Use the artifact's **Copy results** output when the author pastes it. Otherwise ask for a one-line outcome per row.

### Step 8 — Present a summary

In the terminal, short:

- **After the artifact:** the change under test, count of cases, which carry scripts, environments covered, and the artifact link. Restate any gaps or values you had to ask for.
- **After the run:** pass / fail counts and the hand checks left for the author, each with what it needs.

---

## Local plan artifact

Publish as an **Artifact** (private by default). Before writing it, load the `artifact-design` skill and follow its page contract. Write the source file to `.agents/output/<type>/<slug>/local-test-plan.html` (`bugs/`, `features/`, or `techdebt/` per change type), then publish that path. Re-publish the same path to update.

If no Artifact tool exists, produce the same page as a self-contained styled HTML file per the **HTML Output Convention** in AGENTS.md (inline JS for copy buttons) and give the user the file path.

The page contains, in this order:

1. **Header** — the change under test, linked to the PR or ticket. Chips for environment and ticket key.
2. **Links** — everything the author will open: ticket, PR, app URL per environment, the mitmweb UI (`http://127.0.0.1:19191`) when a proxy is in play, log or dashboard links, design links. Only links you can see or the user supplied (Principle 5). No broken or guessed links.
3. **Setup** — a short checklist, one line per item, each with a copy button on anything runnable or pasteable: branch checkout, local run command, test account email, student/org ID, flag name. Not repeated per case. When injection is in play, add the proxy-start step and point at the Scripts section.
4. **Cases** — one table, sequenced per Principle 2. Row order *is* run order. Each row has:
   - an **agent** or **hand check** tag,
   - the `Do` and `Expect` text,
   - a **Pass / Fail** control and an optional note field. The agent fills these for agent rows.
   - Any value a row tells the tester to type or paste gets its own copy button.
5. **Notes** — the short bullet list (see **Test plan table rules**).
6. **Scripts** — every script, per the block granularity rule below. Each block has a copy button. Each script ships with its `mkdir -p ~/tc-scripts/<key>/` + heredoc install block.
7. **Copy results** — a button that copies the pass/fail state and notes as markdown, for pasting back to the agent.

Copy-button rules:

- One button per independently-run unit. Never one button for a whole page of commands.
- The button copies the exact text shown. No hidden prefixes.
- Button gives visible feedback ("Copied") and degrades if the clipboard API is blocked (select the text).

Result state may persist in `localStorage` as a per-viewer convenience. Wrap every read and write in `try/catch`. The page must render without it.

Keep the length budget from the table rules. The artifact adds links, buttons, and result controls — not prose.

---

## Test plan table rules

Applies to the case table. `/djt-qa-plan` uses the same rules. **A table, not prose.**

**Length budget, enforced:** the plan must be shorter than the change deserves, not longer. A small diff gets one heading, one setup line, one table, and a handful of notes. Nothing else. If it runs past that, compress — do not add sections.

- **Cases** — a single table, sequenced per Principle 2. Row order *is* run order, most important first within a setup group.

  | # | Do | Expect |
  |---|---|---|
  | 1 | `<terse imperative actions, one row per behavior>` | `<what the tester should see>` |

  Rules:
  - **One row per behavior, not per assertion.** Gestures of the same family collapse into one row — "click the edge, click the text, drag from text off the edge" is one row with a combined expectation, not three.
  - **No importance labels.** Row order carries it. `(highest)` / `(high)` on every row is noise.
  - **No per-case rationale.** Why a case exists belongs in the PR, not the plan. The tester needs the action and the expectation.
  - Merge no-regression checks into one row where they share a setup.
  - Fault-injection rows name their script inline (`TC3 Script below`) and state the real-data alternative in the same cell. Never embed script bodies or mitmweb commands in a row.
  - Env-specific values go in the Notes, not in rows.
- **Notes** — a short bullet list after the table, only for things that change what the tester does or how they read a result. Typical members, and nothing beyond them:
  - a target that is hard to hit or measure (exact pixel bands, timing windows),
  - **known-expected behavior that looks like a bug** — say "expected, tracked on `<TICKET>`, not a regression", so it does not get filed against this change,
  - collateral a tester will trip over (a dev tool that is unreachable in this state),
  - which rows need an account, flag, or physical device the agent cannot set up. Those rows are hand checks.

  This list replaces a separate Gaps section for anything a note can carry.
- **Gaps / confidence** — only for a case you could not write at all, or a value nobody could supply. Anything a Notes bullet can carry belongs there instead. Omit the section entirely otherwise, which is the common case.

### Worked example

A frontend fix to a modal's close button plus two new dismiss gestures — five changed files. The case table and notes for the whole plan:

> ## Local test plan — [PR 6009](https://example.invalid/pr/6009)
>
> staging, no proxy. Need a student with a reading-comprehension passage that has a reference story — the story button appears once the questions start.
>
> | # | Do | Expect |
> |---|---|---|
> | 1 | Badge showing (feature-flag license, forced assessment), Chrome font size **Very large**. Reopen the story mid-questions, tap the X. | X visible at the book's top-right, drawn over the ribbon. Closes to the same question, answers intact. |
> | 2 | Reopen the story, press Escape. | Closes. |
> | 3 | Reopen, click near the left screen edge. Reopen, click the passage text. Reopen, drag from the text off the book. | Edge click closes. Text click and drag do not. |
> | 4 | Story open, narrow the window (or rotate a tablet to portrait). | "Please rotate your device" sits **above** the book. |
> | 5 | Nonverbal student, first read: press Escape, click off the book, then tap the green arrow. | No X. Escape and off-book do nothing. Only the arrow closes it and starts the questions. |
> | 6 | On an iPad: story open, tap just inside the left screen edge. | Closes. If nothing happens, report it — the X and Escape still work. |
> | 7 | Badge with no story open. Then the excerpts view in live reading: Escape, click off the book. | Badge unchanged. Excerpts close only via the X. |
>
> Notes
>
> - The off-book band is narrow — roughly 41px left, 68px right at 1366 wide. Aim at the screen edge.
> - Nonverbal question 2+ still auto-opens the passage with the arrow and replays the intro audio. Expected, tracked on PROJ-2529 — not a regression.
> - The debug menu cannot be opened while the story is up.
> - Case 1 needs an feature-flag account; create one on staging if none exists. Case 6 needs a physical iPad (hand check).

Note what it does *not* contain: no restatement of the bug, no root-cause summary, no list of what the unit tests already cover, no per-case importance label, no rationale paragraphs, and no Gaps section — the two genuine gaps are the last Notes bullet. In the artifact, this same table also carries links, copy buttons, and result controls.

---

## Scripts section

At the bottom of the plan, after all cases. One block per script, titled `TC{n} Script`. Contains: the full mitmweb command per environment and the Python script body.

**Block granularity = one independently-run unit per block.** A unit is the set of commands the tester runs in one go without stopping:

- All four `networksetup` enable lines are one unit (one block).
- Both disable lines are one unit (one block).
- Each per-environment mitmweb command is its own unit (one block each, since the tester picks exactly one).
- Each script's `mkdir -p` + heredoc install is one unit.

Every block gets a copy button in the artifact, or its own fenced block in a markdown plan. Splitting commands that belong together is just as bad as grouping commands that must be chosen between.

Example shape for two environments:

**TC1 — install script**
` ` `bash
mkdir -p ~/tc-scripts/TICKET && cat > ~/tc-scripts/TICKET/tc1-fail-x.py <<'EOF'
<script body>
EOF
` ` `
**TC1 — staging**
` ` `bash
mitmweb --listen-port 9090 --set web_port=19191 --allow-hosts <staging-host> -s ~/tc-scripts/TICKET/tc1-fail-x.py
` ` `
**TC1 — production**
` ` `bash
mitmweb --listen-port 9090 --set web_port=19191 --allow-hosts <production-host> -s ~/tc-scripts/TICKET/tc1-fail-x.py
` ` `
**Enable proxy** (new tab; leave mitmweb running)
` ` `bash
networksetup -setwebproxy "Wi-Fi" 127.0.0.1 9090
networksetup -setsecurewebproxy "Wi-Fi" 127.0.0.1 9090
networksetup -setwebproxystate "Wi-Fi" on
networksetup -setsecurewebproxystate "Wi-Fi" on
` ` `
**Disable proxy** when done, then Ctrl+C in the mitmweb tab
` ` `bash
networksetup -setwebproxystate "Wi-Fi" off
networksetup -setsecurewebproxystate "Wi-Fi" off
` ` `

Never use `# --- TC1 — staging ---` comment lines inside a shared block. Keeping scripts out of the case list is what makes the cases scannable.

---

## mitmproxy script conventions

The reproduction primitive is **operation-level fault injection on a shared GraphQL endpoint** using mitmproxy's Python API. Because every GraphQL call hits the same URL, matching must happen on the **request POST body** (the `operationName` / query name), not the URL.

- **Match on the operation, not the host.** This makes the fault logic identical across local/dev/prod. Example shape:

  ```python
  import json
  import re
  from mitmproxy import http

  # TC<n> — <fault> <OperationName>  (djt-test-plan)
  # Host-agnostic: matches the GraphQL operation in the request body.
  # Run via: mitmweb --allow-hosts <env host> -s <script_name>.py

  def request(flow: http.HTTPFlow):
      if "/graphql" in flow.request.path and flow.request.method == "POST":
          try:
              body = flow.request.json()
              # Extract operation name directly or fallback to regex on query
              op = body.get("operationName")
              if not op and body.get("query"):
                  match = re.search(r'\b(?:query|mutation)\s+(\w+)', body["query"])
                  if match:
                      op = match.group(1)
              
              if op == "<OperationName>":
                  # Drop/fail: client error path fires
                  flow.response = http.Response.make(
                      503,
                      json.dumps({ "errors": [{ "message": "Simulated failure (djt-test-plan TC<n>)" }] }),
                      {"Content-Type": "application/json"}
                  )
          except ValueError:
              pass # Ignore invalid JSON
  ```

- **Heredocs, no repo files.** A plan ships each script as a `mkdir -p ~/tc-scripts/<key>/` + heredoc block the reader pastes once (`<key>` = the ticket key, else a short slug). No per-environment folders, no README files, no repo copies. Name each file after its case (`tc7-fail-getlicenses.py`).
- **Why the host still matters** even though scripts are host-agnostic: `--allow-hosts` prevents a prod fault from misfiring on local traffic and reduces mitmweb UI noise; any non-GraphQL/URL-based case needs the URL explicitly.
- **Every command is fully populated with real values — no `<placeholders>`** in the shipped plan. Each environment gets its own command block; there is no reason to leave any variable for the reader to fill in.
- **Paths are always absolute or home-relative** — never a bare filename. The reader opens the plan cold and does not know which folder to `cd` into. Use `~/tc-scripts/<key>/tc1-fail-x.py`.
- **Use these exact macOS commands** for the proxy (assume Wi-Fi; user can substitute their interface name):
  - `--listen-port 9090`: proxy port (avoids local dev servers on 8080).
  - `--set web_port=19191`: web UI on an uncommon port (8080-8083 are all commonly taken by local apps). The UI is at `http://127.0.0.1:19191`.
  - Enable and disable blocks are as shown in the **Scripts section** example.
