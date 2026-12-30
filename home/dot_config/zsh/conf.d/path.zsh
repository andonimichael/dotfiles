typeset -U path

if [[ "$OSTYPE" == darwin* ]]; then
    export ANDROID_HOME="$HOME/Library/Android/sdk"
    path=("$ANDROID_HOME/emulator" "$ANDROID_HOME/platform-tools" $path)
fi
path=("$HOME/.local/bin" $path)
