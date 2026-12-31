#!/bin/bash
# Runs inside the container that test-linux.sh starts.
set -euo pipefail

export DOTFILES_NAME='Mona "Octocat" Lisa' DOTFILES_EMAIL=octocat@example.com DOTFILES_GITHUB_ACCOUNT=octocat
if [[ "$(id -un)" != octocat ]]; then
    echo 'Run tests/test-linux.sh instead. This script would replace your own settings.' >&2
    exit 1
fi
cd ~

run_in_login_shell() {
    # fzf warns on every start without a terminal.
    env -i PATH=/usr/local/bin:/usr/bin:/bin HOME="$HOME" USER=octocat TERM=dumb zsh -l -i -c "$1" </dev/null 2> >(grep -v "can't change option: zle" >&2)
}

check() {
    local description=$1
    if ! "${@:2}"; then
        echo "FAILED: $description" >&2
        exit 1
    fi
    echo "Passed: $description"
}

has_every_tool() {
    # shellcheck disable=SC2016
    run_in_login_shell '
        for tool in aws bat btop buf chezmoi claude cloudflared codex delta difft doppler dust eza fd ffmpeg flyctl fzf gh gitleaks \
            hyperfine jq k6 magick node opencode pnpm rg shellcheck shfmt stripe supabase terraform tofu uv xh yq yt-dlp zoxide; do
            $tool --version &>/dev/null || $tool version &>/dev/null || $tool -version &>/dev/null || { echo "$tool does not run."; exit 1; }
        done
        [[ -z "$(mise ls --missing)" ]]'
}

has_working_shell() {
    local output
    # shellcheck disable=SC2016
    output=$(run_in_login_shell 'print $+functions[__git_ps1] $+functions[_zsh_autosuggest_start] $+functions[gwa]')
    [[ "$output" == '1 1 1' ]] || { echo "$output" && return 1; }
}

skips_mac_files() {
    [[ ! -e ~/Library && ! -e ~/.config/homebrew && ! -e ~/.config/zed && ! -e ~/.local/bin/ec2-ssh ]]
}

has_backup() {
    [[ "$(cat ~/dotfiles-backup-*/.npmrc)" == min-release-age=1 && "$(cat ~/.npmrc)" == min-release-age=5 ]]
}

uses_forwarded_agent() {
    local settings
    settings=$(ssh -G github.com)
    ! grep -Eq '^(identityagent|forwardagent yes)' <<<"$settings" && ssh-keygen -F github.com >/dev/null
}

protects_main() {
    local hook=~/.config/git/hooks/protect-main
    echo 'refs/heads/main 1 refs/heads/main 0' | "$hook" &&
        echo 'refs/heads/octocat/topic 1 refs/heads/octocat/topic 0' | "$hook" &&
        ! echo 'refs/heads/octocat/topic 1 refs/heads/main 0' | "$hook"
}

removes_worktree() {
    # shellcheck disable=SC2016
    run_in_login_shell '
        set -e
        git init -q --bare ~/origin.git
        git clone -q ~/origin.git ~/code/projects/app 2>/dev/null
        cd ~/code/projects/app
        git commit -q --allow-empty -m Start
        git push -q origin main
        gwa topic
        [[ "$(git rev-parse --abbrev-ref @{upstream})" == origin/main ]]
        git commit -q --allow-empty -m Work
        git push -q
        [[ "$(git ls-remote --heads origin | wc -l)" == 2 ]]
        git reset -q --hard origin/main
        gwo main
        [[ "$PWD" == ~/code/projects/app ]]
        gwo topic
        [[ "$PWD" == ~/code/projects/worktrees/app-worktrees/topic ]]
        if gwo missing || gwa main; then echo "gwo or gwa took a wrong name."; exit 1; fi
        touch .env
        if gwrm topic; then echo "gwrm deleted a personal file."; exit 1; fi
        rm .env
        gwrm topic
        [[ ! -e ~/code/projects/worktrees/app-worktrees/topic ]]
        gwa nested/topic
        gwrm nested/topic
        [[ -d ~/code/projects/worktrees/app-worktrees && ! -e ~/code/projects/worktrees/app-worktrees/nested ]]'
}

