---
name: delegate
description: Hand scoped tasks to the user's local LLM (a Claude Code worker started with claude-local) while you keep the planning and review. Use when the user asks the local agent, local model, local LLM, local worker or claude-local to do something, asks to offload or delegate work locally or to save cloud tokens, or when CLAUDE.md says to. Not for a plain request for a subagent, agent or worker, for web or service workers, or for running something on this machine ("run the tests locally"). For a full plan that the local model then builds, use local-agent:plan.
argument-hint: "[task]"
---

# Delegate to the local agent

You are the lead: you decide what to do and check the result. The local LLM does the scoped work. Plugin folder: `${CLAUDE_PLUGIN_ROOT}`. Read `${CLAUDE_PLUGIN_ROOT}/reference/worker.md` before the first run: it has the commands, flags, result format and troubleshooting.

## 1. Split the work

- **Delegate:** investigation, mechanical refactors, boilerplate, tests for existing behavior, and code from a decided design scoped to named files.
- **Keep:** design decisions, security-sensitive code, permission or config changes, git operations, and the final review.
- If the user explicitly asks to delegate something on the keep list, do it, with a one-line warning.
- Rules in the project's `CLAUDE.md` take precedence.

## 2. Brief and run

1. Write the brief as described in `worker.md`.
2. Run a one-shot worker with the Investigation or Edits preset. Use Edits only when the brief names the files.
3. Use a background session instead only when the user wants to watch or steer the worker.

## 3. Review and fix

1. Read the report, then review as described in `worker.md`: `git diff`, scope, the project's checks.
2. Send problems back with a fix round (`--resume <session_id>`), at most two per task.
3. If it still fails, take the task back and do it yourself.

Tell the user what the worker changed, what you checked, and anything left open.
