#!/bin/bash
# A fork changes this line.
repository=${DOTFILES_REPOSITORY:-andonimichael/dotfiles}

set -euo pipefail

main() {
    prepare_run
    check_mac
    check_disk_space
    check_apple_accounts
    install_homebrew
    sign_in_to_github
    find_repository
    choose_details
    set_up_ssh_key
    trust_github_host_keys
    test_github_login
    choose_repository_list
    configure_chezmoi
    back_up_files
    apply_dotfiles
    configure_system
    run_doctor
    offer_backup_removal
    print_manual_steps
    report_unfinished_steps
}

prepare_run() {
    if [[ ! -t 0 || ! -t 1 ]]; then
        echo 'This script asks questions, so run it in a terminal. The README shows the command. Nothing was changed.' >&2
        exit 1
    fi

    icloud_drive="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
    chezmoi_config="$HOME/.config/chezmoi/chezmoi.toml"
    backup_folder="$HOME/dotfiles-backup-$(date +%Y-%m-%d-%H%M%S)"
    old_files=()
    unfinished_steps=()
    has_reached_end=false
    temporary_folder=$(mktemp -d)
    trap finish_run EXIT
    trap 'exit 130' INT TERM

    # The sign-in must come from the browser and be saved, which gh refuses while one of these is set.
    unset GH_TOKEN GITHUB_TOKEN

    # chezmoi, gh and Homebrew look here for their settings.
    export XDG_CONFIG_HOME="$HOME/.config"
    # Without this, an install can also remove old versions and unused dependencies.
    export HOMEBREW_NO_INSTALL_CLEANUP=1
}

finish_run() {
    find "$temporary_folder" -delete
    if [[ "$has_reached_end" == false ]]; then
        echo >&2
        echo 'The setup stopped early. Run it again to continue. It skips what is already done.' >&2
        if [[ -d "$backup_folder" ]]; then
            explain_restore >&2
        fi
    fi
}

check_mac() {
    start_step 'This Mac'
    if ((EUID == 0)); then
        fail 'Run this as yourself and not with sudo.'
    fi

    if [[ "$(uname -sm)" != 'Darwin arm64' ]]; then
        fail 'This setup needs a Mac with Apple silicon, in a terminal that does not run through Rosetta.'
    fi

    local version
    version=$(sw_vers -productVersion)
    if ((${version%%.*} < 15)); then
        fail "This Mac runs macOS $version. Update it to macOS 15 or later first."
    fi

    # chezmoi would replace the link with a folder and lose its own settings behind it.
    if [[ -L ~/.config ]]; then
        fail 'Your ~/.config is a link. Replace it with a real folder that holds the same files first.'
    fi

    echo "macOS $version on Apple silicon works."
}

check_disk_space() {
    local free_gigabytes minimum_gigabytes=20
    free_gigabytes=$(df -k "$HOME" | awk 'NR == 2 { print int($4 / 1048576) }')
    if ((free_gigabytes >= minimum_gigabytes)) || is_brewfile_installed; then
        return
    fi

    echo "Only $free_gigabytes GB are free, which is probably too little for every app."
    echo 'MacTeX alone downloads about 7 GB and needs more to install. To skip an app, remove it from the Brewfile first:'
    echo '  home/dot_config/homebrew/Brewfile in the dotfiles repository'
    confirm 'Continue with this little space?' || fail 'Free some space or shorten the Brewfile first.'
}

is_brewfile_installed() {
    local pending_scripts
    pending_scripts=$(/opt/homebrew/bin/chezmoi status --include scripts </dev/null 2>/dev/null) || return
    [[ "$pending_scripts" != *brew-bundle* ]]
}

check_apple_accounts() {
    local settings=x-apple.systempreferences:com.apple.systempreferences.AppleIDSettings
    start_step 'Apple Account'
    if [[ -d "$icloud_drive" ]]; then
        echo 'iCloud Drive is on.'
    else
        check_sign_in 'your Apple Account' "$settings"
        check_sign_in 'iCloud Drive' "$settings:icloud"
    fi
    echo 'Some apps come from the App Store.'
    check_sign_in 'the App Store' -a 'App Store'
}

check_sign_in() {
    local service=$1
    if confirm "Are you signed in to $service?"; then
        return
    fi

    if confirm 'Open the window where you sign in?'; then
        open "${@:2}"
        wait_for_return 'Press Return when you are signed in.'
    fi
}

