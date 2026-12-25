CONNECT="qemu:///system"
APP_NAME="VM Menu"

notify() {
    # notify [urgency] "title" "body"
    local urgency="$1" title="$2" body="$3"
    notify-send -a "$APP_NAME" -u "$urgency" -- "$title" "$body" || true
}

pick_vm() {
    local raw_names n selected
    local -a vms=()

    if ! raw_names=$(virsh -r --connect "$CONNECT" list --all --name 2>&1); then
        notify critical "Failed to list VMs" "$raw_names"
        return 1
    fi

    while IFS= read -r n; do
        if [ -n "$n" ]; then
            vms+=("$n")
        fi
    done <<< "$raw_names"

    if [ "${#vms[@]}" -eq 0 ]; then
        notify normal "No VMs" "No libvirt domains defined."
        return 0
    fi

    # Build TSV lines (name\tdisplay) so fuzzel displays column 2 only while
    # returning the full line, allowing cut -f1 to recover names with spaces
    # or parentheses intact.
    selected=$(
        {
            local item state
            for item in "${vms[@]}"; do
                state=$(virsh -r --connect "$CONNECT" domstate "$item" 2>/dev/null || echo "unknown")
                printf '%s\t%-24s (%s)\n' "$item" "$item" "$state"
            done
        } | fuzzel --dmenu --with-nth 2 --prompt "VM: "
    ) || return 0

    if [ -z "$selected" ]; then
        return 0
    fi

    printf '%s\n' "$selected" | cut -f1
}

pick_action() {
    local vm="$1" state="$2"
    local -a actions

    case "$state" in
        running)
            actions=("Connect" "Shutdown" "Reboot" "Force off")
            ;;
        paused)
            actions=("Resume" "Connect" "Force off")
            ;;
        *)
            actions=("Start" "Start & Connect")
            ;;
    esac

    printf '%s\n' "${actions[@]}" | fuzzel --dmenu --prompt "$vm ($state): " || true
}

connect_vm() {
    local vm="$1"
    local log_file="${XDG_RUNTIME_DIR:-/tmp}/vm-menu-console.log"
    notify normal "$vm" "Opening virt-manager console..."
    virt-manager --connect "$CONNECT" --show-domain-console "$vm" </dev/null >"$log_file" 2>&1 &
}

# Try to start a VM; if it fails because a required network is inactive,
# offer to bring the network up and retry once.
start_vm() {
    local vm="$1"
    local err net choice err2

    if err=$(virsh --connect "$CONNECT" start "$vm" 2>&1 1>/dev/null); then
        notify normal "$vm started" "Domain is now running."
        return 0
    fi

    # Common libvirt phrasing when a network exists but isn't started:
    #   error: Requested operation is not valid: network 'NAME' is not active
    net=$(printf '%s\n' "$err" | grep -oP "network '\K[^']+(?=' is not active)" || true)

    if [ -n "$net" ]; then
        choice=$(printf 'Yes\nNo\n' | fuzzel --dmenu --prompt "Network '$net' is down. Start it? " || true)
        if [ "$choice" = "Yes" ]; then
            if virsh --connect "$CONNECT" net-start "$net" >/dev/null 2>&1; then
                notify normal "Network '$net' started" "Retrying VM start..."
                if err2=$(virsh --connect "$CONNECT" start "$vm" 2>&1 1>/dev/null); then
                    notify normal "$vm started" "Domain is now running."
                    return 0
                else
                    notify critical "$vm failed to start" "$err2"
                    return 1
                fi
            else
                notify critical "Failed to start network '$net'" "Check virsh net-list --all"
                return 1
            fi
        else
            notify normal "Cancelled" "Left '$net' inactive; $vm not started."
            return 1
        fi
    else
        notify critical "$vm failed to start" "$err"
        return 1
    fi
}

vm=$(pick_vm)
[ -z "$vm" ] && exit 0

state=$(virsh -r --connect "$CONNECT" domstate "$vm" 2>/dev/null || echo "unknown")
action=$(pick_action "$vm" "$state")
[ -z "$action" ] && exit 0

case "$action" in
    Start)
        start_vm "$vm" || true
        ;;

    "Start & Connect")
        start_vm "$vm" || exit 1
        connect_vm "$vm"
        ;;

    Connect)
        connect_vm "$vm"
        ;;

    Resume)
        if err=$(virsh --connect "$CONNECT" resume "$vm" 2>&1 1>/dev/null); then
            notify normal "$vm resumed" "Domain is running again."
        else
            notify critical "$vm resume failed" "$err"
        fi
        ;;

    Shutdown)
        if err=$(virsh --connect "$CONNECT" shutdown "$vm" 2>&1 1>/dev/null); then
            notify normal "$vm shutting down" "ACPI shutdown requested."
        else
            notify critical "$vm shutdown failed" "$err"
        fi
        ;;

    "Force off")
        confirm=$(printf 'No\nYes\n' | fuzzel --dmenu --prompt "Force off '$vm'? ") || exit 0
        if [ "$confirm" != "Yes" ]; then
            exit 0
        fi
        if err=$(virsh --connect "$CONNECT" destroy "$vm" 2>&1 1>/dev/null); then
            notify normal "$vm forced off" "Domain destroyed."
        else
            notify critical "$vm force off failed" "$err"
        fi
        ;;

    Reboot)
        if err=$(virsh --connect "$CONNECT" reboot "$vm" 2>&1 1>/dev/null); then
            notify normal "$vm rebooting" "ACPI reboot requested."
        else
            notify critical "$vm reboot failed" "$err"
        fi
        ;;
esac
