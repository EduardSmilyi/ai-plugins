---
description: Install or update the claude-local command and its settings
disable-model-invocation: true
---

Run the line for this operating system and report each line of its output.

Windows, with the PowerShell tool:

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/setup.ps1"
```

Linux and macOS, with the Bash tool:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh"
```

- If the settings are not filled in, or the user wants to change them, give them the same line with `-Configure` (Windows) or `--configure` to run in their own terminal. It asks for a token, so do not run the dialog yourself or collect values in chat.
- Do not read, print, or edit the settings file.
- Do not change `PATH`. If the folder is not on it, tell the user how to add it.
