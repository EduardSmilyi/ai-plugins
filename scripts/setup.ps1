<#
.SYNOPSIS
    Installs claude-local and its settings on Windows.

.DESCRIPTION
    claude-local.ps1 is placed in the folder that holds claude and the settings
    in ~/.claude/local-agent. The skill comes from the local-agent plugin.
    A replaced launcher is kept with a .bak suffix. PATH is never changed.

    The settings are asked for in this terminal. Linux and macOS use setup.sh.

.PARAMETER Configure
    Ask for the settings again, even if they are filled in.

.PARAMETER Uninstall
    Remove claude-local. The settings are kept.

.PARAMETER InstallDir
    Install claude-local into this folder instead.
#>
param(
    [switch]$Configure,
    [switch]$Uninstall,
    [string]$InstallDir
)

$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
    throw 'setup: on Linux and macOS run: bash scripts/setup.sh'
}

$repo = Split-Path $PSScriptRoot
$configDir = if ($env:CLAUDE_CONFIG_DIR) {
    $env:CLAUDE_CONFIG_DIR
} else {
    Join-Path $env:USERPROFILE '.claude'
}
$settingsDir = Join-Path $configDir 'local-agent'
$settingsFile = Join-Path $settingsDir 'settings.json'
$oldSettingsFile = Join-Path $configDir 'settings-local.json'

if (-not $InstallDir) {
    $claude = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (-not $claude) {
        throw 'setup: claude was not found on PATH. Install Claude Code, or pass -InstallDir.'
    }
    $InstallDir = Split-Path $claude.Source
}

$source = Join-Path $PSScriptRoot 'claude-local.ps1'
$target = Join-Path $InstallDir 'claude-local.ps1'

# Earlier versions copied the skill here. It would now duplicate the plugin's.
$oldSkill = Join-Path $configDir 'skills\local-agent\SKILL.md'
if (Test-Path -LiteralPath $oldSkill) {
    Move-Item -LiteralPath $oldSkill -Destination "$oldSkill.bak" -Force
    "skill: disabled the old personal copy (now $oldSkill.bak); the plugin provides the skill"
}

if ($Uninstall) {
    foreach ($file in $target, "$target.bak") {
        if (Test-Path -LiteralPath $file) {
            Remove-Item -LiteralPath $file
            "launcher: removed $file"
        }
    }
    "settings: kept in $settingsDir"
    return
}

