# claude-local-agent

A [Claude Code plugin marketplace](https://code.claude.com/docs/en/plugin-marketplaces).

## Plugins

| Plugin | Description |
| :--- | :--- |
| [local-agent](plugins/local-agent/README.md) | Run local-LLM Claude Code agents alongside cloud models (Windows, Linux, macOS) |

## Use the marketplace

Add it once, from your terminal or the `/plugin` menu:

```powershell
claude plugin marketplace add EduardSmilyi/claude-local-agent
```

Install a plugin:

```powershell
claude plugin install local-agent@claude-local-agent
```

Then start a new session. Some plugins need a setup step; see the plugin's README.

## Update

```powershell
claude plugin marketplace update claude-local-agent
```

```powershell
claude plugin update local-agent@claude-local-agent
```

## Remove

```powershell
claude plugin uninstall local-agent@claude-local-agent
```

```powershell
claude plugin marketplace remove claude-local-agent
```

Check the plugin's README first: it may have placed files outside the plugin.

## Repository layout

```text
.claude-plugin/marketplace.json    catalog of the plugins
plugins/<name>/
    .claude-plugin/plugin.json     name, version, description
    README.md
    LICENSE
    skills/ commands/ scripts/     whatever the plugin provides
```

## Add a plugin

1. Create `plugins/<name>/` with `.claude-plugin/plugin.json`, a README and a license. Claude Code copies only this folder on install, so a plugin must not reference files outside it.
2. Add an entry with `"source": "./plugins/<name>"` to [marketplace.json](.claude-plugin/marketplace.json).
3. Add a row to the table above.
4. Validate both manifests:

   ```powershell
   claude plugin validate .
   ```

   ```powershell
   claude plugin validate plugins/<name>
   ```

5. Try it from a clone before publishing: `claude --plugin-dir plugins/<name>`.

Raise `version` in `plugin.json` with every released change. Installed copies update only when it changes.

## License

[MIT](LICENSE)
