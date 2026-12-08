---
name: plan
description: Plan a change in Claude Code's plan mode, then have the user's local LLM (a Claude Code worker started with claude-local) implement every step while you review and validate each one. Use when the user asks to plan something and let the local model, local agent or claude-local build it, or wants the local model to implement while you review. Not for an ordinary planning request that does not mention the local model.
argument-hint: "[what to build]"
---

# Plan, then the local agent builds

You plan and review; the local LLM implements. Plugin folder: `${CLAUDE_PLUGIN_ROOT}`. The result format, review checklist and troubleshooting are in `${CLAUDE_PLUGIN_ROOT}/reference/worker.md`.

## 1. Plan in plan mode

1. Enter plan mode with the `EnterPlanMode` tool (load it with ToolSearch if it is deferred). If you are already in plan mode, continue.
2. Follow plan mode's own rules: read-only exploration, clarifying questions, the plan file, and `ExitPlanMode` for approval, revising on the user's feedback.
3. Write the plan file with the sections in `${CLAUDE_PLUGIN_ROOT}/skills/plan/plan-template.md`. Each step must be small enough for one worker run and name its files.
4. End the plan with this section, unchanged:

   > ## Execution
   > Every step is implemented by the local agent through `claude-local`, not by you. Follow `${CLAUDE_PLUGIN_ROOT}/skills/plan/SKILL.md`, section 2, and `${CLAUDE_PLUGIN_ROOT}/reference/worker.md`. You review and validate each step.

   The approval dialog can clear the context, which drops this skill. The section keeps the instruction in the plan.

If plan mode is not available (for example in a `-p` session), stop and tell the user to run `/local-agent:plan` in an interactive session.

## 2. Build with the local agent

After approval, do not implement steps yourself. Run each worker with `run_in_background: true`, from the folder you work in, and wait for the notification.

1. The approved plan file (in `~/.claude/plans/`) is the brief. Send it on stdin; the worker gets no access to the plan folder, so it cannot change the plan.
2. **Step 1** (`--worker read` if the step only reads):

   ```bash
   claude-local --worker edit "Implement step 1 of the plan on stdin only." < '<plan file>'
   ```

   PowerShell: `Get-Content -Raw -Encoding UTF8 '<plan file>' | claude-local --worker edit "Implement step 1 of the plan on stdin only."`

3. **Later steps** continue the same worker, so it keeps the plan and its context:

   ```bash
   claude-local --worker edit --resume <session_id> "Implement step N only."
   ```

   If the worker loses track or reports context trouble, start a fresh run as in step 1, with "Implement step N of the plan on stdin only."
4. If a run ends with `subtype` `error_max_turns`, resume it once with "Finish the step and report."
5. **After each step:**
   - review the diff against that step's acceptance check;
   - run the project's checks;
   - send at most two fix rounds;
   - if it still fails, stop and ask the user whether to take the step back.
6. Do not continue past a step that failed its check.

Finish with a summary: each step, its result, what you checked, and anything left open. Git operations stay with the user.
