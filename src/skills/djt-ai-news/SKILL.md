---
name: djt-ai-news
description: "Quick morning brief of what is new in AI in the last 24-48 hours: model releases, tools, research, industry moves. Short, linked, skimmable in under a minute. Use when the user asks for AI news, what's new in AI, or their morning AI brief. /djt-ai-news [days] [topic]"
trigger: /djt-ai-news
---

# /djt-ai-news

A 60-second read on what changed in AI since yesterday. Speed over depth.

## Arguments

- `days`: lookback window. Default `1` (Monday: `3`, to cover the weekend).
- `topic`: optional focus, such as `agents`, `open models`, `coding tools`.

## Steps

1. Note today's date. Compute the window start.
2. Run 3–4 web searches in one turn, standard mode. Suggested queries, with the date in each:
   - `AI model release <date>`
   - `OpenAI OR Anthropic OR Google DeepMind OR Meta AI announcement <date>`
   - `AI developer tools coding agents news <date>`
   - `AI research paper trending <date>` (or the `topic` argument, if given)
3. If a result is thin or out of date, run one extended search. Do not fetch full articles unless a headline is ambiguous.
4. Drop anything older than the window, rumor without a source, funding under $100M, and duplicates. Keep at most 8 items.
5. Rank by how much it changes what a working engineer can do today.

## Output

Print in chat. No file, no artifact.

```
AI brief — <date>, last <N>h

Models
- <Who> <what>. <Why it matters, ≤12 words>. [source](url)
Tools & products
- ...
Research
- ...
Industry
- ...

Worth a click: <the one item to read in full, and why>
```

- One line per item. Omit empty sections.
- Every item has a source link. No link, no item.
- Nothing new in a section: leave it out. Quiet day: say so in one line.
- No preamble, no closing offer.

## Run every morning

Suggest, do not set up unprompted:
- Claude Code cloud schedule: `/schedule` with prompt `/djt-ai-news`, weekdays 7:00 local.
- Local session: `/loop 24h /djt-ai-news`.
