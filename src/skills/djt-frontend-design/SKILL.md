---
name: djt-frontend-design
description: "Design or build any UI (HTML/React page, component, redesign) or audit an existing view, avoiding generic AI-looking output. Use before writing any frontend code. /djt-frontend-design [brief | file | url]"
trigger: /djt-frontend-design
---

# /djt-frontend-design

Turn a design ask into a deliberate interface, never the default AI look. Declare the design reasoning before writing code. Not for backend, data, or non-visual work.

```
/djt-frontend-design                          # vague/no brief: Advisor Mode
/djt-frontend-design "landing page for a dev tool, dark, technical"
/djt-frontend-design @path/to/View.tsx        # audits and repairs an existing view
```

**Read `references/design.md` before writing the first component.** It holds the paradigm list and the Tailwind/Babel gotchas.

## Workflow

Pick the scenario, run its steps in order. Never skip Step 3.

### Scenario A — From scratch

1. **Brief inference and Advisor Mode.** Read the prompt for page kind, audience, and vibe.
   - Vague prompt (e.g. "design a dashboard"): **pause, write no code.** Present the 4 directions below and ask the user to pick one.
   - Enough signal: output a one-line **Design Read** first, e.g. *"Reading this as: B2B SaaS landing for technical buyers, leaning Tactile Brutalism, monochrome with one accent."*

   | Direction | Aesthetic execution | Best for |
   |---|---|---|
   | Precision & Density | Tight 4px grids, monochrome, monospaced data, minimal padding | Dev tools, dashboards, BI, power-user apps |
   | Warmth & Approachability | Generous spacing, soft shadows, rounded geometry, warm accents | Consumer SaaS, education, health tech |
   | Sophistication & Trust | Deep cool tones, layered depth, neo-serifs, tactile brutalism | Fintech, enterprise B2B, security, legal |
   | Editorial & Kinetic | Viewport-scale type, asymmetric grids, raw texture, scroll motion | Portfolios, agencies, luxury retail |

2. **Verify facts.** If a real brand is named, verify its hex colors, typography, and current UI by web search. Never invent brand colors. Write confirmed tokens to `DESIGN.md` in the workspace so later generations inherit them.

### Scenario B — Existing view / redesign

1. Audit the design system. Find root causes, do not patch symptoms (wrapping text is usually container width, not font size).
2. Output a **Project Design Profile**: framework detected, and the identity signals worth keeping.
3. Flag AI-slop patterns with file/line references.
4. Produce a ranked repair plan: **Critical / Recommended / Optional Polish**. Each item has root cause, evidence, and regression risk. Fix container architecture and type scale before cosmetics.

### Step 3 — Pre-flight design plan (mandatory)

Before any HTML/React, write a `<design_plan>` block:

- **Typography** — font stack, `clamp()` fluid variables, scale ratio.
- **Color tokens** — background, surface, primary, accent, text (and dark/light pair if themed).
- **Grid and spacing** — 4px-multiple scale, bento shape, gutters.
- **Motion** — hover/scroll transitions and timing.

Check contrast ratios and grid alignment arithmetically. Do not eyeball.

### Step 4 — Execution

In a repo, try `/djt-handoff` first, with the Design Read, the design plan, the hard bans below, and every reference image in the brief. Review its draft against this skill. If the handoff fails, build it yourself as below.

Build the complete, self-contained artifact from `references/boilerplate.html` as the exact skeleton (React + Babel + Tailwind CDN). Never truncate.

## Hard bans

Any violation is a failed output.

- No purple-to-indigo or cyan-to-blue gradients, no glowing "AI orb". Why: the top AI tell.
- No emojis in the DOM, not as icons or bullets. Use Lucide or Phosphor SVG. Why: reads as unfinished.
- No "three identical rounded cards with a left-border accent". Why: template default.
- No reflexive glassmorphism. Needs a specific reason.
- No heavy blurred shadows (`shadow-2xl` etc.). Use 1px borders (`border`, `border-white/10`) and sharp geometry. Why: depth without mush.
- No headers wrapping past 2-3 lines.
- No arbitrary pixel spacing and no inline `style` props. Use the Tailwind 4px/rem scale (`p-4`, `mb-8`, `gap-12`). Why: keeps the grid consistent.
- No generic variable names (`data`, `temp`). No filler copy ("Let's delve into...", "In today's fast-paced world...").

## References

- `references/design.md` — paradigms, Tailwind/Babel gotchas.
- `references/boilerplate.html` — the HTML/React/Tailwind/Babel skeleton for every artifact.
