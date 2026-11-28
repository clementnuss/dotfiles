#!/bin/bash
# Lets TRIM through every open LUKS mapping whose disk supports it (the flag is stored in
# the LUKS2 header). Accepted cost: free-block layout visible on the raw disk; contents stay encrypted.
set -euo pipefail

lsblk -nro NAME,TYPE,DISC-MAX,PKNAME | while read -r name type max parent; do
    [ "$type" = crypt ] && [ "$max" = 0B ] || continue
    [ "$(lsblk -dnro DISC-MAX "/dev/$parent")" != 0B ] || continue
    echo "luks: enabling discards on $name (may ask for the LUKS passphrase)"
    sudo cryptsetup refresh --allow-discards --persistent "$name" </dev/tty
done
