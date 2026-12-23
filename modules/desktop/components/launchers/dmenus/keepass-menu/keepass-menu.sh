PW_MENU=(fuzzel --dmenu --lines=0 --width=70)
LIST_MENU=(fuzzel --dmenu --width=50)
ACTION_MENU=(fuzzel --dmenu --lines=6 --width=50)

notify_info() {
    notify-send "KeePass Menu" "$1" || true
}

notify_err() {
    notify-send -u critical "KeePass Menu" "$1" || true
}

cleanup() {
    unset -v password secret user totp entries
    if [ -n "${errfile:-}" ]; then
        rm -f "$errfile"
    fi
}
trap cleanup EXIT

fetch_user() {
    if ! user=$(printf '%s\n' "$password" | keepassxc-cli show -s -q -a UserName -- "$DB" "$entry" 2>"$errfile"); then
        notify_err "Failed to retrieve username for '$entry': $(cat "$errfile")"
        exit 1
    fi
    if [ -z "$user" ]; then
        notify_err "Entry '$entry' has no username"
        exit 1
    fi
}

fetch_secret() {
    if ! secret=$(printf '%s\n' "$password" | keepassxc-cli show -s -q -a Password -- "$DB" "$entry" 2>"$errfile"); then
        notify_err "Failed to retrieve password for '$entry': $(cat "$errfile")"
        exit 1
    fi
    if [ -z "$secret" ]; then
        notify_err "Entry '$entry' has no password"
        exit 1
    fi
}

fetch_totp() {
    local err_msg=""
    if ! totp=$(printf '%s\n' "$password" | keepassxc-cli show -q -t -- "$DB" "$entry" 2>"$errfile"); then
        err_msg=$(cat "$errfile")
        if [ -n "$err_msg" ]; then
            notify_err "Failed to retrieve TOTP for '$entry': $err_msg"
        else
            notify_err "Entry '$entry' has no TOTP configured"
        fi
        exit 1
    fi
    totp=$(printf '%s\n' "$totp" | awk '
        /^TOTP:[[:space:]]*/ {
            sub(/^TOTP:[[:space:]]*/, "")
            sub(/[[:space:]]+$/, "")
            if ($0 != "") {
                code = $0
                found = 1
            }
            next
        }
        /^[[:space:]]*$/ { next }
        {
            nonempty++
            line = $0
        }
        END {
            if (found) {
                print code
            } else if (nonempty == 1 && line ~ /^[[:space:]]*[[:alnum:]]+[[:space:]]*$/) {
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
                print line
            }
        }
    ')
    if [ -z "$totp" ]; then
        notify_err "Entry '$entry' has no TOTP configured"
        exit 1
    fi
}

type_text() {
    if ! printf '%s' "$1" | wtype -; then
        notify_err "wtype failed to type $2"
        exit 1
    fi
}

scrub_cliphist() {
    local target="$1"
    local -a items=()
    local item=""
    local decoded=""
    local count=0

    command -v cliphist >/dev/null 2>&1 || return 0
    sleep 0.5
    mapfile -t items < <(cliphist list 2>/dev/null || true)
    for item in "${items[@]}"; do
        if [ -z "$item" ]; then
            continue
        fi
        decoded=$(printf '%s\n' "$item" | cliphist decode 2>/dev/null || true)
        if [[ "$decoded" == "$target" ]]; then
            printf '%s\n' "$item" | cliphist delete >/dev/null 2>&1 || true
        fi
        count=$((count + 1))
        if [ "$count" -ge 5 ]; then
            break
        fi
    done
}

copy_sensitive() {
    local val="$1" label="$2" timeout="$3"
    local used_sensitive=0

    if printf '%s' "$val" | wl-copy --sensitive 2>/dev/null; then
        used_sensitive=1
    elif ! printf '%s' "$val" | wl-copy; then
        notify_err "wl-copy failed to copy $label"
        exit 1
    fi

    notify_info "Copied $label for $entry (clears in ${timeout}s)"
    unset -v password entries user secret totp
    (
        if [ "$used_sensitive" -eq 0 ]; then
            scrub_cliphist "$val"
        fi
        sleep "$timeout"
        if [[ "$(wl-paste --no-newline 2>/dev/null || true)" == "$val" ]]; then
            wl-copy --clear || true
        fi
    ) </dev/null >/dev/null 2>&1 &
}

if [ ! -f "$DB" ]; then
    notify_err "Database not found: $DB"
    exit 1
fi

errfile=$(mktemp)
password=""
entries=""
user=""
secret=""
totp=""

attempt=1
while [ "$attempt" -le "$MAX_ATTEMPTS" ]; do
    if ! password=$("${PW_MENU[@]}" --password --prompt "Master password ($attempt/$MAX_ATTEMPTS): " < /dev/null); then
        exit 0
    fi
    if [ -z "$password" ]; then
        exit 0
    fi

    if entries=$(printf '%s\n' "$password" | keepassxc-cli ls -q -R -f -- "$DB" 2>"$errfile"); then
        break
    fi

    if [ "$attempt" -eq "$MAX_ATTEMPTS" ]; then
        notify_err "Failed to unlock database after $MAX_ATTEMPTS attempts: $(cat "$errfile")"
        exit 1
    fi
    attempt=$((attempt + 1))
done

entries=$(printf '%s\n' "$entries" | grep -Ev '(^$|/$|^Recycle Bin/|/Recycle Bin/)' || true)

if [ -z "$entries" ]; then
    notify_err "Database opened but no entries found"
    exit 1
fi

if ! entry=$(printf '%s\n' "$entries" | "${LIST_MENU[@]}" --prompt "Entry: "); then
    exit 0
fi
if [ -z "$entry" ]; then
    exit 0
fi

if ! action=$(
    printf '%s\n' \
        "Autotype (user + pass)" \
        "Type password" \
        "Type username" \
        "Type TOTP" \
        "Copy password (15s)" \
        "Copy TOTP (30s)" |
        "${ACTION_MENU[@]}" --prompt "$entry: "
); then
    exit 0
fi
if [ -z "$action" ]; then
    exit 0
fi

case "$action" in
    "Autotype (user + pass)")
        fetch_user
        fetch_secret
        sleep 0.3
        type_text "$user" "username"
        if ! wtype -k Tab; then
            notify_err "wtype failed to press Tab"
            exit 1
        fi
        type_text "$secret" "password"
        ;;
    "Type password")
        fetch_secret
        sleep 0.3
        type_text "$secret" "password"
        ;;
    "Type username")
        fetch_user
        sleep 0.3
        type_text "$user" "username"
        ;;
    "Type TOTP")
        fetch_totp
        sleep 0.3
        type_text "$totp" "TOTP"
        ;;
    "Copy password (15s)")
        fetch_secret
        copy_sensitive "$secret" "password" 15
        ;;
    "Copy TOTP (30s)")
        fetch_totp
        copy_sensitive "$totp" "TOTP" 30
        ;;
    *)
        notify_err "Unknown action: $action"
        exit 1
        ;;
esac