install_homebrew() {
    start_step 'Homebrew'
    if [[ -x /opt/homebrew/bin/brew ]] && xcode-select -p &>/dev/null; then
        echo 'Homebrew is installed.'
    else
        echo "Homebrew installs everything else. Its official installer also brings Apple's Command Line Tools."
        echo 'It asks for your password and can take several minutes. You can ignore the next steps it prints.'
        confirm 'Install Homebrew?' || fail 'The setup needs Homebrew.'

        local installer
        installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
        /bin/bash -c "$installer"
    fi

    local environment
    environment=$(/opt/homebrew/bin/brew shellenv)
    eval "$environment"

    local tool
    for tool in chezmoi gh; do
        if ! command -v "$tool" >/dev/null; then
            brew install "$tool"
        fi
    done
}

sign_in_to_github() {
    start_step 'GitHub'
    if ! gh auth status --active --hostname github.com &>/dev/null; then
        echo 'Your browser opens so that you can sign in. The sign-in may add SSH keys to your account.'
        open_github_sign_in
    fi
    github_login=$(gh api user --jq .login)
    echo "You are signed in as $github_login."

    github_account=$(chezmoi execute-template '{{ .githubAccount }}' </dev/null 2>/dev/null) || github_account=''
    if ! is_github_login "$github_account"; then
        choose_github_account
    fi
    github_account=$github_login
}

open_github_sign_in() {
    # With HTTPS, gh would offer to change the Git config.
    gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key --web --scopes admin:public_key
}

find_repository() {
    start_step 'Dotfiles repository'
    local script=${BASH_SOURCE[0]:-} script_folder=''
    if [[ -f "$script" ]]; then
        script_folder=$(cd "$(dirname -- "$script")" && pwd -P)
    fi

    saved_repository_folder=$(chezmoi execute-template '{{ .chezmoi.workingTree }}' </dev/null 2>/dev/null) || saved_repository_folder=''
    if is_dotfiles_checkout "$script_folder"; then
        repository_folder=$script_folder
    elif is_dotfiles_checkout "$saved_repository_folder"; then
        repository_folder=$saved_repository_folder
    else
        clone_repository
    fi
    check_repository_origin
}

is_dotfiles_checkout() {
    [[ -e "$1/.git" && -f "$1/home/.chezmoi.toml.tmpl" ]]
}

