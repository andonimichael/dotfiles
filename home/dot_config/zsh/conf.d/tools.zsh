if (($+commands[mise])); then
    eval "$(mise activate zsh)"
fi

if (($+commands[zoxide])); then
    eval "$(zoxide init zsh)"
fi

if (($+commands[fzf])); then
    source <(fzf --zsh)
fi

# zsh-syntax-highlighting only works when it loads after everything else that changes the command line.
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    if [[ -r "/opt/homebrew/share/$plugin/$plugin.zsh" ]]; then
        source "/opt/homebrew/share/$plugin/$plugin.zsh"
    fi
done
unset plugin
