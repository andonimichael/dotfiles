# Dotfiles Architecture

**Current status (2026-12-24):** The design is approved and is being built phase by phase, following the
[roadmap](#15-roadmap).

This repository turns a fresh Mac into Andoni's working machine and keeps every machine in step afterwards. It holds
the shell, git, packages, runtimes, editors, terminal, agent configuration and macOS settings. It never holds secrets,
and it never holds project conventions, which belong to a project template.

## Contents

- [0. Summary of Decisions](#0-summary-of-decisions)
- [1. Principles](#1-principles)
- [2. Layers](#2-layers)
- [3. Repository Layout](#3-repository-layout)
- [4. Bootstrap and Daily Operation](#4-bootstrap-and-daily-operation)
- [5. Packages](#5-packages)
- [6. Runtimes and Supply Chain](#6-runtimes-and-supply-chain)
- [7. Shell](#7-shell)
- [8. Git and Worktrees](#8-git-and-worktrees)
- [9. Secrets and Account Access](#9-secrets-and-account-access)
- [10. Editors and Terminal](#10-editors-and-terminal)
- [11. Agents](#11-agents)
- [12. macOS, Services and Backups](#12-macos-services-and-backups)
- [13. Open Questions](#13-open-questions)
- [14. Verification Before Building](#14-verification-before-building)
- [15. Roadmap](#15-roadmap)
- [16. Out of Scope](#16-out-of-scope)

## 0. Summary of Decisions

| #   | Decision                                                                                                                                                                                     | Status | Why                                                                                                                                                      |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | chezmoi manages the dotfiles                                                                                                                                                                 | Agreed | The most widely adopted dedicated manager. Templates, setup scripts, external repositories and Keychain access are built in, so no custom glue is needed |
| 2   | The repository stays `andonimichael/dotfiles`. Its contents are replaced, and the old history is removed before it becomes public                                                            | Agreed | `dotfiles` is the convention, and `chezmoi init andonimichael` resolves to it                                                                            |
| 3   | The repository lives at `~/code/projects/personal/dotfiles` and is chezmoi's source directory                                                                                                | Agreed | It sits beside every other repository and is edited like one                                                                                             |
| 4   | Homebrew's `brew bundle` is the package inventory                                                                                                                                            | Agreed | The standard for macOS packages                                                                                                                          |
| 5   | mise is the only runtime manager                                                                                                                                                             | Agreed | Replaces pyenv, Homebrew Node, the `n` package and the Intel JDKs                                                                                        |
| 6   | A five-day release cooldown applies globally in every package manager that supports one                                                                                                      | Agreed | Supply-chain defense moves from per-project habit to machine default                                                                                     |
| 7   | Secrets are Mac-native: Secure Enclave, Keychain and Touch ID. Doppler holds project secrets                                                                                                 | Agreed | Hardware-backed keys and no new vendor                                                                                                                   |
| 8   | Added: Secretive, difftastic, DBeaver, Time Machine, dust, bat, ripgrep and Apple's `container`                                                                                              | Agreed | Each fills a gap found in the inventory                                                                                                                  |
| 9   | No lazygit. Zed's git panel and Rex cover it                                                                                                                                                 | Agreed | Avoids a third git interface                                                                                                                             |
| 10  | AWS profiles are a separate exercise                                                                                                                                                         | Agreed | Deserves its own deep design                                                                                                                             |
| 11  | chezmoi runs in symlink mode                                                                                                                                                                 | Agreed | Settings that apps edit themselves (Zed, VS Code, Claude) show up as git diffs to review                                                                 |
| 12  | Three layers: machine, personal and project                                                                                                                                                  | Agreed | Each fact gets one home. This repository owns only the first two                                                                                         |
| 13  | One personal `AGENTS.md` serves every agent. It holds the working agreements and the coding and testing standards shared by every repository                                                 | Agreed | Ends a dozen hand-copied repository files drifting apart, and starts from the newest version of the rules                                                |
| 14  | By default agents leave git to Andoni, who reads, stages and commits. They stage or commit when asked. Claude asks before every push, merge, rebase and pull request, and never force pushes | Agreed | A strong default, not a forced rule                                                                                                                      |
| 15  | Editors format on save with each project's own tools, and with the house style where a project has no config                                                                                 | Agreed | Same output as the hooks, so personal editor settings never change a diff and files arrive formatted before review                                       |
| 16  | Terraform stays installed, through mise, beside OpenTofu                                                                                                                                     | Agreed | Existing infrastructure still uses it. Homebrew no longer serves it                                                                                      |
| 17  | Sublime Text, VS Code and LaTeX stay. Typst and the fonts in section 5.2 are added. Authy, Adobe Creative Cloud and 1Blocker go                                                              | Agreed | Review of section 5                                                                                                                                      |
| 18  | The global mise config lists only tools used outside projects, with loose versions under the cooldown                                                                                        | Agreed | Projects own exact pins. Global pins would repeat them and need manual bumps                                                                             |
| 19  | mise trusts `~/code/projects` only, never the third-party clones in `~/code/reference`                                                                                                       | Agreed | A trusted `mise.toml` can run code on `cd`                                                                                                               |
| 20  | zsh with no framework. Aliases are for humans only, zoxide replaces directory aliases and the prompt uses git's `git-prompt.sh`                                                              | Agreed | Review of section 7                                                                                                                                      |
| 21  | One git identity, `Andoni Michael Garcia <andoni.m.garcia@gmail.com>`                                                                                                                        | Agreed | Others can be added later                                                                                                                                |
| 22  | Linear history: trunk-based, rebase only, no merge commits, every commit self-contained                                                                                                      | Agreed | Each commit on `main` stands alone                                                                                                                       |
| 23  | Worktrees live in `~/code/projects/worktrees/<repository>/<name>` and are driven by `gwa`, `claudew`, `rexw`, `rexc` and `gwrm`                                                              | Agreed | One convention for people and every agent, kept apart from the main checkouts ([section 8.4](#84-worktrees))                                             |
| 24  | Each worktree gets a stable port offset from a hash of its name                                                                                                                              | Agreed | Parallel dev servers never collide                                                                                                                       |
| 25  | The global ignore holds only personal files. Build output belongs to each repository                                                                                                         | Agreed | Collaborators get the same ignores                                                                                                                       |
| 26  | Accounts are named `<vendor>-<account_name>` everywhere, with one SSH key per account per machine and connections shared for 15 minutes                                                      | Agreed | Projects can move to their own accounts cleanly                                                                                                          |
| 30  | One editor spec: Fira Code, 120 columns, 4 spaces, format on save, and basedpyright, ruff and mypy for Python                                                                                | Agreed | Review of section 10                                                                                                                                     |
| 31  | Every commit starts with exactly one lowercase module tag                                                                                                                                    | Agreed | One convention in every repository                                                                                                                       |
| 32  | Every change lands through a pull request merged by rebase. Commits are not signed                                                                                                           | Agreed | Public repositories enforce it. Private ones follow it on the free plan                                                                                  |
| 33  | Code folders follow purpose. `~/code/projects` holds your work and `~/code/reference` holds other people's code                                                                              | Agreed | Trust follows the folder, and a change of GitHub owner moves nothing ([section 6.2](#62-code-folders-and-trust))                                         |

## 1. Principles

1. **Standard tools first.** Custom code exists only where no standard tool covers the need, and it stays thin.
2. **One home per fact.** A setting lives in exactly one file. Every other location is a symlink to it.
3. **The repository describes the machine.** Anything installed or configured by hand is drift, and
   `mise run doctor` reports it.
4. **Review before apply.** `chezmoi diff` shows every change before it lands, the same way agent code is reviewed.
5. **No secrets in the repository or the shell environment.** Every agent inherits the environment.
6. **The supply chain is configuration.** Cooldowns and exact pins are set once for the machine.
7. **Machine, not project.** Project conventions come from a project template and are never repeated here.
8. **Idempotent and tested.** Every script runs twice safely, and hooks and CI prove it.
9. **Templates only when needed.** Plain files until a second kind of machine exists.

## 2. Layers

| Layer    | Holds                                                                                 | Lives in                                                             |
| -------- | ------------------------------------------------------------------------------------- | -------------------------------------------------------------------- |
| Machine  | Shell, git, packages, runtimes, editors, terminal, fonts, macOS settings and services | This repository, applied by chezmoi                                  |
| Personal | How agents work with Andoni, and the standards shared by every repository             | `~/.config/agents/AGENTS.md` and `WORKFLOW.md`, from this repository |
| Project  | Project-specific conventions, toolchain pins, hooks and supply-chain settings         | A project template and its managed `AGENTS.md` block                 |

The global instructions hold every rule that applies everywhere, and a repository's own instructions win over them. A
repository's `AGENTS.md` and its local `.claude/CLAUDE.md`, which is never committed, hold only what is specific to it.
Its `.claude/` folder can also hold committed settings, skills, agents and rules.

## 3. Repository Layout

A `.chezmoiroot` file holding `home` makes only `home/` map onto `$HOME`, so docs, hooks and CI stay out of the home
directory.

```
dotfiles/                                   ~/code/projects/personal/dotfiles
├── .chezmoiroot                            holds "home"
├── README.md
├── AGENTS.md, CLAUDE.md                    rules for agents working on this repository
├── docs/ARCHITECTURE.md                    this document
├── mise.toml, mise.lock, .mise/locks/      tools for developing this repository, with their checksums
├── .prettierrc, .prettierignore            the house style, linked to home/dot_prettierrc
├── prek.toml                               shellcheck, shfmt, Prettier, gitleaks, JSON and TOML checks
├── .github/workflows/ci.yml
└── home/
    ├── .chezmoi.toml.tmpl                  sourceDir, symlink mode and the repository list's path
    ├── .chezmoidata.toml                   the default path of the repository list
    ├── .chezmoiignore
    ├── .chezmoiscripts/
    │   ├── run_once_before_10-install-homebrew.sh
    │   ├── run_onchange_after_20-brew-bundle.sh.tmpl
    │   ├── run_onchange_after_30-mise-install.sh.tmpl
    │   ├── run_onchange_after_40-macos-defaults.sh
    │   ├── run_onchange_after_50-code-extensions.sh.tmpl
    │   ├── run_onchange_after_60-services.sh.tmpl
    │   ├── run_onchange_after_70-time-machine-exclusions.sh
    │   └── run_onchange_after_80-clone-repositories.sh.tmpl
    ├── dot_zshenv                          sets ZDOTDIR and XDG paths
    ├── dot_config/
    │   ├── zsh/                            dot_zprofile, dot_zshrc, conf.d/
    │   ├── git/                            config, ignore
    │   ├── homebrew/Brewfile
    │   ├── asimov/config
    │   ├── mise/                           config.toml, tasks/
    │   ├── uv/uv.toml
    │   ├── ruff/ruff.toml
    │   ├── code/extensions.txt
    │   ├── pnpm/config.yaml
    │   ├── vim/vimrc
    │   ├── zed/                            settings.json, keymap.json
    │   ├── rex/init.lua
    │   ├── bat/config
    │   ├── ripgrep/config
    │   ├── gh/config.yml
    │   └── agents/                         AGENTS.md, WORKFLOW.md, skills/
    ├── dot_local/bin/
    │   └── executable_project-mypy             runs a project's own mypy for Zed
    ├── private_dot_npmrc                   release cooldown for npm, copied so a login token never lands here
    ├── dot_prettierrc                      house style for projects without a config
    ├── dot_colima/_templates/default.yaml
    ├── private_dot_ssh/config
    ├── dot_claude/                         settings.json, statusline.py, symlink_CLAUDE.md
    ├── dot_codex/                          config.toml, rules/, symlink_AGENTS.md
    ├── dot_agents/skills/                  links to the shared skills, for Codex and Antigravity
    ├── dot_gemini/                         symlink_GEMINI.md, read by Antigravity too
    └── private_Library/
        ├── Application Support/Code/User/  settings.json, keybindings.json
        └── LaunchAgents/                   the weekly package check
```

In symlink mode, chezmoi links every plain file and copies templates, scripts, private files and executables. App-managed
JSON files stay plain so they remain links.

The clone script reads each repository's address and folder under `~/code` from a list outside this repository.
`chezmoi init` asks once where the list is and saves the path in the chezmoi config. The default is
`Documents/dotfiles/repositories.txt` in iCloud Drive, so the list reaches a new Mac by itself. The script clones a
repository only when its folder is missing and never pulls. It does nothing while the list is missing or
downloading, and a failed clone is tried again on the next apply.

## 4. Bootstrap and Daily Operation

### 4.1 A New Machine

1. Sign in to the Apple Account so iCloud Drive is available. Sign in to the App Store too, because the Brewfile installs
   apps from it.
2. `xcode-select --install`
3. Install Homebrew with its official installer, then `brew install chezmoi gh` and `brew install --cask secretive`.
4. `gh auth login`, then `gh repo clone` over HTTPS into `~/code/projects/personal/dotfiles`.
5. Create the machine's Secretive keys and add them to GitHub ([section 9](#9-secrets-and-account-access)). They come
   before the apply, because git uses SSH for every GitHub address from then on.
6. `chezmoi init --source ~/code/projects/personal/dotfiles`, then `chezmoi apply`. The first command
   asks where the repository list is. The scripts run the Brewfile,
   `mise install`, the macOS settings, the services, the VS Code extensions and the Time Machine exclusions, and clone
   every listed repository.
7. Log out and back in, then `mise run doctor` lists the steps that remain, such as the Time Machine destination and Touch
   ID for `sudo`. The [README](../README.md#set-up-a-new-mac) has every command.

### 4.2 Daily Operation

| Task                                    | Command                                                                       |
| --------------------------------------- | ----------------------------------------------------------------------------- |
| Change a linked config                  | Edit it anywhere. The link writes into the repository and `git diff` shows it |
| Change a template or script             | `chezmoi edit <target>`                                                       |
| Preview changes                         | `chezmoi diff`                                                                |
| Apply                                   | `chezmoi apply`                                                               |
| Pull and apply on another machine       | `chezmoi update`                                                              |
| Health check                            | `mise run doctor`                                                             |
| Upgrade everything                      | `mise run update`                                                             |
| List installs missing from the Brewfile | `mise run doctor`                                                             |

### 4.3 Tasks

The tasks are scripts in `~/.config/mise/tasks/`, so they run from any directory. `mise run --global` runs them inside a
project that has a task with the same name.

`doctor` reports, and changes nothing. mise would install missing tools before a task, so
`task.run_auto_install` is off:

- `chezmoi verify` for drift between the repository and the machine
- `brew bundle check --no-upgrade` and `brew bundle cleanup` for package drift. Without a terminal to ask in, `cleanup`
  only lists
- the updates, security problems and major versions that `check-packages` finds, without a new download
- `mise doctor`
- duplicate `PATH` entries
- free disk space under 15 percent
- the Time Machine destination and the age of the last backup (`tmutil latestbackup`)
- Postgres, Redis and asimov starting at login
- worktrees older than a week
- the repository list, the GitHub key in Secretive, Tailscale, the firewall with stealth mode and Touch ID for `sudo`
- a manual checklist for what it cannot check: the trust in `~/code/projects` in Zed and VS Code, App Store sign-in and
  QuickTime Player's folder

`update` runs `brew update`, `brew upgrade` (which asks first), `mise upgrade` (which respects the cooldown),
`claude plugin update` for each plugin and then `doctor`. It stops at the first failure.

`check-packages` counts Homebrew updates, known security problems and new major versions. A LaunchAgent runs it every
Monday at 8:00, or when the Mac next wakes up, and shows one notification when there is something to update. It never
upgrades.

- **Updates** come from Homebrew's package list, which it downloads directly. Packages from other taps are compared
  with the copy from the last `brew update`.
- **Security problems** come from `brew vulns`, which sends the source address and version of each outdated formula to
  OSV.dev. It does not cover casks.
- **It never asks for Touch ID or a password.** It skips `brew update` and turns off Homebrew's GitHub lookups, so
  neither Git nor the Keychain is used. A few reported problems may therefore already be fixed.

## 5. Packages

One Brewfile at `~/.config/homebrew/Brewfile`, found through `HOMEBREW_BUNDLE_FILE`, with commented sections. A change
to it triggers `brew bundle` on the next `chezmoi apply`. Runtimes and language tools (node, pnpm, uv, Java, OpenTofu,
Terraform) come from mise, never Homebrew ([section 6](#6-runtimes-and-supply-chain)).

### 5.1 Inventory

| Section          | Packages                                                                                                                    | Status |
| ---------------- | --------------------------------------------------------------------------------------------------------------------------- | ------ |
| Core             | git, gh, chezmoi, mise, mas, vim, coreutils, jq, yq, tree, wget, watchman                                                   | Agreed |
| Search and view  | ripgrep, bat, dust, difftastic                                                                                              | Agreed |
| Shell            | zoxide, fzf                                                                                                                 | Agreed |
| Modern CLI       | fd, eza, git-delta, zsh-autosuggestions, zsh-syntax-highlighting, xh, btop, tlrc, hyperfine, shellcheck, shfmt, gitleaks    | Agreed |
| Containers       | colima, docker, docker-buildx, docker-credential-helper, container                                                          | Agreed |
| Platforms        | supabase, flyctl, doppler, cloudflared, pscale, stripe, buf, k6, maestro, cocoapods, tailscale, awscli                      | Agreed |
| Databases        | postgresql@18, redis                                                                                                        | Agreed |
| Local AI         | ollama                                                                                                                      | Agreed |
| Backups          | asimov (excludes dependency folders from Time Machine)                                                                      | Agreed |
| Editors          | zed, visual-studio-code, sublime-text                                                                                       | Agreed |
| Agents           | antigravity-cli, claude, claude-code, codex, opencode                                                                       | Agreed |
| Development apps | rex-app, secretive, dbeaver-community, android-studio, ngrok                                                                | Agreed |
| Documents        | mactex-no-gui and typst ([section 5.3](#53-latex-and-typst)), adobe-acrobat-reader, microsoft-office, obsidian              | Agreed |
| Everyday apps    | google-chrome, slack, discord, signal, zoom, spotify, flux-app, gimp                                                        | Agreed |
| Design and notes | figma, heynote                                                                                                              | Agreed |
| Fonts            | [Section 5.2](#52-fonts)                                                                                                    | Agreed |
| App Store        | Developer (640199958), Keynote (361285480), Numbers (361304891), Pages (361309726), WhatsApp (310633997), Xcode (497799835) | Agreed |

### 5.2 Fonts

| Cask                           | Why                                                                                                           |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------- |
| font-fira-code, font-fira-mono | The canonical coding font                                                                                     |
| font-symbols-only-nerd-font    | Icon glyphs for eza and other command-line tools. Editors fall back to it, so the coding font stays unpatched |
| font-jetbrains-mono            | An alternative coding font                                                                                    |
| font-inter                     | The standard interface face for web work and design files                                                     |
| font-sf-pro, font-sf-mono      | Apple's system faces, for designing Expo screens in Figma that match iOS                                      |
| font-philosopher, font-roboto  | Kept from today's Brewfile                                                                                    |

Brand fonts belong in the project that uses them, so they stay out of the Brewfile.

### 5.3 LaTeX and Typst

MacTeX is a TeX distribution, not an editor. The proposal keeps the full TeX Live through `mactex-no-gui` and edits in
VS Code with the LaTeX Workshop extension, the most widely used local LaTeX setup. Zed's LaTeX extension works too.
TeXstudio is disabled in Homebrew, and the full `mactex` cask only adds older GUI apps such as TeXShop. Typst is
installed beside it as the modern alternative for new documents.

### 5.4 Left Out

| Removal                                                                                        | Reason                                                                                                                     |
| ---------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| Dead taps `homebrew/cask`, `homebrew/cask-fonts`, `AdoptOpenJDK/openjdk`                       | Merged or abandoned                                                                                                        |
| node@22, pnpm, uv, prek, pyenv, pipx, python@3.11, openjdk@17, the AdoptOpenJDK 8 and 11 casks | mise and uv own runtimes and project tools                                                                                 |
| terraform (formula)                                                                            | Homebrew no longer serves it. The installed 1.5.7 is left over from before it was removed. mise installs Terraform instead |
| the_silver_searcher, zsh-git-prompt, maven                                                     | Replaced by ripgrep and git's own `git-prompt.sh`. No Java builds remain                                                   |
| docker, docker-desktop                                                                         | Receipts with no app behind them                                                                                           |
| intellij-idea-ce, pycharm-ce and their settings                                                | Discontinued, apps already gone                                                                                            |
| adobe-creative-cloud                                                                           | Not wanted                                                                                                                 |
| 1Blocker                                                                                       | Not wanted                                                                                                                 |
| antigravity (desktop app)                                                                      | Not wanted. Only its command line tool is installed                                                                        |
| authy                                                                                          | Not wanted                                                                                                                 |
| sequel-pro                                                                                     | Abandoned. Replaced by DBeaver                                                                                             |
| devin-desktop (formerly Windsurf)                                                              | Not wanted                                                                                                                 |
| grok-build-app (formerly Cursor)                                                               | Not wanted                                                                                                                 |
| flux (old cask)                                                                                | Duplicated                                                                                                                 |
| mysql, mysql@8.4, mongodb-community                                                            | No current repository uses them                                                                                            |
| mactex                                                                                         | Replaced by mactex-no-gui                                                                                                  |

These are left out of the Brewfile. Nothing here uninstalls them.

## 6. Runtimes and Supply Chain

### 6.1 mise

Projects own exact versions. Each repository's `mise.toml` and `mise.lock` pin its toolchain, and that is where
reproducibility lives. The global config is only the fallback for work outside any project, so it lists only tools
needed there, with loose versions:

```toml
[settings]
minimum_release_age = '5d'
locked_scopes = ['project']
task.run_auto_install = false
trusted_config_paths = ['~/code/projects']

[tools]
node = 'lts'
pnpm = 'latest'
uv = 'latest'
java = 'temurin-17'
opentofu = 'latest'
terraform = 'latest'
'npm:eas-cli' = 'latest'
'pipx:python-lsp-server' = { version = 'latest', uvx_args = '--with pylsp-mypy' }
```

- **Loose versions with a cooldown.** `lts` and `latest` resolve to the newest release that is at least five days old,
  and `mise run update` moves them forward. Exact global pins would repeat every project's pins and need manual bumps.
- **Only tools used outside projects.** node, pnpm and uv for one-off scripts and `dlx` runs. Java 17 for Android builds
  of Expo apps, which also sets `JAVA_HOME` and removes the `java_home` call from every shell start. OpenTofu,
  Terraform and eas-cli for ad hoc commands. pylsp and its mypy plugin for type checking in Zed
  ([section 10.4](#104-per-editor)). The five-day wait covers both.
- **OpenTofu is the default for new projects.** Existing Terraform projects stay on Terraform.
- **Projects can lock their tools.** `locked_scopes` applies a project's `locked = true` to its own tools only, so the
  global ones keep working there.
- **Not global:** prek and Poetry. Each repository that uses them pins them in its own `mise.toml`. Terraform
  repositories pin their exact version the same way, such as `~> 1.5.7`.

### 6.2 Code Folders and Trust

```
~/code/
├── projects/                               your work, trusted
│   ├── personal/
│   ├── professional/
│   ├── <product>/                          a product that grows into several repositories
│   └── worktrees/                          see section 8.4
└── reference/                              other people's code, for reading, never trusted
```

A fork that is being worked on belongs in `projects`. Folders follow purpose and not GitHub owner, because git already
picks the account from the repository's address. A change of owner then moves nothing.

mise refuses to load a config that can run code (environment templates, hooks and tasks) until it is trusted, because
a cloned repository's `mise.toml` can execute commands on `cd`. `trusted_config_paths` skips the prompt for listed
directories.

- **`~/code/projects` is trusted.** It holds only your own repositories, including their worktrees.
- **`~/code/reference` stays untrusted.** Trust one of its repositories with `mise trust` only after reading its config.
- The setting lives in the global config, so every machine gets the same boundary.

### 6.3 Python

uv owns every Python. Projects pin with `.python-version`. A global interpreter for scripts comes from uv, and mise
activates each project's `.venv` on `cd`, which ends manual `source .venv/bin/activate`.

### 6.4 Cooldowns Everywhere

| Tool     | Setting                                                       | File                                                                                                          |
| -------- | ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| mise     | `minimum_release_age = '5d'`                                  | `~/.config/mise/config.toml`                                                                                  |
| uv       | `exclude-newer = '5 days'`                                    | `~/.config/uv/uv.toml`, covering `uvx` and scripts outside projects                                           |
| pnpm     | `minimumReleaseAge: 7200` and `minimumReleaseAgeStrict: true` | `~/.config/pnpm/config.yaml`, linked from `~/Library/Preferences/pnpm/`, covering `pnpm dlx` outside projects |
| prek     | `cooldown_days = 5`                                           | Each repository's `prek.toml`                                                                                 |
| npm      | `min-release-age=5`                                           | `~/.npmrc`. `pnpm dlx` replaces `npx`                                                                         |
| Homebrew | None available                                                | Accepted gap. A weekly check reports updates and known security problems                                      |

Project files keep their own settings, which win inside each repository.

## 7. Shell

zsh, with no framework. Rex draws the terminal and owns fonts, theme, key bindings and panes. zsh runs inside it, in
Zed's terminal and in every agent's shell, and owns everything below. This is the current mainstream setup: a small
config, plugins from Homebrew and no oh-my-zsh. fish and Nushell were considered and rejected because agents and
scripts assume POSIX shells.

### 7.1 Files

| File                   | Role                                                                       |
| ---------------------- | -------------------------------------------------------------------------- |
| `~/.zshenv`            | `ZDOTDIR=~/.config/zsh` and XDG paths. Nothing else                        |
| `.zprofile`            | `brew shellenv`, run once                                                  |
| `.zshrc`               | Sources `conf.d/` in order                                                 |
| `conf.d/path.zsh`      | `typeset -U path`, then Android SDK and `~/.local/bin`                     |
| `conf.d/history.zsh`   | 100,000 lines with timestamps, shared across sessions and deduplicated     |
| `conf.d/options.zsh`   | Completion with a cache, key bindings                                      |
| `conf.d/tools.zsh`     | mise, zoxide and fzf, then zsh-autosuggestions and zsh-syntax-highlighting |
| `conf.d/prompt.zsh`    | The prompt ([section 7.5](#75-prompt))                                     |
| `conf.d/aliases.zsh`   | Human aliases, skipped when `CLAUDECODE` is set                            |
| `conf.d/functions.zsh` | `dp`, `svc` and the worktree helpers                                       |
| `local.zsh`            | Untracked, for machine-only settings                                       |

**Agents get a clean shell.** Claude Code sets `CLAUDECODE=1` and loads the user's aliases into its shell. Today that
breaks `diff` (aliased to the missing `colordiff`) and changes `ls` output. Aliases load only when `CLAUDECODE` is
unset.

**Environment:** `EDITOR=vim`, `HOMEBREW_NO_ANALYTICS=1`, `HOMEBREW_BUNDLE_FILE`, and `RIPGREP_CONFIG_PATH`. Removed:
`MAVEN_OPTS`, `PYARROW_IGNORE_TIMEZONE`, `LOG_DIR` and the Intel `/usr/local/opt` paths.

### 7.2 Moving Around

zoxide replaces the directory aliases. It learns from every `cd`, so `z app` jumps to `my-app` and `z app api` jumps to
its `api` folder. `zi` opens an fzf picker. Zed's recent projects picker covers opening projects.

Removed: `code`, `persproj`, `profproj`, `ghub` and `cdl`.

### 7.3 Aliases

| Group             | Aliases                                                                                                                                        |
| ----------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Shell             | `cc` (clear), `src` (reloads `.zshrc`), `ls`, `ll`, `la`, `grep` (with color), `bc`, `ipaddr`, `todo`                                          |
| Status and review | `gs` status, `gd` diff, `gds` staged diff, `gdt` difftastic diff                                                                               |
| Staging           | `ga` add, `gaa` add tracked, `gap` add by hunk, `grs` unstage                                                                                  |
| Commits           | `gc` commit, `gca` amend                                                                                                                       |
| Branches          | `gbr` branch, `gch` checkout, `gsw` switch, `gswc` create and switch                                                                           |
| Log               | `glol` graph of the current branch, `gll` graph of every branch, `gsh` show                                                                    |
| Sync              | `gf` fetch, `gpr` pull with rebase, `grom` rebase onto `origin/main`, `gpo` push to origin, `gpf` push with lease, `gpof` force push to origin |
| Rebase            | `gri` interactive, `grc` continue, `gra` abort                                                                                                 |
| Stash             | `gst` stash, `gstp` pop                                                                                                                        |
| Worktrees         | `gwl` list, `gwp` prune. The rest are functions in section 7.4                                                                                 |

`glol` and `gll` call the git aliases `lg` and `lga` ([section 8.1](#81-config)), which print one line per commit with
the short hash, subject, branches and tags, relative date and author. Arguments still pass through, as in `glol -2`.

Removed: `code`, `diff`, `egrep`, `fgrep`, `startmysql`, `stopmysql`, `services`, every Maven alias and the directory
aliases in section 7.2.

### 7.4 Functions

- **`dp <config> <command>`** runs `doppler run` with the project set up for the current directory instead of a
  hard-coded project.
- **`svc start|persist|stop|status <service>`** wraps `brew services` for Postgres, Redis and Ollama. `persist` also
  starts the service at every login.
- **Worktree helpers:** `gwa`, `claudew`, `rexw`, `rexc`, `gwo` and `gwrm`, specified in
  [section 8.4](#84-worktrees).

### 7.5 Prompt

The prompt keeps today's layout and uses git's own `git-prompt.sh`, which ships with git and supports zsh. It shows
exactly the markers wanted: `*` for unstaged changes, `+` for staged changes, nothing when clean, and the state of an
operation in progress. The rest is plain zsh, with no extra tool.

```
[andoni:my-app] (main)                        clean
[andoni:my-app] (main*)                       unstaged changes
[andoni:my-app] (main+)                       everything staged
[andoni:my-app] (main*+|REBASE 2/5)           unstaged and staged changes during a rebase
[andoni:my-app] (main*) 14s ✗ 1                      the last command took 14 seconds and exited with 1
[andoni:api] (my-app:andoni/payments)         inside a linked worktree of my-app
[andoni@mini:my-app] (main) &1                over SSH, with one background job
$
```

| Element     | Rule                                                                                                                                              |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| Location    | `user:directory`, with `@host` added only over SSH                                                                                                |
| Git         | Branch in parentheses with `*` and `+`. Operation states such as `REBASE 2/5`, `MERGING` and `CHERRY-PICKING`. A short hash when HEAD is detached |
| Worktree    | Inside a linked worktree, the main repository's name prefixes the branch. One `git rev-parse` call per prompt                                     |
| Duration    | Shown for commands that ran longer than three seconds                                                                                             |
| Failure     | The exit code appears in red on the information line, directly under the failed output. `$` stays neutral                                         |
| Jobs        | `&` and a count when background jobs exist                                                                                                        |
| Second line | `$` on its own line, as today                                                                                                                     |
| Not shown   | Untracked files, stashes, upstream distance, language versions, Python environments and the clock                                                 |

The `zsh-git-prompt` plugin is removed. It was loaded but never used, so the old prompt showed the branch without its
state, by running `git branch` on every prompt.

## 8. Git and Worktrees

History is linear. Development is trunk-based on `main`, every change lands by rebase, and no merge commit is ever
created. That makes every commit a unit on `main`, so each one must be fully self-contained: it builds, passes every
check and makes sense on its own.

### 8.1 Config

The config moves to `~/.config/git/config`, and `~/.gitignore` merges into `~/.config/git/ignore`.

| Setting                                                   | Value                                                         | Why                                                                                                                                                                             |
| --------------------------------------------------------- | ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `user.name`                                               | `Andoni Michael Garcia`                                       | One identity for every repository for now. More can be added later                                                                                                              |
| `user.email`                                              | `andoni.m.garcia@gmail.com`                                   | Links commits to the GitHub account                                                                                                                                             |
| `init.defaultBranch`                                      | `main`                                                        | Kept                                                                                                                                                                            |
| `url.git@github-<account_name>:<account_name>/.insteadOf` | Both GitHub URL forms for that owner                          | Picks the right account and key ([section 9.3](#93-ssh-keys))                                                                                                                   |
| `url.git@github.com:.insteadOf`                           | `https://github.com/`                                         | Kept. GitHub always uses SSH                                                                                                                                                    |
| `core.editor`                                             | `vim`                                                         | Kept                                                                                                                                                                            |
| `pull.rebase`                                             | `true`                                                        | Kept. Pulls rebase instead of merging                                                                                                                                           |
| `merge.ff`                                                | `only`                                                        | `git merge` can only fast-forward, so a merge commit can never be created by accident                                                                                           |
| `rebase.autoStash`                                        | unset                                                         | Tested: reapplying the stash unstages everything already staged, which erases review progress. Without it, git refuses to pull into a dirty checkout, which is the safe failure |
| `core.pager`, `interactive.diffFilter`                    | delta                                                         | Readable diffs, including `git add -p`                                                                                                                                          |
| `alias.dft`                                               | difftastic                                                    | Syntax-aware review of agent changes, behind `gdt`                                                                                                                              |
| `alias.lg`, `alias.lga`                                   | One-line graph logs of the current branch and of every branch | Behind `glol` and `gll`                                                                                                                                                         |
| `diff.algorithm`                                          | `histogram`                                                   | Better hunks                                                                                                                                                                    |
| `merge.conflictStyle`                                     | `zdiff3`                                                      | Shows the base in conflicts                                                                                                                                                     |
| `rerere.enabled`                                          | `true`                                                        | Remembers conflict resolutions across repeated rebases                                                                                                                          |
| `fetch.prune`                                             | `true`                                                        | Removes deleted remote branches                                                                                                                                                 |
| `push.autoSetupRemote`                                    | `true`                                                        | First push needs no `-u`                                                                                                                                                        |
| `core.fsmonitor`, `core.untrackedCache`                   | `true`                                                        | Faster status in large monorepos                                                                                                                                                |

`git branch` keeps git's default alphabetical order, and the commit editor shows no diff.

### 8.2 Global Ignore

The global ignore holds only what is personal to this machine: the operating system, editors, agents, local
environment and private notes.

```gitignore
# Agents
**/.claude/CLAUDE.md
**/.claude/agent-memory-local/
**/.claude/settings.local.json
**/.claude/worktrees/
CLAUDE.local.md

# Editors
.idea/
.vscode/

# Local environment
.env
.env.*
!.env.example
mise.local.toml

# macOS
.DS_Store

# Private notes
.docs/
```

Build output such as `node_modules`, `__pycache__`, `target/` and Terraform providers belongs in each repository's own
`.gitignore`, where collaborators get it too and a missing entry shows up instead of hiding. A global ignore never
untracks a file that is already tracked.

### 8.3 Landing Changes

Every change reaches `main` through a pull request that GitHub merges by rebase.

1. Commit in the worktree. Each commit is self-contained.
2. `grom` rebases onto a fresh `origin/main`.
3. `git rebase --exec '<checks>' origin/main` proves every commit passes on its own.
4. Push the branch and open a pull request.
5. `gh pr merge --rebase` lands the commits on `main` once the checks pass.
6. `gwrm <name>` removes the worktree and its branch.

To land only some commits, cherry-pick them onto a new branch from `origin/main` and open a pull request from it.

Rebase is the only merge method turned on in every repository.

- **Public repositories** enforce the rest on GitHub. `main` requires a pull request with no approvals, passing checks and
  linear history, and blocks force pushes and deletion. The rules apply to everyone, with no bypass.
- **Private repositories** follow the same steps without enforcement, because the free GitHub plan does not include it.

### 8.4 Worktrees

Worktrees replace stashes for parallel work. One task gets one worktree and one branch, so no agent ever touches the
checkout being reviewed.

**Location:** `~/code/projects/worktrees/<repository>/<name>`, for personal and professional repositories alike.

```
~/code/projects/
├── personal/my-app/                main checkout, always on main
├── professional/store/
└── worktrees/
    ├── my-app/payments/            branch <username>/payments
    └── store/checkout/
```

**Why there:**

- **No agent owns it.** A folder such as `.claude/worktrees/` ties a git feature to one tool, and changing agents would
  mean moving everything.
- **Worktrees stay separate from the main checkout.** Many tools search the folders above the one they run in. In a
  worktree inside the repository, Node can find a package that only `main` installed, and an agent can load the
  instructions on `main` beside the branch's own.
- **Tools in the main checkout never see the copies.** Linters, searches and file watchers need no extra ignore rules.
- **Everything in progress is in one place,** across every repository.
- **It is already trusted.** mise and Zed trust `~/code/projects`.
- **Editors find worktrees through git, not by folder.** Zed's worktree picker lists them from the repository's own
  window, wherever they live.

**The alternative** was `<repository>/.worktrees/<name>`. It keeps a repository self-contained, but gives up the
separation above.

**Exceptions:**

- Claude Code creates its own temporary worktrees in `.claude/worktrees/`, which is ignored globally. It has no setting
  to move them.
- Zed can only create worktrees inside or beside a repository, so `gwa` creates them and Zed opens them.

`gwa` links the main checkout's private `.claude/CLAUDE.md` and `.claude/settings.local.json` into each worktree.

**The helpers stop with a message when:**

- **The repository is outside `~/code/projects`.** Its worktree would land in the trusted folder.
- **Another repository has the name.** Two repositories with the same folder name share `worktrees/<repository>/`, so
  each worktree is checked before it is entered or removed.
- **The worktree would sit inside another one,** such as `payments/api` when `payments` exists.
- **The username is not valid in a branch name.**

**Helpers** ([section 7.4](#74-functions)):

| Command          | Does                                                                                                                                                                                                                                                                                                                                                                          |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `gwa <name>`     | Moves into the worktree for `<name>`, creating it first if needed. An existing worktree is reused. An existing `<username>/<name>` branch, local or on origin, gets a worktree. Otherwise a new `<username>/<name>` branches from a fresh `origin/main`. A new worktree gets `mise install`, the project's install command, a port offset and links to the local Claude files |
| `claudew <name>` | `gwa <name>`, then `claude` in the current terminal                                                                                                                                                                                                                                                                                                                           |
| `rexw <name>`    | `gwa <name>` in a new Rex session labeled `<repository>/<name>`                                                                                                                                                                                                                                                                                                               |
| `rexc <name>`    | `claudew <name>` in a new Rex session labeled `<repository>/<name>`                                                                                                                                                                                                                                                                                                           |
| `gwo`            | Picks a worktree with fzf and moves into it                                                                                                                                                                                                                                                                                                                                   |
| `gwl`, `gwp`     | List and prune                                                                                                                                                                                                                                                                                                                                                                |
| `gwrm <name>`    | Removes the worktree, which git refuses while anything is uncommitted, then deletes the branch once its pull request is merged. It also stops for commits outside a branch and for ignored personal files. Empty parent folders go too                                                                                                                                        |

Rex sessions start with `rex new --interactive` so mise loads in them.

**Practices:**

1. **One task, one worktree, one branch.** The branch is `<username>/<name>`, with the username of the Mac account, and
   the folder is `<name>`. The prompt then reads `(<repository>:<username>/<name>)`.
2. **The main checkout stays on `main`.** Each worktree has its own index, so review and staging happen in the
   worktree's own Zed window.
3. **Start from a fresh `origin/main`.** `gwa` fetches first.
4. **Install, never copy.** pnpm and uv link from their shared stores, so installs are fast and cheap on disk. Doppler
   holds secrets, so nothing needs copying.
5. **Hooks are shared.** prek installs into the common `.git`, so one `prek install` per repository covers every
   worktree.
6. **Clean up after landing.** `mise run doctor` lists worktrees older than a week.

### 8.5 Ports

Parallel worktrees would collide on dev server ports, so every process takes a `--port` option and each worktree gets a
stable offset.

- **The offset:** the main checkout uses offset 0. A new worktree gets
  `100 × (1 + cksum("<repository>/<name>") mod 99)`, so the offset is between 100 and 9900 and stays the same every
  time the worktree is created.
- **Collisions:** two names can hash to the same slot. `gwa` checks the offsets of the repository's other worktrees and
  takes the next free slot when one is taken.
- **Delivery:** `gwa` writes `WORKTREE_PORT_OFFSET` into the worktree's `mise.local.toml`, which mise exports on `cd`.
- **Use:** each service adds the offset to its default port, so web on 5173 runs on 5173 plus the offset and the API on
  8000 runs on 8000 plus the offset. A single offset covers repositories with several services.

Every dev server accepting `--port` and reading `WORKTREE_PORT_OFFSET` is a project convention. It belongs in a project template.

## 9. Secrets and Account Access

Secrets are never exported into the shell environment. Each one is fetched for the single command that needs it.

### 9.1 Where Secrets Live

| Secret                | Home                                                  | Use                                                                                                                                                       |
| --------------------- | ----------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| SSH login keys        | Secure Enclave through Secretive, with Touch ID       | [Section 9.3](#93-ssh-keys)                                                                                                                               |
| GitHub token          | Keychain, stored by `gh`                              | `GH_TOKEN=$(gh auth token) <command>`                                                                                                                     |
| Other personal tokens | Login Keychain, named `<vendor>-<account_name>`       | `security add-generic-password -a "$USER" -s <vendor>-<account_name> -w` to store, `security find-generic-password -s <vendor>-<account_name> -w` to read |
| Project secrets       | Doppler                                               | `doppler setup` per directory, `dp` to run                                                                                                                |
| `sudo`                | Touch ID through `pam_tid` in `/etc/pam.d/sudo_local` | Set up by hand on each machine                                                                                                                            |
| This repository       | Nothing                                               | gitleaks runs in prek and CI                                                                                                                              |

AWS credentials and EC2 access are part 2.

### 9.2 Account Names

Every account on every vendor is named `<vendor>-<account_name>`, such as `github-andonimichael`, `aws-my-app` or
`cloudflare-andonimichael`. SSH hosts, Secretive keys, Keychain items and CLI profiles all use that name. A project that
moves to its own account adds a new name and changes nothing else.

### 9.3 SSH Keys

- Each machine creates its own keys in Secretive. Keys never leave the chip, and a lost machine has its keys revoked.
- Each vendor account has one login key per machine.
- git picks the account from the repository owner. Remotes keep their normal URLs.
- A connection is shared until it has been idle for 15 minutes, so Touch ID prompts once per working stretch.
- Agent forwarding is off.

```
# ~/.ssh/config
Host github-andonimichael github.com
    HostName github.com
    User git
    IdentityFile ~/.ssh/github-andonimichael.pub

Host *
    IdentityAgent ~/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh
    IdentitiesOnly yes
    ForwardAgent no
    ControlMaster auto
    ControlPath ~/.ssh/control-%r@%n:%p
    ControlPersist 15m
    ServerAliveInterval 15
```

```ini
# ~/.config/git/config
[url "git@github-andonimichael:andonimichael/"]
    insteadOf = https://github.com/andonimichael/
    insteadOf = git@github.com:andonimichael/
```

## 10. Editors and Terminal

### 10.1 Canonical Spec

| Setting              | Value                                                                                                                                                                                                                         |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Code font            | Fira Code Light (300), ligatures on, size 11, line height 1.4, with Menlo as fallback                                                                                                                                         |
| UI font              | Size 14, weight 400. VS Code has no setting for it                                                                                                                                                                            |
| Terminal font        | Fira Code, size 12                                                                                                                                                                                                            |
| Theme                | Zed uses Ayu Dark and Ayu Light, following the system appearance. VS Code uses Default Dark Modern                                                                                                                            |
| Line length          | 120, with a ruler and soft wrap at 120                                                                                                                                                                                        |
| Indentation          | 4 spaces for every language                                                                                                                                                                                                   |
| On save              | Format, add a final newline and trim trailing whitespace. Zed does not format TOML, shell and LaTeX files. Markdown keeps its trailing spaces                                                                                 |
| Autosave             | On focus change                                                                                                                                                                                                               |
| Python               | basedpyright for navigation, ruff for linting and formatting, the project's own mypy for type checking                                                                                                                        |
| TypeScript           | vtsls with the project's TypeScript version, ESLint for linting, Prettier for formatting                                                                                                                                      |
| Shown                | Whitespace at boundaries, current line highlight, sticky scroll, colored bracket pairs                                                                                                                                        |
| Hidden               | Minimap, inlay hints, cursor animation, private values                                                                                                                                                                        |
| Disabled             | Auto-closing quotes and brackets, auto-deleting closing brackets                                                                                                                                                              |
| Trust                | Only `~/code/projects`. Every other folder opens restricted                                                                                                                                                                   |
| Excluded from search | `node_modules`, `.venv`, `.mypy_cache`, `.ruff_cache`, `.pytest_cache`, `generated/`, `.claude/worktrees/`. Zed can only hide a folder everywhere, so it hides just `.claude/worktrees/` and otherwise skips what git ignores |
| Telemetry            | Off                                                                                                                                                                                                                           |

### 10.2 Formatting

Editors run the project's own ruff and Prettier, with the project's config. The house style applies wherever a project
has no config of its own:

| File                       | Style                                                    |
| -------------------------- | -------------------------------------------------------- |
| `~/.config/ruff/ruff.toml` | 120 columns, 4 spaces, single quotes                     |
| `~/.prettierrc`            | 120 columns, 4 spaces, single quotes, no trailing commas |

Projects carry their style in `pyproject.toml` and their Prettier config, and no `.editorconfig` is checked in. This
repository links its `.prettierrc` to the house style, and a hook runs Prettier on Markdown, JSON and YAML. Files that
another tool writes, such as Claude's `settings.json`, are in `.prettierignore`.
Terraform and OpenTofu files use the 2 spaces their formatter enforces.

### 10.3 Keys

The JetBrains keymap is the base in every editor, with these additions:

| Key           | Action                           | Zed                     | VS Code                                    |
| ------------- | -------------------------------- | ----------------------- | ------------------------------------------ |
| `cmd-alt-2`   | Split the window                 | `pane::SplitRight`      | `workbench.action.splitEditorToRightGroup` |
| `cmd-alt-1`   | Unsplit the window               | `pane::JoinIntoNext`    | `workbench.action.joinTwoGroups`           |
| `shift-cmd-d` | Open the git diff                | `git::Diff`             | `git.openChange`                           |
| `shift-enter` | New line in Claude, in terminals | Sends an escaped return | Sends an escaped return                    |

### 10.4 Per Editor

- **Zed** is primary. `settings.json` and `keymap.json` implement the spec. Claude and Codex are its agent
  servers. `trust_all_worktrees` is off, and `~/code/projects` is trusted once per machine from Zed's trust prompt. The
  git panel shows staged and unstaged files separately, in a tree (`git_panel` with `group_by` set to `staging` and
  `tree_view` on).
    - **Type checking:** basedpyright's own type checking is off, so mypy is the only type checker. It runs through
      pylsp and checks unsaved edits. pylsp can also show a second hover popup. `project-mypy` finds the mypy in the
      `.venv` of the project that holds the file, so its version, plugins and config all apply. A project without a
      `.venv`, or without mypy in it, shows nothing. No language server starts in a folder that is not trusted.
    - **Extensions:** Dockerfile, LaTeX, OpenTofu, Proto, Svelte, Terraform and Typst. Tailwind CSS needs none.
- **VS Code** has its own `settings.json` and `keybindings.json`. `~/code/projects` is trusted once per machine, with
  "Add Folder" under "Workspaces: Manage Workspace Trust". The source control view lists every worktree of the open
  repository, wherever it lives (`git.detectWorktrees`).
    - **Extensions:** `extensions.txt` lists basedpyright, Buf, Claude Code, Docker, ESLint, Expo, the IntelliJ keymap,
      LaTeX Workshop, mypy, OpenTofu, Prettier, Ruff, Svelte, Tailwind CSS, Tinymist and YAML.
- **Vim** moves to `~/.config/vim/vimrc`, which Vim 9.1 reads. It stays small because it is git's commit editor.
- **Rex** reads `init.lua` for custom actions and keeps appearance in macOS preferences. `init.lua` is versioned. The
  macOS settings script writes the chosen preferences one key at a time, never exporting the whole domain, because it
  holds a secret launch key.

## 11. Agents

### 11.1 Personal Instructions

`~/.config/agents/AGENTS.md` holds the rules every agent follows in every repository. `~/.claude/CLAUDE.md`,
`~/.codex/AGENTS.md` and `~/.gemini/GEMINI.md` are symlinks to it. Antigravity reads `~/.gemini/GEMINI.md` and OpenCode
reads `~/.claude/CLAUDE.md`, so neither needs a link of its own.

```markdown
# Working Agreements

These rules apply in every repository. A repository's own instructions add to them and win when they conflict.

## Communication

- **Speak like a human.** Use normal everyday language. Be concise and direct.
- **Write for the end user.** This covers docs, comments, error messages and commit messages. Never write notes
  to yourself or to a colleague.
- **Keep punctuation simple.** Never use em dashes or semicolons. Use colons sparingly.
- **Keep docs short.** Prefer brevity and self documenting code.
- **Code should be self documenting.** Only ever add code comments or docstrings to add context that is not
  available from reading the code directly.
- **Verbs and Nouns.** Methods should be verbs that operate over objects that are nouns. Care deeply about your method
  naming, parameter ordering, and overall API design.

## Decisions

- **Ask when you are unsure.** Never make assumptions.
- **Present competing options fairly.** Give the facts, pros and cons of each, and always include your recommendation.
- **Design before building.** For product, schema, architecture or API changes, propose a design and get approval first.
- **Build only what is asked.** Mention anything else you notice at the end. Never add placeholders, demo content or
  speculative features.
- **Push for modern best practice.** Recommend the best current approach and say why.

## Safety

- **Never run deploy or publish commands.** Provide the exact commands and let me run them.
- **Ask before anything irreversible.** This includes deleting data, rewriting history and changing shared systems.
- **Ask before any action against a vendor.** This includes real accounts, live APIs and anything that costs money.
- **Ask before installing or upgrading tools on this machine.** Project dependencies follow the repository's rules.
- **Ask before writing outside the repository.**
- **Never weaken supply chain protections.** New releases wait five days. Versions are pinned and lockfiles are committed.
- **Protect secrets and personal data.** Never log them, print them or commit them.

## Git

- **Prefer worktrees.** Give each task its own worktree and branch so my main checkout stays free.
- **Read `~/.config/agents/WORKFLOW.md`** before you create a worktree, open a pull request or land a change.
- **Leave staging and commits to me by default.** I read the code, stage what I agree with and commit it. Stage or commit
  only when I ask.
- **Never stage a file to make a hook see it.** Use `prek run --files` instead.
- **Keep commits small and self contained.** Each one does one thing and passes every check on its own.
- **Follow Chris Beams' seven rules for commit messages.** Suggest a message with every change you hand over.
- **Start each subject with exactly one lowercase tag.** It names the top-level module that changed, such as
  `[python-core]`, or `[repository]` for root configuration and docs. A change that spans two modules becomes two
  commits.
- **Keep history linear.** Rebase and never merge.
- **Share only project settings from `.claude/`.** Commit its settings, hooks, skills, agents and rules. Never commit
  `CLAUDE.local.md`, `.claude/CLAUDE.md`, `.claude/settings.local.json` or `.claude/worktrees/`.

## Building

- **Read the code first.** Find similar code in the repository and follow its patterns.
- **Use subagents to explore, write and run code.** They follow these same rules, and you own the result.
- **Verify before you use it.** Check commands, flags and APIs in the help, docs or source.
- **Validate everything.** A task ends only when tests, linting, formatting and type checking all pass. Report anything
  that failed or was skipped.
- **Get a clean review before mine.** A new subagent with no shared context reviews every change set. Never use a fork.
  Use the arxitect reviewers for architecture and API changes. Report everything that they find and fix findings you
  agree with. Report everything to me though.
- **Update the docs** in the same change as the code.

## Code

- **Use full, descriptive names.** Write `result` and never `res`. Write `error` and never `e`. Types and variables are
  nouns. Functions are verbs.
- **Write acronyms as words.** Use `HttpClient`, `toIsoTimestamp` and `api_key`.
- **Name external IDs after the vendor.** Use `stripe_payment_intent_id` and never `provider_id`.
- **Let code document itself.** Comment only to explain why, when the code cannot. Never add section banners, file
  headers, commented out code or comments that repeat the code.
- **Describe the present.** Code never mentions project phases, future plans or removed code.
- **Write docstrings for public APIs.** Keep them to a sentence or two. Private code rarely needs them.
- **Put the public API first in each file.** Private helpers follow.
- **Prefer object-oriented code.** Follow SOLID design principles, and use Gang of Four design patterns where they fit
  the problem.
- **Keep it DRY and KISS.** Share repeated logic, but three similar lines beat a premature abstraction. Never add
  compatibility shims or support for a hypothetical future.
- **Design for low coupling.** Prefer composition, immutability and small helpers.
- **Accept general types and return specific ones.** Callers get flexibility going in and detail coming out.
- **Keep business logic on the server.** The server owns rules, logic, and permissions. Apps display the results.
- **Follow each language's own conventions.** Use its idioms, naming style and standard features before inventing your
  own.
- **Name intermediate results.** Never nest one call inside another when a named value reads better.
- **Leave a blank line after a guard clause.**
- **Keep types strict.** Fix type and lint errors and never silence them. When a suppression is unavoidable, name its
  code and give the reason.
- **Keep money exact.** Use decimals and never floats.
- **Validate input at the edges.** Convert it to one standard form as it enters the system.
- **Let errors propagate.** Catch them only where they can be handled.
- **Write error messages as complete sentences.** Show people a friendly message and keep internal details in logs.

## Python

- **Follow PEP 8 naming.** Use `snake_case` for variables, functions and modules, `PascalCase` for classes and
  `UPPER_SNAKE_CASE` for constants.
- **Respect privacy.** Names and modules that start with `_` are private. Never use a private name outside its class or
  module, and never import a private module outside its package.
- **Export the public API from `__init__.py`.** Other packages import from there and never from the modules behind it.
- **Use Pydantic models for structured data.** Never use dataclasses or raw dictionaries.
- **Type every parameter and return value.**
- **Use modern type syntax.** Write `str | None` and `list[str]`, and never `Optional` or `List`.
- **Avoid `Any`.** Use `object` when a type is truly unknown, then narrow it.
- **Define interfaces with `Protocol`.**
- **Mark overrides with `@override`.**
- **Cover every case in a match.** End it with `assert_never` so a new case fails type checking.
- **Use absolute imports, at the top of the file.**
- **Importing a module only defines it.** Imports are cheap and re-runnable. They should never read the environment,
  open a connection or start work.
- **Use uv, ruff, strict mypy and pytest.**

## TypeScript

- **Follow TypeScript naming.** Use `camelCase` for variables and functions, `PascalCase` for types, classes and
  components, `UPPER_SNAKE_CASE` for constants and `kebab-case` for files.
- **Never silence the compiler.** Never use `any`, non-null assertions or type assertions that hide an error.
- **Parse untrusted input into a known type** before using it.
- **Use named exports.** Use a default export only when a framework requires it.
- **Import through path aliases.** Never use `../`.
- **Write React components as functions with hooks.** Keep business logic in services and classes outside them.
- **Prefer `const`, `readonly` and new objects** over changing existing ones.
- **Generate API types from the contract.** Never write them by hand.
- **Style with theme tokens.** Never hardcode colors, sizes or fonts in components.
- **Use pnpm, ESLint, Prettier and strict TypeScript.**

## Testing

- **Ship tests with every change.** Cover success and failure for every public function.
- **Give every test a timeout.** Keep test runs within safe memory and CPU limits.
- **Keep tests fast and cheap.** Avoid long or expensive tests. Tests never call real vendors.
- **Run one suite at a time.** Run only the affected tests while you work, then the full suite once at the end. Leave
  nothing running.
- **Test real behavior.** Use real components where practical. Replace only what is external or slow, and never name a
  replacement "fake".
- **Mirror the source directory.** Every test file sits at the same path as the code it tests.
- **Keep tests independent.** Each one starts fresh. Shared fixtures live in one place.
- **Make test factories strict.** They reject unknown overrides.
- **Control time.** Inject a clock and never sleep.
- **Prove that new checks work.** Show that each one fails when its rule is broken.
- **Fix the environment when tests cannot run.** Never skip a test or work around it.
```

New private repositories keep only project-specific rules in their `AGENTS.md`. Public repositories also keep the shared rules so every contributor can read them.

### 11.2 Workflow

`~/.config/agents/WORKFLOW.md` is the human playbook. `AGENTS.md` tells agents when to read it, and it is never loaded by default.

- **Branches:** trunk-based on `main`, with topics on `<username>/<topic>`.
- **Worktrees:** as in [section 8.4](#84-worktrees). A second task in flight gets its own worktree, never a branch
  switch in the checkout under review.
- **Review loop:**
    1. The agent implements with tests and runs every check until it passes.
    2. A clean subagent reviews the change set. The arxitect reviewers review architecture and API changes.
    3. The agent reports every finding, fixes the ones it agrees with and hands off with a summary and a suggested commit message.
    4. Andoni reviews and stages while reviewing.
    5. Andoni commits, or asks the agent to.
- **Linear history:** trunk-based, rebase only, never a merge commit. Landing follows
  [section 8.3](#83-landing-changes).
- **Self-contained commits:** every commit builds and passes every check on its own.
- **Commit messages:** exactly one lowercase tag naming the top-level module changed, such as `[python-core]` or
  `[repository]`, then Chris Beams' seven rules with a subject under 50 characters. A change that spans two modules is
  two commits.

### 11.3 Claude Code

`settings.json` is versioned. Claude runs in auto mode with a short list of firm rules.

```json
{
    "permissions": {
        "defaultMode": "auto",
        "ask": [
            "Bash(git push *)",
            "Bash(git merge *)",
            "Bash(git rebase *)",
            "Bash(gh pr create *)",
            "Bash(gh pr merge *)",
            "Bash(rm -r*)",
            "Bash(rm -R*)",
            "Bash(rm -f*)",
            "Bash(rm * -r*)",
            "Bash(rm * -R*)",
            "Bash(rm * -f*)",
            "Bash(rm *--recursive*)",
            "Bash(rm *--force*)",
            "Bash(pnpm add *)",
            "Bash(pnpm * add *)",
            "Bash(pnpm dlx *)",
            "Bash(pnpx *)",
            "Bash(npm install *)",
            "Bash(npm i *)",
            "Bash(npm add *)",
            "Bash(npm exec *)",
            "Bash(npm x *)",
            "Bash(npx *)",
            "Bash(uv add *)",
            "Bash(uv pip install *)",
            "Bash(uv tool install *)",
            "Bash(uv tool run *)",
            "Bash(uvx *)",
            "Bash(poetry add *)",
            "Bash(pip install *)",
            "Bash(pip3 install *)"
        ],
        "deny": [
            "Bash(sudo *)",
            "Bash(git push *--force*)",
            "Bash(git push -f*)",
            "Bash(git push * -f)",
            "Bash(git push * -f *)",
            "Bash(git push -uf*)",
            "Bash(git push +*)",
            "Bash(git push * +*)",
            "Bash(git push *--mirror*)",
            "Read(//**/.env*)",
            "Edit(//**/.env*)"
        ]
    },
    "autoMode": {
        "soft_deny": [
            "$defaults",
            "Staging or committing changes unless the user asked for it",
            "Any action against a real vendor account or live vendor API unless the user asked for it",
            "Installing or upgrading tools on the machine, outside the project, unless the user asked for it"
        ]
    }
}
```

- **Ask** stops for approval every time. Installs from a lockfile, such as `pnpm install` and `uv sync`, do not ask.
- **Deny** always blocks, even when Andoni asks for the action. Those commands are run by hand.
- **Auto mode** blocks the actions in `soft_deny` until Andoni asks for them. There is no allow list.

Other settings:

- An MCP server that only one project needs belongs in a committed `.mcp.json` in that project.
- The enabled plugins are arxitect, claude-md-management, frontend-design, plugin-dev and skill-creator.
- The Rex `SessionStart` hook stays.

**Status line:** `~/.claude/statusline.py` prints two lines.

```
[Opus 5.6:medium] andoni:my-app:main | +42 -7
▓▓▓▓▓▓▓░░░ 72% | $1.84 | 0:41:07 | 58210 In | 9304 Out
```

| Part        | Shows                                                                |
| ----------- | -------------------------------------------------------------------- |
| First line  | Model and effort, user, project, branch, and lines added and removed |
| Second line | Context remaining, cost, session time, and tokens in and out         |
| Context bar | Green above 50 percent, yellow above 20 percent and red below        |

Inside a worktree, the location matches the shell prompt and names the main repository beside the branch.

```
[Opus 5.6:medium] andoni:payments (my-app:andoni/payments) | +42 -7
```

The location follows the session when it moves into a worktree.

### 11.4 Other Agents

- **Codex:** `config.toml` and `rules/dotfiles.rules` are versioned. Both are copied, because Codex ignores linked rules
  and saves project paths in its config. Approvals saved in Codex go to its own `rules/default.rules`. The `rules/`
  directory and the old `default.rules` are owned by root today and need fixing by hand.
    - Commands run in a sandbox without network access, and Andoni reviews every approval.
    - The sandbox blocks every `.env*` file on the Mac, for reading and writing.
    - The rules forbid `sudo` and force pushes. They ask before commits, pushes, merges, rebases, pull requests, recursive
      or forced `rm`, `curl`, `wget` and the package commands Claude asks for. There are no allow rules.
    - Codex matches the first words of a command, so a force option after the branch name asks instead.
- **Gemini:** only the `GEMINI.md` symlink.
- **Antigravity:** its command line tool, `agy`, shares Gemini's `GEMINI.md` symlink.
- **OpenCode:** no files of its own. It reads Claude's instructions and skills.

### 11.5 Skills

Personal skills live in `~/.config/agents/skills/`, linked into `~/.claude/skills/` for Claude and OpenCode and into
`~/.agents/skills/` for Codex and Antigravity.

- `commit-message` writes messages in the house style for the staged files, everything uncommitted or a set of work. It
  splits work into self-contained commits and lists the files for each. It only writes messages.
- More skills are added only when a repeated request shows the need.

## 12. macOS, Services and Backups

### 12.1 Settings

`run_onchange_after_40-macos-defaults.sh` applies these with `defaults write`, with short comments saying why. They take
effect at the next login, and the script restarts nothing.

| Setting                                | Value                                                                                                                                                                                                          |
| -------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Key repeat                             | `KeyRepeat` 5, `InitialKeyRepeat` 25                                                                                                                                                                           |
| Press and hold accent menu             | On, except in Zed, VS Code and Rex, where the letter repeats                                                                                                                                                   |
| Screenshots and screen recordings      | `~/Documents/screenshots`. QuickTime Player's camera and audio recordings follow once one is saved there by hand, because it remembers its folder in a protected bookmark                                      |
| `.DS_Store` on network and USB drives  | Off                                                                                                                                                                                                            |
| Finder search                          | Searches the current folder                                                                                                                                                                                    |
| Firewall                               | On, with stealth mode. Set by hand because it needs `sudo`                                                                                                                                                     |
| New documents default to iCloud        | Off                                                                                                                                                                                                            |
| Dock autohide delay                    | 0                                                                                                                                                                                                              |
| Save panels                            | Expanded                                                                                                                                                                                                       |
| Click the wallpaper to see the desktop | Off                                                                                                                                                                                                            |
| Warning when a file extension changes  | Off                                                                                                                                                                                                            |
| Drag a window from anywhere in it      | On, with control and command                                                                                                                                                                                   |
| Desktops                               | Keep their order. Opening an app never switches to another one                                                                                                                                                 |
| Typing, already set                    | Tab reaches every control. Smart quotes, dashes, autocorrect, automatic capitals and the double-space period are off                                                                                           |
| Trackpad, already set                  | Tap to click, a light press and the pointer speed                                                                                                                                                              |
| Windows, already set                   | Documents open as tabs, windows come back after an app quits, and closing asks about changes. Tiled windows have no margins. Stage Manager and the bottom right hot corner are off. The desktop shows no files |
| Finder, already set                    | Hidden files, extensions and the path bar shown, no status bar, list view, folders first, and new windows open the home folder                                                                                 |
| Dock, already set                      | Autohide, no recents, its size, windows minimize into their app, and no swipe for an app's windows                                                                                                             |
| Look, already set                      | Dark mode, and scroll bars that show only while scrolling                                                                                                                                                      |

### 12.2 Services

Postgres and Redis start at login. The services script registers each one once. It skips a service that is not installed
or whose port is taken. Tailscale starts with the Mac, set up once by hand because its daemon needs root. Ollama, which
serves local AI models, starts through `svc` when needed.

colima starts on demand and stays small, with 2 CPUs, 4 GB of memory and a disk of up to 60 GB.
`~/.colima/_templates/default.yaml` holds that size for new instances and never changes an existing one.

Apple's `container` runs beside colima for single containers. It has no Docker API or Compose, which Supabase's local
stack and Compose files need, so colima stays.

### 12.3 Backups

- Time Machine backs up to a destination chosen by hand. `doctor` warns when the last backup is older than a day.
- asimov excludes `node_modules`, `.venv`, `Pods` and similar folders under `~/code`. Its config adds Xcode DerivedData
  and simulators, `~/.cache`, `~/.colima`, `~/.ollama` and mise installs. macOS already excludes `~/Library/Caches`.
- asimov runs at login and once a day. An exclusion belongs to the folder itself, so a new or recreated folder needs
  another run. The exclusions script starts its schedule.

## 13. Open Questions

None.

## 14. Verification Before Building

Everything else was confirmed against documentation and source code. These need a live test during the build.

1. Claude Code, Zed and VS Code keep their linked settings files after saving.
2. Which instruction files Claude loads when it starts in a worktree.
3. `rexw` and `rexc` sessions use each project's mise tools.
4. Zed and VS Code format with the project's tools, then with the house style. Zed shows the project's mypy errors.
5. The global uv cooldown passes a project's own supply-chain check.
6. `doctor` reports package drift without removing anything.
7. Claude's ask and deny rules catch each command in section 11.3.

## 15. Roadmap

Every commit only changes files in this repository. Nothing reaches the Mac until Andoni runs `chezmoi apply`. Each phase is
one pull request.

### 15.1 Repository

| #   | Commit                                           | Contents                                                                       |
| --- | ------------------------------------------------ | ------------------------------------------------------------------------------ |
| 1   | `[repository] Replace old dotfiles with chezmoi` | The new layout, README, agent instructions and this document. The old files go |
| 2   | `[repository] Add checks and CI`                 | `mise.toml`, `prek.toml` and the GitHub workflow                               |

### 15.2 Packages

| #   | Commit                                     | Contents                                                               |
| --- | ------------------------------------------ | ---------------------------------------------------------------------- |
| 3   | `[homebrew] Add the Brewfile`              | Every package in section 5                                             |
| 4   | `[homebrew] Install packages on apply`     | The scripts that install Homebrew and run the Brewfile when it changes |
| 5   | `[mise] Add the global toolchain`          | The global config and its install script                               |
| 6   | `[package-managers] Add release cooldowns` | The five-day wait for uv, pnpm and npm                                 |

### 15.3 Shell and Git

| #   | Commit                                         | Contents                                                         |
| --- | ---------------------------------------------- | ---------------------------------------------------------------- |
| 7   | `[zsh] Add startup files`                      | Path, history, options, tools and environment                    |
| 8   | `[zsh] Add aliases and functions`              | The aliases in section 7.3, `dp` and `svc`                       |
| 9   | `[zsh] Add the prompt`                         | The prompt in section 7.5                                        |
| 10  | `[git] Add the config and global ignore`       | Sections 8.1 and 8.2                                             |
| 11  | `[zsh] Add worktree helpers`                   | `gwa`, `gwrm`, `gwo`, `claudew`, `rexw`, `rexc` and port offsets |
| 12  | `[command-line] Configure bat, ripgrep and gh` | Their config files                                               |

### 15.4 Secrets

| #   | Commit                              | Contents                                                |
| --- | ----------------------------------- | ------------------------------------------------------- |
| 13  | `[ssh] Add account aliases`         | The SSH config for Secretive and `github-andonimichael` |
| 14  | `[git] Choose the account by owner` | The URL rules in section 9.3                            |

### 15.5 Agents

| #   | Commit                                  | Contents                                               |
| --- | --------------------------------------- | ------------------------------------------------------ |
| 15  | `[agents] Add shared instructions`      | `AGENTS.md` and its links for Claude, Codex and Gemini |
| 16  | `[agents] Add the workflow guide`       | `WORKFLOW.md`                                          |
| 17  | `[agents] Add the commit message skill` | The skill and its links                                |
| 18  | `[claude] Add settings and permissions` | Section 11.3                                           |
| 19  | `[claude] Add the status line`          | `statusline.py`, with worktree support                 |
| 20  | `[codex] Add config and rules`          | Section 11.4                                           |

### 15.6 Editors

| #   | Commit                                        | Contents                                    |
| --- | --------------------------------------------- | ------------------------------------------- |
| 21  | `[zsh] Move worktrees out of repositories`    | Sections 6.2 and 8.4                        |
| 22  | `[formatters] Add the house style`            | ruff and Prettier defaults                  |
| 23  | `[zed] Add settings and keys`                 | Section 10, with mypy through pylsp         |
| 24  | `[vscode] Add settings, keys and extensions`  | Section 10, with the extension script       |
| 25  | `[vim] Add the config`                        | `vimrc`                                     |
| 26  | `[rex] Add the config and appearance`         | `init.lua`, font and theme                  |
| 27  | `[repository] Format with Prettier`           | The formatting and nothing else             |
| 28  | `[repository] Check formatting with Prettier` | The config, the pinned version and the hook |

### 15.7 Machine

| #   | Commit                                      | Contents                                                        |
| --- | ------------------------------------------- | --------------------------------------------------------------- |
| 29  | `[macos] Add system settings`               | Section 12.1                                                    |
| 30  | `[services] Configure services`             | Postgres and Redis at login, and the colima defaults            |
| 31  | `[backups] Skip build folders`              | asimov, its config and its schedule                             |
| 32  | `[repositories] Clone missing repositories` | The clone script, with its list of repositories in iCloud Drive |
| 33  | `[mise] Add doctor and update tasks`        | Section 4.3                                                     |
| 34  | `[homebrew] Check packages every week`      | `check-packages`, its LaunchAgent and its result in `doctor`    |
| 35  | `[repository] Explain new machine setup`    | The setup steps in the README                                   |

### 15.8 Publishing

| #   | Commit                               | Contents                                                           |
| --- | ------------------------------------ | ------------------------------------------------------------------ |
| 36  | `[zsh] Name branches after the user` | The branch prefix in the worktree helpers, from the Mac's username |
| 37  | `[docs] Remove personal details`     | Personal names and private details leave the docs                  |
| 38  | `[repository] Explain how to fork`   | What to change in a fork, in the README                            |

The old history is removed before the repository becomes public, and Andoni does the force push.

## 16. Out of Scope

- **AWS profiles** are part 2.
- **Project conventions** belong to a project template.
- **Everything outside this repository,** including personal files, accounts, installed apps and other repositories.
