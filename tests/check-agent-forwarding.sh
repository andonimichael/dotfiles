#!/bin/bash
# Checks that only a named dev server can use the SSH keys of a Mac. Usage: tests/check-agent-forwarding.sh <temporary home>
set -euo pipefail

temporary_home=${1:?Usage: tests/check-agent-forwarding.sh <temporary home>}
config="$temporary_home/ssh-config-for-test"
# ssh takes ~ from the account and not from HOME.
sed "s#~/#$temporary_home/#g" "$temporary_home/.ssh/config" >"$config"
printf 'Host dev-1.octocat-admin.aws\n    User octocat\n    ForwardAgent yes\n' >"$temporary_home/.ssh/dev-servers.d/dev-1.octocat-admin.aws"

check_forwarding() {
    local server=$1 expected=$2 settings
    # With a profile, the SSH config would look for the short name in EC2.
    settings=$(env -u AWS_PROFILE ssh -F "$config" -G "$server")
    if ! grep -qx "forwardagent $expected" <<<"$settings"; then
        echo "FAILED: Agent forwarding to $server should be $expected." >&2
        exit 1
    fi
    echo "Passed: Agent forwarding to $server is $expected."
}

check_forwarding dev-1.octocat-admin.aws yes
check_forwarding dev-1 no
check_forwarding dev-1.store-admin.aws no
check_forwarding web-1.octocat-admin.aws no
check_forwarding github.com no
