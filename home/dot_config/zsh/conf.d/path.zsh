typeset -U path

export ANDROID_HOME="$HOME/Library/Android/sdk"
path=("$HOME/.local/bin" "$ANDROID_HOME/emulator" "$ANDROID_HOME/platform-tools" $path)
