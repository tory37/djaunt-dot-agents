# Design reference

Read before writing the first component.

## Paradigms

Pick the one(s) that fit the Design Read. Do not default to the first for every brief.

- **Tactile Brutalism** — technical/developer audiences. Stark backgrounds (e.g. `#0a0a0a`), 1px solid borders, monospaced utility fonts, raw overlapping geometry, zero blur.
- **Gapless bento grid** — dense data in a CSS Grid where every corner aligns. No missing corners, no dead voids.
- **Kinetic typography and fluid scaling** — hero H1 uses viewport-scaled size (`text-[clamp(2.5rem,5vw,6rem)]`) across the full layout width. Pair a high-contrast neo-serif with a geometric sans for body and utility text.
- **Asymmetric layouts** — break the centered default. Push text left, use large negative space, let imagery bleed off-viewport for editorial or zine feel.
- **Liquid interactions** — subtle hover physics on every clickable element (`transition-transform duration-500 ease-out hover:scale-[1.02]`).
- **Cute-alism / Dial-Up Delight** — youth/subculture consumer brands only. Brutalist structure plus kawaii color and shape (Cute-alism), or Y2K gothic/candy maximalism (Dial-Up Delight). Never for enterprise or B2B.

## Tailwind / Babel gotchas

- Use the CDN links from `boilerplate.html` verbatim, including `crossorigin` on the React UMD scripts. Omitting it causes CORS failures.
- Put application logic in a single `<script type="text/babel">` block. A bare `<script>` throws `Unexpected token <`.
- Two components must not declare same-named inline style objects (e.g. two `const styles = {}`). Babel standalone scope isolation collides silently. Scope constants per component, or use Tailwind classes only. Inline `style={{ }}` is banned anyway.
- For variations, do not emit multiple files. Add a floating **Tweaks panel** (bottom-right) exposing color, typography, and layout variants.
