# Running local workers

Shared by the `delegate`, `plan` and `solo` skills. `<plugin>` below is the plugin folder named in the skill you are following. Use full long paths everywhere: a short Windows path such as `NAME~1` makes the worker's file access fail.

`claude-local` is `claude` running against the local LLM from the plugin's options. It takes every `claude` flag. The built-in Agent tool cannot use the local model, so a worker is always a separate `claude-local` process.

## The brief

The worker starts with no memory of this conversation. Write a brief file in the scratchpad directory (or, for `plan`, use the approved plan file) with:

- Goal, and what done looks like.
- The exact files in scope, by path.
- The project rules that apply (from `CLAUDE.md` or `AGENTS.md`), quoted, since the worker may not weigh them as you do.
- Facts you already found, so the worker does not search again: function names, line ranges, patterns to copy.

The worker's own rules (scope, no git, no questions, the report) come from `<plugin>/reference/local-worker-rules.md`; do not repeat them.

## One-shot run

Put the prompt right after `-p`. A prompt placed after `--tools`, `--allowedTools`, `--disallowedTools` or `--add-dir` is read as one more value of that flag.

Bash:

```bash
claude-local -p "Read the brief at <brief file> and carry it out." \
  --output-format json --json-schema "$(cat '<plugin>/reference/report.schema.json')" \
  --append-system-prompt-file '<plugin>/reference/local-worker-rules.md' \
  --permission-prompts none --exclude-dynamic-system-prompt-sections --max-turns 40 \
  <preset> --add-dir '<brief folder>'
```

PowerShell:

```powershell
claude-local -p "Read the brief at <brief file> and carry it out." `
  --output-format json --json-schema (Get-Content -Raw '<plugin>\reference\report.schema.json') `
  --append-system-prompt-file '<plugin>\reference\local-worker-rules.md' `
  --permission-prompts none --exclude-dynamic-system-prompt-sections --max-turns 40 `
  <preset> --add-dir '<brief folder>'
```

| Preset | Flags |
| :--- | :--- |
| Investigation | `--tools "Read,Grep,Glob"` |
| Edits | `--permission-mode acceptEdits --tools "Read,Grep,Glob,Edit,Write"` |

- **Why these flags:** `--tools` loads only those tools, so the worker has no shell and a shorter system prompt, which matters for a small local context window. `--permission-prompts none` turns any approval prompt into a denial instead of a hang. `--exclude-dynamic-system-prompt-sections` keeps the start of every prompt identical, so local servers that cache prompt prefixes reuse it. `--max-turns` stops a looping worker.
- **Edits stay inside the project.** `acceptEdits` covers the working folder and `--add-dir` folders only; anything else is denied.
- Run it with the shell tool and `run_in_background: true`; you are notified when it exits. Short investigations can run in the foreground.
- Run one worker at a time: a local server usually serves one request at a time. Run several only if the user says the server handles it.

## Reading the result

stdout is one JSON object:

| Field | Use |
| :--- | :--- |
| `structured_output` | The report: `status`, `summary`, `files_changed`, `assumptions`, `open_questions` |
| `session_id` | Pass to `--resume` for a fix round |
| `is_error`, `subtype` | `subtype` is `success` when the run finished normally |
| `permission_denials` | Tool calls that were refused; often the reason for `partial` or `blocked` |
| `result` | The worker's final text; use it when `structured_output` is missing (some local models cannot produce it) |

## Fix round

Continue the same worker with its context, instead of writing a new brief. Same flags as the run, plus `--resume`:

```bash
claude-local -p "Fix these review findings: 1. ... 2. ..." --resume <session_id> <same flags>
```

Give at most two fix rounds for one task. If it still fails, take the task back and do it yourself.

## Background session

For work the user wants to watch, or `solo`. It is an interactive session running in the background, with no JSON report.

```bash
claude-local --bg "Read the brief at <brief file> and carry it out." --name local-<task> \
  --append-system-prompt-file '<plugin>/reference/local-worker-rules.md' \
  --permission-mode acceptEdits --tools "Read,Grep,Glob,Edit,Write" --add-dir '<brief folder>'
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

- Treat the report as unverified. Check `git status` and `git diff`: every changed file must be in the brief and in `files_changed`.
- Read the diff for scope creep, deleted code, placeholder code and changed tests.
- Run the project's checks (tests, build, lint) yourself: the worker cannot.
- Never ask a worker to do something that was denied or blocked in this session.

## Troubleshooting

| Symptom | Check |
| :--- | :--- |
| `claude-local` not found | Start a new session with the plugin enabled. |
| `no settings found` | The user runs `/plugin configure local-agent`, then starts a new session. On Windows the setup hook needs Git for Windows. |
| Changed options have no effect | Start a new session: the hook applies them at session start. |
| `401 missing or wrong API key` | The user re-enters the token with `/plugin configure local-agent`, then starts a new session. |
| Connection errors | Is the local server running, and does it match the Server URL option? |
| Edits denied | A path outside the project, or a short `~1` path. Use long paths, and `--add-dir` for other folders. |
| `"..." was read as a value of --tools` | Put the prompt before the list flags. |
| `structured_output` missing | Read `result` instead. |
| `Workspace not trusted` | See Background session. |
| `Auto mode can't check actions in this session` | The worker was started in auto mode. Stop it and set `--permission-mode`. |
| `claude.ai connectors are disabled`, `unrecognized_model` | Expected with a local model. |

Never read, print or copy the files in the plugin's data folder (`~/.claude/plugins/data/local-agent-*`): they hold the token. The user sets values with `/plugin configure local-agent`; never ask for them in chat.
