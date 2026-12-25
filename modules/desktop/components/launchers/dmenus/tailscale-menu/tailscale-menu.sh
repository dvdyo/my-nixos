MENU=(fuzzel --dmenu --with-nth 2)
APP_NAME="Tailscale Menu"
TAB=$'\t'

notify_err() {
    notify-send -a "$APP_NAME" -u critical "Tailscale" "$1" || true
}

notify_ok() {
    notify-send -a "$APP_NAME" "Tailscale" "$1" || true
}

notify_sensitive() {
    notify-send -a "$APP_NAME" -h int:transient:1 "Tailscale" "$1" || true
}

copy_to_clipboard() {
    printf '%s' "$1" | wl-copy
}

copy_sensitive_to_clipboard() {
    printf '%s' "$1" | wl-copy --sensitive
}

run_ts() {
    local out rc=0
    out=$(tailscale "$@" 2>&1) || rc=$?

    if [ "$rc" -ne 0 ]; then
        case "${out,,}" in
            *"access denied"*|*"--operator"*|*"must be run as root"*|*"permission denied"*)
                local pkexec_bin=""
                if [ -x /run/wrappers/bin/pkexec ]; then
                    pkexec_bin="/run/wrappers/bin/pkexec"
                elif command -v pkexec >/dev/null 2>&1; then
                    pkexec_bin="pkexec"
                fi

                if [ -n "$pkexec_bin" ]; then
                    local ts_bin
                    ts_bin=$(command -v tailscale || printf '%s' tailscale)
                    rc=0
                    out=$("$pkexec_bin" "$ts_bin" "$@" 2>&1) || rc=$?
                fi
                ;;
        esac
    fi

    if [ -n "$out" ]; then
        printf '%s\n' "$out"
    fi
    return "$rc"
}

fetch_status() {
    local err_file out err rc=0
    if ! err_file=$(mktemp); then
        notify_err "Failed to create temporary file"
        return 1
    fi
    out=$(tailscale status --json 2>"$err_file") || rc=$?
    err=$(<"$err_file")
    rm -f "$err_file"

    if [ -n "$out" ] && jq -e 'type == "object" and has("BackendState")' >/dev/null 2>&1 <<<"$out"; then
        printf '%s\n' "$out"
        return 0
    fi

    if [ "$rc" -ne 0 ]; then
        notify_err "Unable to reach tailscaled: ${err:-${out:-exit code $rc}}"
    else
        notify_err "Unexpected response from tailscale status"
    fi
    return 1
}

