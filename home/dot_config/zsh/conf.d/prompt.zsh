zmodload zsh/datetime
autoload -Uz add-zsh-hook

GIT_PS1_SHOWDIRTYSTATE=1
GIT_PS1_OMITSPARSESTATE=1
GIT_PS1_STATESEPARATOR=''

for git_prompt in \
    /opt/homebrew/etc/bash_completion.d/git-prompt.sh \
    /Library/Developer/CommandLineTools/usr/share/git-core/git-prompt.sh \
    /usr/lib/git-core/git-sh-prompt \
    /usr/share/git-core/contrib/completion/git-prompt.sh; do
    if [[ -r "$git_prompt" ]]; then
        source "$git_prompt"
        break
    fi
done
unset git_prompt

# The changing parts go through psvar, which zsh prints as plain text, so a branch name can never run a command.
PROMPT="[%n${SSH_CONNECTION:+@%m}:%1~]%(1V. (%1v).)%(4V. %F{red}aws:%4v%f.)%(5V. aws:%5v.)%(2V. %2v.)%(3V. %F{red}✗ %3v%f.)%(1j. &%j.)"$'\n$ '

_start_command_timer() {
    command_start_time=$EPOCHREALTIME
}

_update_prompt() {
    local exit_code=$?
    psvar=("$(_describe_git_state)")

    # Red means that a command can change something.
    if [[ "$AWS_PROFILE" == *-viewonly ]]; then
        psvar[5]=$AWS_PROFILE
    elif [[ -n "$AWS_PROFILE" ]]; then
        psvar[4]=$AWS_PROFILE
    fi

    if [[ -z "$command_start_time" ]]; then
        return
    fi

    local -F duration=$((EPOCHREALTIME - command_start_time))
    unset command_start_time

    if ((duration > 3)); then
        psvar[2]="${duration%.*}s"
    fi

    if ((exit_code != 0)); then
        psvar[3]=$exit_code
    fi
}

_describe_git_state() {
    if (($+functions[__git_ps1] == 0)); then
        return
    fi

    local state="$(__git_ps1 '%s')"
    if [[ -z "$state" ]]; then
        return
    fi

    local -a repository=("${(@f)$(git rev-parse --path-format=absolute --git-dir --git-common-dir --short HEAD 2>/dev/null)}")
    local git_directory=$repository[1] common_directory=$repository[2] short_hash=$repository[3]

    # git-prompt.sh shows a detached HEAD as a tag or hash in parentheses, or as "detached HEAD" during a rebase.
    if [[ "$state" == (\(|detached\ HEAD)* ]]; then
        state="$short_hash${state#(*\)|detached HEAD)}"
    fi

    if [[ "$git_directory" != "$common_directory" ]]; then
        state="${common_directory:h:t}:$state"
    fi

    print -r -- "$state"
}

add-zsh-hook preexec _start_command_timer
add-zsh-hook precmd _update_prompt
