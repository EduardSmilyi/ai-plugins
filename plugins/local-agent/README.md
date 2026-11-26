# local-agent

A Claude Code plugin that runs local-LLM agents alongside cloud models. The cloud session plans and reviews; scoped work goes to a second Claude Code process that talks to your local model.

Windows, Linux and macOS.

## How it works

```mermaid
flowchart LR
    main["Claude Code session\n(cloud model)"] -->|"brief"| wrapper["claude-local\n(local-agent/settings.json)"]
    wrapper --> worker["Claude Code worker"]
    worker --> server["Local LLM server"]
    worker -->|"result or SendMessage"| main
```

`claude-local` is `claude` with different settings: it skips the user-level `settings.json` and loads `~/.claude/local-agent/settings.json`. All arguments are passed through.

The built-in Agent tool cannot use the local model, so a worker is always a separate process. It can run one-shot, or as a background session that you can message and attach to.

## Requirements

- Claude Code on `PATH`.
- A local server that speaks the Anthropic API.
- Linux and macOS: `jq`, `node` or `python3`, to read the settings file.

## Install

```powershell
claude plugin marketplace add EduardSmilyi/ai-skills
```

```powershell
claude plugin install local-agent@ai-skills
```

## Setup

1. Start a new session and run `/local-agent:setup`. It installs `claude-local`.
2. It then gives you a line to run in your own terminal. That opens a dialog for the server URL, token (hidden), model, context window and max output. The token stays out of the chat.

| What | Where |
| :--- | :--- |
| `claude-local-agent` skill and `/local-agent:setup` | The plugin, managed by Claude Code |
| `claude-local` | The folder that holds `claude`, so it is already on `PATH` |
| Settings | `~/.claude/local-agent/settings.json` |

`CLAUDE_CONFIG_DIR` replaces `~/.claude` if you set it. `PATH` is never changed.

| Setup option (Windows / Linux, macOS) | Effect |
| :--- | :--- |
| `-Configure` / `--configure` | Ask for the settings again |
| `-InstallDir <dir>` / `--install-dir <dir>` | Put `claude-local` somewhere else, for example when the folder of `claude` is not writable |

After a plugin update, run `/local-agent:setup` again to refresh `claude-local`. A replaced launcher is kept with a `.bak` suffix.

## Configuration

The setup dialog covers the usual values. You can also edit the `env` block of the settings file.

| Variable | Meaning |
| :--- | :--- |
| `ANTHROPIC_BASE_URL` | Address of your local server |
| `ANTHROPIC_AUTH_TOKEN` | Server token |
| `ANTHROPIC_MODEL`, `ANTHROPIC_SMALL_FAST_MODEL`, `ANTHROPIC_DEFAULT_*_MODEL` | Model name served locally |
| `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, `CLAUDE_CODE_MAX_OUTPUT_TOKENS` | Limits that match your model |

Set `CLAUDE_LOCAL_SETTINGS` to use a different settings file.

Never put a real token in this repository. [settings.template.json](settings.template.json) is a template only.

## Usage

Name the local agent in your request, or type `/claude-local-agent`.

| Request | Uses the local model |
| :--- | :--- |
| `/claude-local-agent find every TODO in src` | Yes, explicit |
| "Use claude-local-agent to add tests for the parser" | Yes, explicit |
| "Run `claude-local` to summarize this module" | Yes, explicit |
| "Have the local model rename these methods" | Yes, implicit |
| "Offload this boilerplate to my local LLM" | Yes, implicit |
| "Delegate this investigation locally" | Yes, implicit |
| "Use a subagent to search the repo" | No, built-in agent |
| "Add a web worker for image resizing" | No |
| "Run the tests locally" | No |

Claude decides from the skill description, so implicit requests are less certain than explicit ones.

You can also run a worker yourself:

```powershell
claude-local -p "List the C# files that define a service." --allowedTools "Read,Grep,Glob"
```

The [skill](skills/claude-local-agent/SKILL.md) describes permissions, background sessions and review.

## Remove

Uninstall the plugin:

```powershell
claude plugin uninstall local-agent@ai-skills
```

That leaves what setup placed outside the plugin. Delete these yourself:

- `claude-local` (Windows: `claude-local.ps1`) and any `.bak` copy, in the folder that holds `claude`. Keep `claude` itself.
- `~/.claude/local-agent/`, which holds your token. Keep it if you plan to reinstall.

## Limitations

- Nothing technically restricts a worker's edits to the files in its brief. Review the diff.
- Workers get no shell access with the documented flags, so they cannot run tests or builds.
- Background sessions cannot use auto mode through a local server. Set `--permission-mode`.
- On Windows, `claude-local` is a PowerShell script, so it is not available from `cmd`.

## Troubleshooting

See the table in the [skill](skills/claude-local-agent/SKILL.md#troubleshooting).

## License

[MIT](LICENSE)
