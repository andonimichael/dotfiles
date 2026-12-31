# Dotfiles

[![CI](https://github.com/andonimichael/dotfiles/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/andonimichael/dotfiles/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue)](LICENSE)

This repository sets up my Mac and my Linux dev servers, and keeps every machine in step.
[chezmoi](https://www.chezmoi.io) applies the files in `home/` to the home directory.
[How it works and why](docs/ARCHITECTURE.md) is a separate document.

## Set Up a Mac

One command sets up a new Mac, or one you already use. It needs macOS 15 or later on Apple silicon.

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/andonimichael/dotfiles/main/install-mac.sh)"
```

In an existing clone, run `./install-mac.sh` instead. It then uses that folder.

[The script](install-mac.sh) installs Homebrew, signs you in to GitHub, creates an SSH key and applies the files in
`home/`. Along the way it asks for these things:

- **Your details:** the name and email for your commits, and your GitHub account. GitHub fills them in and you can
  change them.
- **Your folders:** where this repository goes, and which [repositories](#your-repositories) to clone.
- **Your old files:** whether to back up what the new setup replaces. It lists every change before it applies any. The
  backup folder has a `restore.sh` that brings everything back.
- **Your permission:** before each use of `sudo` and each step that is hard to undo. Return means no.

If it stops, or ends with steps that are not finished, run it again. It skips what is done and continues. To change your
details later, run `chezmoi init --prompt` and then `chezmoi apply`. If you move the repository, run `./install-mac.sh`
in its new folder.

These steps stay with you:

- Log out and back in once the script is done.
- Open Tailscale and sign in.
- Choose a Time Machine disk in System Settings.
- Trust `~/code/projects` in Zed and VS Code.

### Set Up by Hand

To read the script first, open it on GitHub or download it, then run your copy:

```sh
curl -fsSLO https://raw.githubusercontent.com/andonimichael/dotfiles/main/install-mac.sh
less install-mac.sh
/bin/bash install-mac.sh
```

To run no script, follow these steps:

1. Sign in to your Apple Account, iCloud Drive and the App Store.
2. Install [Homebrew](https://brew.sh), then run `brew install chezmoi gh` and `brew install --cask secretive`.
3. Sign in and clone. With these options, `gh` leaves your Git config alone:

    ```sh
    gh auth login --git-protocol ssh --skip-ssh-key --web --scopes admin:public_key
    git clone https://github.com/andonimichael/dotfiles.git ~/dotfiles
    ```

4. Open [Secretive](https://github.com/maxgoedjen/secretive), install its agent and create a key named `github-` and
   your GitHub account, such as `github-octocat`. Create the folder with `mkdir -p -m 700 ~/.ssh` and save the public
   half in it as `github-octocat.pub`. Then add it with `gh ssh-key add ~/.ssh/github-octocat.pub`.
5. Sign in with the key, and compare the host key that `ssh` shows with
   [GitHub's list](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/githubs-ssh-key-fingerprints):

    ```sh
    export SSH_AUTH_SOCK=~/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh
    ssh -T git@github.com
    ```

6. Move `~/.gitconfig` and `~/.vimrc` away, because they override the new settings. Back up what `chezmoi diff` shows as
   replaced, then apply:

    ```sh
    chezmoi init --source ~/dotfiles
    chezmoi diff
    chezmoi apply
    ```

7. Log out and back in, then run `mise run doctor`. It lists what is still missing, such as the firewall.
   Open Tailscale and sign in. This turns on Touch ID for `sudo`:

    ```sh
    sed 's/^#auth/auth/' /etc/pam.d/sudo_local.template | sudo tee /etc/pam.d/sudo_local
    ```

### Your Repositories

The apply clones every repository in a list that stays out of this repository. The setup asks once where the list is.
Its default is `Documents/dotfiles/repositories.txt` in iCloud Drive, so the list follows you to each Mac.

Each line holds an address and a folder under `~/code`. A folder that exists is left alone.

```
https://github.com/octocat/hello-world.git projects/personal/hello-world
```

Without a list, `./install-mac.sh` offers to build one from your GitHub account and the repositories already in
`~/code`. Forks go to `reference`, and you choose the folder for the rest. You can edit the list before it is saved.

A Linux server looks for its list in `~/.config/dotfiles/repositories.txt`. Without one, it clones nothing.

### Your AWS Accounts

Sign-in goes through IAM Identity Center, which has to be on in each of your organizations. Give yourself two permission
sets there. Name one `ViewOnly`, with the AWS policy `ViewOnlyAccess`, because agents and the prompt look for that name.
The other can be `Admin`.

1. Create `aws-organizations.txt` in the folder of your repository list. Each line holds a short name, the start URL,
   the region of IAM Identity Center and your default region:

    ```
    octocat https://octocat.awsapps.com/start us-east-1 us-west-2
    ```

2. Run `mise run aws-profiles`. It signs you in and writes a profile for every account and role you can use. Run it again
   when your access changes.
3. For SSH to EC2, create a key named `aws-ec2` in Secretive. Then add it to each server with `ec2-add-key`.

A server needs the SSM agent, outbound access to AWS and an instance role that allows it, such as one with
`AmazonSSMManagedEC2InstanceDefaultPolicy`. It needs no public address and no open port.

| Task                                 | Command                                              |
| ------------------------------------ | ---------------------------------------------------- |
| Choose a profile and sign in         | `awssso [profile]`                                   |
| Leave the profile                    | `unset AWS_PROFILE`                                  |
| Connect with the chosen profile      | `ssh web-1` or `ssh i-0123456789abcdef0`             |
| Connect with any profile, in any app | `ssh web-1.octocat-admin.aws`                        |
| Add your key for `ec2-user`          | `ec2-add-key web-1`                                  |
| Add your key for another or new user | `ec2-add-key web-1 octocat`                          |
| Remove your key                      | `ec2-add-key --remove web-1 octocat`                 |
| Remove the key of a lost Mac         | `ec2-add-key --remove web-1 octocat octocat@old-mac` |

## Set Up a Linux Server

A dev server gets the same shell, Git settings, command-line tools and agents as the Mac. It needs Ubuntu 26.04, Amazon
Linux 2023 or a later version of either, and at least 8 GB of free disk space.

For an EC2 server, set up [your AWS accounts](#your-aws-accounts) first. Give the server an instance role with
`AmazonSSMManagedEC2InstanceDefaultPolicy` and nothing more, because every program and agent on it can use that role.
Then run this on the Mac, with a profile that may use Run Command:

```sh
awssso octocat-admin
ec2-set-up dev-1
ssh dev-1.octocat-admin.aws
```

It creates a user with your Mac username, installs everything and lets the server use your SSH keys while you are
connected. That only works with the full name, which the command prints at the end. Each use of a key asks for Touch ID
on the Mac. Approve only what you started yourself.

- **Another user:** `ec2-set-up dev-1 octocat`
- **After a failure:** run it again. It skips what is done and continues.
- **Take the keys away:** run `ssh -O exit <full name>`, then delete the server's file in `~/.ssh/dev-servers.d`. In the
  other order, the open connection keeps them. Also close every session to the server that is still open.

On any other server, run the script there as your own user:

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/andonimichael/dotfiles/main/install-linux.sh)"
```

It asks for your details, or takes them from `DOTFILES_NAME`, `DOTFILES_EMAIL` and `DOTFILES_GITHUB_ACCOUNT`. Git
reaches GitHub only with a key from your Mac. If you trust the server, add a `Host` entry with `ForwardAgent yes` for it
to a file in `~/.ssh/dev-servers.d` on the Mac.

Files that the setup replaces are copied to `~/dotfiles-backup-<date>`. Copy them back by hand if you need them.

These steps stay with you on each server:

- Run `claude` and `codex` once to sign in.
- Connect with the full name before you run `mise run update`, because Claude's plugins can come from GitHub.
- Run `gh auth login` if you want pull requests or `gwrm` there. `gh` saves its token unencrypted on a server.

## Daily Use

| Task                                        | Command                                          |
| ------------------------------------------- | ------------------------------------------------ |
| Preview changes                             | `chezmoi diff`                                   |
| Apply changes                               | `chezmoi apply`                                  |
| Pull and apply changes from another machine | `chezmoi update`                                 |
| Change a linked file                        | Edit it in place, then review it with `git diff` |
| Change a template or script                 | `chezmoi edit <file>`                            |
| Check this machine                          | `mise run doctor`                                |
| Upgrade packages, tools and Claude plugins  | `mise run update`                                |

These tasks run from any folder. Inside a project with a task of the same name, add `--global`.

Every Monday, a notification says when Homebrew has updates. `mise run check-packages` shows the details.

## Structure

| Path                                           | Purpose                                          |
| ---------------------------------------------- | ------------------------------------------------ |
| `install-mac.sh`                               | Sets up a Mac                                    |
| `install-linux.sh`                             | Sets up a Linux server                           |
| `tests/`                                       | Sets up a container and checks the result        |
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

To use this setup as it is, on any machine and with any GitHub account, a plain clone is enough. To change it, fork this
repository, then change what belongs to you.

Both install scripts clone the repository in the `repository` variable on their first lines, so change it to your
fork. To try a fork without a change, set `DOTFILES_REPOSITORY=<your account>/dotfiles` before the command.

After you clone your fork, run `gh repo set-default <your account>/dotfiles` in it. Otherwise `gh` opens pull
requests in my repository, and `gwrm` looks for yours there.

| File                                                           | What to change                                                                                              |
| -------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| `install-mac.sh`, `install-linux.sh`                           | The `repository` variable                                                                                   |
| `README.md`                                                    | The GitHub account in the CI badge and the addresses, and this section                                      |
| `.github/CODEOWNERS`                                           | Your GitHub account                                                                                         |
| `home/.chezmoidata.toml`                                       | The default path of [your list of repositories](#your-repositories). `.chezmoi.toml.tmpl` has the Linux one |
| `home/dot_config/homebrew/Brewfile`                            | The packages and apps you want                                                                              |
| `home/dot_config/mise/conf.d/linux.toml`                       | The packages and tools you want on a server                                                                 |
| `home/dot_config/code/extensions.txt`                          | Your VS Code extensions. Zed's are in `home/dot_config/zed/settings.json`                                   |
| `home/.chezmoiscripts/run_onchange_after_40-macos-defaults.sh` | The macOS settings, which are all my own taste                                                              |
| `home/.chezmoiscripts/run_onchange_after_60-services.sh.tmpl`  | The databases that start at login. `doctor` and `svc` name them too                                         |
| `home/dot_config/agents/`                                      | How agents work with you, and the standards they follow                                                     |
| `home/dot_claude/settings.json`                                | The plugins. arxitect updates itself from my GitHub account, and the agent instructions use its reviewers   |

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

To set up a container with the Linux script and check the result, run `tests/test-linux.sh ubuntu:26.04` or
`tests/test-linux.sh amazonlinux:2023`. It needs Docker and takes a few minutes.

To see what chezmoi would write without touching your own files, apply to a temporary home with the commands in
[`AGENTS.md`](AGENTS.md#safety).
