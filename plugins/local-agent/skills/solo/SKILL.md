---
name: solo
description: Hand a whole task to the user's local LLM in a background claude-local session, with no cloud review, and show its result in this chat. Started only by the user.
argument-hint: "[task]"
disable-model-invocation: true
---

# Solo: the local agent works alone

The local LLM does the whole task; you only start it, wait for it, and show its result in this chat. Background session details and troubleshooting are in `${CLAUDE_PLUGIN_ROOT}/reference/worker.md`, section "Background session".

1. **First run in this conversation:** before you start, tell the user once that running `claude-local` in their own terminal is more efficient and friendlier: the session is fully interactive and shows every step live, while the chat shows only the result and spends cloud tokens on it. Then continue without waiting for an answer. Do not repeat this on later runs in the same conversation.

2. **Start:** do not plan, split or research the task. Note `git status --porcelain` first, so that changes that were already there are not blamed on the worker. From the folder you work in, start one background worker with the user's request unchanged, followed by the two fixed lines below, named `local-<short task name>`:

   Bash:

   ```bash
   claude-local --worker edit --bg "$(cat <<'EOF'
   <the user's request>

   Follow the project's CLAUDE.md.
   When you finish, end with a short summary of what you did and which files you changed.
   EOF
   )" --name local-<task>
   ```

   PowerShell:

   ```powershell
   $request = @'
   <the user's request>

   Follow the project's CLAUDE.md.
   When you finish, end with a short summary of what you did and which files you changed.
   '@
   claude-local --worker edit --bg $request --name local-<task>
   ```

   If the request is about files the worker may not be able to read, first make them readable as described in `worker.md`, section "Task data", without opening them. Then add a line to the request that names the folder with the copies and tells the worker to read each file in it.

3. **Attach it to this chat:** the worker belongs to this chat while it runs, and its result comes back here without the user opening another window. For live steps, the user attaches in a terminal.
   - Take the session id from the `backgrounded · <id> · <name>` line and tell the user the id and name.
   - If a `local-` worker you started earlier in this conversation is still running, say so and follow that one instead of starting a second. Never touch sessions you did not start.
   - Wait for it cheaply: every check you make costs cloud tokens, so do not poll it and do not report progress. Run one background command that loops locally, checking the state with `claude-local agents --json --all` (filter to your id: the list holds every session) every few seconds, and exits printing only the state once it is `done`, `failed`, `stopped` or `blocked`. You are notified when it exits. Do not read the logs while it works.
   - On `blocked`, tell the user to answer the prompt with `claude-local attach <id>`, then wait the same way once it is `working` again.

4. **Show the result only:** the local model writes the summary, you pass it on. When the worker ends, get its final summary out of `claude-local logs <id>` with a script, and read only that output: the logs are hundreds of KB of raw terminal screens, with the summary somewhere before spinner frames, so neither reading the whole log nor its tail works. Strip control codes, drop separators and spinner lines, and print the last message the worker wrote. Post that summary to the user as the worker wrote it, without rewriting or adding to it. Then post the state and the files that changed: compare `git status --porcelain` with the one from before the start, since `git diff --stat` leaves out new files and shows changes that were already there. Tell the user these commands, then stop:
   - `claude-local attach <id>` to watch live, answer prompts, or give follow-ups;
   - `claude-local logs <id>` for recent output;
   - `claude-local stop <id>` when done.

   The output of `backgrounded` suggests `claude attach`, `claude logs` and `claude stop`; the right commands are the `claude-local` ones above, because plain `claude` does not use the local model's settings.

5. **Afterwards:** showing is not reviewing. Do not review, test or fix the result unless the user asks, and say that nothing has checked it. If they ask for more than the worker's summary, read the logs and `git diff`.
