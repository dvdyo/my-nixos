confirm "Reboot to UEFI" || exit 0
if ! systemctl reboot --firmware-setup; then
    notify_err "systemctl reboot --firmware-setup failed"
    exit 1
fi
