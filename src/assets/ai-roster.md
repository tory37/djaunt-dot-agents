# AI Roster

The Orchestrator in `AGENTS.md` names generic roles. This file names the subagent and model that each AI uses for each role. Which AI does a job comes from `~/.agents/assets/model-routing.md`, not from this file.

Items marked **unverified** come from docs or sync output but have not run live. If one fails, use the AI's general subagent on the session's model, and say so in one line.

## Roles

| Role | Jobs |
|---|---|
| runner | Installs, test suites, builds, logs, deploy status, data queries |
| explorer | Find code, bulk code reads |
| reviewer | Code review, diff review |
| planner | Plans, heavy analysis |
| implementer | Implement, investigate, debug, anything else |
| researcher | Research across many sources, web research |

## Claude Code

Spawn with the `Agent` tool. Pass the model shown, or none for `inherit` and `pinned`.

| Role | Agent type | Model |
|---|---|---|
| runner | `djt-runner` | `sonnet` (pinned in its file) |
| explorer | `Explore` | `sonnet` |
| reviewer | `general-purpose`, or `djt-code-reviewer` through `/djt-code-review` | inherit |
| planner | `Plan` | inherit |
| implementer | `general-purpose` | inherit |
| researcher | `general-purpose` | inherit |

## Codex (GPT)

Spawn with the `spawn_agent` tool. It takes `task_name`, `message`, `model`, and `reasoning_effort`. Spawning on a chosen model is confirmed live.

| Role | Subagent | Model |
|---|---|---|
| runner | `spawn_agent` | `gpt-6-luna` |
| explorer | `spawn_agent` | `gpt-6-luna` |
| reviewer | `spawn_agent` | inherit |
| planner | `spawn_agent` | inherit |
| implementer | `spawn_agent` | inherit |
| researcher | `spawn_agent` | inherit |
| UI, visual, 3D (routed to Codex) | `spawn_agent` | `gpt-6.3-astra` |

- Sync writes each shared agent to `~/.codex/agents/<name>.toml`. A `sonnet` or `haiku` agent becomes `gpt-6-luna`. An `opus` agent becomes `gpt-6.3-astra`.
- **Unverified:** that Codex loads these TOML agents, and that `spawn_agent` can pick one by name. Until a live test confirms it, pass the agent's brief in `message` and set `model` from the table.

## Antigravity (Gemini)

Built-in subagent types: `self`, `research`, `image-generator`. The model is `gemini-4-hydrogen-{low,medium,high,xhigh}`. `high` is the default.

| Role | Subagent | Model |
|---|---|---|
| runner | `djt-runner` from `~/.gemini/config/agents/` (**unverified**), else `self` | inherit |
| explorer | `self` | inherit |
| reviewer | `djt-code-reviewer` from `~/.gemini/config/agents/` (**unverified**), else `self` | inherit |
| planner | `self` | inherit |
| implementer | `self` | inherit |
| researcher | `research` | inherit |

- Sync writes each shared agent to `~/.gemini/config/agents/<name>.md` with `model: inherit`.
- **Unverified:** that agy runs the `djt-*` subagents from that folder.
- **Unverified:** a lower Hydrogen level for a subagent. To run cheap, start the session with `--model gemini-4-hydrogen-low`.
- `image-generator` returned HTTP 500 on every live try. Do not route image work to it.
- Never pick a Claude model in Antigravity. Claude work goes to Claude Code.
