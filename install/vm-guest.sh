#!/bin/bash
# Runs inside the live ISO (archiso script= hook), driven by vm-test.sh.
# Output goes to the serial log; CHECK/RESULT lines are the verdict.
exec > >(tee /dev/ttyS0) 2>&1
set -x

check() { if eval "$2"; then echo "CHECK ok   $1"; else echo "CHECK FAIL $1"; fails=1; fi; }
fails=0

# the day-zero path: prep.sh as piped from GitHub, but fed the working copy
curl -fsS http://10.0.2.2:8000/prep.sh | TARBALL=http://10.0.2.2:8000/main.tar.gz bash ||
  { echo "CHECK FAIL prep.sh"; echo "RESULT fail"; poweroff; exit 1; }
cd /root/install

# creds.sh answers piped in instead of typed, never on disk
set +x
creds=$(printf 'vmtest\n%.0s' 1 2 3 4 | bash creds.sh)
set -x
if archinstall --config fw13-fit.json --creds <(printf '%s' "$creds") --silent; then
  echo "CHECK ok   archinstall exit 0"
else
  echo "CHECK FAIL archinstall exit $?"; tail -50 /var/log/archinstall/install.log
  echo "RESULT fail"; poweroff; exit 1
fi

# the README's first-boot checks, run against the still-open target
m=/mnt
if ! mountpoint -q $m; then  # archinstall unmounted: open it the recovery-recipe way
  printf vmtest | cryptsetup open /dev/nvme0n1p2 root -
  mount -o subvol=@ /dev/mapper/root $m && mount /dev/nvme0n1p1 $m/boot
fi
set +x
check "LUKS2"            "cryptsetup luksDump /dev/nvme0n1p2 | grep -q 'Version:.*2'"
check "PBKDF argon2id"   "cryptsetup luksDump /dev/nvme0n1p2 | grep -q 'PBKDF:.*argon2id'"
check "HOOKS: encrypt, no systemd/sd-*" \
  "grep '^HOOKS' $m/etc/mkinitcpio.conf | grep -qw encrypt && ! grep '^HOOKS' $m/etc/mkinitcpio.conf | grep -qE '\b(systemd|sd-[a-z]+)\b'"
check "ESP: no group/other access" 'o=$(grep -E "\s/boot\s" $m/etc/fstab); echo "$o" | grep -qE "umask=0?[0-7]77\b" || { echo "$o" | grep -qE "fmask=0?[0-7]77\b" && echo "$o" | grep -qE "dmask=0?[0-7]77\b"; }'
check "/ subvol=@"       "grep -E '\s/\s' $m/etc/fstab | grep -q 'subvol=/\?@[,[:space:]]'"
check "/home subvol=@home" "grep -E '\s/home\s' $m/etc/fstab | grep -q 'subvol=/\?@home'"
check "noatime + zstd:1" "grep -E '\s/\s' $m/etc/fstab | grep -q noatime && grep -E '\s/\s' $m/etc/fstab | grep -q 'compress=zstd:1'"
check "boot entry: cryptdevice + subvol=@" \
  "cat $m/boot/loader/entries/*.conf | grep -q 'cryptdevice=' && cat $m/boot/loader/entries/*.conf | grep -q 'rootflags=subvol=@'"
check "no swap configured" "! grep -qw swap $m/etc/fstab && ! ls $m/etc/systemd/zram-generator.conf 2>/dev/null"
check "user shell zsh"   "grep -q '^cjmnuss:.*:/usr/bin/zsh$\|^cjmnuss:.*:/bin/zsh$' $m/etc/passwd"
check "console font ter-128b" "grep -qx 'FONT=ter-128b' $m/etc/vconsole.conf"
check "hostname"         "grep -qx fw13-cjmn $m/etc/hostname"
check "NetworkManager enabled" "ls $m/etc/systemd/system/multi-user.target.wants/ | grep -q NetworkManager"
check "/scratch: LUKS2 on p3" '[ "$(blkid -o value -s TYPE /dev/nvme0n1p3)" = crypto_LUKS ] && cryptsetup luksDump /dev/nvme0n1p3 | grep -q "^Version:\s*2"'
check "/scratch: no-workqueue flags persisted" 'cryptsetup luksDump /dev/nvme0n1p3 | grep "^Flags:" | grep -q no-read-workqueue'
check "/scratch: keyfile is the only key slot" '[ "$(cryptsetup luksDump /dev/nvme0n1p3 | grep -cE "^\s+[0-9]+: luks2")" = 1 ] && cryptsetup luksDump /dev/nvme0n1p3 | grep -qE "^\s+1: luks2"'
check "/scratch: crypttab keyfile, 0400" 'grep -q "^ainstnvme0n1p3 UUID=.* /etc/cryptsetup-keys.d/ainstnvme0n1p3.key luks" $m/etc/crypttab && [ "$(stat -c %a $m/etc/cryptsetup-keys.d/ainstnvme0n1p3.key)" = 400 ]'
check "/scratch in fstab, noatime" 'grep -E "\s/scratch\s" $m/etc/fstab | grep -q noatime'
check "/scratch: keyfile opens it, ext4 owned by uid 1000" '[ -e /dev/mapper/ainstnvme0n1p3 ] || cryptsetup open --key-file $m/etc/cryptsetup-keys.d/ainstnvme0n1p3.key /dev/nvme0n1p3 ainstnvme0n1p3; mkdir -p /tmp/s && mount /dev/mapper/ainstnvme0n1p3 /tmp/s && [ "$(stat -c %u /tmp/s)" = 1000 ]; r=$?; umount /tmp/s 2>/dev/null; [ $r = 0 ]'
check "root locked"      "grep -q '^root:[!*]' $m/etc/shadow"

echo "--- evidence"
grep '^HOOKS' $m/etc/mkinitcpio.conf; cat $m/etc/fstab $m/etc/crypttab; cat $m/boot/loader/entries/*.conf
grep '^cjmnuss:' $m/etc/passwd
[ $fails = 0 ] && echo "RESULT ok" || echo "RESULT fail"
# VM only, after the checks: LUKS prompt + login on the serial console for phase 2
sed -i '/^options/ s/$/ console=ttyS0,115200/' $m/boot/loader/entries/*.conf
umount -R $m 2>/dev/null; cryptsetup close root 2>/dev/null
poweroff