check_repository_origin() {
    local origin
    origin=$(git -C "$repository_folder" config remote.origin.url) || origin='an unknown repository'
    origin=$(to_portable_address "$origin")
    echo "The setup uses $(shorten_home "$repository_folder"), a clone of $origin."
    if [[ "$(to_lowercase "$origin")" != "$(to_lowercase "https://github.com/$repository.git")" ]]; then
        echo "This script belongs to https://github.com/$repository.git."
        confirm 'Use that clone anyway?' || fail 'Run install-mac.sh from the clone you want, or set DOTFILES_REPOSITORY.'
    fi
}

clone_repository() {
    echo 'Your settings become links into this folder, so choose one that can stay.'
    while true; do
        ask 'Folder for the repository' \~/dotfiles
        repository_folder=$(expand_home "$answer")
        if is_dotfiles_checkout "$repository_folder"; then
            return
        elif [[ "$repository_folder" != /* ]]; then
            echo 'Start the path with ~/ or /.'
        elif [[ -e "$repository_folder" && -n "$(ls -A "$repository_folder")" ]]; then
            echo 'That folder already holds something else.'
        else
            break
        fi
    done

    # The new Git config sends GitHub addresses through SSH, and an old one can do the same. The key comes later.
    GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 git -c credential.helper= -c 'credential.helper=!gh auth git-credential' \
        clone -- "https://github.com/$repository.git" "$repository_folder"
    repository_folder=$(cd "$repository_folder" && pwd -P)
}

choose_details() {
    start_step 'Your details'
    name=$(read_answer .name)
    email=$(read_answer .email)

    if [[ -n "$name" && -n "$email" ]]; then
        echo "Your saved answers are $name, $email and $github_account. chezmoi init --prompt changes them later."
        return
    fi

    echo 'Git writes your name and email into every commit. Press Return to accept a suggestion.'
    local user github_id github_name='' public_email='' private_email
    user=$(gh api user --jq '.id, (.name // "" | gsub("\\p{C}"; "")), (.email // "" | gsub("\\p{C}"; ""))')
    { read -r github_id && read -r github_name && read -r public_email; } <<<"$user" || true
    private_email="$github_id+$github_account@users.noreply.github.com"

    ask_until is_name 'Your name for Git commits' "${name:-${github_name:-$github_account}}"
    name=$answer
    if [[ -n "$public_email" ]]; then
        echo "To keep your address private, enter $private_email instead."
    else
        echo 'GitHub hides your email, so the suggestion is the private address it gives you.'
    fi
    ask_until is_email 'Your email for Git commits' "${email:-${public_email:-$private_email}}"
    email=$answer
}

choose_github_account() {
    ask_until is_account 'GitHub account for this Mac' "${github_account:-$github_login}"
    while ! is_github_login "$answer"; do
        echo "Sign in to GitHub as $answer, because the SSH key goes to that account."
        if ! gh auth switch --hostname github.com --user "$answer" &>/dev/null; then
            open_github_sign_in
        fi
        github_login=$(gh api user --jq .login)
        if ! is_github_login "$answer"; then
            ask_until is_account "GitHub knows you as $github_login. Your GitHub account" "$github_login"
        fi
    done
}

is_github_login() {
    [[ "$(to_lowercase "$1")" == "$(to_lowercase "$github_login")" ]]
}

is_account() {
    [[ "$1" =~ ^[A-Za-z0-9-]+$ ]]
}

is_name() {
    [[ -n "$1" && "$1" != *[[:cntrl:]]* ]]
}

is_email() {
    [[ "$1" =~ ^[^@[:space:][:cntrl:]\<\>]+@[^@[:space:][:cntrl:]\<\>]+$ ]]
}

set_up_ssh_key() {
    start_step 'SSH key'
    local key_name="github-$github_account"
    secretive_socket="$HOME/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh"
    public_key_file="$HOME/.ssh/$key_name.pub"

    public_key=$(find_secretive_key "$key_name")
    if [[ -n "$public_key" ]]; then
        echo 'Secretive already holds your key.'
    else
        create_secretive_key "$key_name"
    fi
    save_public_key
    add_key_to_github "$key_name-$(hostname -s)"
}

create_secretive_key() {
    local key_name=$1
    if [[ ! -d /Applications/Secretive.app ]]; then
        brew install --cask secretive
    fi
    echo 'Secretive makes a key that never leaves this Mac. In its window:'
    echo '  1. On the first start, click Install, OK and Configure. Close the integrations unchanged, then click Done.'
    echo "  2. Click + and create a key with exactly this name: $key_name"
    echo '     Leave its protection level on Require Authentication.'
    open -a Secretive

    while [[ -z "$public_key" ]]; do
        wait_for_return 'Press Return when the key exists.'
        public_key=$(find_secretive_key "$key_name")
        if [[ -z "$public_key" ]]; then
            echo "Secretive offers no key named $key_name yet. Check the name and that its agent runs."
        fi
    done
}

find_secretive_key() {
    local key_name=$1 keys status=0 saved_key=''
    # The agent can hang after an update of Secretive, and macOS has no timeout command.
    keys=$(SSH_AUTH_SOCK=$secretive_socket perl -e 'alarm 10; exec @ARGV' ssh-add -L 2>/dev/null) || status=$?
    if ((status == 142)); then
        fail "Secretive's agent does not answer. Restart it: launchctl kickstart -k gui/$UID/com.maxgoedjen.Secretive.SecretAgent"
    elif ((status != 0)); then
        return
    fi

    if [[ -s "$public_key_file" ]]; then
        read -r _ saved_key _ <"$public_key_file" || true
    fi

    # Secretive adds @ and the name of the Mac to the name of the key.
    awk -v name="$key_name" -v saved_key="$saved_key" '
        $2 == saved_key { found = $0; exit }
        !found && ($3 == name || index($3, name "@") == 1) { found = $0 }
        END { if (found) print found }
    ' <<<"$keys"
}

save_public_key() {
    if is_key_in "$public_key" "$(cat "$public_key_file" 2>/dev/null)"; then
        return
    fi

    if exists "$public_key_file"; then
        echo "$(shorten_home "$public_key_file") holds another key. The setup moves it to $(shorten_home "$backup_folder")."
        confirm 'Replace it?' || fail 'Move that file away first.'
        copy_to_backup "${public_key_file#"$HOME/"}"
        move_to_backup "${public_key_file#"$HOME/"}"
    fi
    (umask 077 && mkdir -p ~/.ssh)
    echo "$public_key" >"$public_key_file"
}

add_key_to_github() {
    local title=$1 github_keys
    github_keys=$(gh api --paginate "users/$github_account/keys" --jq '.[].key')
    if is_key_in "$public_key" "$github_keys"; then
        echo 'GitHub already has the key.'
        return
    fi

    echo 'This is the public half of your key:'
    echo "$public_key"
    confirm "Add it to the GitHub account $github_account?" || fail 'The setup needs the key on GitHub.'

    local status
    status=$(gh auth status --active --hostname github.com 2>&1)
    if [[ "$status" != *"'admin:public_key'"* ]]; then
        echo 'gh first needs permission to add keys. Approve it in your browser. If gh offers to set up Git, answer no.'
        gh auth refresh --hostname github.com --scopes admin:public_key
    fi
    gh ssh-key add "$public_key_file" --title "$title"
}

# Compares only the type and the key, because the comment can differ.
is_key_in() {
    local type key
    read -r type key _ <<<"$1"
    [[ -n "$key" && "$2" == *"$type $key"* ]]
}

trust_github_host_keys() {
    start_step 'GitHub over SSH'
    local known_hosts="$HOME/.ssh/known_hosts" host_keys known_keys host_key
    host_keys=$(gh api meta --jq '.ssh_keys[]')
    known_keys=$(ssh-keygen -F github.com -f "$known_hosts" 2>/dev/null) || true

    while read -r host_key; do
        if [[ ! "$host_key" =~ ^[a-z0-9-]+\ [A-Za-z0-9+/=]+$ ]]; then
            fail 'GitHub sent a host key in an unknown form.'
        fi

        if ! is_key_in "$host_key" "$known_keys"; then
            # A file without a final newline would merge the key into its last line.
            if [[ -s "$known_hosts" && -n "$(tail -c 1 "$known_hosts")" ]]; then
                echo >>"$known_hosts"
            fi
            echo "github.com $host_key" >>"$known_hosts"
        fi
    done <<<"$host_keys"
}

test_github_login() {
    echo 'The setup now signs in to GitHub with your key. Secretive can ask for Touch ID.'
    local greeting
    # GitHub ends the connection with an error even when the login works. The old SSH config could pick another key.
    greeting=$(ssh -F /dev/null -o "IdentityAgent=\"$secretive_socket\"" -o "IdentityFile=\"$public_key_file\"" -o IdentitiesOnly=yes \
        -o StrictHostKeyChecking=yes -o ConnectTimeout=15 -T git@github.com </dev/null 2>&1) || true
    if [[ "$greeting" != *"Hi $github_account!"* ]]; then
        echo "$greeting" >&2
        fail 'GitHub did not accept the key.'
    fi
    echo 'GitHub accepts your key.'
}

choose_repository_list() {
    start_step 'Repository list'
    repository_list=$(read_answer .repositoryList)
    if exists "$(expand_home "$repository_list")"; then
        echo "The setup clones what is missing from $repository_list."
        return
    fi

    echo 'The setup can clone your repositories into ~/code. It reads them from a list that stays out of the dotfiles.'
    if [[ "$(expand_home "$repository_list")" != "$icloud_drive"/* ]]; then
        echo "There is no list at $repository_list yet."
    elif [[ -d "$icloud_drive" ]]; then
        echo 'There is no list in iCloud Drive. If another Mac saved one, stop here with Ctrl-C and wait until Finder shows it.'
    else
        echo 'iCloud Drive is off, so this list stays on this Mac.'
        repository_list=\~/Documents/dotfiles/repositories.txt
    fi

    ask_until is_list_path 'Path of the list' "$repository_list"
    repository_list=$answer
    if exists "$(expand_home "$repository_list")"; then
        return
    fi

    if confirm 'Build the list from GitHub and from the repositories on this Mac?'; then
        build_repository_list "$(expand_home "$repository_list")"
    else
        echo 'Nothing is cloned until the list exists.'
    fi
}

is_list_path() {
    [[ ("$1" == \~/* || "$1" == /*) && "$1" != */ && "$1" != *[[:cntrl:]]* ]]
}

build_repository_list() {
    local list=$1 draft="$temporary_folder/repositories.txt" editor=${EDITOR:-nano}
    draft_repository_list >"$draft"
    # The folder comes second, so projects and reference repositories end up in their own groups.
    sort -k 2 -o "$draft" "$draft"

    echo 'Each line holds an address and a folder under ~/code:'
    print_paths "$(cat "$draft")"
    while confirm 'Change the list in an editor?'; do
        # The editor can be a command with options.
        /bin/sh -c "$editor \"\$1\"" editor "$draft" || echo 'The editor reported an error. This is what it saved:'
        print_paths "$(cat "$draft")"
        report_invalid_lines <"$draft" || true
    done

    if ! report_invalid_lines <"$draft" || ! confirm "Save the list to $repository_list?"; then
        echo 'The list was not saved, so nothing is cloned. Run the setup again to build a new one.'
        return
    fi

    mkdir -p "$(dirname "$list")"
    # iCloud Drive can deliver a list from another Mac in the meantime.
    if ! (set -o noclobber && cat "$draft" >"$list"); then
        fail "The list could not be saved to $repository_list. A list that is already there stays as it is."
    fi
}

# Prints the list. Messages and questions go to the terminal.
draft_repository_list() {
    local local_repositories local_addresses github_repositories
    local is_archived is_fork repository_name address folder include_archived=false
    echo 'Looking for your repositories. This can take a minute.' >&2
    local_repositories=$(list_local_repositories)
    local_addresses=$(cut -d ' ' -f 1 <<<"$local_repositories")
    github_repositories=$(gh api --paginate 'user/repos?affiliation=owner&per_page=100' --jq '.[] | "\(.archived) \(.fork) \(.full_name)"')

    if grep -q '^true' <<<"$github_repositories" && confirm 'Add your archived repositories too?'; then
        include_archived=true
    fi
    ask_until is_folder 'Folder under ~/code for repositories that are not on this Mac yet' projects/personal
    folder=$answer
    if grep -q '^[a-z]* true ' <<<"$github_repositories"; then
        echo 'Forks go to ~/code/reference, which your tools do not trust. If you work on one, give it a folder in projects.' >&2
    fi

    if [[ -n "$local_repositories" ]]; then
        echo "$local_repositories"
    fi

    while read -r is_archived is_fork repository_name; do
        address="https://github.com/$repository_name.git"
        # This repository has its own checkout already.
        if [[ "$repository_name" == "$repository" || ("$is_archived" == true && "$include_archived" == false) ]] ||
            grep -qixF -- "$address" <<<"$local_addresses"; then
            continue
        fi
        if [[ "$is_fork" == true ]]; then
            print_repository "$address" "reference/${repository_name#*/}"
        else
            print_repository "$address" "$folder/${repository_name#*/}"
        fi
    done <<<"$github_repositories"
}

list_local_repositories() {
    if [[ ! -d ~/code ]]; then
        return
    fi

    local folders folder address
    folders=$(cd ~/code && find . -path ./projects/worktrees -prune -o -type d -exec test -d '{}/.git' \; -print -prune 2>/dev/null) || true
    while IFS= read -r folder; do
        if [[ -z "$folder" ]]; then
            continue
        elif address=$(git -C "$HOME/code/$folder" config remote.origin.url 2>/dev/null); then
            print_repository "$(to_portable_address "$address")" "${folder#./}"
        else
            report_left_out "${folder#./}" 'it has no origin'
        fi
    done <<<"$folders"
}

# Drops passwords and the SSH host names that only this Mac knows.
to_portable_address() {
    sed -E -e 's#^(https?://)[^/]*@#\1#' \
        -e 's#^(ssh://)?git@github(\.com|-[A-Za-z0-9-]+)[:/]#https://github.com/#' \
        -e '/^https:\/\/github\.com\//s#(\.git)?/?$#.git#' <<<"$1"
}

print_repository() {
    local address=$1 folder=$2
    if ! is_address "$address"; then
        report_left_out "$folder" 'another Mac could not clone from its address'
    elif ! is_folder "$folder"; then
        report_left_out "$folder" 'the list cannot hold the name of its folder'
    else
        echo "$address $folder"
    fi
}

report_left_out() {
    echo "The list leaves out ~/code/${1//[[:cntrl:]]/}, because $2." >&2
}

report_invalid_lines() {
    local address folder line_number=0 is_valid=true
    while read -r address folder || [[ -n "$address" ]]; do
        line_number=$((line_number + 1))
        if [[ -z "$address" || "$address" == '#'* ]]; then
            continue
        fi

        if ! is_address "$address" || ! is_folder "$folder"; then
            echo "Line $line_number needs an https:// or git@ address without a password, then a folder under ~/code."
            is_valid=false
        fi
    done
    [[ "$is_valid" == true ]]
}

# The clone script in home/.chezmoiscripts has the same two checks.
is_address() {
    [[ "$1" =~ ^(https://|git@)[A-Za-z0-9][^@[:space:][:cntrl:]]*$ ]]
}

is_folder() {
    case "/$1/" in
    *//* | */./* | */../* | */-* | /~* | *[[:cntrl:]]*) return 1 ;;
    esac
}

configure_chezmoi() {
    start_step 'chezmoi'
    if [[ -e "$chezmoi_config" && "$saved_repository_folder" != "$repository_folder" ]]; then
        echo "chezmoi already uses another folder on this Mac. Its settings are copied to $(shorten_home "$backup_folder")."
        confirm "Use $(shorten_home "$repository_folder") instead?" || fail 'chezmoi keeps its old folder.'
        copy_to_backup "${chezmoi_config#"$HOME/"}"
    fi

    # chezmoi init asks only for answers that its config does not have.
    printf '{"data": {"name": %s, "email": %s, "githubAccount": %s, "repositoryList": %s}}\n' \
        "$(quote_json "$name")" "$(quote_json "$email")" "$(quote_json "$github_account")" "$(quote_json "$repository_list")" \
        >"$temporary_folder/answers.json"
    chezmoi init --source "$repository_folder" --config "$temporary_folder/answers.json" --config-path "$chezmoi_config" \
        --persistent-state "${chezmoi_config%/*}/chezmoistate.boltdb"
    echo 'chezmoi knows your answers.'
}

quote_json() {
    local value=${1//\\/\\\\}
    echo "\"${value//\"/\\\"}\""
}

back_up_files() {
    start_step 'Backup'
    local replaced_files file
    replaced_files=$(list_replaced_files)
    if [[ -n "$replaced_files" ]]; then
        echo 'The new setup replaces these files:'
        print_paths "$replaced_files"
        if confirm "Copy them to $(shorten_home "$backup_folder") first?"; then
            while IFS= read -r file; do
                copy_to_backup "$file"
            done <<<"$replaced_files"
        else
            echo 'There is no backup of them. Nothing is replaced before you agree to the changes.'
        fi
    fi

    offer_to_move 'These old files override the new settings:' .gitconfig .vimrc .vim/vimrc
    offer_to_move 'zsh no longer reads these old files. Settings only for this Mac go in ~/.config/zsh/local.zsh:' \
        .zshrc .zprofile .zlogin .zlogout

    if [[ -d "$backup_folder" ]]; then
        echo 'Only you can read the backup, and it can hold tokens. A link is kept as a link, so keep the file behind it.'
        explain_restore
    elif [[ -z "$replaced_files" ]]; then
        echo 'Nothing was backed up.'
    fi
}

explain_restore() {
    echo 'To bring back every file in the backup, run this:'
    echo "  /bin/bash $(shorten_home "$backup_folder")/restore.sh"
}

list_replaced_files() {
    local files folders status path
    # Bash ignores set -e in here, and a missing answer would look like nothing to back up.
    files=$(chezmoi status --include files,symlinks </dev/null) || return
    folders=$(chezmoi status --include dirs </dev/null) || return

    while IFS= read -r status; do
        path=${status:3}
        # A folder that is a link gets replaced. In any other folder only the permissions change.
        if [[ "${status:1:1}" == M && -L "$HOME/$path" ]] && ! is_behind_link "$path"; then
            echo "$path"
        fi
    done <<<"$folders"

    while IFS= read -r status; do
        path=${status:3}
        if [[ "${status:1:1}" == M ]] && ! is_behind_link "$path"; then
            echo "$path"
        fi
    done <<<"$files"
}

# Replacing a linked folder leaves the files behind the link alone, so the link is all there is to keep.
is_behind_link() {
    local folder=$1
    while [[ "$folder" == */* ]]; do
        folder=${folder%/*}
        if [[ -L "$HOME/$folder" ]]; then
            return 0
        fi
    done
    return 1
}

offer_to_move() {
    local explanation=$1 file
    local files=()
    for file in "${@:2}"; do
        if exists "$HOME/$file"; then
            files+=("$file")
        fi
    done
    if ((${#files[@]} == 0)); then
        return
    fi

    echo "$explanation"
    print_paths "$(printf '%s\n' "${files[@]}")"
    if confirm "Copy them to $(shorten_home "$backup_folder"), and remove them once the new settings are in place?"; then
        for file in "${files[@]}"; do
            copy_to_backup "$file"
        done
        old_files+=("${files[@]}")
    fi
}

copy_to_backup() {
    if exists "$HOME/$1"; then
        create_backup_parent "$1"
        cp -RPp "$HOME/$1" "$backup_folder/files/$1"
        echo "$1" >>"$backup_folder/paths.txt"
    fi
}

# Replaces an earlier copy of the same file.
move_to_backup() {
    create_backup_parent "$1" && mv -f "$HOME/$1" "$backup_folder/files/$1"
}

create_backup_parent() {
    (umask 077 && mkdir -p "$(dirname "$backup_folder/files/$1")") || return
    if [[ ! -e "$backup_folder/restore.sh" ]]; then
        print_restore_script >"$backup_folder/restore.sh"
    fi
}

print_restore_script() {
    cat <<'SCRIPT'
#!/bin/bash
# Brings back the files in this folder. Whatever is in their place moves to a new folder in your home folder.
set -euo pipefail
cd "$(dirname "$0")"
replaced="$HOME/dotfiles-replaced-$(date +%Y-%m-%d-%H%M%S)"

move_away() {
    if [[ -e "$HOME/$1" || -L "$HOME/$1" ]]; then
        (umask 077 && mkdir -p "$(dirname "$replaced/$1")")
        mv "$HOME/$1" "$replaced/$1"
    fi
}

# The new ~/.zshenv makes zsh ignore the old files.
if grep -Eq '^\.z(shrc|profile|login|logout)$' paths.txt; then
    move_away .zshenv
fi

while IFS= read -r path; do
    move_away "$path"
    mkdir -p "$(dirname "$HOME/$path")"
    cp -RPp "files/$path" "$HOME/$path"
    echo "Restored ~/$path"
done <paths.txt
echo "The files from before are in $replaced."
SCRIPT
}

apply_dotfiles() {
    start_step 'Changes'
    local changes
    changes=$(chezmoi status </dev/null)
    if [[ -n "$changes" ]]; then
        summarize_changes
        if confirm 'Show every change in full? This also shows tokens in old files such as ~/.npmrc.'; then
            chezmoi diff || true
        fi
        echo 'This also changes macOS settings, which the backup does not hold.'
        echo 'Homebrew and the App Store can take an hour or more and ask for your password along the way.'
        echo 'Large downloads show no progress. MacTeX alone can look stuck for 20 minutes, so let it run.'
        confirm 'Apply the changes?' || fail 'No settings were changed.'
        run_chezmoi_apply
    fi
    move_old_files
}

run_chezmoi_apply() {
    local has_failed=false different_files unfinished_scripts script
    # One package that fails must not keep the later scripts from running.
    chezmoi apply --keep-going || has_failed=true
    different_files=$(chezmoi status --exclude scripts </dev/null)
    unfinished_scripts=$(chezmoi status --include scripts </dev/null)

    if [[ -n "$different_files" ]]; then
        echo 'These files do not match the repository:' >&2
        print_paths "$different_files" >&2
        if [[ "$has_failed" == true ]]; then
            fail 'chezmoi could not write them. Fix what it reports above first.'
        fi
        old_files=()
        unfinished_steps+=('Some files do not match the repository, so your old files stayed. chezmoi diff shows the difference.')
    fi

    while read -r _ script; do
        case "$script" in
        '') ;;
        *brew-bundle*)
            unfinished_steps+=("Homebrew did not install everything. Its errors are above, and the check lists what is missing.
  If you installed an app by hand, this replaces it with Homebrew's copy: brew install --cask --force <app>")
            ;;
        *) unfinished_steps+=("The script $(basename "$script") failed. Its error is above.") ;;
        esac
    done <<<"$unfinished_scripts"
}

# The old files stay until the new ones are in place, so the shell and Git always have settings.
move_old_files() {
    local file
    for file in ${old_files[@]+"${old_files[@]}"}; do
        if exists "$HOME/$file" && ! move_to_backup "$file"; then
            unfinished_steps+=("The old ~/$file could not be removed. A copy is in the backup, so remove it by hand.")
        fi
    done
}

summarize_changes() {
    local changes
    changes=$(chezmoi status --exclude dirs </dev/null)
    echo "New files: $(grep -c '^.A' <<<"$changes" || true)"
    echo 'Replaced files:'
    print_paths "$(sed -n 's/^.M //p' <<<"$changes")"
    echo 'Scripts that run:'
    print_paths "$(sed -n 's/^.R .*\/[0-9]*-\(.*\)\.sh$/\1/p' <<<"$changes")"
}

configure_system() {
    start_step 'System settings'
    offer_touch_id_for_sudo
    offer_firewall
    offer_tailscale
    offer_time_machine
}

offer_touch_id_for_sudo() {
    local settings="$temporary_folder/sudo_local"
    if grep -Eqs '^auth.*pam_tid' /etc/pam.d/sudo_local; then
        echo 'sudo accepts Touch ID.'
    elif [[ -e /etc/pam.d/sudo_local ]]; then
        echo 'Your /etc/pam.d/sudo_local has other settings, so add Touch ID to it by hand.'
    else
        sed 's/^#auth/auth/' /etc/pam.d/sudo_local.template >"$settings"
        offer_with_sudo 'Use Touch ID for sudo? This creates a system file with sudo.' 'Touch ID for sudo' \
            install -m 444 "$settings" /etc/pam.d/sudo_local || true
    fi
}

offer_firewall() {
    local firewall=/usr/libexec/ApplicationFirewall/socketfilterfw
    if ! "$firewall" --getglobalstate | grep 'enabled' >/dev/null; then
        # Stealth mode does nothing without the firewall.
        offer_with_sudo 'Turn on the firewall? This uses sudo.' 'The firewall' "$firewall" --setglobalstate on || return 0
    fi

    if "$firewall" --getstealthmode | grep 'mode is on' >/dev/null; then
        echo 'The firewall is on, with stealth mode.'
    else
        offer_with_sudo 'Turn on stealth mode, so this Mac does not answer strangers on the network? This uses sudo.' \
            'Stealth mode' "$firewall" --setstealthmode on || true
    fi
}

offer_tailscale() {
    if [[ ! -d /opt/homebrew/opt/tailscale ]]; then
        return
    fi

    if [[ ! -e /Library/LaunchDaemons/sh.brew.tailscale.plist && ! -e /Library/LaunchDaemons/homebrew.mxcl.tailscale.plist ]]; then
        offer_with_sudo 'Start Tailscale with this Mac? This uses sudo.' 'Tailscale at startup' \
            /opt/homebrew/bin/brew services start tailscale || return 0
    fi

    if tailscale status &>/dev/null; then
        echo 'Tailscale is connected.'
    elif confirm 'Sign in to Tailscale? It prints a link to open in your browser.'; then
        tailscale up || unfinished_steps+=('Tailscale is not connected. Run tailscale up.')
    fi
}

offer_with_sudo() {
    local question=$1 task=$2
    if ! confirm "$question"; then
        echo "$task stays off."
        return 1
    fi

    # sudo -k asks for the password each time and does not remember it.
    if ! sudo -k "${@:3}"; then
        echo "$task could not be turned on. The setup continues." >&2
        unfinished_steps+=("$task is still off.")
        return 1
    fi
}

offer_time_machine() {
    local destinations
    destinations=$(tmutil destinationinfo 2>&1) || true
    if [[ "$destinations" == *'No destinations'* ]] && confirm 'Time Machine has no backup disk. Open its settings?'; then
        open x-apple.systempreferences:com.apple.Time-Machine-Settings.extension
    fi
}

run_doctor() {
    start_step 'Check'
    (cd ~ && mise run doctor) || unfinished_steps+=('The check did not finish. Run mise run doctor.')
}

offer_backup_removal() {
    if ((${#unfinished_steps[@]} > 0)); then
        return
    fi

    local folder
    for folder in "$HOME"/dotfiles-backup-*/; do
        if [[ -d "$folder" ]] && confirm "Move the backup $(shorten_home "${folder%/}") to the Trash?"; then
            if trash "${folder%/}"; then
                echo 'It is gone for good once you empty the Trash.'
            else
                unfinished_steps+=("$(shorten_home "${folder%/}") could not be moved to the Trash.")
            fi
        fi
    done
}

print_manual_steps() {
    start_step 'By hand'
    echo '- Log out and back in to use the new settings.'
    echo '- Choose a Time Machine disk in System Settings, if this Mac has none.'
    echo '- Trust ~/code/projects in Zed and VS Code when they ask.'
    if [[ "$SHELL" != */zsh ]]; then
        echo '- Switch your login shell to zsh with chsh -s /bin/zsh.'
    fi
}

report_unfinished_steps() {
    has_reached_end=true
    if ((${#unfinished_steps[@]} == 0)); then
        echo
        echo 'The setup is finished.'
        return
    fi

    start_step 'Not finished'
    printf -- '- %s\n' "${unfinished_steps[@]}"
    echo 'Then run the setup again. It retries only what is missing.'
    exit 1
}

start_step() {
    printf '\n\033[1m%s\033[0m\n' "$1"
}

confirm() {
    local reply
    read -r -p "$1 [y/N] " reply || echo >&2
    [[ "$reply" == [Yy] || "$reply" == [Yy][Ee][Ss] ]]
}

ask() {
    local question=$1 suggestion=$2
    read -r -p "$question [$suggestion]: " answer || exit 1
    answer=${answer:-$suggestion}
}

ask_until() {
    local is_valid=$1
    ask "${@:2}"
    while ! "$is_valid" "$answer"; do
        echo 'That does not work here. Try again.' >&2
        ask "${@:2}"
    done
}

wait_for_return() {
    read -r -p "$1 " || exit 1
}

fail() {
    echo "$1" >&2
    exit 1
}

exists() {
    [[ -e "$1" || -L "$1" ]]
}

expand_home() {
    echo "${1/#\~\//$HOME/}"
}

shorten_home() {
    echo "${1/#"$HOME"/~}"
}

print_paths() {
    awk '{ print "  " $0 }' <<<"${1:-none}"
}

# Prints the saved answer, or the default when chezmoi has none.
read_answer() {
    chezmoi execute-template --source "$repository_folder" "{{ $1 }}" </dev/null
}

to_lowercase() {
    tr '[:upper:]' '[:lower:]' <<<"$1"
}

main "$@"
