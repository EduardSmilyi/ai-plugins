# eduardsmilyi-ai-plugins

A [Claude Code plugin marketplace](https://code.claude.com/docs/en/plugin-marketplaces).

## Plugins

| Plugin | Description |
| :--- | :--- |
| [local-agent](plugins/local-agent/README.md) | Run local-LLM Claude Code agents alongside cloud models (Windows, Linux, macOS) |

## Use the marketplace

Add it once, from your terminal or the `/plugin` menu:

```powershell
claude plugin marketplace add EduardSmilyi/ai-plugins
```

Install a plugin:

```powershell
claude plugin install local-agent@eduardsmilyi-ai-plugins
```

Some plugins need configuring first; see the plugin's README.

## Update

```powershell
claude plugin marketplace update eduardsmilyi-ai-plugins
```

```powershell
claude plugin update local-agent@eduardsmilyi-ai-plugins
```

## Remove

```powershell
claude plugin uninstall local-agent@eduardsmilyi-ai-plugins
```

```powershell
claude plugin marketplace remove eduardsmilyi-ai-plugins
```

Check the plugin's README: it may have placed files outside the plugin.

## Repository layout

```text
.claude-plugin/marketplace.json    catalog of the plugins
plugins/<name>/
    .claude-plugin/plugin.json     name, version, description
    README.md
    LICENSE
    skills/ hooks/ bin/            whatever the plugin provides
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
