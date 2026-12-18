# Model Routing

Some jobs go to an outside model that measurably does them better. The agent stays the orchestrator: it writes the brief, reviews what comes back, runs the tests, and owns git.

## The rule

1. Match the job against the table below. No row matches: do the job yourself.
2. A row matches: hand the job off with `/djt-handoff`.
3. The handoff fails for any reason (CLI missing, not signed in, model not on the plan, usage cap, network): say so in one line and do the job yourself. Never stop to ask.
4. A handoff that succeeds is a draft. Review the diff, run the tests, and check visual work with a render before it lands.

There is no availability check. Trying is the check.

## Routed jobs

| Job | Model | Evidence | Certainty | Checked |
|---|---|---|---|---|
| Front-end UI, web pages, components | `gpt-6.3-astra` | [WebDev Arena](https://arena.ai/leaderboard/code/webdev): 1,949 vs Opus 5.5 1,818 | Confirmed | 2026-12-17 |
| Visual polish, styling, theming | `gpt-6.3-astra` | [Frontend board](https://arena.ai/leaderboard/code/webdev/frontend), [Intelligence index](https://intelligence.ai/leaderboard): 62 vs Fable 54 | Confirmed | 2026-12-17 |
| Layout or art from a reference image | `gpt-6.3-astra` | [Reference-based design](https://arena.ai/leaderboard/code/webdev/reference-based-design): 1,994 vs 1,842 | Confirmed | 2026-12-17 |
| 3D models, WebGL, shaders, game visuals | `gpt-6.3-astra` | [3D board](https://arena.ai/leaderboard/code/webdev/3d): 2,070 vs Fable 1,914. No shader-only benchmark | Confirmed | 2026-12-17 |

## Kept by the agent

| Job | Why |
|---|---|
| Fixing bugs from screenshots in a real repo | [Vals SWE-bench Multimodal](https://www.vals.ai/models/openai_gpt-6.3-astra), 2026-12: Opus 5.5 about 70% vs Astra 43% |
| Long agent tasks, orchestration | [LiveBench](https://intelligence.ai/leaderboard) agentic, 2026-12: Fable 82.9 vs Astra 74.4 |
| Code review, writing, docs | [Creative writing board](https://arena.ai/leaderboard/text/creative-writing), [code review study](https://coderabbit.ai/blog/gpt-6-3-astra-code-review), 2026-12 |
| Wiring, tests, git, verification | Needs the session's context |

## Adding a model

Add a row only with a dated benchmark source. Remove a row when newer evidence reverses it.

A routed row whose Checked date is more than 90 days old still routes. Tell the user in one line that it is due for a re-check. A re-check opens the row's sources again and updates the scores and the date.

Gemini leads on long video, OCR and research accuracy. Its rows wait until `djt-handoff` can drive the Gemini CLI. The row's model is what a handoff runs. The default in `djt-handoff/handoff.sh` is only a fallback.
