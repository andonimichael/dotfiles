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
    for folder in /opt/homebrew/share "$HOME/.local/share"; do
        if [[ -r "$folder/$plugin/$plugin.zsh" ]]; then
            source "$folder/$plugin/$plugin.zsh"
            break
        fi
    done
done
unset plugin folder
