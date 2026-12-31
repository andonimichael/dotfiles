#!/bin/bash
# A fork changes this line.
repository=${DOTFILES_REPOSITORY:-andonimichael/dotfiles}
# These come from SHASUMS256.txt in the mise release, so change all three together. CI pins the version too.
mise_version=v2026.12.12
mise_checksum_x64=cc98a038f7c1cc65842e94f2f6640c030f992482163f50cdb86f38232b6a7a7b
mise_checksum_arm64=5e5eaeefa5d7fcb82194ebda95259fc10829c945f734cf96b15b452f7f409266

set -euo pipefail

main() {
    prepare_run
    check_server
    check_details
    prepare_apt
    install_git
    install_mise
    find_repository
    configure_chezmoi
    check_old_files
    back_up_replaced_files
    apply_dotfiles
    trust_github_host_keys
    use_zsh_at_login
    report_result
}

prepare_run() {
    chezmoi_config="$HOME/.config/chezmoi/chezmoi.toml"
    has_failed=false
    temporary_folder=$(mktemp -d)
    trap 'find "$temporary_folder" -delete' EXIT

    script_folder=''
    # The script has no file when it arrives over ssh.
    if [[ -f "${BASH_SOURCE[0]:-}" ]]; then
        script_folder=$(cd "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
    fi

    # mise would refuse to run in a folder that holds an untrusted config.
    cd ~
    export PATH="$HOME/.local/bin:$PATH"
    export XDG_CONFIG_HOME="$HOME/.config"
    # The mise config sets the same wait, but it is not here yet.
    export MISE_MINIMUM_RELEASE_AGE=5d
}

check_server() {
    start_step 'This server'
    if ((EUID == 0)); then
        fail 'Run this as your own user and not as root.'
    fi

    # chezmoi would replace the link with a folder and lose its own settings behind it.
    if [[ -L ~/.config ]]; then
        fail 'Your ~/.config is a link. Replace it with a real folder that holds the same files first.'
    fi

    local distribution version minimum_version
    distribution=$(read_os_release ID)
    version=$(read_os_release VERSION_ID)
    case "$distribution" in
    ubuntu) minimum_version=26 ;;
    amzn) minimum_version=2023 ;;
    *) fail 'This setup needs Ubuntu 26.04 or Amazon Linux 2023, or a later version of either.' ;;
    esac
    if ((${version%%.*} < minimum_version)); then
        fail "$(read_os_release PRETTY_NAME) is too old. Use Ubuntu 26.04 or Amazon Linux 2023, or a later version of either."
    fi

    if ! sudo -n true 2>/dev/null && [[ ! -t 0 ]]; then
        fail 'sudo needs a password here, so run this script in a terminal on the server.'
    fi

    local free_gigabytes minimum_gigabytes=8
    free_gigabytes=$(df -k "$HOME" | awk 'NR == 2 { print int($4 / 1048576) }')
    if [[ ! -x ~/.local/bin/mise ]] && ((free_gigabytes < minimum_gigabytes)); then
        fail "Only $free_gigabytes GB are free, and the tools need $minimum_gigabytes GB. Give the server a larger disk."
    fi
    echo "$(read_os_release PRETTY_NAME) works."
}

read_os_release() {
    sed -n "s/^$1=//p" /etc/os-release | tr -d '"'
}

check_details() {
    local details="${DOTFILES_NAME:-}${DOTFILES_EMAIL:-}${DOTFILES_GITHUB_ACCOUNT:-}"
    if [[ -n "$details" ]]; then
        if [[ -z "${DOTFILES_NAME:-}" || -z "${DOTFILES_EMAIL:-}" || -z "${DOTFILES_GITHUB_ACCOUNT:-}" ]]; then
            fail 'Set all three of DOTFILES_NAME, DOTFILES_EMAIL and DOTFILES_GITHUB_ACCOUNT, or none of them.'
        fi
    elif [[ ! -e "$chezmoi_config" && ! -t 0 ]]; then
        fail 'Set DOTFILES_NAME, DOTFILES_EMAIL and DOTFILES_GITHUB_ACCOUNT, or run this script in a terminal.'
    fi
}

