#!/bin/bash
set -euo pipefail

if [[ -x /opt/homebrew/bin/brew ]]; then
    exit 0
fi

installer=$(curl --fail --silent --show-error --location https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
/bin/bash -c "$installer"
