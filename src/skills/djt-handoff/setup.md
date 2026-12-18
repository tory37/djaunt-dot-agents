# Set up GPT on a new machine

Run when the user says "setup gpt" or "set up codex". Every step checks first and skips what is already done, so a rerun is safe. Run the commands from Git Bash.

1. **Install the Codex CLI.** Check: `codex --version`. If it is missing: `npm install -g @openai/codex@latest`. The package must be `@openai/codex`, published by OpenAI. Never a lookalike.
2. **Sign in.** Check: `codex login status`. If it is not signed in, ask the user to type `! codex login`. It opens a browser. Use the ChatGPT account that has the paid plan.
3. **Allow unattended runs.** `bash ~/.agents/skills/djt-handoff/codex-config.sh`. It adds `approval_policy = "never"` and `sandbox_mode = "danger-full-access"` to `~/.codex/config.toml` when they are missing, and never changes a key already set.
   - This also applies to Codex sessions the user starts by hand. They run like a Claude session with no permission prompts.
   - Exit 1: a key holds another value, a top-level `profile` is selected, or the file could not be written. The message names which. Show the user that line, and change it only on their yes.
4. **Skip the tests if they passed before.** If `~/.codex/djt-setup-passed` names the version `codex --version` prints, go to step 8.
5. **Smoke test the cheapest model.** From a scratch folder:
   `codex exec --skip-git-repo-check -m gpt-6-luna -c model_reasoning_effort=low "Reply with exactly: OK" < /dev/null`
   No `OK`: the sign-in failed. Go back to step 2.
6. **Test the routed model.** The same command with `-m gpt-6.3-astra`.
   - "not supported when using Codex with a ChatGPT account": the plan does not include it. Astra needs ChatGPT Plus or higher. Tell the user, then stop. Handoffs fall back on their own until then.
7. **Test a real handoff.** In a temp git repo, run `handoff.sh` with `HANDOFF_MODEL=gpt-6-luna HANDOFF_EFFORT=low` and a brief to create `hello.txt`. Exit 0 and the file in the worktree: write the `codex --version` line to `~/.codex/djt-setup-passed`.
8. **Report** each step's result in one line.

A machine where steps 1 to 3 are not done still works. Every handoff exits 3 with one line, and the agent does the job itself.

# Set up Antigravity on a new machine

Run when the user says "setup antigravity" or "set up agy". Every step checks first, so a rerun is safe. Run the commands from Git Bash.

1. **Check the install.** `agy --version`. On Windows, if `agy` is not on the PATH, try `"$LOCALAPPDATA/agy/bin/agy.exe" --version`; `handoff.sh` finds it there too. If both fail, ask the user to install the Antigravity CLI from Google's own download page, then stop. agy updates itself, so the version can change between runs.
2. **Sign in once.** agy signs in through a browser, so it cannot sign in headless. Ask the user to type `! agy` and finish the sign-in, then exit it.
3. **List the models.** `agy models`. The routed `gemini-*` names must be in the list. A missing name: the plan does not include it. Tell the user. Handoffs to it exit 4 and fall back.
4. **Smoke test.** From a scratch folder:
   `agy -p "Reply with exactly: OK" --model gemini-4-hydrogen-low --output-format json < /dev/null`
   No `OK` in `response`: the sign-in failed. Go back to step 2.
5. **Test a real handoff.** In a temp git repo, run `handoff.sh` with `HANDOFF_MODEL=gemini-4-hydrogen-low` and a brief to create `hello.txt`. Exit 0 and the file in the worktree means it works. Remove the worktree and its branch.
6. **Report** each step's result in one line.
