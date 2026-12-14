---
name: delegate
description: Hand scoped tasks to the user's local LLM (a Claude Code worker started with claude-local) while you keep the planning and review. Use when the user asks the local agent, local model, local LLM, local worker or claude-local to do something, asks to offload or delegate work locally or to save cloud tokens, or when CLAUDE.md says to. Not for a plain request for a subagent, agent or worker, for web or service workers, or for running something on this machine ("run the tests locally"). For a full plan that the local model then builds, use local-agent:plan.
argument-hint: "[task]"
---

# Delegate to the local agent

You are the lead: you decide what to do and check the result. The local LLM does the scoped work. Read `${CLAUDE_PLUGIN_ROOT}/reference/worker.md` before the first run: it has the brief, the result format, background sessions and troubleshooting.

## 1. Split the work

- **Delegate:** investigation, working through documents or records, mechanical refactors, boilerplate, tests for existing behavior, and code from a decided design scoped to named files.
- **Keep:** design decisions, security-sensitive code, permission or config changes, git operations, and the final review.
- If the user explicitly asks to delegate something on the keep list, do it, with a one-line warning.
- Rules in the project's `CLAUDE.md` take precedence.
- Batch small related tasks into one brief: each run costs a worker start-up.

## 2. Brief and run

1. Note `git status --porcelain`.
2. Write the brief as described in `worker.md` and send it on stdin. When the task works through documents, records or other data, follow its section "Task data": do not work through the data yourself, and make sure the worker can read it. Use `--worker edit` only when the brief names the files; use `--worker read` for investigation.

   Bash:

   ```bash
   claude-local --worker edit "Carry out the brief on stdin." <<'EOF'
   <brief>
   EOF
   ```

   PowerShell:

   ```powershell
   @'
   <brief>
   '@ | claude-local --worker edit "Carry out the brief on stdin."
   ```

3. Run it with `run_in_background: true` and wait for the notification.
4. Use a background session (`--bg`, see `worker.md`) instead only when the user wants to watch or steer the worker.

## 3. Review and fix

1. Read the result: `is_error`, `subtype`, then the report in `structured_output`.
2. Review as described in `worker.md`: `git diff --stat`, then the diff, then the project's checks. For data, use the review in "Task data".
3. Send problems back to the same worker, at most two rounds per task:

   ```bash
   claude-local --worker edit --resume <session_id> "Fix: 1. ... 2. ..."
   ```

4. If it still fails, take the task back and do it yourself.

Tell the user what the worker changed, what you checked, and anything left open.
