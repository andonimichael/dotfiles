dp() {
    if (($# < 2)); then
        print -u2 'Usage: dp <config> <command>'
        return 1
    fi

    doppler run --config "$1" -- "${@:2}"
}

awssso() {
    if (($# > 1)); then
        print -u2 'Usage: awssso [profile]'
        return 1
    fi

    local profile=$1 profiles
    if [[ -z "$profile" ]]; then
        profiles=$(aws configure list-profiles) || return
        if [[ -z "$profiles" ]]; then
            print -u2 'There are no AWS profiles yet. Run mise run aws-profiles to write them.'
            return 1
        fi
        profile=$(fzf <<<"$profiles") || return
    fi

    # The AWS CLI renews credentials by itself until the sign-in ends.
    if ! aws configure export-credentials --profile "$profile" &>/dev/null; then
        aws sso login --profile "$profile" || return
    fi
    export AWS_PROFILE=$profile
}

svc() {
    if (($# != 2)); then
        print -u2 'Usage: svc start|persist|stop|status <service>'
        return 1
    fi

    local service=$2
    if [[ "$service" == postgres ]]; then
        service=postgresql@18
    fi

    # Only persist changes which services start at login.
    case "$1" in
    start) brew services run "$service" ;;
    # A service that already runs must stop first, because start would leave it as it is.
    persist) brew services stop "$service" && brew services start "$service" ;;
    stop) brew services stop --keep "$service" ;;
    status) brew services info "$service" ;;
    *)
        print -u2 'Usage: svc start|persist|stop|status <service>'
        return 1
        ;;
    esac
}

gwa() {
    local main_checkout worktree
    main_checkout=$(_find_main_checkout) || return
    worktree=$(_get_worktree_path "$main_checkout" "$1") || return

    if [[ -e "$worktree/.git" && -e "$worktree/mise.local.toml" ]]; then
        cd "$worktree"
        return
    fi

    if [[ ! -e "$worktree/.git" ]]; then
        _create_worktree "$main_checkout" "$worktree" "$USERNAME/$1" || return
    fi

    _link_claude_files "$main_checkout" "$worktree"
    if ! (cd -q "$worktree" && _install_project); then
        print -ru2 -- "The install failed. Run gwa $1 to try again."
        cd "$worktree"
        return 1
    fi

    # The port file marks a finished setup, so it comes last.
    _write_port_offset "$main_checkout" "$worktree" "$1"
    cd "$worktree"
}

claudew() {
    local main_checkout repository_worktrees
    main_checkout=$(_find_main_checkout) || return
    repository_worktrees=$(_get_repository_worktrees "$main_checkout") || return

    mkdir -p "$repository_worktrees" || return
    # --add-dir takes every word after it as a folder, so it comes last.
    (cd "$main_checkout" && claude "$@" --add-dir "$repository_worktrees")
}

rexw() {
    _open_rex_session "$1"
}

rexc() {
    _open_rex_session "$1" --interactive -- claude
}

gwo() {
    local name=$1 main_checkout worktrees worktree branch
    if [[ -z "$name" ]]; then
        worktrees=$(_list_worktrees) || return
        worktree=$(fzf <<<"$worktrees") || return
        cd "$worktree"
        return
    fi

    main_checkout=$(_find_main_checkout) || return
    if [[ "$name" == main ]]; then
        cd "$main_checkout" || return
        branch=$(git branch --show-current)
        if [[ "$branch" != main ]]; then
            print -ru2 -- "The main checkout is on ${branch:-no branch} and not on main. Run git switch main to change that."
        fi
        return
    fi

    worktree=$(_get_worktree_path "$main_checkout" "$name") || return
    if [[ ! -e "$worktree/.git" ]]; then
        print -ru2 -- "There is no worktree named $name. Run gwa $name to create it."
        return 1
    fi
    cd "$worktree"
}

zd() {
    if (($# > 1)); then
        print -u2 'Usage: zd [project]'
        return 1
    fi

    local name=$1 main_checkout repository_worktrees
    if [[ "$name" == . ]]; then
        main_checkout=$(_find_main_checkout) || return
    else
        main_checkout=$(_pick_main_checkout "$name") || return
    fi
    repository_worktrees=$(_get_repository_worktrees "$main_checkout") || return

    # Zed cannot watch a folder that does not exist yet.
    mkdir -p "$repository_worktrees" || return
    zed --existing "$main_checkout" "$repository_worktrees"
}

gwrm() {
    local main_checkout worktree repository_worktrees personal_files
    main_checkout=$(_find_main_checkout) || return
    worktree=$(_get_worktree_path "$main_checkout" "$1") || return

    if [[ -e "$worktree/.git" ]]; then
        # Commits that are not on a branch would disappear with the worktree.
        if ! git -C "$worktree" symbolic-ref --quiet HEAD >/dev/null; then
            print -ru2 -- "$worktree is not on a branch. Finish its rebase or create a branch for its commits first."
            return 1
        fi

        personal_files=$(_list_personal_files "$main_checkout" "$worktree") || return
        if [[ -n "$personal_files" ]]; then
            print -ru2 -- "Move or delete these ignored files in $worktree first:"
            print -ru2 -- "$personal_files"
            return 1
        fi

        # git skips its check for untracked files when a repository hides them.
        git -C "$main_checkout" -c status.showUntrackedFiles=normal worktree remove "$worktree" || return
        if [[ ! -d "$PWD" ]]; then
            cd "$main_checkout"
        fi
        repository_worktrees=$(_get_repository_worktrees "$main_checkout") || return
        _remove_empty_parents "$repository_worktrees" "$worktree"
    fi

    _delete_merged_branch "$USERNAME/$1"
}

_find_main_checkout() {
    local git_directory
    git_directory=$(git rev-parse --path-format=absolute --git-common-dir) || return

    if [[ "${git_directory:t}" != .git ]]; then
        print -u2 'This repository has no main checkout.'
        return 1
    fi

    print -r -- "${git_directory:h}"
}

_pick_main_checkout() {
    local name=$1 checkouts
    checkouts=$(_list_main_checkouts)
    local -a matches=(${(f)checkouts})
    if [[ -n "$name" ]]; then
        matches=(${(M)matches:#*/"$name"})
    fi

    if (($#matches == 0)); then
        print -ru2 -- "There is no project${name:+ named $name} in ~/code/projects."
        return 1
    fi

    if [[ -n "$name" ]] && (($#matches == 1)); then
        print -r -- "$matches[1]"
        return
    fi

    fzf <<<"${(F)matches}"
}

_list_main_checkouts() {
    local projects=~/code/projects
    # One unreadable folder must not hide the projects that find can reach.
    find "${projects:A}" -path "${projects:A}/worktrees" -prune -o -type d -exec test -d '{}/.git' \; -print -prune 2>/dev/null
}

_get_worktree_path() {
    local main_checkout=$1 name=$2
    # zsh sets USERNAME itself. USER can be missing or wrong in shells that agents and launchd start.
    if ! git check-ref-format --branch "$USERNAME/name" &>/dev/null; then
        print -ru2 -- "Your username \"$USERNAME\" is not valid in a branch name."
        return 1
    fi

    if ! git check-ref-format --branch "$USERNAME/$name" &>/dev/null; then
        print -ru2 -- "\"$name\" is not a valid worktree name."
        return 1
    fi

    if [[ "$name" == main ]]; then
        print -u2 'main is the name of the main checkout. Open it with gwo main, or choose another name.'
        return 1
    fi

    local repository_worktrees
    repository_worktrees=$(_get_repository_worktrees "$main_checkout") || return
    local worktree="$repository_worktrees/$name"
    if [[ -e "$worktree/.git" ]] && ! _is_worktree_of "$main_checkout" "$worktree"; then
        print -ru2 -- "$worktree does not belong to $main_checkout. Choose another name, or run git worktree repair if you moved the repository."
        return 1
    fi

    local parent=${worktree:h}
    while [[ "$parent" != "$repository_worktrees" ]]; do
        if [[ -e "$parent/.git" ]]; then
            print -ru2 -- "$worktree would be inside the worktree $parent. Choose another name."
            return 1
        fi
        parent=${parent:h}
    done

    print -r -- "$worktree"
}

_get_repository_worktrees() {
    local main_checkout=$1 projects=~/code/projects
    projects=${projects:A}
    # Every worktree lands in this trusted folder, so it only takes repositories that are already trusted.
    if [[ "$main_checkout" != "$projects"/* ]]; then
        print -ru2 -- "$main_checkout is outside $projects. If you trust it, move it there to use worktrees."
        return 1
    fi

    # Editors show only the last folder name, so it has to differ from the main checkout.
    print -r -- "$projects/worktrees/${main_checkout:t}-worktrees"
}

_is_worktree_of() {
    local main_checkout=$1 worktree=$2 git_directory
    git_directory=$(git -C "$worktree" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return
    [[ "$git_directory" == "$main_checkout/.git" ]]
}

_list_worktrees() {
    local worktrees
    worktrees=$(git worktree list --porcelain) || return
    sed -n 's/^worktree //p' <<<"$worktrees"
}

_create_worktree() {
    local main_checkout=$1 worktree=$2 branch=$3
    # git would create the branch before it notices the folder.
    if [[ -e "$worktree" ]]; then
        print -ru2 -- "$worktree already exists and is not a worktree. Choose another name."
        return 1
    fi

    if git show-ref --verify --quiet "refs/heads/$branch"; then
        git -C "$main_checkout" worktree add "$worktree" "$branch"
        return
    fi

    git fetch origin || return

    if git show-ref --verify --quiet "refs/remotes/origin/$branch"; then
        git -C "$main_checkout" worktree add --track -b "$branch" "$worktree" "origin/$branch"
        return
    fi

    # Status and pull then compare with main. The Git config still pushes to a branch with the same name.
    git -C "$main_checkout" worktree add --track -b "$branch" "$worktree" origin/main
}

_remove_empty_parents() {
    local repository_worktrees=$1 worktree=$2
    local parents=${${worktree#"$repository_worktrees/"}:h}
    if [[ "$parents" == . ]]; then
        return
    fi

    # rmdir stops at the first folder that still holds something. The repository's own folder stays for open editors.
    (cd -q "$repository_worktrees" && rmdir -p "$parents") 2>/dev/null
}

_write_port_offset() {
    local main_checkout=$1 worktree=$2 name=$3
    local -a worktrees=("${(@f)$(_list_worktrees)}")
    local -a taken_offsets=($(sed -n "s/^WORKTREE_PORT_OFFSET = '\(.*\)'$/\1/p" /dev/null ${^worktrees}/mise.local.toml(N)))
    local checksum=$(print -rn -- "${main_checkout:t}/$name" | cksum | cut -d ' ' -f 1)
    local -i offset=$((100 * (1 + checksum % 99)))

    while (($#taken_offsets < 99 && $taken_offsets[(Ie)$offset])); do
        offset=$((offset % 9900 + 100))
    done

    print -r -- "[env]
WORKTREE_PORT_OFFSET = '$offset'" >"$worktree/mise.local.toml"
}

_link_claude_files() {
    local main_checkout=$1 worktree=$2 file
    for file in CLAUDE.md settings.local.json; do
        if [[ -e "$main_checkout/.claude/$file" && ! -e "$worktree/.claude/$file" ]]; then
            mkdir -p "$worktree/.claude"
            ln -s "$main_checkout/.claude/$file" "$worktree/.claude/$file"
        fi
    done
}

_list_personal_files() {
    local main_checkout=$1 worktree=$2 ignored matches files file empty_folder check_result
    ignored=$(git -C "$worktree" status --porcelain -z --untracked-files=all --ignored=matching) || return
    local -a paths=(${${(M)${(0)ignored}:#'!! '*}#'!! '})
    if (($#paths == 0)); then
        return
    fi

    # An empty work tree hides the project's own .gitignore files, so only personal patterns match. The added name makes
    # git treat a folder as a folder.
    empty_folder=$(mktemp -d) || return
    matches=$(print -rN -- ${paths/%\//\/x} | git -C "$empty_folder" --git-dir="$main_checkout/.git" --work-tree="$empty_folder" check-ignore -z --no-index --stdin)
    check_result=$?
    rmdir "$empty_folder"
    if ((check_result > 1)); then
        return 1
    fi

    # A project that ignores .claude/ itself can still have personal files in it.
    paths=(${${(0)matches}/%\/x/\/} ${(M)paths:#(|*/).claude/*})
    if (($#paths == 0)); then
        return
    fi

    files=$(git -C "$worktree" ls-files -z --others --ignored --exclude-from="$XDG_CONFIG_HOME/git/ignore" --exclude=.claude/ --exclude='!.DS_Store' -- ":(literal)"${^paths}) || return
    for file in ${(0)files}; do
        if ! _is_worktree_setup_file "$main_checkout" "$worktree" "$file"; then
            print -r -- "$file"
        fi
    done
}

_is_worktree_setup_file() {
    local main_checkout=$1 worktree=$2 file=$3
    case "$file" in
    mise.local.toml) [[ "$(<"$worktree/$file")" == $'[env]\nWORKTREE_PORT_OFFSET = \''<->\' ]] ;;
    .claude/CLAUDE.md | .claude/settings.local.json) [[ "$(readlink "$worktree/$file")" == "$main_checkout/$file" ]] ;;
    *) return 1 ;;
    esac
}

_install_project() {
    mise install || return

    if mise tasks info install &>/dev/null; then
        mise run install
        return
    fi

    if [[ -e pnpm-lock.yaml ]]; then
        mise exec -- pnpm install || return
    fi

    if [[ -e uv.lock ]]; then
        mise exec -- uv sync || return
    fi
}

_open_rex_session() {
    local name=$1 main_checkout worktree
    main_checkout=$(_find_main_checkout) || return
    worktree=$(gwa "$name" >&2 && print -r -- "$PWD") || return
    rex new "${main_checkout:t}/$name" --cwd "$worktree" "${@:2}"
}

_delete_merged_branch() {
    local branch=$1 pull_request_commits merged_commit
    if ! git show-ref --verify --quiet "refs/heads/$branch"; then
        print -r -- "There is no $branch branch to delete."
        return
    fi

    local reason='it has commits that are not in a merged pull request'
    pull_request_commits=$(gh pr list --head "$branch" --base main --state merged --json headRefOid --jq '.[].headRefOid') ||
        reason='its pull request could not be checked'

    # Merging by rebase changes the hashes, so compare with the commit GitHub merged. Later commits then keep the branch.
    for merged_commit in origin/main ${(f)pull_request_commits}; do
        if git merge-base --is-ancestor "refs/heads/$branch" "$merged_commit" 2>/dev/null; then
            git branch -D "$branch"
            return
        fi
    done

    print -r -- "Kept $branch because $reason."
}
