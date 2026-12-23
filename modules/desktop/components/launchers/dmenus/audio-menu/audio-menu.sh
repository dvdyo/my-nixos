MENU=(fuzzel --dmenu --with-nth 2)

notify_info() {
    notify-send -a "Audio Menu" -- "$1" "$2" || true
}

notify_err() {
    notify-send -a "Audio Menu" -u critical -- "Audio Menu" "$1" || true
}

get_default_id() {
    local target="$1"
    local info
    info=$(wpctl inspect "$target" 2>/dev/null || true)
    awk 'NR==1 && $1 == "id" { gsub(/,/, "", $2); if ($2 ~ /^[0-9]+$/) print $2 }' <<< "$info"
}

is_muted() {
    local target="$1"
    local vol
    vol=$(wpctl get-volume "$target" 2>/dev/null || true)
    [[ "$vol" == *"[MUTED]"* ]]
}

strip_marker() {
    local text="$1"
    case "$text" in
        "●  "*) printf '%s\n' "${text#●  }" ;;
        "○  "*) printf '%s\n' "${text#○  }" ;;
        *)      printf '%s\n' "$text" ;;
    esac
}

list_nodes() {
    local dump="$1"
    local media_class="$2"
    local prefix="$3"
    local default_id="$4"

    jq -r \
        --arg target_class "$media_class" \
        --arg key_prefix "$prefix" \
        --arg active_id "$default_id" \
        '
        [
          .[]
          | select(.type == "PipeWire:Interface:Node" and .id != null)
          | (.info.props // {}) as $props
          | ($props["media.class"] // "" | tostring) as $mc
          | ($props["node.name"] // "" | tostring) as $name
          | select($mc == $target_class)
          | select(($name | endswith(".monitor")) | not)
          | select(($mc | ascii_downcase | contains("monitor")) | not)
          | (.id | tostring) as $id
          | (
              (
                [
                  $props["node.description"],
                  $props["node.nick"],
                  $props["node.name"]
                ]
                | map(select(type == "string" and length > 0))
                | .[0]
              ) // ("Node " + $id)
              | gsub("[\t\r\n]"; " ")
            ) as $desc
          | {
              id: $id,
              desc: $desc,
              active: ($id == $active_id)
            }
        ]
        | sort_by([(if .active then 0 else 1 end), (.desc | ascii_downcase)])
        | .[]
        | (if .active then "●" else "○" end) as $marker
        | "\($key_prefix):\(.id)\t\($marker)  \(.desc)"
        ' <<< "$dump"
}

build_output_menu() {
    local sinks="$1"
    printf '%s\n' "$sinks"
    if is_muted @DEFAULT_AUDIO_SINK@; then
        printf 'toggle-mute\t󰕾  Unmute output\n'
    else
        printf 'toggle-mute\t󰖁  Mute output\n'
    fi
    printf 'inputs\t  Switch microphone (input)...\n'
}

build_input_menu() {
    local sources="$1"
    printf '%s\n' "$sources"
    if is_muted @DEFAULT_AUDIO_SOURCE@; then
        printf 'toggle-mic-mute\t  Unmute microphone\n'
    else
        printf 'toggle-mic-mute\t  Mute microphone\n'
    fi
}

input_menu() {
    local dump="$1"
    local default_source_id sources selection key label id desc err

    default_source_id=$(get_default_id @DEFAULT_AUDIO_SOURCE@)
    if ! sources=$(list_nodes "$dump" "Audio/Source" "source" "$default_source_id"); then
        notify_err "Failed to parse PipeWire audio inputs"
        return 0
    fi

    if [ -z "$sources" ]; then
        notify_err "No audio input devices found"
        return 0
    fi

    if ! selection=$(build_input_menu "$sources" | "${MENU[@]}" --prompt "Audio Input: "); then
        return 0
    fi
    if [ -z "$selection" ]; then
        return 0
    fi

    key=""
    label=""
    IFS=$'\t' read -r key label <<< "$selection" || true

    case "$key" in
        source:*)
            id="${key#source:}"
            desc=$(strip_marker "$label")
            if [[ ! "$id" =~ ^[0-9]+$ ]]; then
                notify_err "Invalid audio input ID: $id"
                exit 1
            fi
            if ! err=$(wpctl set-default "$id" 2>&1); then
                notify_err "Failed to switch audio input to $desc${err:+: $err}"
                exit 1
            fi
            notify_info "Audio input" "Switched to $desc"
            exit 0
            ;;
        toggle-mic-mute)
            if ! err=$(wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle 2>&1); then
                notify_err "Failed to toggle microphone mute${err:+: $err}"
                exit 1
            fi
            if is_muted @DEFAULT_AUDIO_SOURCE@; then
                notify_info "Audio input" "Muted"
            else
                notify_info "Audio input" "Unmuted"
            fi
            exit 0
            ;;
        *)
            return 0
            ;;
    esac
}

if ! dump=$(pw-dump 2>/dev/null); then
    notify_err "Failed to query PipeWire (pw-dump)"
    exit 1
fi
if [ -z "$dump" ]; then
    notify_err "PipeWire returned no audio state"
    exit 1
fi

while true; do
    default_sink_id=$(get_default_id @DEFAULT_AUDIO_SINK@)
    if ! sinks=$(list_nodes "$dump" "Audio/Sink" "sink" "$default_sink_id"); then
        notify_err "Failed to parse PipeWire audio outputs"
        exit 1
    fi

    if [ -z "$sinks" ]; then
        notify_err "No audio output devices found"
        exit 1
    fi

    if ! selection=$(build_output_menu "$sinks" | "${MENU[@]}" --prompt "Audio Output: "); then
        exit 0
    fi
    if [ -z "$selection" ]; then
        exit 0
    fi

    key=""
    label=""
    IFS=$'\t' read -r key label <<< "$selection" || true

    case "$key" in
        sink:*)
            id="${key#sink:}"
            desc=$(strip_marker "$label")
            if [[ ! "$id" =~ ^[0-9]+$ ]]; then
                notify_err "Invalid audio output ID: $id"
                exit 1
            fi
            if ! err=$(wpctl set-default "$id" 2>&1); then
                notify_err "Failed to switch audio output to $desc${err:+: $err}"
                exit 1
            fi
            notify_info "Audio output" "Switched to $desc"
            exit 0
            ;;
        toggle-mute)
            if ! err=$(wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle 2>&1); then
                notify_err "Failed to toggle output mute${err:+: $err}"
                exit 1
            fi
            if is_muted @DEFAULT_AUDIO_SINK@; then
                notify_info "Audio output" "Muted"
            else
                notify_info "Audio output" "Unmuted"
            fi
            exit 0
            ;;
        inputs)
            input_menu "$dump"
            ;;
        *)
            exit 0
            ;;
    esac
done
