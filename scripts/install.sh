#!/usr/bin/env bash
# Installs the local-agent plugin and runs its setup on Linux and macOS.
#
#   curl -fsSL https://raw.githubusercontent.com/EduardSmilyi/claude-local-agent/main/scripts/install.sh | bash
#
# Options are those of setup.sh, passed after `bash -s --`.
# Adds this repository as a plugin marketplace, installs the plugin, then
# downloads the repository, runs setup and removes the download.

set -eu -o pipefail

# Everything runs from main, so that a truncated download executes nothing.
main() {
    url=https://github.com/EduardSmilyi/claude-local-agent/archive/refs/heads/main.tar.gz
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT

    curl -fsSL "$url" | tar -xz -C "$work" --strip-components=1 || {
        echo 'install: download failed.' >&2
        exit 1
    }

    # `add` succeeds if the marketplace is already there; `update` refreshes it.
    claude plugin marketplace add EduardSmilyi/claude-local-agent </dev/null
    claude plugin marketplace update claude-local-agent </dev/null
    claude plugin install local-agent@claude-local-agent </dev/null

    # With `curl | bash`, stdin is this script. Give setup the terminal so that
    # it can ask its questions.
    if [ ! -t 0 ] && (: </dev/tty) 2>/dev/null; then
        bash "$work/scripts/setup.sh" "$@" </dev/tty
    else
        bash "$work/scripts/setup.sh" "$@"
    fi
}

main "$@"
