# Dotfiles

[![CI](https://github.com/andonimichael/dotfiles/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/andonimichael/dotfiles/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

This repository sets up my Mac and keeps every machine in step. [chezmoi](https://www.chezmoi.io) applies the
files in `home/` to the home directory. [How it works and why](docs/ARCHITECTURE.md) is a separate document.

## Set Up a New Mac

1. Sign in to your Apple Account and turn on iCloud Drive. Then open the App Store and sign in, because the apply
   installs apps from it.
2. Install the Command Line Tools with `xcode-select --install`.
3. Install Homebrew and the three tools that the next steps need:

    ```sh
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
    brew install chezmoi gh
    brew install --cask secretive
    ```

4. Sign in to GitHub and clone this repository over HTTPS. Any folder works. These steps use `~/dotfiles`. Answer no
   when `gh` offers to set up Git, because SSH takes over later:

    ```sh
    gh auth login --git-protocol https --web --scopes admin:public_key
    gh repo clone andonimichael/dotfiles ~/dotfiles
    ```

5. Open [Secretive](https://github.com/maxgoedjen/secretive), let it install its agent and create a key named
   `github-` and your GitHub account, such as `github-octocat`. The key never leaves the Mac. Save its public half and
   add it to GitHub:

    ```sh
    account=octocat
    export SSH_AUTH_SOCK=~/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh
    mkdir -p -m 700 ~/.ssh
    ssh-add -L | grep "github-$account" > ~/.ssh/"github-$account.pub"
    gh ssh-key add ~/.ssh/"github-$account.pub" --title "github-$account-$(hostname -s)"
    ```

6. Run `ssh -T git@github.com`, accept GitHub's host key and check that it greets you. The apply downloads from GitHub
   with this key.
7. Connect chezmoi to the repository, preview the changes and apply them. The first command asks for your name, email
   and GitHub account, and where [your list of repositories](#your-repositories) is. To change an answer later, run
   `chezmoi init --prompt` and then `chezmoi apply`. Homebrew asks for your password along the way:

    ```sh
    chezmoi init --source ~/dotfiles
    chezmoi diff
    chezmoi apply
    ```

8. Log out and back in, then run `mise run doctor`. It lists everything that is still missing.

If an apply stops, fix what it reports and run `chezmoi apply` again. It continues with the step that failed. If you
move the repository later, run `chezmoi init --source <new folder>` and `chezmoi apply` again.

### Steps That Need You

`doctor` checks most of these and reminds you of the rest.

- **Touch ID for `sudo`:** `sed 's/^#auth/auth/' /etc/pam.d/sudo_local.template | sudo tee /etc/pam.d/sudo_local`
- **Tailscale:** `sudo brew services start tailscale`, then `tailscale up`
- **Firewall:** turn it on under Network in System Settings, with stealth mode in its options
- **Time Machine:** choose a backup disk in System Settings
- **Editors:** trust `~/code/projects` in Zed and VS Code
- **QuickTime Player:** save one recording in `~/Documents/screenshots`. It then offers that folder for every camera and
  audio recording. Screenshots and screen recordings already go there.

### Your Repositories

The apply clones every repository in a list that stays out of this repository. `chezmoi init` asks once where the list
is, and its default is `Documents/dotfiles/repositories.txt` in iCloud Drive, so the list follows you to each Mac.

Each line holds an address and a folder under `~/code`. A folder that exists is left alone.

```
https://github.com/octocat/hello-world.git projects/personal/hello-world
```

To write the list from the repositories already on a Mac:

```sh
list=$(chezmoi execute-template '{{ .repositoryList }}')
list=${list/#\~/$HOME}
mkdir -p "$(dirname "$list")"
(cd ~/code && find projects reference -path projects/worktrees -prune -o -type d -exec test -d {}/.git \; -print -prune |
    while read -r folder; do
        address=$(git -C "$folder" config remote.origin.url) && echo "$address $folder"
    done) | sed -E 's|^(https?://)[^/ ]*@|\1|' > "$list"
```

## Daily Use

| Task                                        | Command                                          |
| ------------------------------------------- | ------------------------------------------------ |
| Preview changes                             | `chezmoi diff`                                   |
| Apply changes                               | `chezmoi apply`                                  |
| Pull and apply changes from another machine | `chezmoi update`                                 |
| Change a linked file                        | Edit it in place, then review it with `git diff` |
| Change a template or script                 | `chezmoi edit <file>`                            |
| Check this Mac                              | `mise run doctor`                                |
| Upgrade packages, tools and Claude plugins  | `mise run update`                                |

These tasks run from any folder. Inside a project with a task of the same name, add `--global`.

Every Monday, a notification says when Homebrew has updates. `mise run check-packages` shows the details.

## Structure

| Path                                           | Purpose                                          |
| ---------------------------------------------- | ------------------------------------------------ |
| `home/`                                        | Everything chezmoi applies to the home directory |
| `home/.chezmoi.toml.tmpl`                      | The chezmoi settings written on each machine     |
| `.chezmoiroot`                                 | Tells chezmoi to apply only `home/`              |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | How everything works and why                     |
| [`AGENTS.md`](AGENTS.md)                       | Rules for agents working on this repository      |
| `mise.toml`, `mise.lock`, `.mise/`             | Pinned versions of the development tools         |
| `.prettierrc`, `.prettierignore`               | How Prettier formats this repository             |
| `prek.toml`                                    | The checks that run on each commit               |
| `.github/workflows/ci.yml`                     | The same checks on each pull request             |

## Make It Yours

Fork this repository, then change what belongs to me. Your name, email and GitHub account are not in it, because
`chezmoi init` asks for them. The scripts expect a Mac with Apple silicon.

After you clone your fork, run `gh repo set-default <your account>/dotfiles` in it. Otherwise `gh` opens pull
requests in my repository, and `gwrm` looks for yours there.

| File                                                           | What to change                                                                                            |
| -------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `README.md`                                                    | The GitHub account in the CI badge and the clone address, and this section                                |
| `.github/CODEOWNERS`                                           | Your GitHub account                                                                                       |
| `home/.chezmoidata.toml`                                       | The default path of [your list of repositories](#your-repositories)                                       |
| `home/dot_config/homebrew/Brewfile`                            | The packages and apps you want                                                                            |
| `home/dot_config/code/extensions.txt`                          | Your VS Code extensions. Zed's are in `home/dot_config/zed/settings.json`                                 |
| `home/.chezmoiscripts/run_onchange_after_40-macos-defaults.sh` | The macOS settings, which are all my own taste                                                            |
| `home/.chezmoiscripts/run_onchange_after_60-services.sh.tmpl`  | The databases that start at login. `doctor` and `svc` name them too                                       |
| `home/dot_config/agents/`                                      | How agents work with you, and the standards they follow                                                   |
| `home/dot_claude/settings.json`                                | The plugins. arxitect updates itself from my GitHub account, and the agent instructions use its reviewers |

**Folders:** this repository works from any folder, but everything else expects your code in `~/code`. To use other
folders, change every path that this finds:

```sh
git grep -nE '~/code|\$HOME/code|find projects' -- home README.md AGENTS.md docs
```

**Rex:** without it, remove its cask from the Brewfile, its `SessionStart` hook from Claude's settings and its lines
from the macOS settings. `rexw` and `rexc` then have nothing to open.

At the end, `git grep -i andoni` shows what still names me. Only this section, the arxitect plugin and the license
should be left. The license has to keep my name, and you can add yours.

## Contributing

Install [mise](https://mise.jdx.dev), then set up the tools and the git hooks:

```sh
mise install
mise exec -- prek install
```

1. Create a branch from `main`.
2. Make small commits that each do one thing. Start each subject with one lowercase tag, such as `[zsh]`.
3. Open a pull request and merge it by rebase once CI passes.

### Testing

Run the hooks on every file with `mise exec -- prek run --all-files`. They also run on each commit. The local secret
scan covers only staged changes, and CI scans the whole history.

To see what chezmoi would write without touching your own files, apply to a temporary home with the commands in
[`AGENTS.md`](AGENTS.md#safety).
