# Set up GPT on a new machine

Run when the user says "setup gpt" or "set up codex". Each step checks first and skips what is already done.

1. **Install the Codex CLI.** `codex --version`. If it is missing: `npm install -g @openai/codex@latest`. The package must be `@openai/codex`, published by OpenAI. Never a lookalike.
2. **Sign in.** `codex login status`. If it is not signed in, ask the user to type `! codex login`. It opens a browser. Use the ChatGPT account that has the paid plan.
3. **Smoke test the cheapest model.** From a scratch folder:
   `codex exec --skip-git-repo-check -m gpt-6-luna -c model_reasoning_effort=low "Reply with exactly: OK" < /dev/null`
   No `OK`: the sign-in failed. Go back to step 2.
4. **Test the routed model.** The same command with `-m gpt-6.3-astra`.
   - "not supported when using Codex with a ChatGPT account": the plan does not include it. Astra needs ChatGPT Plus or higher. Tell the user, then stop. Handoffs fall back on their own until then.
5. **Test a real handoff.** In a temp git repo, run `handoff.sh` with `HANDOFF_MODEL=gpt-6-luna HANDOFF_EFFORT=low` and a brief to create `hello.txt`. Exit 0 and the file in the worktree: done.
6. **Report** each step's result in one line.

A machine where step 1 or 2 is not done still works. Every handoff fails fast and the agent does the job itself.
