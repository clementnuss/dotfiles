# fw13 bare-metal install (archinstall)

The manual runbook from install run #1 (LUKS2/btrfs laptop, proven, gotchas
baked in) expressed as **archinstall data**. Scope: bare metal → reboot into
a login shell. `BRIDGE.md` takes over from there. This file supersedes the
stored runbook note; the recovery recipe at the bottom stays manual by design.

**Status: modeled on archinstall's shipped `examples/config-sample.json`.**
Run the VM proof below with the ISO the USB will carry before any real disk
is wiped. It settles the open questions listed at the bottom. `fw13.json`
contains no secrets: credentials never enter this repo.

## Reinstall, start to finish

1. Get and verify a fresh ISO (section below).
2. VM proof with that ISO (section below). Fix `fw13.json` until it says
   `RESULT ok`, and record what changed under "archinstall 4.5 schema".
3. Write the same ISO to the USB stick. Commit + push `install/`: day zero
   downloads it from GitHub.
4. Day zero on the real machine (below), then `BRIDGE.md`.

## ISO: download + verify

Each download goes into its own directory:
```sh
mkdir -p ~/Downloads/archiso && cd ~/Downloads/archiso
v=$(curl -fsS https://geo.mirror.pkgbuild.com/iso/latest/sha256sums.txt | grep -om1 'archlinux-[0-9.]*-x86_64.iso')
curl -fO https://geo.mirror.pkgbuild.com/iso/latest/sha256sums.txt
curl -fO "https://geo.mirror.pkgbuild.com/iso/latest/$v"
curl -fO "https://geo.mirror.pkgbuild.com/iso/latest/$v.sig"
grep " $v\$" sha256sums.txt | sha256sum -c
export GNUPGHOME=$(mktemp -d)
gpg --auto-key-locate clear,wkd --locate-external-key pierre@archlinux.org
gpg --verify "$v.sig" "$v"
```
Expect `Good signature from "Pierre Schmitz"` with primary fingerprint
`3E80 CA1A 8B89 F69C BA57 D98A 76A5 EF90 5444 9A5C` (cross-check on
archlinux.org/download). The throwaway `GNUPGHOME` keeps the key out of your
keyring. The sha256 alone only proves the mirror served what it lists.
Verified 2026-12-18 for `archlinux-2026.12.01-x86_64.iso`.

USB: `lsblk` to find the stick, then
`sudo dd if="$v" of=/dev/sdX bs=4M conv=fsync oflag=direct status=progress`
(the whole device, not a partition).

## VM proof (`vm-test.sh`)

Needs qemu + edk2-ovmf + KVM, all present on fw13. The VM gets a 20G sparse
NVMe image, so the config's `/dev/nvme0n1` matches as-is. Throwaway
password for everything: `vmtest`. Work files land in
`~/Downloads/archiso/vm/` (delete the dir afterwards, ~5G after a run).

```sh
~/.local/share/chezmoi/install/vm-test.sh install ~/Downloads/archiso/archlinux-<version>-x86_64.iso
```
Phase 1, unattended: boots the ISO kernel directly with archiso's
`script=` hook pointing at `vm-guest.sh`, served from the host over HTTP
(`10.0.2.2:8000` in the guest). The guest runs the day-zero steps
(`prep.sh` fed a tarball of the working copy instead of GitHub's,
`creds.sh` with the answers piped in, `archinstall … --creds <(…) --silent`),
then the first-boot checks below against the installed target, prints
`CHECK ok|FAIL …` lines and powers off. No window: qemu-base has no UI
modules, so the serial console streams into the terminal (`Ctrl-a x` quits
qemu) and is saved to `serial-install.log`. The script prints the verdict
at the end.