opens_project() {
    # shellcheck disable=SC2016
    run_in_login_shell '
        set -e
        zed() { print -rl -- "$@"; }
        expected=$(print -rl -- --existing ~/code/projects/shop ~/code/projects/worktrees/shop-worktrees)
        git init -q ~/code/projects/shop
        [[ "$(zd shop)" == "$expected" ]]
        [[ -d ~/code/projects/worktrees/shop-worktrees ]]
        cd ~/code/projects/shop
        git commit -q --allow-empty -m Start
        git worktree add -q ~/code/projects/worktrees/shop-worktrees/topic
        cd ~/code/projects/worktrees/shop-worktrees/topic
        [[ "$(zd .)" == "$expected" ]]
        if zd sho || zd topic || zd shop extra; then echo "zd took a wrong name."; exit 1; fi
        git init -q ~/code/projects/clients/shop
        fzf() { grep -x "$choice"; }
        for choice in ~/code/projects/shop ~/code/projects/clients/shop; do
            [[ "$(zd shop | sed -n 2p)" == "$choice" ]]
            [[ "$(zd | sed -n 2p)" == "$choice" ]]
        done
        fzf() { return 130; }
        if zd; then echo "zd ignored a cancelled choice."; exit 1; fi
        git init -q ~/code/reference/other
        cd ~/code/reference/other
        if zd .; then echo "zd opened an untrusted project."; exit 1; fi'
}

starts_claude() {
    # shellcheck disable=SC2016
    run_in_login_shell '
        set -e
        claude() { print -rl -- "$PWD" "$@"; }
        git init -q ~/code/projects/library
        cd ~/code/projects/library
        git commit -q --allow-empty -m Start
        worktrees=~/code/projects/worktrees/library-worktrees
        expected=$(print -rl -- "$PWD" --continue "two words" --add-dir "$worktrees")
        [[ "$(claudew --continue "two words")" == "$expected" ]]
        [[ -d "$worktrees" ]]
        git worktree add -q "$worktrees/topic"
        cd "$worktrees/topic"
        [[ "$(claudew --continue "two words")" == "$expected" ]]
        claudew >/dev/null
        [[ "$PWD" == "$worktrees/topic" ]]
        claude() { return 7; }
        if claudew; then echo "claudew hid a failure."; exit 1; fi
        git init -q ~/code/reference/library
        cd ~/code/reference/library
        if claudew; then echo "claudew opened an untrusted project."; exit 1; fi'
}

opens_rex_session() {
    # shellcheck disable=SC2016
    run_in_login_shell '
        set -e
        rex() { print -rl -- "$@"; }
        git init -q ~/code/projects/museum
        cd ~/code/projects/museum
        git commit -q --allow-empty -m Start
        worktree=~/code/projects/worktrees/museum-worktrees/topic
        git worktree add -q "$worktree"
        expected=$(print -rl -- new museum/topic --cwd "$worktree" --interactive -- claude)
        [[ "$(rexw topic)" == "$expected" ]]
        [[ "$(rexw topic --continue | tail -n 1)" == --continue ]]
        [[ "$PWD" == ~/code/projects/museum ]]
        if rexw || rexw main; then echo "rexw took a wrong name."; exit 1; fi
        git worktree add -q ~/code/projects/worktrees/museum-worktrees/broken
        mise() { return 1; }
        if rexw broken; then echo "rexw ignored a failed install."; exit 1; fi'
}

# ec2-set-up sends the script the same way.
bash -s <~/dotfiles/install-linux.sh
second_run=$(bash ~/dotfiles/install-linux.sh)
echo "$second_run"

check 'A second run replaces nothing' grep -q 'Nothing needs a backup' <<<"$second_run"
check 'The home folder matches the repository' run_in_login_shell 'chezmoi verify'
check 'The login shell is zsh' grep -q '^octocat:.*zsh$' /etc/passwd
check 'Git knows the user' test "$(git config user.name)" = "$DOTFILES_NAME"
if command -v apt-get >/dev/null; then
    check 'apt waits for other installs' test -s /etc/apt/apt.conf.d/90-dotfiles-lock-timeout
fi
check 'Every tool runs' has_every_tool
check 'The shell loads its functions and plugin' has_working_shell
check 'Mac files stay away' skips_mac_files
check 'The old file is in the backup' has_backup
check 'SSH uses the forwarded agent and trusts GitHub' uses_forwarded_agent
check 'Only main can be pushed to main' protects_main
check 'Worktrees can be created and removed' removes_worktree
check 'Projects open with their worktrees' opens_project
check 'Claude starts with access to the worktrees' starts_claude
check 'Rex opens a worktree with Claude' opens_rex_session

report=$(run_in_login_shell 'mise run doctor' 2>&1)
echo "$report"
problems=$(grep '^✗' <<<"$report" | grep -v '^✗ The disk has')
# The container has no Mac to share keys, and its disk is the one of the host.
check 'doctor finds nothing else' test "$(wc -l <<<"$problems")" = 1
check 'doctor misses the SSH keys' grep -q '^✗ Your Mac shares no SSH keys' <<<"$problems"
