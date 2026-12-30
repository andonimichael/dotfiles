if (($+commands[mise])); then
    eval "$(mise activate zsh)"
fi

if (($+commands[zoxide])); then
    eval "$(zoxide init zsh)"
fi

if (($+commands[fzf])); then
    source <(fzf --zsh)
fi

for folder in /opt/homebrew/share "$HOME/.local/share"; do
    if [[ -r "$folder/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
        source "$folder/zsh-autosuggestions/zsh-autosuggestions.zsh"
        break
    fi
done
unset folder
