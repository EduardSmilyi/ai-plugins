---
name: solo
description: Hand a whole task to the user's local LLM in a background claude-local session, with no cloud review. Started only by the user.
argument-hint: "[task]"
disable-model-invocation: true
---

# Solo: the local agent works alone

The local LLM does the whole task; you only start it and report how to follow it. Plugin folder: `${CLAUDE_PLUGIN_ROOT}`. Commands and troubleshooting are in `${CLAUDE_PLUGIN_ROOT}/reference/worker.md`, section "Background session".

1. **Brief:** write a brief file in the scratchpad directory. It holds the user's request unchanged and the path of the project's `CLAUDE.md` if there is one. Do not plan, split or research the task.
2. **Start:** run one background session with the Edits preset and no shell, named `local-<short task name>`.
3. **Report:** tell the user the session id and these commands, then stop:
   - `claude-local attach <id>` to watch, answer prompts, or give follow-ups;
   - `claude-local logs <id>` for recent output;
   - `claude-local stop <id>` when done.
4. **Afterwards:** do not review, test or fix the result unless the user asks. If they ask how it went, summarize from `claude-local logs <id>` and `git diff`.

Running `claude-local` in a terminal directly gives the same result without using any cloud tokens; mention it once if the user seems to use `/local-agent:solo` often.
