confirm "Log out" || exit 0
if ! niri msg action quit --skip-confirmation; then
    notify_err "niri quit failed"
    exit 1
fi
