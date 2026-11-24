# Report layout

Full report path: `.agents/output/reviews/<slug>/review.html` under the repo root.

Slug: `pr-<n>`, the branch name with `/` as `-`, or the short SHAs of the range.

Follow the HTML Output Convention: read `~/.agents/assets/html-output.md` first. Use `badge-review`. Sections, in order:

1. **Change and claim.** What changes, the core claim, and whether it holds.
2. **Recommendation.** The verdict and why.
3. **Findings.** One `.finding-card` each. Class by severity: BLOCKER `critical`, MAJOR `warning`, MINOR and NIT `suggestion`. Put `file:line` in `.finding-file`. Body: problem, why it breaks, fix, evidence. Tag blocking or non-blocking and pre-existing.
4. **Verified claims.**
5. **Questions for the author.**
6. **Test gaps.**
7. **Praise.** `.finding-card positive`.
8. **Dropped by the verifier.** Each with its reason.
9. **Limits.** A `.callout warning`: "This review read the code. It did not build or run it. No findings is not proof the code is correct or secure."