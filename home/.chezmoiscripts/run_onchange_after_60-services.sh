#!/bin/bash
set -euo pipefail

start_at_login() {
    local service=$1 port=$2

    if [[ ! -d "/opt/homebrew/opt/$service" ]]; then
        echo "$service is not installed, so it will not start at login."
        return
    fi

    # Homebrew has used both names for the file that starts a service at login.
    if [[ -e "$HOME/Library/LaunchAgents/sh.brew.$service.plist" || -e "$HOME/Library/LaunchAgents/homebrew.mxcl.$service.plist" ]]; then
        return
    fi

    # launchd would restart the service forever while something else holds its port.
    if nc -z localhost "$port" 2>/dev/null; then
        echo "Port $port is in use, so $service will not start at login. Stop what uses it, then run: brew services start $service"
        return
    fi

    /opt/homebrew/bin/brew services start "$service"
}

start_at_login postgresql@18 5432
start_at_login redis 6379
