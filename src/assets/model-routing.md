# Model Routing

Three AIs share these rules: Claude Code (Claude), Codex (GPT), and Antigravity (Gemini). Each job goes to the AI and model that measurably does it best. The session that gets the request stays the orchestrator. It writes the brief, reviews what comes back, runs the tests, and owns git.

## The rule

1. Match the job against the table. A row names your AI, or no row matches: do the job yourself, or spawn your own subagent. `~/.agents/assets/ai-roster.md` names your subagent and model for each role.
2. A row names another AI: hand the job off with `/djt-handoff`.
3. The handoff fails for any reason (no handoff path to that AI yet, CLI missing, not signed in, model not on the plan, usage cap, network): say so in one line and do the job yourself. Never stop to ask.
4. A handoff that succeeds is a draft. Review the diff, run the tests, and check visual work with a render before it lands.

There is no availability check. Trying is the check. Routing never uses Claude models served through Antigravity. Claude work stays in Claude Code.

## Jobs

"How" says how the named AI does the job. Every other AI hands it off.

| Job | Best AI · model | How | Evidence | Certainty | Checked |
|---|---|---|---|---|---|
| Front-end UI, web pages, components | Codex · `gpt-6.3-astra` | Self | [WebDev Arena](https://arena.ai/leaderboard/code/webdev): 1,949 vs Opus 5.5 1,818 | Confirmed | 2026-12-17 |
| Visual polish, styling, theming | Codex · `gpt-6.3-astra` | Self | [Frontend board](https://arena.ai/leaderboard/code/webdev/frontend), [Intelligence index](https://intelligence.ai/leaderboard): 62 vs Fable 54 | Confirmed | 2026-12-17 |
| Layout or art from a reference image | Codex · `gpt-6.3-astra` | Self | [Reference-based design](https://arena.ai/leaderboard/code/webdev/reference-based-design): 1,994 vs 1,842 | Confirmed | 2026-12-17 |
| 3D models, WebGL, shaders, game visuals | Codex · `gpt-6.3-astra` | Self | [3D board](https://arena.ai/leaderboard/code/webdev/3d): 2,070 vs Fable 1,914. No shader-only benchmark | Confirmed | 2026-12-17 |
| Fixing bugs from screenshots in a real repo | Claude · session model | Self or own subagent | [Vals SWE-bench Multimodal](https://www.vals.ai/models/openai_gpt-6.3-astra), 2026-12: Opus 5.5 about 70% vs Astra 43% | Confirmed | 2026-12-17 |
| Coding in a real repo: features, fixes, refactors | Claude · session model | Self or own subagent | Owner's call. The screenshot-fix row supports it. No general coding benchmark checked yet | Possible | 2026-12-18 |
| Long agent tasks, orchestration | Claude · session model | Self | [LiveBench](https://intelligence.ai/leaderboard) agentic, 2026-12: Fable 82.9 vs Astra 74.4 | Confirmed | 2026-12-17 |
| Code review, writing, docs | Claude · session model | Self or own subagent | [Creative writing board](https://arena.ai/leaderboard/text/creative-writing), [code review study](https://coderabbit.ai/blog/gpt-6-3-astra-code-review), 2026-12 | High Probability | 2026-12-17 |
| Wiring, tests, git, verification | The session's own AI | Self or own subagent | Needs the session's context. Never hand it off | Confirmed | 2026-12-17 |

Antigravity rows are pending. This account has only `gemini-4-hydrogen-{low,medium,high,xhigh}`, a fast model. Older Gemini results (long video, OCR, research accuracy) were for other models. `djt-model-research` adds Antigravity rows when it finds dated evidence for Hydrogen.

## Handoff paths

- `/djt-handoff` drives Codex and Antigravity (`agy`). The row's model is what a handoff runs, and it picks the CLI: `gemini-*` goes to agy, any other model to Codex. The default in `djt-handoff/handoff.sh` is only a fallback.
- No handoff path reaches Claude Code yet. A row that names it falls to step 3.

## Adding or changing a row

- Add a row only with a dated source. Remove a row when newer evidence reverses it.
- Certainty is Confirmed (two independent benchmarks, or one benchmark plus a live test here), High Probability (one study or review), or Possible (judgment, no data yet).
- A row whose Checked date is more than 90 days old still routes. Tell the user in one line that it is due for a re-check with `/djt-model-research`.
- Run `/djt-model-research` for re-checks and new rows. It opens each row's sources again and proposes new scores, certainty, and dates as a diff. It changes this file only on the user's yes.