# Git and curl fetch everything else. mise installs the other packages during the apply.
install_git() {
    start_step 'Git'
    if command -v git >/dev/null && command -v curl >/dev/null; then
        echo 'Git is installed.'
    elif command -v apt-get >/dev/null; then
        sudo DEBIAN_FRONTEND=noninteractive apt-get install --yes ca-certificates curl git
    else
        sudo dnf install --assumeyes git
    fi
}

# A new server installs its own updates first, and apt fails at once while something else uses it.
prepare_apt() {
    if ! command -v apt-get >/dev/null; then
        return
    fi

    start_step 'apt'
    if command -v cloud-init >/dev/null; then
        cloud-init status --wait >/dev/null || true
    fi
    # This covers installs, also the later ones from mise, but not apt-get update.
    echo 'DPkg::Lock::Timeout "300";' | sudo tee /etc/apt/apt.conf.d/90-dotfiles-lock-timeout >/dev/null

    local attempt
    for ((attempt = 1; attempt <= 20; attempt++)); do
        if sudo apt-get update; then
            return
        fi
        echo 'apt is not ready yet. The setup tries again in 15 seconds.'
        sleep 15
    done
    fail 'apt could not update its package list. The errors are above.'
}

install_mise() {
    start_step 'mise'
    # The package script and mise self-update need this copy, even when the system has another one.
    if [[ -x ~/.local/bin/mise ]]; then
        echo 'mise is installed.'
        return
    fi

    local architecture checksum
    case "$(uname -m)" in
    x86_64) architecture=x64 checksum=$mise_checksum_x64 ;;
    aarch64) architecture=arm64 checksum=$mise_checksum_arm64 ;;
    *) fail 'This setup needs a server with an x86-64 or ARM64 processor.' ;;
    esac

    local download="$temporary_folder/mise"
    curl -fsSL -o "$download" "https://github.com/jdx/mise/releases/download/$mise_version/mise-$mise_version-linux-$architecture"
    if ! sha256sum --check --status <<<"$checksum  $download"; then
        fail 'The mise download does not match its checksum, so it was not installed.'
    fi
    install -D -m 755 "$download" ~/.local/bin/mise
    echo "mise ${mise_version#v} is installed."
}

find_repository() {
    start_step 'Dotfiles repository'
    repository_folder="$HOME/dotfiles"
    if is_dotfiles_checkout "$script_folder"; then
        repository_folder=$script_folder
    elif is_dotfiles_checkout "$repository_folder"; then
        update_repository
    else
        # The new Git config sends GitHub addresses through SSH, which needs a key.
        GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 git clone -- "https://github.com/$repository.git" "$repository_folder"
    fi
    local origin
    origin=$(git -C "$repository_folder" config remote.origin.url) || origin='an unknown repository'
    # The address can hold a token.
    origin=$(sed -E 's#^(https?://)[^/]*@#\1#' <<<"$origin")
    echo "The setup uses $repository_folder, a clone of $origin."
}

# A rerun needs the fixes that were made since the first run.
update_repository() {
    local changes
    if ! changes=$(git -C "$repository_folder" status --porcelain 2>/dev/null) || [[ -n "$changes" ]] ||
        ! GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 git -C "$repository_folder" pull --ff-only; then
        echo "$repository_folder has its own changes or could not be updated, so it stays as it is."
    fi
}

is_dotfiles_checkout() {
    [[ -e "$1/.git" && -f "$1/home/.chezmoi.toml.tmpl" ]]
}

configure_chezmoi() {
    start_step 'chezmoi'
    if [[ -e "$chezmoi_config" || -z "${DOTFILES_NAME:-}" ]]; then
        if [[ -e "$chezmoi_config" ]]; then
            echo 'Your saved details stay. chezmoi init --prompt changes them.'
        fi
        run_chezmoi init --source "$repository_folder"
        return
    fi

    printf '{"data": {"name": %s, "email": %s, "githubAccount": %s}}\n' \
        "$(quote_json "$DOTFILES_NAME")" "$(quote_json "$DOTFILES_EMAIL")" "$(quote_json "$DOTFILES_GITHUB_ACCOUNT")" \
        >"$temporary_folder/answers.json"
    run_chezmoi init --source "$repository_folder" --config "$temporary_folder/answers.json" --config-path "$chezmoi_config" \
        --persistent-state "${chezmoi_config%/*}/chezmoistate.boltdb" </dev/null
}

