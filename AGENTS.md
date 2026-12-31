# Dotfiles

Rules for agents working on this repository. [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) explains how it works and why.
Read it before you change anything, and ask before you depart from it.

## Safety

- **Never apply to the real home directory.** Only the owner runs `chezmoi init`, `chezmoi apply` and `chezmoi update`
  there.
- **Test in a temporary home.** Run chezmoi with an empty environment and a new `HOME` to protect the real one.
  The dry run renders every template, including the scripts, and runs no script.

    ```sh
    chezmoi=$(mise which chezmoi)
    temporary_home=$(mktemp -d)
    env -i HOME="$temporary_home" "$chezmoi" init --source "$PWD"
    env -i HOME="$temporary_home" "$chezmoi" apply --source "$PWD" --dry-run
    env -i HOME="$temporary_home" "$chezmoi" apply --source "$PWD" --exclude scripts
    ```

- **Never render templates you have not read.** A template can run commands as your user, even in a dry run with a
  temporary home. Test changes from other people in a container.
- **Treat linked files as live.** chezmoi links plain files into the home directory, so an edit in the main checkout
  takes effect at once. Work in a worktree.
- **Never add secrets.** This includes tokens, keys, recovery codes and app settings that contain them.

## Files

- **Put only home directory files in `home/`.** Everything else about the repository stays outside it.
- **Prefer plain files.** Use a template only when the content must differ between machines or be computed.
- **Keep project conventions out.** This repository configures the machine and how agents work with the owner.

## Scripts

- **Make every script safe to run twice.**
- **Keep template actions inside comments in `.sh.tmpl` files.** The file then stays valid shell for shellcheck and
  shfmt.
- **Test Linux changes in a container.** Run `tests/test-linux.sh` with `ubuntu:26.04` and `amazonlinux:2023`.
