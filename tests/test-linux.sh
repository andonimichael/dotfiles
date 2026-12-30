#!/bin/bash
# Sets up a container twice with install-linux.sh, then checks the result. Usage: tests/test-linux.sh <image>
set -euo pipefail

image=${1:?Usage: tests/test-linux.sh <image>}
cd "$(dirname "$0")/.."

# The token only raises GitHub's limit on downloads. The checkout arrives as a stream, because Docker cannot always mount it.
tar -c --exclude .git . | docker run --rm --interactive --memory 4g --env GITHUB_TOKEN "$image" bash -c '
set -euo pipefail
if command -v apt-get >/dev/null; then
    apt-get update -qq
    # Ubuntu servers come with curl and Git. Amazon Linux servers have no Git.
    apt-get install -y -qq curl git openssh-client sudo >/dev/null
else
    dnf install -y -q findutils openssh-clients shadow-utils sudo tar >/dev/null
fi
useradd --create-home --shell /bin/bash octocat
echo "octocat ALL=(ALL) NOPASSWD:ALL" >/etc/sudoers.d/octocat
mkdir /home/octocat/dotfiles
tar -x -C /home/octocat/dotfiles
# The setup installs Git itself, and only looks for this folder.
mkdir /home/octocat/dotfiles/.git
echo "min-release-age=1" >/home/octocat/.npmrc
chown -R octocat /home/octocat
exec sudo -u octocat --set-home --preserve-env=GITHUB_TOKEN timeout 1200 bash /home/octocat/dotfiles/tests/check-linux-setup.sh
'
