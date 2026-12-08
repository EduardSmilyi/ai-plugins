---
name: solo
description: Hand a whole task to the user's local LLM in a background claude-local session, with no cloud review. Started only by the user.
argument-hint: "[task]"
disable-model-invocation: true
---

# Solo: the local agent works alone

The local LLM does the whole task; you only start it and report how to follow it. Background session details and troubleshooting are in `${CLAUDE_PLUGIN_ROOT}/reference/worker.md`, section "Background session".

1. **Start:** do not plan, split or research the task. From the folder you work in, start one background worker with the user's request unchanged, named `local-<short task name>`:

   Bash:

   ```bash
   claude-local --worker edit --bg "$(cat <<'EOF'
   <the user's request>

   Follow the project's CLAUDE.md.
   EOF
   )" --name local-<task>
   ```

   PowerShell:

   ```powershell
   $request = @'
   <the user's request>

   Follow the project's CLAUDE.md.
   '@
   claude-local --worker edit --bg $request --name local-<task>
   ```

2. **Report:** tell the user the session id from the `backgrounded · <id> · <name>` line and these commands, then stop:
   - `claude-local attach <id>` to watch, answer prompts, or give follow-ups;
   - `claude-local logs <id>` for recent output;
   - `claude-local stop <id>` when done.
3. **Afterwards:** do not review, test or fix the result unless the user asks. If they ask how it went, summarize from `claude-local logs <id>` and `git diff`.

Running `claude-local` in a terminal directly gives the same result without using any cloud tokens; mention it once if the user seems to use `/local-agent:solo` often.
