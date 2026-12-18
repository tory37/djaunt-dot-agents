# djt-model-research reference

## Model inventory

List what this machine and account can run before any research. Record the command, the output, and the date in the report.

| AI | How to list models | Notes |
|---|---|---|
| Antigravity | `agy models` | Prints the model slugs the account has. Drop every Claude model from the list: routing never uses them. |
| Codex | `codex --help` for a model-list command. Else read `model` in `~/.codex/config.toml`, and the `/model` menu inside a session. | Cross-check slugs against the vendor's models page. A slug in the docs but not in the menu is not available. |
| Claude Code | The `/model` menu, or `claude --help`. Cross-check against the vendor's models overview doc. | Claude Code takes aliases (`opus`, `sonnet`, `haiku`) and full model IDs. Record both. |

If a command fails, record the error. Mark that AI's inventory "unknown" and route nothing new to it this run.

## Source rules

Prefer dated, independent sources. Record for every source: URL, publish or snapshot date, the eval, sample size (votes, tasks, or runs), and whether the eval matches the job.

| Source kind | Examples of the kind | Weight |
|---|---|---|
| Arena-style human preference boards | Pairwise votes on web dev, text, vision, or image tasks | Strong when the category matches the job and the vote count is shown |
| Agentic coding evals | SWE-bench-style boards (verified, multimodal, multilingual), terminal-task boards | Strong for repo coding jobs. Check the harness: a score with a custom scaffold is not a model-only score. |
| Independent aggregate indexes | Boards that rerun many evals on one harness | Medium. Read which evals feed the number. |
| Third-party studies and reviews | A published comparison with its method | One study alone is High Probability at most |
| Vendor model cards, launch posts | The vendor's own scores | Possible only. Use them to find models and claims, not to confirm them. |
| A live test the user asked for | Same prompt on each model, judged by the user | Confirmed for that job only, with the prompt and date recorded |

Rules:

- **Confirmed:** at least 2 independent sources agree, and at least one eval matches the job. A live test on this machine (a real handoff that landed good work) counts as one source. Two boards from one vendor count as one source.
- **High Probability:** one strong independent source that matches the job, or two that match it only in part.
- **Possible:** vendor claims only, an eval that does not match the job, sources that disagree, or the owner's judgment.
- **Young models:** a model released less than 30 days ago is Possible at most. Its board scores move while votes come in.
- **Stale sources:** a source older than 90 days does not refresh a row's Checked date.
- **Small samples:** under about 1,000 arena votes or under about 100 eval tasks, say so in the evidence cell. Treat a gap inside the board's confidence interval as a tie.
- **Ties:** a tie keeps the current row. Note the tie in the report.
- **Mismatch:** a general coding score does not settle a UI job, and a UI score does not settle a repo coding job. Write the mismatch in the evidence cell.
- Never copy a number from memory or from another report. Open the source this run.

## Source table (one per job)

| Source | URL | Date | Eval | Sample | Matches job? | Result |
|---|---|---|---|---|---|---|

## Row format

Rows in `model-routing.md` keep its columns: Job, Best AI · model, How, Evidence, Certainty, Checked. The Evidence cell holds a linked source name, the date, and the key numbers in the form "1,949 vs 1,818". Checked is today's date in `YYYY-MM-DD`.

Rows in `ai-roster.md` keep its tables: Role, Subagent, Model. Change a roster model only with a source that compares models inside that AI on the role's jobs. Keep the **unverified** marks until a live run confirms them.

## Report layout

Follow `~/.agents/assets/html-output.md`. Sections, in order:

1. **Problem.** What was checked and why: the argument, the stale rows, the jobs the user named.
2. **Answer.** One table: job, current AI and model, proposed AI and model, certainty, changed or same.
3. **Model inventory.** Per AI: the command, the slugs found, the date. Models seen in sources but not on this account go in their own list.
4. **Per job.** The source table, then two or three lines on why the pick wins. Include the best model inside each AI, not only the winner.
5. **Roster.** Per AI: role, current model, proposed model, evidence.
6. **Proposed diff.** The unified diff for `model-routing.md` and `ai-roster.md`, in a code block.
7. **Open questions.** Jobs with no good eval, sources that disagree, live tests worth running.
8. **Sources.** Every URL opened, with its date.
