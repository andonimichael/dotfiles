#!/bin/bash
set -euo pipefail

if [[ ! -x /opt/homebrew/bin/asimov ]]; then
    echo 'asimov is not installed, so Time Machine will back up build folders.'
    # Homebrew can still be missing it. Failing makes the next apply try again.
    if grep -q "^brew 'asimov'" "$HOME/.config/homebrew/Brewfile"; then
        exit 1
    fi
    exit
fi

# Homebrew fails when it starts a scheduled service twice.
if [[ ! -e "$HOME/Library/LaunchAgents/sh.brew.asimov.plist" ]]; then
    /opt/homebrew/bin/brew services start asimov
fi