New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
if (-not (Test-Path -LiteralPath $target)) {
    Copy-Item -LiteralPath $source -Destination $target
    "launcher: installed at $target"
} elseif ((Get-FileHash -LiteralPath $source).Hash -eq (Get-FileHash -LiteralPath $target).Hash) {
    "launcher: up to date at $target"
} else {
    Copy-Item -LiteralPath $target -Destination "$target.bak" -Force
    Copy-Item -LiteralPath $source -Destination $target -Force
    "launcher: updated $target (previous copy: $target.bak)"
}
$onPath = ($env:PATH -split ';' | ForEach-Object { $_.TrimEnd('\') }) -contains $InstallDir.TrimEnd('\')
if (-not $onPath) {
    "path: $InstallDir is NOT on PATH. Add it to your user PATH, then restart your terminal."
}

New-Item -ItemType Directory -Force -Path $settingsDir | Out-Null
if (-not (Test-Path -LiteralPath $settingsFile) -and (Test-Path -LiteralPath $oldSettingsFile)) {
    Move-Item -LiteralPath $oldSettingsFile -Destination $settingsFile
    "settings: moved $oldSettingsFile to $settingsFile"
}

$template = Join-Path $repo 'settings.template.json'
$base = if (Test-Path -LiteralPath $settingsFile) { $settingsFile } else { $template }
try {
    $settings = Get-Content -LiteralPath $base -Raw | ConvertFrom-Json
} catch {
    # Do not echo the parser message: it quotes the file, which can contain secrets.
    throw "setup: $base is not valid JSON. Fix or delete it and run setup again."
}
if (-not $settings.env) {
    $settings | Add-Member -NotePropertyName env -NotePropertyValue ([pscustomobject]@{}) -Force
}

# Current value of a variable, or nothing if it is missing or still a <placeholder>.
function Get-Value([string]$name) {
    $value = [string]$settings.env.$name
    if ($value -notmatch '^<.*>$') { $value }
}

function Set-Value([string]$name, [string]$value) {
    $settings.env | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force
}

$filled = (Get-Value 'ANTHROPIC_BASE_URL') -and (Get-Value 'ANTHROPIC_MODEL')
$interactive = [Environment]::UserInteractive -and -not [Console]::IsInputRedirected

if (-not $Configure -and -not $interactive) {
    if (-not (Test-Path -LiteralPath $settingsFile)) {
        Copy-Item -LiteralPath $template -Destination $settingsFile
    }
    if ($filled) {
        "settings: $settingsFile kept"
    } else {
        "settings: $settingsFile is not filled in. Run setup in a terminal to answer the questions."
    }
    return
}

if (-not $Configure -and $filled) {
    if ((Read-Host "Settings already exist at $settingsFile. Change them? [y/N]") -notmatch '^[Yy]') {
        "settings: $settingsFile kept"
        return
    }
}

function Read-Setting([string]$prompt, [string]$default, [string]$pattern) {
    while ($true) {
        $label = if ($default) { "$prompt [$default]" } else { $prompt }
        $answer = ([string](Read-Host $label)).Trim()
        if (-not $answer) { $answer = $default }
        if ($answer -match $pattern) { return $answer }
        # Without a terminal a retry would loop forever.
        if (-not $answer -and [Console]::IsInputRedirected) {
            throw 'setup: input ended; settings were not changed.'
        }
        Write-Host '  Not a valid value, try again.'
    }
}

Write-Host ''
Write-Host 'Local model settings (press Enter to keep the value in brackets).'
$url = Read-Setting 'Server URL, e.g. http://localhost:1234' (Get-Value 'ANTHROPIC_BASE_URL') '^https?://.+'

$oldToken = Get-Value 'ANTHROPIC_AUTH_TOKEN'
$hint = if ($oldToken) { 'Enter keeps the current one' } else { 'Enter if the server needs none' }
$secure = Read-Host "Server token, input hidden ($hint)" -AsSecureString
$token = (New-Object System.Net.NetworkCredential('', $secure)).Password
if (-not $token) { $token = if ($oldToken) { $oldToken } else { 'local' } }

$oldModel = Get-Value 'ANTHROPIC_MODEL'
$model = Read-Setting 'Model name' $oldModel '^[^<\s]+$'

$context = Get-Value 'CLAUDE_CODE_MAX_CONTEXT_TOKENS'
if (-not $context) { $context = '204800' }
$context = Read-Setting 'Context window, tokens' $context '^[1-9]\d*$'

$output = Get-Value 'CLAUDE_CODE_MAX_OUTPUT_TOKENS'
if (-not $output) { $output = '25600' }
$output = Read-Setting 'Max output, tokens' $output '^[1-9]\d*$'

Set-Value 'ANTHROPIC_BASE_URL' $url
Set-Value 'ANTHROPIC_AUTH_TOKEN' $token
Set-Value 'ANTHROPIC_MODEL' $model
foreach ($name in 'ANTHROPIC_SMALL_FAST_MODEL', 'ANTHROPIC_DEFAULT_SONNET_MODEL',
    'ANTHROPIC_DEFAULT_OPUS_MODEL', 'ANTHROPIC_DEFAULT_HAIKU_MODEL') {
    # Keep a hand-set per-tier model unless the main model changed.
    if ($model -cne $oldModel -or -not (Get-Value $name)) { Set-Value $name $model }
}
Set-Value 'CLAUDE_CODE_MAX_CONTEXT_TOKENS' $context
Set-Value 'CLAUDE_CODE_MAX_OUTPUT_TOKENS' $output

# Windows PowerShell pads its JSON with column-aligned spaces, so indent the
# compact form here, with two spaces like the template and setup.sh.
function Format-Json([string]$json) {
    $result = New-Object Text.StringBuilder
    $depth = 0
    # A token is a whole string, an empty object or array, or a single character.
    foreach ($match in [regex]::Matches($json, '"(?:\\.|[^"\\])*"|\{\}|\[\]|.')) {
        $token = $match.Value
        if ($token -eq '{' -or $token -eq '[') {
            $depth++
            [void]$result.Append($token).Append("`n").Append('  ' * $depth)
        } elseif ($token -eq '}' -or $token -eq ']') {
            $depth--
            [void]$result.Append("`n").Append('  ' * $depth).Append($token)
        } elseif ($token -eq ',') {
            [void]$result.Append(",`n").Append('  ' * $depth)
        } elseif ($token -eq ':') {
            [void]$result.Append(': ')
        } else {
            # Write & ' < > as themselves instead of \u escapes. Matching
            # every escape pair keeps an escaped backslash from being misread.
            $token = [regex]::Replace($token, '\\(u00(26|27|3c|3e)|.)', {
                    param($escape)
                    if ($escape.Groups[2].Success) {
                        [string][char][Convert]::ToInt32($escape.Groups[2].Value, 16)
                    } else {
                        $escape.Value
                    }
                })
            [void]$result.Append($token)
        }
    }
    $result.ToString() + "`n"
}

# No BOM, so that every JSON reader accepts the file.
$json = Format-Json (ConvertTo-Json $settings -Depth 20 -Compress)
[IO.File]::WriteAllText($settingsFile, $json, (New-Object Text.UTF8Encoding($false)))
"settings: saved to $settingsFile"
