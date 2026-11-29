# local-agent

A Claude Code plugin that runs local-LLM agents alongside cloud models. The cloud session plans and reviews; scoped work goes to a second Claude Code process that talks to your local model.

Windows, Linux and macOS.

## How it works

```mermaid
flowchart LR
    main["Claude Code session\n(cloud model)"] -->|"brief"| wrapper["claude-local\n(plugin options)"]
    wrapper --> worker["Claude Code worker"]
    worker --> server["Local LLM server"]
    worker -->|"result or SendMessage"| main
```

`claude-local` is `claude` with different settings: it skips the user-level `settings.json` and uses the server and model from the plugin's options. All arguments are passed through.

So that a local session stays local, `claude-local` ignores `ANTHROPIC_API_KEY`, `ANTHROPIC_CUSTOM_HEADERS`, `CLAUDE_CODE_SUBAGENT_MODEL` and the cloud provider switches (`CLAUDE_CODE_USE_BEDROCK`, `_VERTEX` and the like), whether they come from your shell or from a project's settings.

The built-in Agent tool cannot use the local model, so a worker is always a separate process. It can run one-shot, or as a background session that you can message and attach to.

## Requirements

- Claude Code on `PATH`.
- A local server that speaks the Anthropic API.
- Windows: [Git for Windows](https://git-scm.com/downloads/win), because the setup hook runs in `bash`.

## Install

```powershell
claude plugin marketplace add EduardSmilyi/ai-plugins
```

```powershell
claude plugin install local-agent@ai-plugins
```

## Setup

1. In Claude Code, run `/plugin configure local-agent` and enter the values.
2. Start a new session.

| Option | Meaning |
| :--- | :--- |
| Server URL | Address of your local server (required) |
| Model name | Model served locally (required) |
| Server token | Empty if the server needs none |
| Context window, tokens | Default 204800 |
| Max output, tokens | Default 25600 |

Never put a real token in this repository.

### What the plugin does on session start

| What | Where |
| :--- | :--- |
| Writes your options for `claude-local`, including the token **in plain text** | The plugin's data folder, `~/.claude/plugins/data/local-agent-ai-plugins/` |
| Copies `claude-local` so you can use it in your own terminal | The folder that holds `claude` |

Inside Claude sessions `claude-local` also works straight from the plugin's `bin/` folder. After an update or a change of options, start a new session to apply it.

## Usage

### Local session in your terminal

Run `claude-local` instead of `claude` to work with the local model directly, with no cloud session involved. In your project folder:

```powershell
claude-local
```

It opens the usual interactive Claude Code session, running against your local server. It takes the same arguments as `claude`, for example to continue the last conversation in that folder:

```powershell
claude-local --continue
```

Before the first run, finish [Setup](#setup): configure the plugin, then start one `claude` session so that `claude-local` and its settings are written.

Your user-level `settings.json` is not loaded, so permissions, hooks and plugins set there do not apply. Project settings still do.

### From a cloud session

Name the local agent in your request, or type `/local-agent`.

| Request | Uses the local model |
| :--- | :--- |
| `/local-agent find every TODO in src` | Yes, explicit |
| "Use local-agent to add tests for the parser" | Yes, explicit |
| "Run `claude-local` to summarize this module" | Yes, explicit |
| "Have the local model rename these methods" | Yes, implicit |
| "Offload this boilerplate to my local LLM" | Yes, implicit |
| "Delegate this investigation locally" | Yes, implicit |
| "Use a subagent to search the repo" | No, built-in agent |
| "Add a web worker for image resizing" | No |
| "Run the tests locally" | No |

Claude decides from the skill description, so implicit requests are less certain than explicit ones.

You can also run a one-shot worker yourself:

```powershell
claude-local -p "List the C# files that define a service." --allowedTools "Read,Grep,Glob"
```

The [skill](skills/local-agent/SKILL.md) describes permissions, background sessions and review.

## Remove

```powershell
claude plugin uninstall local-agent@ai-plugins
```

This deletes the plugin's data folder, with the settings and token in it.

> **One file stays behind.** Claude Code has no uninstall hook, so the copy of `claude-local` (Windows: `claude-local.ps1`) in the folder that holds `claude` is not removed. Delete it yourself. Keep `claude`.

## Limitations

- Nothing technically restricts a worker's edits to the files in its brief. Review the diff.
- Workers get no shell access with the documented flags, so they cannot run tests or builds.
- Background sessions cannot use auto mode through a local server. Set `--permission-mode`.
- On Windows, the copy next to `claude` is a PowerShell script, so your own `cmd` or Git Bash terminal cannot run it. Use PowerShell.
- Windows blocks PowerShell scripts by default. If you see "running scripts is disabled on this system", you can allow local scripts for your account with `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`. This changes a security setting, so check your organization's rules first.
- Git Bash rewrites an argument that starts with `/` into a Windows path, so `claude-local -p "/local-agent ..."` arrives garbled there. Use PowerShell, or do not start the prompt with `/`.

## Troubleshooting

See the table in the [skill](skills/local-agent/SKILL.md#troubleshooting).

## License

[MIT](LICENSE)
