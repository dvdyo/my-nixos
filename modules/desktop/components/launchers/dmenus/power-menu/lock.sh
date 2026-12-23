if ! gtklock -d; then
    notify-send -u critical "Power menu" "gtklock failed" || true
    exit 1
fi
