#!/usr/bin/env bash
# SessionStart hook of the local-agent plugin. Linux, macOS and Git Bash.
#
# 1. Writes the plugin options where claude-local can read them. They go into
#    the plugin's data folder, which uninstalling the plugin deletes.
# 2. Copies the worker rules and report schema there too, for
#    `claude-local --worker`.
# 3. Copies claude-local next to claude, so it also works in your own terminal.
set -u

# Git Bash gets Windows paths from Claude Code.
data=${CLAUDE_PLUGIN_DATA//\\//}
root=${CLAUDE_PLUGIN_ROOT//\\//}
messages=

say() {
    messages=${messages:+$messages }$1
}

# For problems the user may choose to live with: report each one only once.
say_once() {
    if [ "$(cat "$data/notice" 2>/dev/null)" != "$1" ]; then
        printf '%s\n' "$1" >"$data/notice"
        say "$1"
    fi
}

json_string() {
    local s=${1//\\/\\\\}
    printf '"%s"' "${s//\"/\\\"}"
}

url=${CLAUDE_PLUGIN_OPTION_BASE_URL:-}
model=${CLAUDE_PLUGIN_OPTION_MODEL:-}

# The files hold the token.
umask 077
mkdir -p "$data"
# Kept in the data folder, where both this plugin's claude-local and the copy
# next to claude find them.
for file in local-worker-rules.md report.schema.json; do
    cp "$root/reference/$file" "$data/$file"
done
if [ -n "$url" ] && [ -n "$model" ]; then
    vars=(
        "ANTHROPIC_BASE_URL=$url"
        "ANTHROPIC_AUTH_TOKEN=${CLAUDE_PLUGIN_OPTION_TOKEN:-local}"
        "ANTHROPIC_MODEL=$model"
        "ANTHROPIC_SMALL_FAST_MODEL=$model"
        "ANTHROPIC_DEFAULT_SONNET_MODEL=$model"
        "ANTHROPIC_DEFAULT_OPUS_MODEL=$model"
        "ANTHROPIC_DEFAULT_HAIKU_MODEL=$model"
        "CLAUDE_CODE_MAX_CONTEXT_TOKENS=${CLAUDE_PLUGIN_OPTION_CONTEXT_TOKENS:-204800}"
        "CLAUDE_CODE_MAX_OUTPUT_TOKENS=${CLAUDE_PLUGIN_OPTION_OUTPUT_TOKENS:-25600}"
        "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1"
        "DISABLE_AUTOUPDATER=1"
        "DISABLE_TELEMETRY=1"
    )
    # claude-local exports `env` and also passes settings.json to claude, so
    # that a project's settings cannot override these values. settings.json also
    # empties what would send the session elsewhere or add credentials.
    cleared=(ANTHROPIC_API_KEY= ANTHROPIC_CUSTOM_HEADERS= CLAUDE_CODE_SUBAGENT_MODEL=
        CLAUDE_CODE_USE_ANTHROPIC_AWS= CLAUDE_CODE_USE_BEDROCK= CLAUDE_CODE_USE_FOUNDRY=
        CLAUDE_CODE_USE_GATEWAY= CLAUDE_CODE_USE_MANTLE= CLAUDE_CODE_USE_VERTEX=)
    printf '%s\n' "${vars[@]}" >"$data/env"
    {
        separator=
        printf '{\n  "env": {\n'
        for var in "${vars[@]}" "${cleared[@]}"; do
            printf '%s    %s: %s' "$separator" "$(json_string "${var%%=*}")" "$(json_string "${var#*=}")"
            separator=$',\n'
        done
        # Background workers edit the checkout in place, like one-shot ones,
        # instead of being made to work in a git worktree first.
        printf '\n  },\n  "worktree": {\n    "bgIsolation": "none"\n  }\n}\n'
    } >"$data/settings.json"
else
    rm -f "$data/env" "$data/settings.json"
    say 'local-agent is not configured: run /plugin configure local-agent, then start a new session.'
fi

case $(uname -s) in
    MINGW* | MSYS* | CYGWIN*) name=claude-local.ps1 ;;
    *) name=claude-local ;;
esac
claude=$(command -v claude || true)
case $claude in
    */*)
        target=$(dirname "$claude")/$name
        # Shown to the user, so a Windows path where there is one.
        shown=$(cygpath -w "$target" 2>/dev/null) || shown=$target
        if ! cmp -s "$root/bin/$name" "$target"; then
            # Keep a file of the same name that is not ours.
            if [ -e "$target" ] && ! grep -q 'local-agent plugin' "$target"; then
                cp "$target" "$target.bak"
            fi
            if cp "$root/bin/$name" "$target" 2>/dev/null; then
                chmod +x "$target"
                rm -f "$data/notice"
                say "claude-local copied to $shown. Uninstalling the plugin does NOT remove this file: delete it yourself."
            else
                say_once "claude-local could not be copied to $shown, so it only works inside Claude sessions."
            fi
        fi
        ;;
    *)
        shown=$(cygpath -w "$root/bin/$name" 2>/dev/null) || shown=$root/bin/$name
        say_once "claude-local was not copied because claude is not on the PATH, so it only works inside Claude sessions. For your terminal, copy $shown to a folder on your PATH."
        ;;
esac

if [ -n "$messages" ]; then
    printf '{"systemMessage": %s}\n' "$(json_string "$messages")"
fi
