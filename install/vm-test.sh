#!/usr/bin/env bash
# VM proof of fw13.json: unattended archinstall into a throwaway NVMe image
# (UEFI/OVMF), then a real boot of the result. See README "VM proof".
#   vm-test.sh install ISO [WORKDIR]   phase 1: unattended install + checks, powers off
#   vm-test.sh boot [WORKDIR]          phase 2: boot the installed disk, you type (serial console)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
pass=vmtest  # throwaway LUKS + user password, the image is deleted afterwards
ovmf=/usr/share/edk2/x64

phase=${1:?usage: vm-test.sh install ISO [WORKDIR] | boot [WORKDIR]}
if [ "$phase" = install ]; then
  iso=$(realpath "${2:?ISO path}")
  work=${3:-$HOME/Downloads/archiso/vm}
else
  work=${2:-$HOME/Downloads/archiso/vm}
fi
mkdir -p "$work/serve"
cd "$work"

common=(-machine q35,accel=kvm -cpu host -smp 4 -m 4G
  -drive "if=pflash,format=raw,readonly=on,file=$ovmf/OVMF_CODE.4m.fd"
  -drive "if=pflash,format=raw,file=$work/OVMF_VARS.fd"
  -drive "file=$work/disk.img,if=none,id=nvm,format=raw"
  -device nvme,serial=vmtest,drive=nvm
  -nic user,model=virtio-net-pci
  # no GUI (qemu-base has no UI modules): serial console in this terminal, Ctrl-a x quits
  -display none -chardev "stdio,id=con,mux=on,signal=off,logfile=$work/serial-$phase.log"
  -serial chardev:con -mon chardev=con)

if [ "$phase" = install ]; then
  chmod -R u+w serve && rm -rf serve && mkdir serve  # ISO files extract read-only
  rm -f disk.img serial-install.log
  truncate -s 140G disk.img  # sparse: room for root + the 100 GiB /scratch
  cp "$ovmf/OVMF_VARS.4m.fd" OVMF_VARS.fd

  # direct kernel boot: the only way to pass script= without typing at the menu
  bsdtar -xf "$iso" -C serve arch/boot/x86_64/vmlinuz-linux arch/boot/x86_64/initramfs-linux.img 'loader/entries/*'
  uuid=$(grep -ohm1 'archisosearchuuid=[^ ]*' serve/loader/entries/*.conf | head -1)

  # the working copy, laid out like GitHub's tarball, for prep.sh
  tar czf serve/main.tar.gz -C "$here/.." --transform 's|^install|dotfiles-main/install|' install
  cp "$here/prep.sh" serve/
  cp "$here/vm-guest.sh" serve/run.sh

  (cd serve && exec python3 -m http.server --bind 127.0.0.1 8000 >/dev/null 2>&1) &
  srv=$!
  trap 'kill $srv' EXIT

  # 10.0.2.2 = the host's loopback under qemu user networking
  qemu-system-x86_64 "${common[@]}" \
    -drive "file=$iso,media=cdrom,readonly=on" \
    -kernel serve/arch/boot/x86_64/vmlinuz-linux \
    -initrd serve/arch/boot/x86_64/initramfs-linux.img \
    -append "archisobasedir=arch $uuid console=ttyS0,115200 console=tty0 script=http://10.0.2.2:8000/run.sh"
  echo "--- verdict (full log: $work/serial-install.log)"
  grep -a -E '^(CHECK|RESULT)' serial-install.log || { echo "no RESULT line: read the log"; exit 1; }
  grep -aq '^RESULT ok' serial-install.log
else
  echo "LUKS passphrase and cjmnuss password: $pass"
  exec qemu-system-x86_64 "${common[@]}"
fi
