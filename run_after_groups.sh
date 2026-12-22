#!/bin/bash
# Converges the user's supplementary groups on every apply; sudo only on drift.
# input + uinput: kanata reads the keyboard and writes /dev/uinput (.root/etc/udev/rules.d/99-input.rules).
set -euo pipefail

want=(input uinput)

if ! getent group uinput >/dev/null; then
    sudo groupadd --system uinput
    # the udev rule named a group that didn't exist yet: re-apply it to /dev/uinput
    sudo udevadm trigger --sysname-match=uinput
fi

missing=()
for g in "${want[@]}"; do
    # id reads the group database, not this session's (stale until re-login) groups
    id -nG "$USER" | tr ' ' '\n' | grep -qx "$g" || missing+=("$g")
done
[ ${#missing[@]} -eq 0 ] && exit 0

sudo usermod -aG "$(IFS=,; echo "${missing[*]}")" "$USER"
echo "groups: added $USER to ${missing[*]}; takes effect after a reboot (kanata needs it)" >&2
