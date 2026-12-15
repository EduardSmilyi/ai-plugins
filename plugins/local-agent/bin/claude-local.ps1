<#
.SYNOPSIS
    Runs Claude Code exactly like `claude`, but against the local model
    configured in the local-agent plugin.

.DESCRIPTION
    For PowerShell on Windows only. Linux, macOS and Git Bash use the
    `claude-local` shell script.

    Every argument is passed through unchanged to the real claude executable,
    so `claude-local -p "hi"`, `claude-local --bg ...`, `claude-local agents`
    etc. behave the same as their `claude` counterparts. stdin, stdout, stderr
    and the exit code are passed through as well.

    The user-level settings.json is skipped, except by the background session
    commands (attach, logs, stop, kill, respawn, rm). Credentials
    (.credentials.json) are not settings and are still used as-is.

    claude-local --worker read|edit [claude arguments]
    starts a scoped worker: only the file tools of that mode, the worker rules,
    and, unless --bg is given, a one-shot run that prints a JSON report.
    Arguments after the mode can override the added flags.
#>

$configDir = if ($env:CLAUDE_CONFIG_DIR) {
    $env:CLAUDE_CONFIG_DIR
} else {
    Join-Path $env:USERPROFILE '.claude'
}
# Written by the plugin's SessionStart hook; deleted when it is uninstalled.
# The folder of the published marketplace wins over any other install.
$data = Get-ChildItem -Path (Join-Path $configDir 'plugins\data\local-agent-*') -Directory -ErrorAction SilentlyContinue |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'env') } |
    Sort-Object { $_.Name -ne 'local-agent-eduardsmilyi-ai-plugins' } |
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

# The caller's arguments, without --worker and its mode.
$rest = @($args)
$workerFlags = @()
$workerEnv = $false
if ($rest.Count -gt 0 -and $rest[0] -ceq '--worker') {
    # --tools takes a list, so it goes first: anything after it that is not a
    # flag, such as the prompt, would be read as one more tool.
    $mode = if ($rest.Count -gt 1) { $rest[1] } else { '' }
    switch -CaseSensitive ($mode) {
        'read' { $workerFlags = @('--tools', 'Read,Grep,Glob') }
        'edit' { $workerFlags = @('--tools', 'Read,Grep,Glob,Edit,Write', '--permission-mode', 'acceptEdits') }
        default {
            [Console]::Error.WriteLine('usage: claude-local --worker read|edit [claude arguments]')
            exit 2
        }
    }
    $rest = @($rest | Select-Object -Skip 2)
    # The SessionStart hook copies these from the plugin.
    $rules = Join-Path $data.FullName 'local-worker-rules.md'
    $schema = Join-Path $data.FullName 'report.schema.json'
    foreach ($file in $rules, $schema) {
        if (-not (Test-Path -LiteralPath $file)) {
            [Console]::Error.WriteLine("claude-local: $file is missing. Start a new Claude session to write it.")
            exit 1
        }
    }
    $workerFlags += '--append-system-prompt-file', $rules
    if (-not ($rest | Where-Object { $_ -ceq '--bg' -or $_ -ceq '--background' })) {
        $workerFlags += '-p', '--output-format', 'json',
            '--json-schema', (Get-Content -Raw -LiteralPath $schema -Encoding UTF8),
            '--permission-prompts', 'none', '--exclude-dynamic-system-prompt-sections', '--max-turns', '40'
        $workerEnv = $true
    }
}

$buildCommandLine = ($workerFlags.Count + $rest.Count) -gt 0 -and
    $PSVersionTable.PSVersion -lt [version]'7.3' -and $claude.Source -like '*.exe'

# npm installs claude.cmd, which runs through cmd.exe. That loses double quotes
# and empty arguments whatever PowerShell does, so claude would get different
# arguments. The report schema of --worker always has quotes.
if ($claude.Source -notlike '*.exe' -and
    @(@($workerFlags) + @($rest) | ForEach-Object { $_ } | Where-Object { "$_" -eq '' -or "$_" -match '"' }).Count -gt 0) {
    [Console]::Error.WriteLine("claude-local: $($claude.Source) runs through cmd.exe, which garbles arguments that hold double quotes or are empty (--worker always passes one). Switch to Claude Code's native build with ``claude install``, then try again.")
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

# Set only when input is piped. Do not pick up a caller's variable instead.
$utf8 = $null

try {
    # The desktop app passes this to child processes. With it set, requests to
    # the local server fail with 401.
    Set-ScopedEnv 'CLAUDE_CODE_ENTRYPOINT' $null

    # Inherited from the caller, these would send the session to a cloud provider,
    # or send the caller's own credentials to the local server. hooks/sync.sh also
    # empties them in settings.json, against a project's settings.
    foreach ($name in 'ANTHROPIC_API_KEY', 'ANTHROPIC_CUSTOM_HEADERS', 'CLAUDE_CODE_SUBAGENT_MODEL',
        'CLAUDE_CODE_USE_ANTHROPIC_AWS', 'CLAUDE_CODE_USE_BEDROCK', 'CLAUDE_CODE_USE_FOUNDRY',
        'CLAUDE_CODE_USE_GATEWAY', 'CLAUDE_CODE_USE_MANTLE', 'CLAUDE_CODE_USE_VERTEX') {
        Set-ScopedEnv $name $null
    }

    # Claude Code does not apply the "env" block of a --settings file to the
    # variables it reads at startup (e.g. ANTHROPIC_BASE_URL), so export them.
    foreach ($line in Get-Content -LiteralPath (Join-Path $data.FullName 'env') -Encoding UTF8) {
        if ($line -match '^([A-Za-z_][A-Za-z0-9_]*)=(.*)$') {
            Set-ScopedEnv $Matches[1] $Matches[2]
        }
    }

    # Our flags go first; anything the caller passes is forwarded after them.
    # claude does not recognize the background session commands after other
    # flags (it would send them to the model as a prompt), so those get none.
    $flags = @()
    if ($rest.Count -eq 0 -or $rest[0] -cnotin 'attach', 'logs', 'stop', 'kill', 'respawn', 'rm') {
        $flags = '--setting-sources', 'project,local', '--settings', (Join-Path $data.FullName 'settings.json')
    }
    if ($workerEnv) {
        # No memory instructions in every request, and a stopped server fails
        # in seconds instead of after a long series of retries. A value the
        # caller set wins, e.g. more retries for a server that answers 503
        # while it loads the model.
        if (-not $env:CLAUDE_CODE_DISABLE_AUTO_MEMORY) { Set-ScopedEnv 'CLAUDE_CODE_DISABLE_AUTO_MEMORY' '1' }
        if (-not $env:CLAUDE_CODE_MAX_RETRIES) { Set-ScopedEnv 'CLAUDE_CODE_MAX_RETRIES' '3' }
    }
    # The worker flags hold the report schema, which has quotes, so they go
    # through the same quoting as the caller's arguments.
    $passed = @($workerFlags) + @($rest | ForEach-Object { $_ })
    if ($buildCommandLine) {
        # An unquoted a,b arrives as an array: pass its items one by one.
        $line = @($passed | ForEach-Object { ConvertTo-NativeArgument $_ }) -join ' '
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
            $piped | & $claude.Source @flags @passed
        }
    } elseif ($buildCommandLine) {
        & $claude.Source @flags --% %CLAUDE_LOCAL_ARGS%
    } else {
        & $claude.Source @flags @passed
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
