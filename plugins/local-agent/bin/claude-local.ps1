<#
.SYNOPSIS
    Runs Claude Code exactly like `claude`, but against the local model
    configured in the local-agent plugin.

.DESCRIPTION
    PowerShell. Linux, macOS and Git Bash use the `claude-local` shell script.

    Every argument is passed through unchanged to the real claude executable,
    so `claude-local -p "hi"`, `claude-local --bg ...`, `claude-local agents`
    etc. behave the same as their `claude` counterparts. stdin, stdout, stderr
    and the exit code are passed through as well.

    The user-level settings.json is skipped. Credentials (.credentials.json)
    are not settings and are still used as-is.
#>

$configDir = if ($env:CLAUDE_CONFIG_DIR) {
    $env:CLAUDE_CONFIG_DIR
} else {
    Join-Path $env:USERPROFILE '.claude'
}
# Written by the plugin's SessionStart hook; deleted when it is uninstalled.
$data = Get-ChildItem -Path (Join-Path $configDir 'plugins\data\local-agent-*') -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'env') } |
    Select-Object -First 1
if (-not $data) {
    [Console]::Error.WriteLine(@"
claude-local: no settings found.
  If the local-agent plugin is installed: run /plugin configure local-agent, then start a new session.
  If you uninstalled it: this file is left over, delete it: $PSCommandPath
"@)
    exit 1
}

# PATH first, then the folder this script was copied into (next to claude).
$claude = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1
if (-not $claude) {
    $claude = Get-Command (Join-Path $PSScriptRoot 'claude') -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
}
if (-not $claude) {
    [Console]::Error.WriteLine('claude-local: the claude executable was not found on PATH.')
    exit 1
}

# Run with `&`, this script shares the caller's process, so remember every
# variable it changes and put it back afterwards.
$previousEnv = @{}
function Set-ScopedEnv([string]$name, $value) {
    if (-not $previousEnv.ContainsKey($name)) {
        $previousEnv[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    }
    [Environment]::SetEnvironmentVariable($name, $value, 'Process')
}

try {
    # The desktop app passes this to child processes. With it set, requests to
    # the local server fail with 401.
    Set-ScopedEnv 'CLAUDE_CODE_ENTRYPOINT' $null

    # Claude Code does not apply the "env" block of a --settings file to the
    # variables it reads at startup (e.g. ANTHROPIC_BASE_URL), so export them.
    foreach ($line in Get-Content -LiteralPath (Join-Path $data.FullName 'env') -Encoding UTF8) {
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
            Set-ScopedEnv $Matches[1] $Matches[2]
        }
    }

    # Our flags go first; anything the caller passes is forwarded after them.
    & $claude.Source '--setting-sources' 'project,local' '--settings' (Join-Path $data.FullName 'settings.json') @args
    $exitCode = $LASTEXITCODE
} finally {
    foreach ($name in $previousEnv.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previousEnv[$name], 'Process')
    }
}
exit $exitCode
