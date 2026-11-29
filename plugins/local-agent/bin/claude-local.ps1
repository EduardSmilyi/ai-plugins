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
    # PowerShell on Linux and macOS has no USERPROFILE.
    Join-Path $(if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }) '.claude'
}
# Written by the plugin's SessionStart hook; deleted when it is uninstalled.
$data = Get-ChildItem -Path (Join-Path $configDir 'plugins/data/local-agent-*') -Directory -ErrorAction SilentlyContinue |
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

# Windows PowerShell drops quotes and empty strings when it builds a command
# line, so build it here. Newer PowerShell does this correctly by itself.
function ConvertTo-NativeArgument([string]$value) {
    if ($value -ne '' -and $value -notmatch '[\s"]') { return $value }
    # Double the backslashes before a quote, including the closing one.
    '"' + ($value -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}
$buildCommandLine = $args.Count -gt 0 -and $PSVersionTable.PSVersion -lt [version]'7.3' -and
    $claude.Source -like '*.exe'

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
    $flags = '--setting-sources', 'project,local', '--settings', (Join-Path $data.FullName 'settings.json')
    if ($buildCommandLine) {
        # An unquoted a,b arrives as an array: pass its items one by one.
        $line = @($args | ForEach-Object { $_ } | ForEach-Object { ConvertTo-NativeArgument $_ }) -join ' '
        Set-ScopedEnv 'CLAUDE_LOCAL_ARGS' $line
    }

    # A script does not hand a PowerShell pipeline on by itself. Under
    # `powershell -File` there is no command line, and claude must inherit the
    # process's stdin untouched.
    if ($MyInvocation.ExpectingInput -and $MyInvocation.Line) {
        # Send UTF-8 without a byte-order mark. The Windows PowerShell default
        # turns non-ASCII characters into "?".
        $utf8 = New-Object Text.UTF8Encoding($false)
        $previousOutputEncoding = $global:OutputEncoding
        $global:OutputEncoding = $utf8
        try {
            $previousInputEncoding = [Console]::InputEncoding
            [Console]::InputEncoding = $utf8
        } catch {
            # No console to configure.
            $previousInputEncoding = $null
        }
        # Not written as $input: merely naming that makes `powershell -File` consume
        # the process's stdin.
        $piped = Get-Variable -Name input -ValueOnly
        if ($buildCommandLine) {
            $piped | & $claude.Source @flags --% %CLAUDE_LOCAL_ARGS%
        } else {
            $piped | & $claude.Source @flags @args
        }
    } elseif ($buildCommandLine) {
        & $claude.Source @flags --% %CLAUDE_LOCAL_ARGS%
    } else {
        & $claude.Source @flags @args
    }
    $exitCode = $LASTEXITCODE
} finally {
    if ($utf8) {
        $global:OutputEncoding = $previousOutputEncoding
        if ($previousInputEncoding) { [Console]::InputEncoding = $previousInputEncoding }
    }
    foreach ($name in $previousEnv.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previousEnv[$name], 'Process')
    }
}
exit $exitCode