```sh
~/.local/share/chezmoi/install/vm-test.sh boot
```
Phase 2, by hand, same terminal: boots the installed disk through its own
systemd-boot. Phase 1 added `console=ttyS0` to the VM disk's boot entry
(VM only, after the checks), so the LUKS prompt shows up here: type
`vmtest`, then log in as `cjmnuss`. This proves the HOOKS and the boot entry
for real; phase 1 could only read them. `sudo poweroff` or `Ctrl-a x` ends it.
Optionally run `BRIDGE.md` steps 1–4 inside it as a dry run of the bridge.

## What each runbook step became

| runbook step | archinstall key |
|---|---|
| `sgdisk` ESP 1G + cryptroot | `disk_config` manual partitioning; ESP flags `boot` + `esp`; root sized by `fit-root.py` |
| (new) 100 GiB `/scratch` at the disk's end | third partition, its own LUKS2 (keyfile on root, see below), ext4 `noatime`, `chown` via `custom_commands` |
| `luksFormat --type luks2 --pbkdf argon2id` | `disk_config.disk_encryption` on the root partition's `obj_id` + creds `encryption_password` (argon2id is cryptsetup's LUKS2 default — verify at VM). Mapper name is `root`, not run #1's `cryptroot` |
| btrfs `@`+`@home` only, `zstd:1`, `noatime` | `btrfs` subvolume list + `mount_options` |
| no swap at install time | `swap.enabled: false` (zram comes with the first `chezmoi apply`, `.root/`) |
| pacstrap + CPU-vendor line | `packages` |
| genfstab + `umask=0077` (gotcha #2) | ESP `mount_options` — declarative |
| chroot locale/timezone/hostname/vconsole | `locale_config`, `timezone`, `hostname` |
| mkinitcpio HOOKS (gotcha #1) | archinstall generates them — verify, never author |
| bootctl + heredoc entry (gotcha #3) | `bootloader_config` Systemd-boot — no heredoc to quote wrong |
| useradd -m -G wheel -s /bin/zsh | `--creds` file: `users: [{sudo: true, …}]`; shell via `custom_commands` (`chsh`), 4.5 never sets one |
| systemctl enable NetworkManager | `network_config` `nm` |

## Day zero

0. **Pre-flight**: backups current + restore smoke-test passed (a backup
   never restored is not a backup). USB with the ISO; `install/` pushed.
   `lsblk` — verify `/dev/nvme0n1`; never assume.
1. **Network** (manual by design): `iwctl --passphrase "…" station wlan0
   connect "SSID"` or ethernet.
2. **Prep** (non-destructive):
   ```sh
   curl -L github.com/clementnuss/dotfiles/raw/main/install/prep.sh | bash
   ```
   `prep.sh`:
   - turns on NTP;
   - ranks mirrors (`reflector`, CH + DE; archinstall inherits the ISO
     mirrorlist, so `mirror_config` is deliberately absent and no stale URL
     list lives in this file);
   - downloads `install/` from `main` into `/root/install` (GitHub's tarball,
     no git, no credential). Only **pushed `main`** counts: a pushed branch
     isn't seen (2026-12-18: `fit-root.py` missing, the work sat on
     `laptop-install`). For a branch, swap `main` in the URL and pipe into
     `BRANCH=<branch> bash`;
   - shows `lsblk`: check that the target is `nvme0n1`;
   - runs `fit-root.py`: archinstall 4.5 has no "rest of the disk", every
     size must be exact. The partition with size 0 (root) gets what the ESP
     and `/scratch` leave. Check its lines: each partition's start/size, the
     sector size, the last partition ending 1 MiB before the disk end.

   It ends by printing step 3. That step stays typed: `creds.sh` needs the
   terminal, and in `curl | bash` the pipe holds stdin.
3. **Type the secrets, then install** (wipes `/dev/nvme0n1`):
   ```sh
   cd /root/install
   creds=$(./creds.sh)
   archinstall --config fw13-fit.json --creds <(printf '%s' "$creds") --silent
   ```
   `creds.sh` asks for the LUKS passphrase and the `cjmnuss` login password,
   each twice, without echo, and prints archinstall's creds JSON (login
   password as a SHA-512 crypt hash). It only lives in that shell variable:
   no file to shred, nothing in `ps`. No root password: root stays locked.
   **US keymap**: the live ISO and the LUKS prompt both type US, so a
   passphrase typed here is typed the same way at boot. Logs land in
   `/var/log/archinstall` (on the ISO and partially on the installed system).
4. `reboot` → pull the USB. Expect the busybox LUKS prompt right after
   kernel messages → hostname login → shell.

## First-boot verification (the old "eyeball it" step, kept)

- `cryptsetup luksDump /dev/nvme0n1p2` → LUKS2, PBKDF **argon2id**
- `grep ^HOOKS /etc/mkinitcpio.conf` → base udev … **encrypt** … and NO
  `systemd`/`sd-*` (run #1's trap: a hybrid set silently skips the unlock →
  90s start-job timeout)
- `/etc/fstab`: ESP line denies group/other (genfstab writes `umask=0077`
  back as `fmask=0177,dmask=0077`: files 0600, dirs 0700); `/` and `/home` have
  `subvol=@`/`subvol=@home`, `noatime`, `compress=zstd:1`
- `/boot/loader/entries/*.conf`: `cryptdevice=PARTUUID=<p2>:root` (or
  `UUID=`), `rootflags=subvol=@`
- TRIM through LUKS is **not** set by archinstall: the first `chezmoi apply`
  (`run_after_luks-discards.sh`) sets the persistent LUKS2 `allow-discards`
  flag. Verify: `lsblk --discard` → the crypt row's DISC-MAX is non-zero
  (`0B` = fstrim silently skips `/` and `/home`). Accepted cost: the
  free-block layout is visible on the raw disk. archinstall also leaves
  `fstrim.timer` off on btrfs (its issue #1837); `units.yaml` enables it
- `/scratch`: `lsblk -f` shows p3 as crypto_LUKS → ext4, mounted without a
  second prompt, owned by `cjmnuss`
- `swapon --show` empty: no swap until the first `chezmoi apply` installs
  the zram config from `.root/` (half of RAM, zstd)
- `getent passwd cjmnuss` ends in `/usr/bin/zsh` (from `custom_commands`)
- Then follow `BRIDGE.md`

## Per-machine copies

`fw13.json` IS the parameters block. New machine: copy the file, edit
`device`, `hostname`, `packages` (CPU-vendor line: AMD = the list as-is;
Intel = `intel-ucode mesa vulkan-intel intel-media-vaapi`; other = stop and
think). The `obj_id`s can stay — they're internal references between
`disk_config` and `disk_encryption`, not real partition UUIDs.

## Recovery recipe (stays manual — it's for broken systems)

ISO → `cryptsetup open /dev/nvme0n1p2 root` → mount
`-o subvol=@ /dev/mapper/root /mnt` (+ `subvol=@home` → `/mnt/home`,
`p1` → `/mnt/boot`) → `arch-chroot /mnt`. Cmdline-only fixes (typo in the
boot entry) need no `mkinitcpio -P`; HOOKS changes do.

## `/scratch`: the load-test partition

100 GiB ext4 at the end of the disk, mounted at `/scratch`, for load tests and
the Windows VM: no btrfs CoW, no snapper, no fuse-overlayfs. Raw-device
benchmarks: `sudo umount /scratch`, then use `/dev/mapper/ainstnvme0n1p3`
(`mkfs.ext4` it again after).

- **Encrypted, with its own LUKS2.** archinstall encrypts every partition
  listed in `disk_encryption.partitions`; a non-root one gets a random
  keyfile on the encrypted root (`/etc/cryptsetup-keys.d/ainstnvme0n1p3.key`,
  0400, key slot 1) and a `crypttab` entry, so it unlocks at boot without a
  second prompt. archinstall also enrolls the install passphrase (slot 0);
  `custom_commands` removes it, so the keyfile is the only key: changing
  root's passphrase can't leave an old one that still opens `/scratch`.
  Cost: no recovery without root, which is fine for disposable data. The
  keyfile opens only this header, not root's. `ainst<partition>` is
  archinstall's mapper name.
- **Cost: measured, negligible.** `cryptsetup benchmark`: AES-XTS 8.4 GiB/s
  encrypt, 9.8 GiB/s decrypt on one core (VAES), above the NVMe's
  sequential speed; VictoriaMetrics load tests are CPU-bound anyway. The
  persistent `no_read_workqueue`/`no_write_workqueue` flags
  (`custom_commands`) drop dm-crypt's queueing latency on small random I/O.
  Unencrypted, it also showed up in `proof-encryption`'s `lsblk` as an
  exception to explain (2026-12-23: converted on fw13).
- Out of every safety net: not in snapper (separate fs), not in kopia (not
  on the allowlist), excluded from the weekly ClamAV scan
  (`.root/etc/clamav/clamd.conf`).
- Its size is fixed at install time. Changing it later means shrinking the
  LUKS btrfs, which is not worth it: decide here, in `fw13.json`.

## Run #1 gotchas → who owns them now

1. **Hybrid HOOKS = silent no-unlock**: archinstall generates the hooks;
   the first-boot check above still eyeballs them.
2. **World-readable ESP warning**: declarative — `mount_options:
   ["umask=0077"]`. (The first fw13 install never had it: its ESP is
   mounted `0022`.)
3. **Unquoted heredoc for the UUID**: gone — archinstall writes the entry.
4. **`pacman -Qqen` from an omarchy box lies** (omarchy's custom repo
   registers AUR packages as native): still true — only reuse package lists
   from a clean-machine run, never from a contaminated host.
5. **One swap mechanism**: zram, from `.root/` since the 2026-12-08 OOM
   session kill. archinstall installs none (`swap.enabled: false`).
   Hibernate would need a btrfs swapfile inside LUKS on top: decide then.

## archinstall 4.5 schema (VM run #1, ISO 2026.12.01)

Read from archinstall's own source at tag `4.5` (`lib/args.py`,
`lib/models/device.py`, `lib/installer.py`) after the first VM run crashed.
Check these again when the ISO's `archinstall --version` changes.

- No `percent` size unit (`KeyError: 'percent'`): absolute, MiB-aligned,
  ending ≥1 MiB before the disk end (backup GPT). Hence `fit-root.py`.
- `disk_encryption` lives **inside** `disk_config`. The top-level form is
  deprecated, and **without a password archinstall silently skips
  encryption** (`DiskEncryption.parse_arg` returns None). The creds key is
  `encryption_password`; the docs-table `!encryption-password` is not read
  at all. Hence the `LUKS2` check in `vm-guest.sh`: an unencrypted install
  must never pass.
- The size-0 "fill" convention is `fit-root.py`'s own, not archinstall's.
- The ESP needs the `esp` flag next to `boot`: `boot` alone passes the
  partitioning, then systemd-boot fails with `Could not detect EFI system
  partition` (VM run #2) — `is_efi()` only looks for `esp`.
- `network_config.type` values: `iso`, `nm`, `nm_iwd`, `iwd`, `manual`.
- `swap` is now the zram setting: `{"enabled": false}` or a bare `false`.
- No `version` key required.
- Users: `enc_password` (crypt hash) or `!password`; no shell field, so
  `custom_commands` (run in the chroot at the end) does the `chsh`.
- HOOKS without a FIDO2 device: classic `base udev … keymap consolefont
  block encrypt filesystems fsck` (systemd/sd-* only with an HSM), kernel
  cmdline `cryptdevice=PARTUUID=…:root`. No hybrid possible.

Still open, `vm-test.sh` will tell: argon2id as luksFormat's default, and
whether everything after the config parse runs clean.
