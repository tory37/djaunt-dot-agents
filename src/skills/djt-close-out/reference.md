# djt-close-out — Reference

Rules for changing the career ledger. Read this before drafting any change.

## Entry schema

```
### <Skill name>
- aliases: <acronyms, full forms, tool names a posting might use>
- level: Used | Working | Proficient | Expert
- first_used: YYYY[-MM[-DD]]
- last_used: YYYY[-MM[-DD]]
- source: resume | session
- related: <other entry names>
- evidence:
  - <date or start/end> | L:<level> | scope:self|team|cross-team|org | employer:<name>
    - did: <the action, in one line>
    - tech: <public tech keywords>
    - result: <outcome> (optional)
    - scale: <magnitude only> (optional)
```

- Keys appear in that order. `lint-ledger.sh` enforces it.
- Each skill sits under exactly one `##` category. The categories are fixed: Languages, Frameworks & Libraries, Cloud & Infrastructure, Data & Storage, Testing & Quality, Observability & Operations, Architecture & Design, AI / LLM Engineering, Developer Productivity & Tooling, Reliability & Incident Response, Leadership & Influence, Domain.
- `employer` is the company name, or `personal`. Nothing below the company name: no team, product codename, or service.
- A session that confirms a `source: resume` entry flips it to `source: session`.
- Store X, Y, and Z separately (`did`, `result`, `scale`). The resume builder phrases the bullet later.

## Levels

| Level | Meaning | Signals in a session |
|---|---|---|
| Used | Worked with it, following existing patterns. | Small change in existing code, guided by docs or the agent. |
| Working | Shipped changes alone. | Chose between options, shipped end to end, wrote the tests. |
| Proficient | Designed with it and solved hard problems in it. | Found a non-obvious cause across components, designed something others build on, caught a real defect in review. |
| Expert | Years of dedicated experience. Leads with it and sets how others use it. | Others adopt the tooling or standards, takes the escalations. |

- One session raises a level by one step at most.
- Proficient needs 2+ evidence lines on different dates.
- Expert needs 3+ lines, one showing adoption by others, and Tory's explicit agreement. Never propose Expert from one session.
- Levels never drop. `last_used` carries recency.
- `last_used` only moves forward. A backfilled session older than it never changes it. A later session may make a year-only date more precise.
- An evidence line's date is the session's date: the first timestamp in its transcript, as `YYYY-MM-DD`.
- Leadership entries stay below Expert until Tory holds a lead title.

## Gates: when to change nothing

A change is proposed only if all six pass. When unsure, change nothing. "No change" is the expected result of most runs.

1. **Substance.** The session shipped a change, confirmed a root cause, made a decision, or built something reusable. Questions, lookups, status checks, and abandoned work fail.
2. **Ownership.** Tory directed, verified, or decided. Accepting agent output without review fails.
3. **Novelty.** The skill is new, or the work shows a higher level, or a new scope or sub-area.
4. **Not a repeat.** No existing `did` line describes the same kind of work. A second triage of the same kind of bug is a repeat.
5. **Resume-worthy.** A hiring manager would care.
6. **Publishable.** After sanitizing, something meaningful is left.

Updating only `last_used` needs gates 1 and 2.

Caps per session:
- At most 2 entries change, not counting `last_used` updates.
- At most 1 new evidence line per entry.
- At most 5 evidence lines per entry. A 6th must replace the weakest line, and the diff says which.

## Sanitize

The test: could a competitor learn something, or could a student, school, or district be identified? If yes, cut it.

| Do | Don't |
|---|---|
| Name public tech: Lambda, React, MCP, DynamoDB. | Name internal services, repos, codenames, or internal tools. |
| Describe the pattern: "event-driven scoring pipeline". | Describe business logic or proprietary algorithms. |
| "Used internal agent tooling to debug a critical production failure." | Say what broke, for whom, when, or what data it touched. |
| Use magnitudes: "millions of records", "hours to minutes". | Give exact revenue, user counts, costs, or dates of incidents. |
| State scope: "coordinated 3 teams". | Name people, teams, or org structure. |
| Describe security as a practice: "hardened an auth flow". | Describe vulnerabilities, auth internals, or network layout. |
| Name shipped public features. | Name unreleased features. |

Never write: student, teacher, school, district, or customer names or IDs (test data included), ticket keys, internal URLs, log excerpts, or any credential. `lint-ledger.sh` catches ticket keys and hex IDs. Everything else is your judgment.

## Examples

- Fixed one more stuck-activity bug, the ledger already has a triage line for that pipeline: **no change**, maybe `last_used`.
- First time writing a Go daemon: **new entry**, level Used or Working.
- Designed a caching layer other teams now call: **new evidence line**, level may rise one step.
- Long research session that ended with no decision: **no change**.
