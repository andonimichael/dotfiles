# Dotfiles

This repository sets up Andoni's Mac and keeps every machine in step. [chezmoi](https://www.chezmoi.io) applies the
files in `home/` to the home directory.

## Usage

Clone this repository to `~/code/projects/personal/dotfiles`, install chezmoi with `brew install chezmoi`, then connect
the two once on each machine:

```sh
chezmoi init --source ~/code/projects/personal/dotfiles
```

| Task | Command |
| ---- | ------- |
| Preview changes | `chezmoi diff` |
| Apply changes | `chezmoi apply` |
| Pull and apply changes from another machine | `chezmoi update` |
| Change a linked file | Edit it in place, then review it with `git diff` |
| Change a template or script | `chezmoi edit <file>` |

## Structure

| Path | Purpose |
| ---- | ------- |
| `home/` | Everything chezmoi applies to the home directory |
| `home/.chezmoi.toml.tmpl` | The chezmoi settings written on each machine |
| `.chezmoiroot` | Tells chezmoi to apply only `home/` |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | The design |
| [`AGENTS.md`](AGENTS.md) | Rules for agents working on this repository |
