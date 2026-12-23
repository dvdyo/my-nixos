MENU=(fuzzel --dmenu)
TAB=$'\t'

notify_err() {
    notify-send -u critical "Bluetooth menu" "$1" || true
}

notify_ok() {
    notify-send "Bluetooth menu" "$1" || true
}

run_bt_cmd() {
    local ok_msg="$1" err_prefix="$2"
    shift 2
    local out
    if out=$(bluetoothctl "$@" 2>&1); then
        if grep -qi "fail" <<<"$out"; then
            notify_err "${err_prefix}${out:+: $out}"
        elif [ -n "$ok_msg" ]; then
            notify_ok "$ok_msg"
        fi
    else
        notify_err "${err_prefix}${out:+: $out}"
    fi
}

is_powered() {
    local show_out
    show_out=$(bluetoothctl show 2>/dev/null) || return 1
    [[ "$show_out" == *"Powered: yes"* ]]
}

build_menu() {
    if is_powered; then
        printf 'power-off\t⏻  Power off\n'
        printf 'scan\t  Scan for devices (%ss)\n' "$SCAN_TIMEOUT"

        local connected_out devices_out
        connected_out=$(bluetoothctl devices Connected 2>/dev/null || true)
        devices_out=$(bluetoothctl devices 2>/dev/null || true)

        local nl=$'\n'
        local connected_macs="$nl"
        local dev_re='^Device[[:space:]]+([0-9A-Fa-f:]{17})([[:space:]]+(.*))?$'
        local line mac name status
        while IFS= read -r line; do
            if [[ "$line" =~ $dev_re ]]; then
                connected_macs+="${BASH_REMATCH[1]}${nl}"
            fi
        done <<<"$connected_out"

        while IFS= read -r line; do
            if [[ "$line" =~ $dev_re ]]; then
                mac="${BASH_REMATCH[1]}"
                name="${BASH_REMATCH[3]:-$mac}"
                name="${name//"$TAB"/ }"
                status="○"
                if [[ "$connected_macs" == *"${nl}${mac}${nl}"* ]]; then
                    status="●"
                fi
                printf 'device:%s:%s\t%s  %s  (%s)\n' "$mac" "$name" "$status" "$name" "$mac"
            fi
        done <<<"$devices_out"
    else
        printf 'power-on\t⏻  Power on\n'
    fi
}

device_action_menu() {
    local mac="$1" name="$2"
    local info
    info=$(bluetoothctl info "$mac" 2>/dev/null || true)

    local -a actions=()
    if [[ "$info" == *"Connected: yes"* ]]; then
        actions+=(Disconnect)
    else
        actions+=(Connect)
    fi

    if [[ "$info" != *"Paired: yes"* ]]; then
        actions+=(Pair)
    fi

    if [[ "$info" == *"Trusted: yes"* ]]; then
        actions+=(Untrust)
    else
        actions+=(Trust)
    fi

    actions+=(Remove)

    local bat_re='Battery Percentage:[[:space:]]*0x[0-9A-Fa-f]+[[:space:]]*\(([0-9]+)\)'
    local bat_dec_re='Battery Percentage:[[:space:]]*([0-9]+)'
    local prompt="$name: "
    if [[ "$info" =~ $bat_re ]]; then
        prompt="$name (${BASH_REMATCH[1]}%): "
    elif [[ "$info" =~ $bat_dec_re ]]; then
        prompt="$name (${BASH_REMATCH[1]}%): "
    fi

    local action
    if ! action=$(printf '%s\n' "${actions[@]}" | "${MENU[@]}" --prompt "$prompt"); then
        return 0
    fi
    if [ -z "$action" ]; then
        return 0
    fi

    case "$action" in
        Connect)    run_bt_cmd "Connect: $name" "Connect failed for $name" connect "$mac" ;;
        Disconnect) run_bt_cmd "Disconnect: $name" "Disconnect failed for $name" disconnect "$mac" ;;
        Pair)       run_bt_cmd "Pair: $name" "Pair failed for $name" pair "$mac" ;;
        Trust)      run_bt_cmd "Trust: $name" "Trust failed for $name" trust "$mac" ;;
        Untrust)    run_bt_cmd "Untrust: $name" "Untrust failed for $name" untrust "$mac" ;;
        Remove)     run_bt_cmd "Remove: $name" "Remove failed for $name" remove "$mac" ;;
        *)          return 0 ;;
    esac
}

if ! bluetoothctl show >/dev/null 2>&1; then
    notify_err "No Bluetooth controller found"
    exit 1
fi

dev_key_re='^([0-9A-Fa-f:]{17}):(.*)$'

while true; do
    menu=$(build_menu)
    selection=$(printf '%s\n' "$menu" | "${MENU[@]}" --with-nth 2 --prompt "Bluetooth: ") || exit 0
    if [ -z "$selection" ]; then
        exit 0
    fi

    key="${selection%%"$TAB"*}"
    case "$key" in
        power-on)
            run_bt_cmd "" "Power on failed" power on
            ;;
        power-off)
            run_bt_cmd "" "Power off failed" power off
            ;;
        scan)
            notify_ok "Scanning for ${SCAN_TIMEOUT}s..."
            bluetoothctl --timeout "$SCAN_TIMEOUT" scan on >/dev/null 2>&1 || true
            ;;
        device:*)
            rest="${key#device:}"
            if [[ "$rest" =~ $dev_key_re ]]; then
                mac="${BASH_REMATCH[1]}"
                devname="${BASH_REMATCH[2]:-$mac}"
                device_action_menu "$mac" "$devname"
            else
                notify_err "Could not parse device address"
            fi
            ;;
        *)
            : # unrecognized entry, redraw menu
            ;;
    esac
done
