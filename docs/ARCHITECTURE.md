# Dotfiles Architecture

This repository turns a fresh Mac or Linux server into a working machine and keeps it in step afterwards. This document
explains how it works and why. The [README](../README.md) shows how to set it up, use it and make it yours.

"You" is anyone who runs this setup. Where a choice is only a matter of taste, the text says so.

## Contents

- [Overview](#overview)
- [Setting Up a Mac](#setting-up-a-mac)
- [Linux Servers](#linux-servers)
- [How an Apply Works](#how-an-apply-works)
- [Keeping a Mac Healthy](#keeping-a-mac-healthy)
- [Packages](#packages)
- [Runtimes and Supply Chain](#runtimes-and-supply-chain)
- [Shell](#shell)
- [Git](#git)
- [Code Folders and Worktrees](#code-folders-and-worktrees)
- [Secrets and Accounts](#secrets-and-accounts)
- [AWS](#aws)
- [Editors and Terminal](#editors-and-terminal)
- [Agents](#agents)
- [macOS, Services and Backups](#macos-services-and-backups)

## Overview

[chezmoi](https://www.chezmoi.io) copies or links the files in `home/` to the home directory and runs the setup scripts
beside them. On a Mac, Homebrew installs packages and apps and mise installs language runtimes. On a [Linux
server](#linux-servers), mise installs both. Everything else is configuration for those tools.

chezmoi is the most widely used tool made for dotfiles. Templates, setup scripts and prompts are built in, so the
repository needs no glue code of its own.

### Three Layers

Each setting belongs to one layer, so it has one home.

| Layer    | Holds                                                                          | Lives in                                                   |
| -------- | ------------------------------------------------------------------------------ | ---------------------------------------------------------- |
| Machine  | Shell, Git, packages, runtimes, editors, macOS settings and services           | This repository                                            |
| Personal | How agents work with their user, and the standards that all repositories share | This repository, in [`agents/`](../home/dot_config/agents) |
| Project  | Exact tool versions, checks and rules that only one project needs              | Each project. Its settings win over the ones here          |

### Principles

- **Standard tools first.** Custom code exists only where no standard tool does the job, and it stays small.
- **The repository describes the machine.** A file or Homebrew package changed by hand is drift, and
  [`doctor`](#keeping-a-mac-healthy) reports it.
- **Review before apply.** `chezmoi diff` shows every change before it lands.
- **No secrets, here or in the shell environment.** Agents and scripts inherit the environment, so a token there is open
  to all of them.
- **New releases wait.** Most harmful packages are found within days, so a [five-day wait](#release-waits) is the
  default wherever a tool supports one.
- **Plain files first.** A file becomes a template only when its content differs between machines or is computed.
- **Safe to run twice.** Every script can run again without harm.

## Setting Up a Mac

[`install-mac.sh`](../install-mac.sh) takes a Mac from nothing to its first apply. Everything it does could be typed by
hand, and the [README](../README.md#set-up-by-hand) shows how. The script exists because the steps depend on each other:
the apply needs chezmoi, a clone, an SSH key and your answers.

- **It is one file that works alone.** On a new Mac it runs before anything else is there, so it uses only what macOS
  ships until Homebrew is installed. macOS ships bash 3.2, so it avoids newer features.
- **It keeps no record of its progress.** Each step looks at the Mac to see whether it is done. A rerun therefore
  continues after a failure, and also works on a Mac that was set up by hand.
- **It asks before anything that needs `sudo`, is hard to undo or replaces something,** and the default is no. `sudo -k`
  asks for the password each time, so one yes never covers the next step. Homebrew's own installer and packages ask by
  themselves.
- **It leaves the work to the standard tools.** Homebrew, `gh` and chezmoi install, sign in and apply. The script only
  puts them in order and explains them.
- **GitHub sign-in leaves the Git config alone.** `gh` offers to change it for HTTPS, so the script picks SSH and clones
  over HTTPS with settings for that one command.
- **GitHub's host keys come from its API over HTTPS.** SSH then never asks you to trust a key you cannot check.
- **Your answers go to `chezmoi init` as a config file.** Its template asks only for what is missing, so nobody answers
  twice, and plain `chezmoi init` still asks for everything.
- **One bad package does not block the rest.** The apply runs with `--keep-going`, so settings, services and clones
  still happen. The script ends with a list of what is not finished, and a rerun tries only that. A file that chezmoi
  cannot write stops the setup, because the rest builds on the files.

### Backup of Old Files

chezmoi itself says which files an apply would replace, so the list is always right. The script copies them to
`~/dotfiles-backup-<date>`, which only you can read, because old files can hold tokens. The `restore.sh` in that folder
brings them back. It moves the new files away and deletes nothing.

chezmoi does not know about old files that get in the way. `~/.gitconfig` and `~/.vimrc` override the new settings, and
zsh stops reading `~/.zshrc` and its companions. The script copies them too, but removes them only once the new files
are in place. Your shell and Git therefore keep working when an apply fails.

At the end it offers to move the backup to the Trash. That can still be undone, which deleting the folder cannot.

## Linux Servers

A dev server is a remote copy of the Mac's command line. It has the same shell, Git settings, tools and agents, but no
apps, services or backups. The two operating systems supported are Ubuntu 26.04 and Amazon Linux 2023.

- **One source for both systems.** [`.chezmoiignore`](../home/.chezmoiignore) lists what only one of them gets. Shared
  files check the system only where a command or path differs.
- **mise replaces Homebrew.** Amazon Linux has an older C library than Homebrew fully supports, so Homebrew would build
  many packages from source. mise downloads finished tools, and they wait [five days](#release-waits) too.
- **[`linux.toml`](../home/dot_config/mise/conf.d/linux.toml) is the package list.** mise installs the system packages
  in it with apt or dnf, and the tools for your user. The Brewfile and this list are separate, so a new command-line
  tool goes in both.
- **The zsh plugin is a [pinned download](../home/.chezmoiexternal.toml.tmpl),** because Amazon Linux does not offer it.

### Setting Up a Server

[`install-linux.sh`](../install-linux.sh) installs Git and mise, clones this repository and applies it. It is separate
from the Mac script, because each has to work alone as one file and most steps differ. It holds the version and
checksums of mise, so a changed download stops the setup. It asks nothing when it gets your details from outside. Files
that an apply would replace are first copied to `~/dotfiles-backup-<date>`. A rerun updates a clone without changes of
its own. On a new Ubuntu server, the script waits until apt is free.

[`ec2-set-up`](../home/dot_local/bin/executable_ec2-set-up) runs it from the Mac. It adds your key with
[`ec2-add-key`](#keys-on-servers), then sends the script and the details that chezmoi saved. The user has your Mac
username, because [worktree branches](#worktree-commands) start with it. The server clones the repository that your Mac
uses, so a Mac set up from a fork on GitHub gives its servers the fork.

### Keys on a Dev Server

A server has no Secure Enclave, so it stores no key. It borrows the keys of the Mac through agent forwarding while you
are connected.

- **Only servers you set up can do this.** `ec2-set-up` writes one file per server to `~/.ssh/dev-servers.d`. Everywhere
  else, forwarding stays off. If another server takes the name, `ec2-add-key` deletes the file.
- **Only the full name works,** because another account can have a server with the same short name.
- **Touch ID still guards each use.** Anyone with root on the server can ask for a signature while you are connected,
  with any key in Secretive. Reject a request you did not expect.
- **An approved connection to GitHub stays open for 15 minutes,** as on the Mac. Root on the server could use it too.
- **Agents cannot reach GitHub once you disconnect.** A key on the server would solve that, but anyone who copies it
  gets your whole account.

### AWS on a Server

A server has no AWS profiles, so the AWS CLI falls back to the role of the instance. That bypasses the
[view-only rule](#sign-in) for agents. The role should therefore allow Systems Manager and nothing else.
AWS's `AmazonSSMManagedInstanceCore` also allows reading parameters, so use `AmazonSSMManagedEC2InstanceDefaultPolicy`.

## How an Apply Works

```mermaid
flowchart TD
    init["chezmoi init"] -->|"asks for your details"| config["Answers saved on this Mac"]
    config --> apply["chezmoi apply"]
    apply --> homebrew["10 Install Homebrew"]
    homebrew --> files["Write files and links to the home directory"]
    files --> packages["20 Homebrew packages, 30 mise tools"]
    packages --> settings["40 macOS settings, 50 VS Code extensions"]
    settings --> services["60 Services, 70 Backup exclusions"]
    services --> clone["80 Clone repositories"]
```

The diagram shows a Mac. A Linux server runs only three scripts, 20 for its own packages, 30 and 80.

The [scripts](../home/.chezmoiscripts) run in the order of their numbers. The Homebrew script runs once. Each other
script runs again only when its own text or a file it depends on changes, so most applies run none of them. This also
means that an apply does not bring back a package you removed by hand, but `doctor` reports it.

A script that fails stops the apply, and the next apply tries it again. The clone script runs last, so one bad address
stops nothing else.

### File Names

chezmoi reads instructions from the names in `home/`. [`.chezmoiroot`](../.chezmoiroot) keeps everything outside that
folder out of the home directory.

| Name            | Meaning                                           |
| --------------- | ------------------------------------------------- |
| `dot_`          | Starts with a dot in the home directory           |
| `private_`      | Only you can read it                              |
| `executable_`   | Can be run                                        |
| `symlink_`      | A link to the path that the file holds            |
| `.tmpl`         | A template that chezmoi fills in                  |
| `run_once_`     | A script that runs once                           |
| `run_onchange_` | A script that runs again when its content changes |
| `before_`       | Runs before the files are written                 |
| `after_`        | Runs after the files are written                  |

### Links and Copies

chezmoi runs in symlink mode, so a plain file in the home directory is a link into this repository. Zed, VS Code and
Claude save their own settings, and those changes show up here as a Git diff to review. The cost is that an edit in the
repository takes effect at once, before any apply. If an app replaces a link with a file, `doctor` reports it.

Templates, private files and executables are always copied. Three files are private only so that they are copied.
`~/.npmrc` can receive a login token from npm, and Codex saves project paths in its config. Links would write both into
this repository. Codex also ignores a linked rules file.

### Your Answers

[`chezmoi init`](../home/.chezmoi.toml.tmpl) asks for your name, email, GitHub account and the path of your repository
list. It saves them on the machine with the folder of this repository, so the repository works from any folder and never
contains your details. Git and SSH get the answers through two templates. Without a name and email, Git refuses to
commit instead of guessing.

`chezmoi update` pulls with rebase and without autostash, which would [unstage work](#git-settings) that is already
staged.

### Your Repository List

The apply clones the repositories in a list that lives outside this repository, because it can name private projects.
The README shows [its format and default path](../README.md#your-repositories). The clone script never pulls or changes
a folder that exists. It refuses an address that holds a password. When the list is missing or iCloud Drive is still
downloading it, the script clones nothing and says so. A failed clone is tried again on the next apply.

The [setup](#setting-up-a-mac) can build a first list. Repositories in `~/code` keep their folder. Of the others on
GitHub, forks go to `reference`, because they hold other people's code and `projects` is [trusted](#trust). The rest get
a folder you choose. It never changes a list that exists, because another Mac may use it too.

### Checks

prek runs Git hooks. [`prek.toml`](../prek.toml) sets the same checks for each commit and for
[CI](../.github/workflows/ci.yml). They cover shell scripts, formatting, JSON, TOML and secrets. CI also scans the whole
history for secrets. On a Mac, it applies everything except the scripts to a temporary home. For Linux, it runs the
real setup twice in a container of each system and [checks the result](../tests/check-linux-setup.sh). Another check
proves that only a named dev server can use the keys of a Mac. `mise.toml` and
`mise.lock` pin the tools behind the checks.

## Keeping a Mac Healthy

Three [tasks](../home/dot_config/mise/tasks) look after a Mac. A Linux server has the first two, with the checks and
upgrades that apply there.

**`doctor`** reports what needs attention and changes nothing. It covers files, packages, tools, disk space, Spotlight,
backups, services, old [worktrees](#worktrees), the GitHub key and security settings. Some commands it uses could change
things, so they run in a safe way.

- `task.run_auto_install` is off in the [mise config](../home/dot_config/mise/config.toml), because mise would otherwise
  install missing tools before it runs any task.
- `brew bundle cleanup` can uninstall packages, but without a terminal to ask in it only lists them. `doctor` runs it
  that way.

Zed, VS Code and the App Store offer no simple way to check their state, so `doctor` ends with a short list for you to
check.

**`update`** upgrades Homebrew packages, mise tools and Claude plugins, then runs `doctor`. Homebrew lists its upgrades
and asks before it starts. If that replaces Secretive, the task restarts its agent, which would otherwise [stop
answering](https://github.com/maxgoedjen/secretive/issues/904). The task stops at the first failure, except that a
failed plugin update still ends with `doctor`. On a server it upgrades mise and the system packages in place of
Homebrew. mise waits five days for its own releases too, but apt and dnf packages do not wait.

**`check-packages`** counts Homebrew updates, known security problems and new major versions. A
[LaunchAgent](../home/private_Library/LaunchAgents/local.dotfiles.check-packages.plist.tmpl) runs it on Mondays at 8:00,
or when the Mac next wakes up, and shows one notification if there is something to do. It never upgrades, so a new major
version never arrives without your decision.

The check runs in the background, so it must never ask for Touch ID or a password. It therefore uses neither Git nor the
Keychain, which has three effects.

- Packages from outside Homebrew's own list are compared with the copy from the last `brew update`.
- Homebrew's lookups on GitHub are off, so a few reported problems may already be fixed.
- Known problems come from `brew vulns`, which sends the source address and version of each outdated command-line
  package to OSV.dev, a public database of security problems. It does not cover apps.

## Packages

The [Brewfile](../home/dot_config/homebrew/Brewfile) lists every formula, app, font and App Store app, grouped by
purpose. An apply only adds what is missing. It upgrades nothing and removes nothing, so an apply never surprises you
with a new version.

Only the Stripe and Maestro formulae come from outside Homebrew's own lists. The Brewfile trusts those two formulae and
not everything their authors publish.

Most entries explain themselves. These do not.

| Package                                  | Why it is there                                                                                                         |
| ---------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| git-delta and difftastic                 | delta makes every diff readable. difftastic compares syntax instead of lines, which helps when reviewing agent changes  |
| colima and container                     | colima provides the Docker API and Compose that tools such as Supabase need. Apple's `container` runs single containers |
| mactex-no-gui                            | The full TeX Live without the Mac apps, because LaTeX is edited in VS Code                                              |
| typst                                    | A modern alternative to LaTeX for new documents                                                                         |
| tailscale-app                            | The formula would run as root from a folder that every program of the user can change. The app avoids that              |
| asimov                                   | Keeps build folders out of [backups](#backups)                                                                          |
| font-symbols-only-nerd-font              | Icons for command-line tools. Editors use it when the coding font has no icon, so the coding font needs no patched copy |
| font-inter, font-sf-pro and font-sf-mono | Typefaces for web design, and for app designs that match iOS                                                            |

Fonts that belong to a brand stay in the project that uses them.

## Runtimes and Supply Chain

### mise

[mise](https://mise.jdx.dev) installs the language runtimes except Python, and the tools that belong to them, so one
tool manages all those versions. Projects pin exact versions in their own `mise.toml`. The [global
config](../home/dot_config/mise/config.toml) is the fallback outside projects.

- **It lists only tools used outside projects.** Node.js, pnpm and uv run one-off scripts. Java 17 builds Expo apps for
  Android. Terraform stays beside OpenTofu because existing infrastructure still uses it. The Python language server is
  there for [type checking in Zed](#python-in-zed).
- **Versions are loose.** Exact versions here would repeat what projects pin and need changes by hand.
- **`locked_scopes` covers projects only.** Without it, a project that locks its tools would refuse the global ones too,
  and its install would fail.

uv manages Python. mise activates the `.venv` of a project with a `uv.lock` when you enter its folder and leaves it when
you go. It never creates one, and it ignores projects you do not [trust](#trust).

### Release Waits

These tools wait five days before they install a new release. A project's own setting wins. All but the last also cover
work outside projects.

| Tool               | Setting                      | File                                                                                                                                                        |
| ------------------ | ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| mise               | `minimum_release_age`        | [`config.toml`](../home/dot_config/mise/config.toml)                                                                                                        |
| uv                 | `exclude-newer`              | [`uv.toml`](../home/dot_config/uv/uv.toml)                                                                                                                  |
| pnpm               | `minimumReleaseAge`          | [`config.yaml`](../home/dot_config/pnpm/config.yaml), in minutes. A link in `~/Library/Preferences` covers programs that start without the shell's settings |
| npm                | `min-release-age`            | [`.npmrc`](../home/private_dot_npmrc)                                                                                                                       |
| VS Code extensions | `extensions.autoUpdateDelay` | [`settings.json`](<../home/private_Library/private_Application Support/private_Code/User/settings.json>), in hours                                          |
| prek hooks         | `cooldown_days`              | Each project's `prek.toml`                                                                                                                                  |

VS Code extensions wait only when they update by themselves, so a first install takes the newest release. Claude plugins
and Homebrew packages never wait, because neither tool has such a setting. The plugins and many apps also update
themselves. This gap is accepted, and the [weekly check](#keeping-a-mac-healthy) reports Homebrew updates
with known security problems.

### Trust

A `mise.toml` can run commands as soon as you enter its folder, so mise does not load one that could until you trust it.
A file that only lists tool versions loads without trust. The global config trusts `~/code/projects`, which is meant
only for your own work. Other people's code goes in `~/code/reference` and stays untrusted. Read a config there before
you run `mise trust` or `mise install`, because both trust the folder. Zed and VS Code follow the [same
boundary](#trusted-folders).

## Shell

The shell is zsh without a framework. Agents and scripts expect a POSIX-style shell, which rules out fish and Nushell. A
few small files and one plugin from Homebrew replace the framework. The plugin suggests commands from the history.
Commands get no colors as you type, because a color should mean that something needs attention.

[`~/.zshenv`](../home/dot_zshenv) points zsh at `~/.config/zsh`. The files in [`conf.d/`](../home/dot_config/zsh/conf.d)
then load in alphabetical order. Settings for one Mac go in `~/.config/zsh/local.zsh`, which chezmoi ignores.

### Aliases and Functions

[`aliases.zsh`](../home/dot_config/zsh/conf.d/aliases.zsh) is for people only. Claude Code loads the shell config of its
user, where an alias such as `ls` would change the output it reads. The file does nothing when `CLAUDECODE` is set.

There are no aliases for folders. zoxide learns from every `cd`, so `z app` jumps to `my-app` and `zi` opens a picker.

[`functions.zsh`](../home/dot_config/zsh/conf.d/functions.zsh) adds these commands, and the [worktree
commands](#worktree-commands).

- **`dp <config> <command>`** runs one command with secrets from Doppler, a secrets manager. Run `doppler setup` once in
  each project first.
- **`awssso [profile]`** chooses the [AWS](#aws) profile of the shell and signs in when needed.
- **`svc start|persist|stop|status <service>`** wraps `brew services`, where starting a service also makes it start at
  every login. Here only `persist` does that.

### Prompt

The [prompt](../home/dot_config/zsh/conf.d/prompt.zsh) uses `git-prompt.sh`, which ships with Git, so it needs no extra
tool.

```
[<username>:my-app] (main)                         clean
[<username>:my-app] (main*+)                       unstaged and staged changes
[<username>:my-app] (main*|REBASE 2/5)             unstaged changes during a rebase
[<username>:my-app] (main) 14s ✗ 1                 took 14 seconds and failed with exit code 1
[<username>:payments] (my-app:<username>/payments) in a worktree of my-app
[<username>@mini:my-app] (main) &1                 over SSH, with one background job
[<username>:my-app] (main) aws:store-admin         with an AWS profile, in red unless it is view-only
```

The input starts on its own line, so long paths and branches leave room for the command. The time shows only after three
seconds. Untracked files, stashes, language versions and the clock are left out to keep the line calm. Branch names are
printed as plain text, so a branch name can never run code.

## Git

History is linear. Development happens on `main` in small steps, every change lands by rebase, and nothing creates a
merge commit. Each commit on `main` therefore has to build, pass every check and make sense on its own.

### Git Settings

The [Git config](../home/dot_config/git/config) is short. These settings have reasons you cannot see in it.

- **`merge.ff = only`** makes `git merge` stop when it would create a merge commit.
- **`rebase.autoStash` is left off.** Putting a stash back unstages everything that was staged, which loses the progress
  of a review. Without it, Git refuses to pull into a checkout with changes, and that is the safe way to fail.
- **`push.default = current`** pushes a branch to its own name on GitHub, whatever it tracks. A new [worktree
  branch](#worktree-commands) tracks `origin/main`, and Git would otherwise refuse to push it.
- **The [`protect-main`](../home/dot_config/git/hooks/executable_protect-main) hook** stops another branch from being
  pushed to `main`. The Push buttons in Zed and VS Code would do that, because they push to the branch that is tracked.
  Git older than 2.54 ignores the hook, so it does nothing on the servers yet.
- **`rerere`** remembers how you solved a conflict, because repeated rebases bring the same conflict back.
- **GitHub always uses SSH.** Git rewrites every `https://github.com/` address, so all access goes through [your
  key](#ssh-keys).

The [global ignore file](../home/dot_config/git/ignore) holds only personal files, such as editor folders, `.env` files
and local agent settings. Build output belongs in each project's `.gitignore`. Everyone who works on the project then
gets the rule, and a missing one is noticed.

### Landing Changes

Every change reaches `main` through a pull request. [`WORKFLOW.md`](../home/dot_config/agents/WORKFLOW.md#landing) has
the steps. Merge commits are turned off, and commits are not signed.

For this repository, GitHub requires passing checks and linear history on `main`, and blocks force pushes. Only
collaborators can open pull requests, because [linked files](#links-and-copies) and [trusted folders](#trust) let a
stranger's branch run code as soon as it is checked out. These rules are settings on GitHub, so a fork needs its own.

## Code Folders and Worktrees

```
~/code/
├── projects/                    your work, trusted
│   ├── personal/my-app/         main checkout, always on main
│   ├── professional/store/
│   ├── <product>/               a product with several repositories
│   └── worktrees/
│       ├── my-app-worktrees/
│       │   └── payments/        branch <username>/payments
│       └── store-worktrees/
│           └── checkout/
└── reference/                   other people's code, for reading, never trusted
```

Folders follow purpose and not the owner on GitHub. Git already picks the account from the address of the repository, so
a change of owner moves nothing. A fork starts in `reference` and moves to `projects` when you work on it.

### Worktrees

A worktree is a second checkout of the same repository. Each task gets its own worktree and branch, so several agents
can work at once and none of them touches the checkout under review.

They live in `~/code/projects/worktrees/<repository>-worktrees/<name>`. Zed shows only the last folder name, so the ending
tells the worktrees from the main checkout.

- **No agent owns the folder.** A folder such as `.claude/worktrees/` ties a Git feature to one tool.
- **Worktrees stay apart from the main checkout.** Many tools also search the folders above the one they run in. In a
  worktree inside the repository, Node.js can find a package that only `main` installed, and an agent can load the
  instructions of `main` beside those of the branch.
- **Tools in the main checkout never see the copies.** Linters, searches and file watchers need no extra ignore rules.
- **All work in progress is in one place,** and that place is already trusted.
- **Editors still find them.** Zed and VS Code ask Git for the worktrees, wherever they are.

The alternative was `<repository>/.worktrees/<name>`. It keeps everything about a repository in one folder, but gives up
the separation above.

Two tools do not fit. Claude Code creates its own temporary worktrees in `.claude/worktrees/`, so the global ignore file
hides that folder. Zed only creates worktrees inside or beside a repository, so `gwa` creates them and Zed opens them.

### Worktree Commands

| Command                  | Does                                                                                        |
| ------------------------ | ------------------------------------------------------------------------------------------- |
| `gwa <name>`             | Moves into the worktree, and creates it first if needed                                     |
| `rexw <name>`            | Creates the worktree if needed and starts Claude there in a new session of the Rex terminal |
| `gwo <name>`, `gwo main` | Moves into a worktree that exists, or into the main checkout                                |
| `gwo`                    | Picks one of them from a list                                                               |
| `gwrm <name>`            | Removes the worktree, then its branch once the pull request is merged                       |
| `claudew`                | Starts Claude in the main checkout with access to all its worktrees                         |
| `zd <project>`, `zd .`   | Opens a project and its worktrees together in Zed                                           |
| `zd`                     | Picks the project from a list                                                               |

`gwa` reuses the branch `<username>/<name>` if it exists here or on GitHub, and otherwise starts it from a fresh
`origin/main`. It then installs the project's mise tools and runs its `install` task, or pnpm and uv if it has none.
Installing beats copying, because both keep one shared store and new installs are fast and small. It also links the
private Claude files of the main checkout.

A new branch tracks `origin/main`, so `git status` counts its commits ahead of `main`, `git pull` rebases onto `main`
and `git diff @{upstream}` shows the whole change. A push still goes to a branch with its own name, because of
[`push.default`](#git-settings).

`claudew` keeps one conversation going across worktrees, while plain `claude` stays in the current folder. It passes its
arguments on, so `claudew --continue` resumes the last conversation of the main checkout. Claude forgets the added
folder when it resumes, so plain `claude --continue` would lose access. Claude does not load the `CLAUDE.md` of a
worktree in this mode. `rexw` is for a separate conversation about one
task, and also passes on what follows the name.

`gwa` stops in these cases.

- **The repository is outside `~/code/projects`.** Its worktree would land in the trusted folder.
- **The folder belongs to another repository.** Two repositories with the same name share
  `worktrees/<repository>-worktrees/`.
- **The worktree would sit inside another one,** such as `payments/api` when `payments` exists.

`gwrm` refuses to lose work. It stops for uncommitted changes, for commits outside a branch and for ignored personal
files such as `.env`. Merging by rebase changes the commit hashes, so it asks GitHub which commit was merged and deletes
the branch only when nothing newer is on it. The folder of the repository stays, because Zed may have it open.

### Ports

Servers in two worktrees would fight over the same port. `gwa` gives each worktree an offset between 100 and 9900 and
saves it as `WORKTREE_PORT_OFFSET` in `mise.local.toml`. Each server adds it to its default port, so one number covers a
project with many servers. The main checkout has no offset.

The offset comes from a hash of the repository and worktree name, so a worktree normally gets the same ports when it is
created again. If another worktree of the repository already has the offset, `gwa` takes the next free one. Reading the
variable is up to each project.

## Secrets and Accounts

Each secret is fetched for the one command that needs it. Keys and tokens stay in what the Mac already offers, which
protects keys in hardware.

| Secret                | Where it lives                                                                   |
| --------------------- | -------------------------------------------------------------------------------- |
| SSH keys              | The Secure Enclave, through [Secretive](https://github.com/maxgoedjen/secretive) |
| GitHub token          | The Keychain, stored by `gh`                                                     |
| AWS sign-in           | `~/.aws`, unencrypted and [short-lived](#sign-in)                                |
| Other personal tokens | The Keychain, added and read with `security`                                     |
| Project secrets       | Doppler, read with [`dp`](#aliases-and-functions)                                |

To pass a token to one command, read it in place, as in `GH_TOKEN=$(gh auth token) <command>`. Other tokens are stored
and read like this:

```sh
security add-generic-password -a "$USER" -s <vendor>-<account_name> -w
security find-generic-password -s <vendor>-<account_name> -w
```

`sudo` uses Touch ID. The [setup](#setting-up-a-mac) turns it on when you agree, because it changes a system file.

### SSH Keys

Each account has one key per Mac. A key never leaves the chip that made it, so a lost Mac costs only its own keys, which
you revoke. A server stores no key and [borrows them](#keys-on-a-dev-server).

The [SSH config](../home/private_dot_ssh/config.tmpl) names only the public half, which tells SSH which key to ask
Secretive for. A connection stays open for 15 minutes after its last use, so Touch ID asks once per stretch of work and
not once per command. Agent forwarding is off, except for [dev servers](#keys-on-a-dev-server) you set up.

### Account Names

Every account is named after its vendor and account, such as `github-octocat`. SSH hosts, keys and Keychain items all
use that name. A [Git rule](../home/dot_config/git/identity.tmpl) picks the key from the owner of a repository, so
repositories keep their normal addresses. A second account needs its own key, SSH host and Git rule. All repositories
use one name and email.

## AWS

### Sign-In

The AWS CLI signs in through IAM Identity Center in the browser, so no long-lived key is stored. All profiles of an
organization share one sign-in, and the CLI renews it until the session ends. Each organization sets that length.
A limit of 12 hours works well, because the CLI keeps the sign-in unencrypted on disk.

[`aws-profiles`](../home/dot_config/mise/tasks/executable_aws-profiles) writes the profiles, because AWS offers no command
that does it for every account. They are named `<organization>-<account>-<role>`, and an account named after its
organization is left out, as in `store-admin`. The list of organizations stays outside this repository. The task
leaves profiles with other names alone, and only names the ones you lost access to.

Granted is not used, because it puts keys in the shell environment by default.

There is no default profile, so a command without one fails instead of reaching the wrong account. Agents use a role
named `ViewOnly`. AWS's broader `ReadOnlyAccess` policy also allows reading parameters, which often hold secrets.

### SSH to EC2

[`ec2-ssh`](../home/dot_local/bin/executable_ec2-ssh) finds a server by name or ID and connects through Systems Manager.
A server therefore needs no public address and no open port. Because this lives in the
[SSH config](../home/private_dot_ssh/config.tmpl), `scp`, `rsync` and editors can use it too.

- **A full name holds its profile,** as in `web-1.store-admin.aws`. It works in every app.
- **A short name uses the profile of the shell.** While one is set, SSH looks for each name without a dot in EC2 first and
  connects normally when it finds nothing. A server with the same name as another machine wins.
- **Without a terminal, SSH hides why a full name failed.** Add `-o ControlPath=none` to see the reason.
- **A name must fit one running server.** Otherwise `ec2-ssh` lists the IDs and stops.
- **Only full names share a connection.** Two accounts can have servers with the same name, so a short name opens a
  new connection each time. Host keys are saved per profile for the same reason.

### Keys on Servers

[`ec2-add-key`](../home/dot_local/bin/executable_ec2-add-key) adds the key of this Mac through Systems Manager, creates
the user when needed and saves the server's host keys. SSH then never asks you to trust a server it does not know. A new
server with an old name needs the command again.

- **It needs Run Command, which acts as root on the server.** A new user therefore gets `sudo` without a password. A
  user that exists keeps the rights it has.
- **One key per Mac opens every server.** The key alone is not enough, because the connection also needs an AWS sign-in.
  On the server it is labeled `<username>@<device>`.
- **EC2 Instance Connect is not used.** It would avoid permanent keys, but AWS lists only RSA and Ed25519 keys for it,
  and the Secure Enclave makes neither.

## Editors and Terminal

[Zed](../home/dot_config/zed/settings.json) is the main editor.
[VS Code](<../home/private_Library/private_Application Support/private_Code/User/settings.json>) follows the same
settings where it has them, with the JetBrains keys as the base in both. Fonts, themes and keys are a matter of taste.

Two settings need an explanation. Zed cannot leave a folder out of search without hiding it everywhere, so it hides only
`.claude/worktrees/`, while VS Code leaves out more folders. In the terminals of both editors, `shift-enter` sends the
keys that start a new line in Claude.

### Worktrees in Zed

Zed's own worktree picker replaces the whole project, including its terminals. `zd` opens the main checkout and the
folder of its worktrees as one project instead. New worktrees appear there by themselves, and the terminals keep
running. If the main checkout is already open, `zd` moves to that window and adds the worktrees to it. Otherwise the
project joins the sidebar of the current window. Two repositories with the same name share a worktrees folder, so Zed
would open them as one project.

`ctrl-cmd-w` normally opens that picker. Here it chooses the repository that the Git panel shows. Zed shows the Git
status of a worktree with a slash in its name only after you open one of its files.

### Formatting

Files are formatted on save, with the project's own tools and style. The editor then produces what the project's checks
expect, so personal settings never show up in a diff. Zed leaves TOML, shell and LaTeX files alone, because its
formatters for them do not follow a project's style.

Where a project has no style, [ruff](../home/dot_config/ruff/ruff.toml) and [Prettier](../home/dot_prettierrc) use the
house style of 120 columns, 4 spaces and single quotes. Prettier looks for its config in the folders above a file, so
`~/.prettierrc` covers everything in the home directory.

This repository uses the same style. [`.prettierignore`](../.prettierignore) leaves out files that other tools write.
Terraform and OpenTofu files keep the 2 spaces of their own formatter.

### Trusted Folders

A project's settings can run code, so both editors open unknown folders in a restricted mode. You trust
`~/code/projects` once per Mac by hand, because both editors keep that choice outside their settings files.

### Python in Zed

basedpyright handles navigation, ruff handles formatting and linting, and each project's own mypy is the only type
checker. Two type checkers would disagree, so the one in basedpyright is off.

Zed has no mypy support that uses a project's version and plugins. The [Python language
server](https://github.com/python-lsp/python-lsp-server) with its mypy plugin fills the gap and checks edits before you
save them. It runs [`project-mypy`](../home/dot_local/bin/executable_project-mypy), which finds the mypy in the nearest
`.venv` above the file.

- A project without mypy in a `.venv` shows no type errors and no warning.
- mypy runs code from the project, which is safe only because Zed starts no language server in a folder you do not
  trust.
- You can see a second popup when you hover over code.

VS Code's mypy extension can use the project's own mypy, so it needs no such helper.

### Vim and Rex

[Vim](../home/dot_config/vim/vimrc) stays small because its main job is to edit commit messages.

[Rex](../home/dot_config/rex/init.lua) is the terminal. It keeps its font and theme in macOS preferences and not in a
file, so the [macOS script](../home/.chezmoiscripts/run_onchange_after_40-macos-defaults.sh) sets them one by one. The
same preferences hold a secret, so never export them as a whole.

## Agents

### Shared Instructions

[`AGENTS.md`](../home/dot_config/agents/AGENTS.md) holds the rules that every agent follows in every repository. It
covers how to communicate, when to ask, what needs approval, how to use Git, and standards for code, Python, TypeScript
and tests. One file replaces a copy in each repository, because copies drift apart. A repository's own instructions add
to it and win when they conflict. Public repositories that take contributions repeat the shared rules, so that
contributors can read them too.

Claude, Codex and Gemini each get a link to the file. Antigravity reads Gemini's link and OpenCode reads Claude's, so
they need none.

[`WORKFLOW.md`](../home/dot_config/agents/WORKFLOW.md) takes a change from an idea to `main`. Agents read it only when
they need it, which keeps every other session shorter.

By default agents leave staging and commits to the user. Staging a file marks it as read, so the staged files show how
far a review is. This is a strong default and not a hard rule, because an agent may commit when asked.

### Claude Code

[`settings.json`](../home/dot_claude/settings.json) runs Claude in auto mode, where it decides which commands are safe.
These lists limit it.

- **`deny` always blocks,** even when you ask for the command. It covers `sudo`, force pushes and `.env` files. Run
  those commands yourself. A script can still open a `.env` file, so this is a guard and not a wall.
- **`ask` stops for approval every time.** It covers pushes, merges, rebases, pull requests, new packages, AWS and SSH
  commands, and reading `~/.aws`. Installing from a lock file does not ask, because it adds nothing new.
- **`allow` in `autoMode` covers Claude's own temporary folder.** Deletes there never need you. There is no `ask` rule
  for `rm`, because it would win over this one. Elsewhere, large or forced deletes are in the next list.
- **`soft_deny` blocks until you ask for the action.** It adds staging, commits, real vendor accounts, new tools on the
  machine and large deletes to Claude's own list.

The settings name no default model, because it would go out of date. Claude saves one there when you set a default with
`/model`. Undo that change, because `chezmoi update` does not pull while a file is changed. An MCP server that one
project needs belongs in that project's `.mcp.json`.

The [status line](../home/dot_claude/statusline.py) shows the model, location, changed lines, context left, cost, time
and tokens. In a worktree, it names the repository and branch like the [prompt](#prompt).

```
[Opus 5.6:medium] <username>:payments (my-app:<username>/payments) | +42 -7
▓▓▓▓▓▓▓░░░ 72% | $1.84 | 0:41:07 | 58210 In | 9304 Out
```

### Codex

The [config](../home/dot_codex/private_config.toml) runs commands in a sandbox without network access, hides every
`.env` file and `~/.aws`, and passes on only a short list of environment variables. The
[rules](../home/dot_codex/rules/private_dotfiles.rules) cover the same commands as Claude's first two lists, and also
ask before commits and downloads.

- **The rules file is copied,** because Codex ignores a linked one. Approvals you save in Codex go to a separate file.
- **Rules match only the first words of a command.** A force option after the branch name therefore asks instead of
  being blocked.
- **There are no allow rules,** because an allowed command would run outside the sandbox.

### Skills

Skills live in [`agents/skills/`](../home/dot_config/agents/skills) and are linked for Claude and OpenCode in one place
and for Codex and Antigravity in another. The links point to the folder and not the file, because Codex skips a linked
`SKILL.md`. The only skill is `commit-message`. A new one is worth adding only for a request that keeps coming back.

## macOS, Services and Backups

### macOS Settings

The [macOS script](../home/.chezmoiscripts/run_onchange_after_40-macos-defaults.sh) explains each setting in a comment.
They take effect at the next login. The script restarts nothing, because restarting Finder could interrupt a copy.

The firewall needs `sudo`, so the [setup](#setting-up-a-mac) asks about it and an apply never touches it.

Screenshots and screen recordings go to `~/Documents/screenshots`, which keeps personal files together.

### Services

[Postgres and Redis](../home/.chezmoiscripts/run_onchange_after_60-services.sh.tmpl) start at login, unless something
else uses their port. macOS would otherwise restart them forever. Ollama starts only when you run
`svc start ollama`.

colima starts by hand and stays small. A [template](../home/dot_colima/_templates/default.yaml) sets the size of new
instances and never changes an existing one. It repeats some of colima's defaults, because colima treats a missing
setting as empty. Its disk keeps the space of deleted containers, so `doctor` shows how to get it back when the Mac runs
low.

### Backups

Time Machine backs up to a disk you choose, and `doctor` warns when the last backup is more than a day old. asimov
leaves out folders in `~/code` that a tool can build again, such as `node_modules` and `.venv`. Its
[config](../home/dot_config/asimov/config) also leaves out caches, simulators, mise tools, Ollama models and everything
in colima. Data inside containers is therefore not backed up.

An exclusion belongs to the folder itself, so a folder that is deleted and created again loses it. asimov therefore runs
at login and once a day, so a new folder can be in up to a day of backups before it does.
