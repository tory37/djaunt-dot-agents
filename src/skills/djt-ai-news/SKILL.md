---
name: djt-ai-news
description: "Quick morning brief of what is new in AI since the last workday: model releases, tools, research, industry moves. Short, linked, skimmable in under a minute. Use when the user asks for AI news, what's new in AI, or their morning AI brief. /djt-ai-news [days] [topic]"
trigger: /djt-ai-news
---

# /djt-ai-news

A 60-second read on what changed in AI since the last workday. Speed over depth.

## Arguments

- `days`: lookback window. Default `1`. On Monday the default is `3`, to cover the weekend.
- `topic`: optional focus, such as `agents`, `open models`, `coding tools`.

## Steps

1. Note today's date. Compute the window: `<start>` to `<today>`.
2. Run 3–4 web searches at once. Put the window in each query. With a `topic`, add it to each query.
   - `AI model release <start> to <today>`
   - `OpenAI OR Anthropic OR Google DeepMind OR Meta AI announcement <start> to <today>`
   - `AI developer tools coding agents news <start> to <today>`
   - `AI research paper trending <start> to <today>`
3. If results are thin or stale, run 1–2 narrower follow-up searches. Open an article only when its headline is unclear or its date is unknown.
4. Drop items with no date or a date before `<start>`. Also drop rumor without a source, funding under $100M, and duplicates. With a `topic`, drop items off that topic. Keep at most 8 items.
5. Rank by how much it changes what a working engineer can do today.

## Output

Print in chat. No file, no artifact. This brief is conversational output by design.

```
AI brief — <today>, last <N> day(s)

Models
- <Who> <what>. <Why it matters, ≤12 words>. [source](url)
Tools & products
- ...
Research
- ...
Industry
- ...

Worth a click: <the one item to read in full, and why>. [source](url)
```

- One line per item. Leave out a section with no items.
- Every item has a source link. No link, no item.
- Quiet day: say so in one line.
- No preamble, no closing offer.

## Run every morning

Suggest, do not set up unprompted:
- Claude Code, cloud: `/schedule` with prompt `/djt-ai-news`, weekdays 7:00 local.
- Claude Code, local: `/loop 24h /djt-ai-news` in a session left open. It also runs on weekends.
- Other tools: use the OS scheduler (`cron`, `launchd`) to start the tool with `/djt-ai-news`, or run it by hand.
