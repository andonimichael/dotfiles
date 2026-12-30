# Agents run commands in this shell and expect the standard behavior.
if [[ -n "$CLAUDECODE" ]]; then
    return
fi

# Shell
alias cc='clear'
alias src='source "$ZDOTDIR/.zshrc"'
if [[ "$OSTYPE" == darwin* ]]; then
    alias ls='ls -aFG'
    alias ipaddr='ipconfig getifaddr en0'
else
    alias ls='ls -aF --color=auto'
    alias ipaddr='hostname -I'
fi
alias ll='ls -lho'
alias la='ls -a'
alias grep='grep --color=auto'
alias bc='bc -li'
alias todo='grep TODO $(git diff HEAD~ --name-only --relative --diff-filter=d) /dev/null'

# Git status and review
alias gs='git status'
alias gd='git diff'
alias gds='git diff --staged'
alias gdt='git dft'

# Git staging
alias ga='git add'
alias gaa='git add --update'
alias gap='git add --patch'
alias grs='git restore --staged'

# Git commits
alias gc='git commit'
alias gca='git commit --amend'

# Git branches
alias gbr='git branch'
alias gch='git checkout'
alias gsw='git switch'
alias gswc='git switch --create'

# Git log
alias glol='git lg'
alias gll='git lga'
alias gsh='git show'

# Git sync
alias gf='git fetch'
alias gpr='git pull --rebase'
alias grom='git fetch origin && git rebase origin/main'
alias gpo='git push origin'
alias gpf='git push --force-with-lease'
alias gpof='git push --force origin'

# Git rebase
alias gri='git rebase --interactive'
alias grc='git rebase --continue'
alias gra='git rebase --abort'

# Git stash
alias gst='git stash'
alias gstp='git stash pop'

# Git worktrees
alias gwl='git worktree list'
alias gwp='git worktree prune'