quote_json() {
    local value=${1//\\/\\\\}
    echo "\"${value//\"/\\\"}\""
}

run_chezmoi() {
    mise exec chezmoi@latest -- chezmoi "$@"
}

check_old_files() {
    local status path file
    status=$(run_chezmoi status --include dirs </dev/null)
    while IFS= read -r path; do
        if [[ -L "$HOME/$path" ]]; then
            fail "Your ~/$path is a link. Replace it with a real folder that holds the same files first."
        fi
    done < <(sed -n 's/^.M //p' <<<"$status")

    for file in .gitconfig .vimrc .vim/vimrc; do
        if [[ -e "$HOME/$file" ]]; then
            echo "Your old ~/$file overrides the new settings. Move it away when you no longer need it."
        fi
    done
}

back_up_replaced_files() {
    start_step 'Backup'
    local status path backup_folder
    status=$(run_chezmoi status --include files,symlinks </dev/null)
    backup_folder="$HOME/dotfiles-backup-$(date +%Y-%m-%d-%H%M%S)"
    while IFS= read -r path; do
        if [[ -e "$HOME/$path" || -L "$HOME/$path" ]]; then
            (umask 077 && mkdir -p "$(dirname "$backup_folder/$path")")
            cp -RPp "$HOME/$path" "$backup_folder/$path"
            echo "Copied ~/$path to $backup_folder."
        fi
    done < <(sed -n 's/^.M //p' <<<"$status")
    if [[ ! -d "$backup_folder" ]]; then
        echo 'Nothing needs a backup.'
    fi
}

apply_dotfiles() {
    start_step 'Changes'
    # The replaced files are in the backup. One tool that fails must not keep the later steps from running.
    run_chezmoi apply --force --keep-going </dev/null || has_failed=true
}

trust_github_host_keys() {
    start_step 'GitHub over SSH'
    local known_hosts="$HOME/.ssh/known_hosts" host_keys invalid_keys
    if ssh-keygen -F github.com -f "$known_hosts" &>/dev/null; then
        echo 'The server knows the host keys of GitHub.'
        return
    fi

    host_keys=$(curl -fsSL https://api.github.com/meta | mise exec jq@latest -- jq -r '.ssh_keys[] | "github.com " + .') || host_keys=''
    invalid_keys=$(grep -Ev '^github\.com [a-z0-9-]+ [A-Za-z0-9+/=]+$' <<<"$host_keys") || true
    if [[ -z "$host_keys" || -n "$invalid_keys" ]]; then
        echo 'GitHub did not send its host keys in a known form.' >&2
        has_failed=true
        return
    fi
    (umask 077 && mkdir -p ~/.ssh)
    # A file without a final newline would merge the key into its last line.
    if [[ -s "$known_hosts" && -n "$(tail -c 1 "$known_hosts")" ]]; then
        echo >>"$known_hosts"
    fi
    echo "$host_keys" >>"$known_hosts"
}

use_zsh_at_login() {
    start_step 'Login shell'
    local user zsh
    user=$(id -un)
    if ! zsh=$(command -v zsh); then
        echo 'zsh is not installed, so your login shell stays the same.' >&2
        has_failed=true
    elif [[ "$(getent passwd "$user" | cut -d : -f 7)" != "$zsh" ]]; then
        sudo usermod --shell "$zsh" "$user"
    fi
}

report_result() {
    echo
    if [[ "$has_failed" == true ]]; then
        fail 'Some steps failed. Their errors are above. Run the setup again to retry only those.'
    fi
    echo 'The setup is finished. Log in again to use the new shell.'
}

start_step() {
    printf '\n\033[1m%s\033[0m\n' "$1"
}

fail() {
    echo "$1" >&2
    exit 1
}

main "$@"
