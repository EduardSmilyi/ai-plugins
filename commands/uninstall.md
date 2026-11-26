---
description: Remove the claude-local command before uninstalling the plugin
disable-model-invocation: true
---

Removing a plugin does not delete files its setup placed outside it. Run the line for this operating system and report each line of its output.

Windows, with the PowerShell tool:

```
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/setup.ps1" -Uninstall
```

Linux and macOS, with the Bash tool:

```
bash "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh" --uninstall
```

Then tell the user to finish with these, and do not run them yourself:

```
claude plugin uninstall local-agent@claude-local-agent
claude plugin marketplace remove claude-local-agent
```

The settings file is kept because it holds their token. Mention where it is and leave deleting it to them.