get_self_ip() {
    local status_json="$1"
    jq -r '
        ((.Self.TailscaleIPs // []) + (.TailscaleIPs // []))
        | ((map(strings | select(contains(":") | not)) | .[0]) // (map(strings) | .[0]) // "")
        | gsub("[\t\r\n]+"; " ")
    ' <<<"$status_json"
}

get_active_exit_node_name() {
    local status_json="$1"
    # shellcheck disable=SC2016
    jq -r '
        ((.Peer // {}) | to_entries | map(.value) | map(select(.ExitNode == true)) | .[0]) as $active
        | if $active != null then
            (($active.HostName // "")
              | if . == "" then (($active.DNSName // "") | sub("\\.$"; "")) else . end
              | if . == "" then
                  (($active.TailscaleIPs // [])
                    | ((map(strings | select(contains(":") | not)) | .[0]) // (map(strings) | .[0]) // ""))
                else . end
              | if . == "" then "Active" else . end)
          elif .ExitNodeStatus != null then
            (((.ExitNodeStatus.TailscaleIPs // []) | (map(strings) | .[0]) // "Active") | split("/") | .[0])
          else
            "None"
          end
        | gsub("[\t\r\n]+"; " ")
    ' <<<"$status_json"
}

get_peer_fields() {
    local status_json="$1" peer_key="$2"
    # shellcheck disable=SC2016
    jq -r --arg key "$peer_key" '
        ((.Peer // {})[$key] // null) as $p
        | if $p == null then
            empty
          else
            (
              (($p.HostName // "") | gsub("[\t\r\n]+"; " ")),
              ((($p.TailscaleIPs // [])
                | ((map(strings | select(contains(":") | not)) | .[0]) // (map(strings) | .[0]) // ""))
                | gsub("[\t\r\n]+"; " ")),
              (($p.DNSName // "") | sub("\\.$"; "") | gsub("[\t\r\n]+"; " ")),
              (if $p.ExitNode == true then "true" else "false" end),
              (if $p.ExitNodeOption == true then "true" else "false" end)
            )
          end
    ' <<<"$status_json"
}

build_main_menu() {
    local status_json="$1" backend_state="$2"

    case "$backend_state" in
        Stopped)
            printf 'connect\t⏻  Connect (tailscale up)\n'
            ;;
        NeedsLogin)
            printf 'login\t󰌆  Needs login (copy auth URL / notify)\n'
            ;;
        NeedsMachineAuth)
            printf 'machine-auth\t󰌆  Needs machine approval (check Tailscale admin console)\n'
            ;;
        Running)
            local self_ip active_exit
            self_ip=$(get_self_ip "$status_json")
            active_exit=$(get_active_exit_node_name "$status_json")

            printf 'disconnect\t⏻  Disconnect (tailscale down)\n'
            if [ -n "$self_ip" ]; then
                printf 'copy-self\t󰩟  Copy own IP (%s)\n' "$self_ip"
            fi
            printf 'exit-node\t󰖂  Exit node: %s\n' "$active_exit"

            # shellcheck disable=SC2016
            jq -r '
                (.Peer // {})
                | to_entries
                | sort_by([
                    (if .value.Online == true then 0 else 1 end),
                    ((.value.HostName // "") | if . == "" then (.value.DNSName // "") else . end | ascii_downcase),
                    .key
                  ])
                | .[]
                | (.key | gsub("[\t\r\n]+"; "")) as $id
                | (if .value.Online == true then "●" else "○" end) as $dot
                | ((.value.HostName // "")
                    | if . == "" then ((.value.DNSName // "") | sub("\\.$"; "")) else . end
                    | if . == "" then "unknown" else . end
                    | gsub("[\t\r\n]+"; " ")) as $host
                | (((.value.TailscaleIPs // [])
                    | ((map(strings | select(contains(":") | not)) | .[0]) // (map(strings) | .[0]) // "no-ip"))
                    | gsub("[\t\r\n]+"; " ")) as $ip
                | ((.value.OS // "") | gsub("[\t\r\n]+"; " ")) as $os
                | (if $os != "" then " [\($os)]" else "" end) as $os_tag
                | (if .value.ExitNode == true then " [exit]"
                   elif .value.ExitNodeOption == true then " [exit-opt]"
                   else "" end) as $exit_tag
                | "peer:\($id)\t\($dot)  \($host)  (\($ip))\($os_tag)\($exit_tag)"
            ' <<<"$status_json"
            ;;
        *)
            printf 'refresh\t󰑐  State: %s (refresh)\n' "$backend_state"
            printf 'connect\t⏻  Connect (tailscale up)\n'
            ;;
    esac
}

exit_node_menu() {
    local status_json="$1"
    local has_active_exit none_dot="●" menu_input peer_rows selection key

    has_active_exit=$(jq -r '
        if (
            ((.Peer // {}) | to_entries | any(.value.ExitNode == true))
            or (.ExitNodeStatus != null)
        ) then "true" else "false" end
    ' <<<"$status_json")

    if [ "$has_active_exit" = "true" ]; then
        none_dot="○"
    fi

    menu_input="none${TAB}${none_dot}  None (disable exit node)"

    # shellcheck disable=SC2016
    peer_rows=$(jq -r '
        (.Peer // {})
        | to_entries
        | map(select(.value.ExitNodeOption == true or .value.ExitNode == true))
        | sort_by([
            (if .value.ExitNode == true then 0 else 1 end),
            (if .value.Online == true then 0 else 1 end),
            ((.value.HostName // "") | if . == "" then (.value.DNSName // "") else . end | ascii_downcase),
            .key
          ])
        | .[]
        | (.key | gsub("[\t\r\n]+"; "")) as $id
        | (if .value.ExitNode == true then "●" else "○" end) as $active_dot
        | (if .value.Online == true then "online" else "offline" end) as $online_state
        | ((.value.HostName // "")
            | if . == "" then ((.value.DNSName // "") | sub("\\.$"; "")) else . end
            | if . == "" then "unknown" else . end
            | gsub("[\t\r\n]+"; " ")) as $host
        | (((.value.TailscaleIPs // [])
            | ((map(strings | select(contains(":") | not)) | .[0]) // (map(strings) | .[0]) // "no-ip"))
            | gsub("[\t\r\n]+"; " ")) as $ip
        | "peer:\($id)\t\($active_dot)  \($host)  (\($ip)) [\($online_state)]"
    ' <<<"$status_json")

    if [ -n "$peer_rows" ]; then
        menu_input+=$'\n'"$peer_rows"
    fi

    if ! selection=$("${MENU[@]}" --prompt "Exit node: " <<<"$menu_input"); then
        return 0
    fi
    if [ -z "$selection" ]; then
        return 0
    fi

    key="${selection%%"$TAB"*}"
    local out
    case "$key" in
        none)
            if out=$(run_ts set --exit-node=); then
                notify_ok "Exit node disabled"
            else
                notify_err "Failed to disable exit node: ${out:-unknown error}"
            fi
            ;;
        peer:*)
            local peer_key="${key#peer:}"
            local host="" ip="" dns=""
            {
                IFS= read -r host || true
                IFS= read -r ip || true
                IFS= read -r dns || true
                IFS= read -r _ || true
                IFS= read -r _ || true
            } < <(get_peer_fields "$status_json" "$peer_key")

            local target="${ip:-${dns:-$host}}"
            local label="${host:-${dns:-$target}}"
            if [ -z "$target" ]; then
                notify_err "Selected peer has no usable IP or hostname"
                return 0
            fi

            if out=$(run_ts set --exit-node="$target"); then
                if [ "$label" != "$target" ]; then
                    notify_ok "Exit node set to $label ($target)"
                else
                    notify_ok "Exit node set to $target"
                fi
            else
                notify_err "Failed to set exit node $label: ${out:-unknown error}"
            fi
            ;;
        *)
            return 0
            ;;
    esac
}

peer_action_menu() {
    local status_json="$1" peer_key="$2"
    local host="" ip="" dns="" is_exit="" is_exit_opt=""
    {
        IFS= read -r host || true
        IFS= read -r ip || true
        IFS= read -r dns || true
        IFS= read -r is_exit || true
        IFS= read -r is_exit_opt || true
    } < <(get_peer_fields "$status_json" "$peer_key")

    if [ -z "$host" ] && [ -z "$ip" ] && [ -z "$dns" ]; then
        notify_err "Peer not found in Tailscale status"
        return 0
    fi

    local label="${host:-${dns:-$ip}}"
    local -a rows=()
    if [ -n "$ip" ]; then
        rows+=("copy-ip${TAB}󰩟  Copy IP ($ip)")
    fi
    if [ -n "$dns" ]; then
        rows+=("copy-dns${TAB}󰖟  Copy DNS name ($dns)")
    fi
    if [ "$is_exit" = "true" ]; then
        rows+=("disable-exit${TAB}󰖂  Disable exit node")
    elif [ "$is_exit_opt" = "true" ]; then
        rows+=("enable-exit${TAB}󰖂  Use as exit node")
    fi

    if [ "${#rows[@]}" -eq 0 ]; then
        notify_err "No actions available for $label"
        return 0
    fi

    local menu_input selection key out
    menu_input=$(printf '%s\n' "${rows[@]}")

    if ! selection=$("${MENU[@]}" --prompt "$label: " <<<"$menu_input"); then
        return 0
    fi
    if [ -z "$selection" ]; then
        return 0
    fi

    key="${selection%%"$TAB"*}"
    case "$key" in
        copy-ip)
            if copy_to_clipboard "$ip"; then
                notify_ok "Copied IP: $ip"
            else
                notify_err "Failed to copy IP to clipboard"
            fi
            ;;
        copy-dns)
            if copy_to_clipboard "$dns"; then
                notify_ok "Copied DNS name: $dns"
            else
                notify_err "Failed to copy DNS name to clipboard"
            fi
            ;;
        disable-exit)
            if out=$(run_ts set --exit-node=); then
                notify_ok "Exit node disabled"
            else
                notify_err "Failed to disable exit node: ${out:-unknown error}"
            fi
            ;;
        enable-exit)
            local target="${ip:-${dns:-$host}}"
            if [ -z "$target" ]; then
                notify_err "No address available for exit node"
            elif out=$(run_ts set --exit-node="$target"); then
                if [ "$label" != "$target" ]; then
                    notify_ok "Exit node set to $label ($target)"
                else
                    notify_ok "Exit node set to $target"
                fi
            else
                notify_err "Failed to set exit node $label: ${out:-unknown error}"
            fi
            ;;
        *)
            return 0
            ;;
    esac
}

while true; do
    status_json=$(fetch_status) || exit 1
    backend_state=$(jq -r '(.BackendState // "") | if . == "" then "Unknown" else . end' <<<"$status_json")

    menu_input=$(build_main_menu "$status_json" "$backend_state")
    if [ -z "$menu_input" ]; then
        notify_err "No menu entries available (state: $backend_state)"
        exit 1
    fi

    if [ "$backend_state" = "Running" ]; then
        prompt="Tailscale: "
    else
        prompt="Tailscale ($backend_state): "
    fi

    if ! selection=$("${MENU[@]}" --prompt "$prompt" <<<"$menu_input"); then
        exit 0
    fi
    if [ -z "$selection" ]; then
        exit 0
    fi

    key="${selection%%"$TAB"*}"
    case "$key" in
        connect)
            if out=$(run_ts up); then
                notify_ok "Connected to Tailscale"
            else
                notify_err "Connect failed: ${out:-unknown error}"
            fi
            ;;
        disconnect)
            if out=$(run_ts down); then
                notify_ok "Disconnected from Tailscale"
            else
                notify_err "Disconnect failed: ${out:-unknown error}"
            fi
            ;;
        login)
            auth_url=$(jq -r '.AuthURL // ""' <<<"$status_json")
            if [ -n "$auth_url" ]; then
                if copy_sensitive_to_clipboard "$auth_url"; then
                    notify_sensitive "Auth URL copied to clipboard (sensitive)"
                else
                    notify_err "Failed to copy auth URL to clipboard"
                fi
            else
                notify_ok "Run 'sudo tailscale up' in a terminal to authenticate"
            fi
            ;;
        machine-auth)
            auth_url=$(jq -r '.AuthURL // ""' <<<"$status_json")
            if [ -n "$auth_url" ]; then
                if copy_sensitive_to_clipboard "$auth_url"; then
                    notify_sensitive "Machine requires approval. Auth URL copied to clipboard (sensitive)"
                else
                    notify_err "Machine requires approval. Failed to copy auth URL"
                fi
            else
                notify_ok "Machine requires approval in the Tailscale admin console"
            fi
            ;;
        copy-self)
            self_ip=$(get_self_ip "$status_json")
            if [ -n "$self_ip" ]; then
                if copy_to_clipboard "$self_ip"; then
                    notify_ok "Copied own IP: $self_ip"
                else
                    notify_err "Failed to copy own IP to clipboard"
                fi
            else
                notify_err "No Tailscale IP found for this device"
            fi
            ;;
        exit-node)
            exit_node_menu "$status_json"
            ;;
        peer:*)
            peer_action_menu "$status_json" "${key#peer:}"
            ;;
        refresh)
            : # redraw menu with fresh status
            ;;
        *)
            : # unrecognized entry, redraw menu
            ;;
    esac
done
