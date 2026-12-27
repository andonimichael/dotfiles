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
