dp() {
    if (($# < 2)); then
        print -u2 'Usage: dp <config> <command>'
        return 1
    fi

    doppler run --config "$1" -- "${@:2}"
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
    persist) brew services start "$service" ;;
    stop) brew services stop --keep "$service" ;;
    status) brew services info "$service" ;;
    *)
        print -u2 'Usage: svc start|persist|stop|status <service>'
        return 1
        ;;
    esac
}
