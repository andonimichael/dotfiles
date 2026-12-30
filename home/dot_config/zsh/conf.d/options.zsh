completion_cache="$XDG_CACHE_HOME/zsh"
mkdir -p "$completion_cache"
autoload -Uz compinit
compinit -d "$completion_cache/zcompdump"
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path "$completion_cache/completions"
unset completion_cache

_complete_aws_profiles() {
    local -a profiles=(${(f)"$(aws configure list-profiles 2>/dev/null)"})
    compadd -a profiles
}
compdef _complete_aws_profiles awssso

# Without this, zsh picks vi key bindings because EDITOR is vim.
bindkey -e
# Terminals send Home, End and the arrows in two forms. macOS sets up one of them, but bindkey -e can drop it.
bindkey '^[[H' beginning-of-line
bindkey '^[OH' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[OF' end-of-line
bindkey '^[[3~' delete-char

autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
