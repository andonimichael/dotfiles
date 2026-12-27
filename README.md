# Dotfiles

This repository sets up Andoni's Mac and keeps every machine in step. [chezmoi](https://www.chezmoi.io) applies the
files in `home/` to the home directory.

## Usage

Clone this repository to `~/code/projects/personal/dotfiles`, install chezmoi with `brew install chezmoi`, then connect
the two once on each machine:

```sh
chezmoi init --source ~/code/projects/personal/dotfiles
```

Git signs in to GitHub with a key that never leaves the Mac. Before the first apply, create a key named
`github-andonimichael` in [Secretive](https://github.com/maxgoedjen/secretive), then save its public half and add it to
GitHub:

```sh
export SSH_AUTH_SOCK=~/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh
mkdir -p -m 700 ~/.ssh
ssh-add -L | grep github-andonimichael > ~/.ssh/github-andonimichael.pub
gh ssh-key add ~/.ssh/github-andonimichael.pub --title "github-andonimichael-$(hostname -s)"
```

| Task                                        | Command                                          |
| ------------------------------------------- | ------------------------------------------------ |
| Preview changes                             | `chezmoi diff`                                   |
| Apply changes                               | `chezmoi apply`                                  |
| Pull and apply changes from another machine | `chezmoi update`                                 |
| Change a linked file                        | Edit it in place, then review it with `git diff` |
| Change a template or script                 | `chezmoi edit <file>`                            |
| Check this Mac                              | `mise run doctor`                                |
| Upgrade everything                          | `mise run update`                                |

These tasks run from any folder. Inside a project with a task of the same name, add `--global`.

Every Monday, a notification says when Homebrew has updates. `mise run check-packages` shows the details.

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
is, and its default is `Documents/dotfiles/repositories.txt` in iCloud Drive, so the list follows you to each Mac. To
change the path, run `chezmoi init --prompt`.

Each line holds an address and a folder under `~/code`. A folder that exists is left alone.

```
https://github.com/andonimichael/dotfiles.git projects/personal/dotfiles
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

## Structure

| Path                                           | Purpose                                          |
| ---------------------------------------------- | ------------------------------------------------ |
| `home/`                                        | Everything chezmoi applies to the home directory |
| `home/.chezmoi.toml.tmpl`                      | The chezmoi settings written on each machine     |
| `.chezmoiroot`                                 | Tells chezmoi to apply only `home/`              |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | The design                                       |
| [`AGENTS.md`](AGENTS.md)                       | Rules for agents working on this repository      |
| `mise.toml`, `mise.lock`, `.mise/`             | Pinned versions of the development tools         |
| `.prettierrc`, `.prettierignore`               | How Prettier formats this repository             |
| `prek.toml`                                    | The checks that run on each commit               |
| `.github/workflows/ci.yml`                     | The same checks on each pull request             |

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
