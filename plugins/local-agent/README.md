# local-agent

A Claude Code plugin that runs local-LLM agents alongside cloud models. The cloud session plans and reviews; scoped work goes to a second Claude Code process that talks to your local model.

Windows, Linux and macOS.

## How it works

```mermaid
flowchart LR
    main["Claude Code session\n(cloud model)"] -->|"brief"| wrapper["claude-local\n(plugin options)"]
    wrapper --> worker["Claude Code worker"]
    worker --> server["Local LLM server"]
    worker -->|"JSON report"| main
```

`claude-local` is `claude` with different settings: it skips the user-level `settings.json` and uses the server and model from the plugin's options. All arguments are passed through.

So that a local session stays local, `claude-local` ignores `ANTHROPIC_API_KEY`, `ANTHROPIC_CUSTOM_HEADERS`, `CLAUDE_CODE_SUBAGENT_MODEL` and the cloud provider switches (`CLAUDE_CODE_USE_BEDROCK`, `_VERTEX` and the like), whether they come from your shell or from a project's settings.

The built-in Agent tool cannot use the local model, so a worker is always a separate process. It runs one-shot with a JSON report, or as a background session that you can attach to.

## Requirements

- Claude Code on `PATH`.
- A local server that speaks the Anthropic API.
- Windows: [Git for Windows](https://git-scm.com/downloads/win), because the setup hook runs in `bash`.

## Install

```powershell
claude plugin marketplace add EduardSmilyi/ai-plugins
```

```powershell
claude plugin install local-agent@eduardsmilyi-ai-plugins
```

## Setup

1. In Claude Code, run `/plugin configure local-agent` and enter the values.
2. Start a new session.
3. **Windows only**, to run `claude-local` in your own PowerShell window: allow local scripts for your account once. Windows blocks them by default. Claude sessions do not need this.

   ```powershell
   Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
   ```

   Scripts made on your computer then run, and unsigned downloaded scripts are still blocked. This changes a security setting, so check your organization's rules first. `Get-ExecutionPolicy -List` shows the current values.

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
| Writes your options for `claude-local`, including the token **in plain text** | The plugin's data folder, `~/.claude/plugins/data/local-agent-eduardsmilyi-ai-plugins/` |
| Copies the worker rules and report schema for `claude-local --worker` | The same data folder |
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

To start a scoped worker instead, put `--worker read` (file reading only) or `--worker edit` (file reading and editing) first. It has no shell, follows the [worker rules](reference/local-worker-rules.md), and prints a JSON report when it is done:

```powershell
claude-local --worker read "List the C# files that define a service."
```

Add `--bg` to run it as a background session that you can attach to. Any other `claude` argument still works after the mode, for example `--max-turns 80`. The details are in [reference/worker.md](reference/worker.md).

### From a cloud session

Three skills, one per way of working:

| Command | Who does what | Cloud review |
| :--- | :--- | :--- |
| `/local-agent:delegate` | The cloud model splits the work and keeps design and git; the local model does scoped tasks | Every result |
| `/local-agent:plan` | The cloud model plans in Claude's plan mode; after you approve, the local model implements every step | Every step, against its check |
| `/local-agent:solo` | The local model does the whole task in a background session; only its final result is shown in the chat | None |

Typing `/local-agent` in the chat box lists all three. In `-p` prompts and scripts, write the full name.

Claude also starts `delegate` and `plan` without the command when your request mentions the local model. `solo` starts only from its command, because nothing checks its result. The first `solo` run in a conversation reminds you that `claude-local` in your own terminal is more efficient: it shows every step live, while the chat shows only the result and spends cloud tokens on it.

| Request | Skill |
| :--- | :--- |
| `/local-agent:delegate find every TODO in src` | delegate |
| "Have the local model rename these methods" | delegate |
| "Offload this boilerplate to my local LLM" | delegate |
| "Run `claude-local` to summarize this module" | delegate |
| "Plan the caching layer and let the local model build it" | plan |
| `/local-agent:solo add input validation to the signup form` | solo |
| "Use a subagent to search the repo" | none, built-in agent |
| "Plan the caching layer" | none, ordinary plan mode |
| "Run the tests locally" | none |

Automatic matches are less certain than the commands.

**Documents and other data:** the cloud model plans from file names, counts and formats, and leaves reading the contents to the local model. When the structure of the files affects the plan, it may open up to three samples, and asks you first if they may hold personal or confidential data. What a worker can read depends on your local model and tools. Where needed, the cloud session first converts the files with the tools on your machine, without looking at the result. If you want the cloud model to read all the files, say so in your request.


**How workers run:** each worker is a `claude-local --worker` process: only the file tools it needs, no shell, the rules in [reference/local-worker-rules.md](reference/local-worker-rules.md), and a JSON report checked against [reference/report.schema.json](reference/report.schema.json). The brief or plan reaches it on stdin. Fixes and later plan steps continue the same worker session with `--resume`, so it keeps its context. Background sessions (`solo`, or `delegate` when you want to watch) can be followed with `claude-local agents`, `attach <id>`, `logs <id>` and `stop <id>`. The details are in [reference/worker.md](reference/worker.md).

## Remove

```powershell
claude plugin uninstall local-agent@eduardsmilyi-ai-plugins
```

This deletes the plugin's data folder, with the settings and token in it.

> **One file stays behind.** Claude Code has no uninstall hook, so the copy of `claude-local` (Windows: `claude-local.ps1`) in the folder that holds `claude` is not removed. Delete it yourself. Keep `claude`.

## Limitations

- Nothing technically restricts a worker's edits to the files in its brief. Review the diff.
- A worker's report goes to the cloud model, and so do the result files it reviews. Workers are told to leave personal details out of the report, but nothing enforces that.
- Workers get no shell, so they cannot run tests or builds. The cloud model runs them in `delegate` and `plan`; in `solo` nobody does. They also cannot convert files they are unable to read.
- Workers edit the folder they start in. When the Claude session works in a git worktree, its workers edit that worktree and leave the main checkout alone.
- Background workers edit your checkout in place: the plugin's settings turn off the worktree isolation that background sessions otherwise require.
- A background worker that hits a permission prompt waits (state `blocked`) until you answer it with `claude-local attach <id>`.
- `/local-agent:plan` needs an interactive session, because it uses plan mode.
- Background sessions cannot use auto mode through a local server. Set `--permission-mode`.
- On Windows, the copy next to `claude` is a PowerShell script, so your own `cmd` or Git Bash terminal cannot run it. Use PowerShell.
- In PowerShell, `--worker` needs Claude Code's native build (`claude.exe`). npm installs `claude.cmd`, which runs through `cmd.exe` and garbles arguments with double quotes, so `claude-local` stops with an error instead. Run `claude install` to switch to the native build.
- Windows blocks PowerShell scripts by default, so your own PowerShell window needs step 3 of [Setup](#setup) before it can run `claude-local`.
- Git Bash rewrites an argument that starts with `/` into a Windows path, so `claude-local -p "/local-agent ..."` arrives garbled there. Use PowerShell, or do not start the prompt with `/`.

## Troubleshooting

**`claude-local.ps1 cannot be loaded because running scripts is disabled on this system`** in your PowerShell window: run the command from step 3 of [Setup](#setup). It applies right away. If it reports that a setting at a more specific scope overrides it, your organization sets the policy; ask your administrator.

For everything else, see the table in [reference/worker.md](reference/worker.md#troubleshooting).

## License

[MIT](LICENSE)
