#!/usr/bin/env bash
# Day zero on the live ISO, once the network is up (README "Day zero"):
#   curl -L github.com/clementnuss/dotfiles/raw/main/install/prep.sh | bash
# Another branch: .../raw/BRANCH/install/prep.sh | BRANCH=BRANCH bash
# Non-destructive: clock, mirrors, install/ into /root/install, disk layout.
# Wiping stays a typed step: creds.sh needs the terminal, which a pipe takes.
# main() wrapper: a download cut short runs nothing.
main() {
  set -euo pipefail
  local tarball=${TARBALL:-https://github.com/clementnuss/dotfiles/archive/refs/heads/${BRANCH:-main}.tar.gz}

  timedatectl set-ntp true
  echo '--- ranking mirrors (~1 min)'
  reflector --country switzerland --country germany --protocol https --latest 20 \
    --sort rate --save /etc/pacman.d/mirrorlist ||
    echo 'reflector failed: keeping the ISO mirrorlist'

  cd /root
  rm -rf install
  curl -fsSL "$tarball" | tar xz --strip-components=1 --wildcards '*/install'  # top dir: dotfiles-<branch>
  cd install

  echo '--- disks: the target must be nvme0n1'
  lsblk -o NAME,SIZE,TYPE,MODEL
  echo '--- layout'
  python3 fit-root.py fw13.json > fw13-fit.json
  archinstall --version

  cat <<'EOF'

Check the layout above, then wipe + install (asks the LUKS and login passwords):
  cd /root/install
  creds=$(./creds.sh)
  archinstall --config fw13-fit.json --creds <(printf '%s' "$creds") --silent
EOF
}
main "$@"
