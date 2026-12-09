---
name: djt-summary
description: "Write a plain, from-zero synopsis of the whole conversation so far: what the problem is, what was done, what was found, where we are now, and what must happen next. Use when the user types /djt-summary or asks to be caught up. /djt-summary"
trigger: /djt-summary
---

# /djt-summary

Write a synopsis of everything in this conversation so far. The reader knows nothing. Start from the beginning.

## Rules

- **Zero assumed knowledge.** Define each system, ticket, or term the first time it appears, in a few words.
- **Brief.** Cut every word that does not carry a fact. No preamble, no recap of the request, no closing offer.
- **Plain words.** No AI or assistant voice: no "Great question", "Let's dive in", "It's worth noting", "I hope this helps". No hedging filler.
- **Enough to understand.** Short is not vague. Keep the facts that explain *why*: the cause, the evidence, the decision.
- **Chunks.** Short headed sections. Bullets, one fact each, about 20 words max.
- **Faithful.** Report only what happened. Mark open guesses as guesses. Say when something was skipped or failed.
- **No tools by default.** Write from the conversation. Check a file or command only if a fact in the summary is uncertain.

## Shape

Use these sections in this order. Drop a section only if it has nothing in it.

```
## The problem
What started this, in 1-3 bullets. Ticket or request, and why it matters.

## Background
Only the context needed to follow the rest: systems, terms, how the parts connect.

## What we did
Steps taken, in order. One bullet each. Include key commands, files, or PRs.

## What we found
Results and decisions, with the evidence behind each.

## Where we are
The current stage in the process (e.g. planning, phase 2 of 4, waiting on review, ready to PR).

## Next
What must happen to move on, and who does it (you, me, someone else).
If nothing is needed, say "Nothing. Done."
```

## Length

- Fit it in the chat if under ~40 lines.
- Longer: write it to `.agents/output/sessions/<slug>-summary.md` and give the path plus the "Where we are" and "Next" sections in chat.
