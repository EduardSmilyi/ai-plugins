# Running local workers

Shared by the `delegate`, `plan` and `solo` skills.

`claude-local` is `claude` running against the local LLM from the plugin's options. It takes every `claude` flag. The built-in Agent tool cannot use the local model, so a worker is always a separate `claude-local` process.

## What `--worker` adds

`claude-local --worker read|edit [claude arguments]` starts a scoped worker. It must be the first argument.

| Mode | Tools | Permissions |
| :--- | :--- | :--- |
| `read` | Read, Grep, Glob | read only |
| `edit` | Read, Grep, Glob, Edit, Write | edits inside the working folder are accepted |

- **Always:** no shell, and the worker rules (scope, no git, no questions, the report). Do not repeat those rules in a brief.
- **Unless `--bg` is given:** a one-shot run (`-p`) that prints one JSON object with a report checked against the report schema, turns approval prompts into denials instead of a hang, stops after 40 turns, and leaves out the memory instructions. A stopped server fails within seconds; to allow more retries, for example for a server that answers 503 while it loads the model, set `CLAUDE_CODE_MAX_RETRIES` before the call.
- Arguments after the mode are passed to `claude` after these flags, so they can override them, for example `--max-turns 80`.
- Put the prompt right after the mode. A prompt placed after a list flag such as `--add-dir` or `--allowedTools` is read as one more value of that flag.

## The brief

The worker starts with no memory of this conversation. Send it on stdin, so it needs no file and no turn to read one:

- Goal, and what done looks like.
- The exact files in scope, by path.
- The project rules that apply (from `CLAUDE.md` or `AGENTS.md`), quoted, since the worker may not weigh them as you do.
- Facts you already found, so the worker does not search again: function names, line ranges, patterns to copy.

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

- The quoted heredoc (`<<'EOF'`) and the single-quoted here-string (`@'`, with `'@` at the start of its line) pass the brief unchanged, quotes and `$` included.
- Run it from the folder you work in, with the shell tool and `run_in_background: true`; you are notified when it exits. Short `read` runs can run in the foreground.
- **Git worktrees:** run from a worktree and the worker edits that worktree; the main checkout is not touched.
- Edits outside the working folder are denied. Add `--add-dir '<folder>'` after the prompt when the task needs another folder.
- Run one worker at a time: a local server usually serves one request at a time. Run several only if the user says the server handles it.

## Reading the result

stdout is one JSON object:

| Field | Use |
| :--- | :--- |
| `is_error` | `true`: the run failed, whatever `subtype` says (for example, the server is down). Read `result` for the reason. |
| `subtype` | `success`, or `error_max_turns` when the worker hit the turn limit: resume once with "Finish the step and report." |
| `structured_output` | The report: `status` (`done`, `partial`, `blocked`), `summary`, `files_changed`, `assumptions`, `open_questions` |
| `session_id` | Pass to `--resume` for a fix round or the next step |
| `permission_denials` | Tool calls that were refused; often the reason for `partial` or `blocked` |
| `result` | The worker's final text; use it when `structured_output` is missing (some local models cannot produce it) |

## Fix round

Continue the same worker with its context instead of writing a new brief:

```bash
claude-local --worker edit --resume <session_id> "Fix: 1. ... 2. ..."
```

Give at most two fix rounds for one task. If it still fails, take the task back and do it yourself.

## Background session

For `solo`, or when the user wants to watch or steer a worker. It is an interactive session running in the background, with no JSON report. It edits the checkout in place, or the worktree it was started in.

```bash
claude-local --worker edit --bg "<prompt>" --name local-<task>
```

- It prints `backgrounded · <id> · <name>`. Note the id: `stop` and `logs` need it, not the name.
- **State:** `claude-local agents --json --all` lists `id`, `sessionId`, `name`, `state` (`working`, `blocked`, `done`, `failed`, `stopped`) and `status`.
- **`blocked`** means it waits for a permission prompt. Tell the user to answer it with `claude-local attach <id>`. Do not loosen the worker's permissions to get past it.
- **Output:** `claude-local logs <id>`.
- **Follow-ups:** the user attaches and types. `claude-local --resume` on a running session starts a copy instead of continuing it, so do not use it for messages.
- **Stop:** `claude-local stop <id>`. Stop only sessions you started, and only when the work is accepted or abandoned.
- Never use auto mode: its safety check does not work through a local server, so every action is refused.
- A background session needs a trusted folder. On `Workspace not trusted`, the user runs `claude` once in that folder and answers the trust prompt. Do not work around it.

## Review

- Treat the report as unverified. Note `git status --porcelain` before a run, so changes that were already there are not blamed on the worker.
- Start with `git diff --stat`: every changed file must be in the brief and in `files_changed`. Then read the diff for scope creep, deleted code, placeholder code and changed tests.
- Run the project's checks (tests, build, lint) yourself: the worker cannot.
- Never ask a worker to do something that was denied or blocked in this session.

## Troubleshooting

| Symptom | Check |
| :--- | :--- |
| `claude-local` not found | Start a new session with the plugin enabled. |
| `no settings found` | The user runs `/plugin configure local-agent`, then starts a new session. On Windows the setup hook needs Git for Windows. |
| `local-worker-rules.md is missing` | Start a new session: the setup hook writes it. |
| `usage: claude-local --worker read\|edit` | Give the mode right after `--worker`. |
| `claude.cmd runs through cmd.exe, which garbles arguments` | Claude Code was installed with npm. The user switches to the native build with `claude install`. Until then, run workers from Bash. |
| Changed options have no effect | Start a new session: the hook applies them at session start. |
| `401 missing or wrong API key` | The user re-enters the token with `/plugin configure local-agent`, then starts a new session. |
| Connection errors, `is_error` within seconds | Is the local server running, and does it match the Server URL option? |
| Edits denied | A path outside the working folder, or a short Windows path such as `NAME~1`. Use long paths, and `--add-dir` for other folders. |
| `"..." was read as a value of --add-dir` | Put the prompt right after the mode. |
| `structured_output` missing | Read `result` instead. |
| `Workspace not trusted` | See Background session. |
| `Auto mode can't check actions in this session` | The worker was started in auto mode. Stop it and start it with `--worker`. |
| `claude.ai connectors are disabled`, `unrecognized_model` | Expected with a local model. |

Never read, print or copy the files in the plugin's data folder (`~/.claude/plugins/data/local-agent-*`): they hold the token. `--worker` reads what it needs from there itself. The user sets values with `/plugin configure local-agent`; never ask for them in chat.
