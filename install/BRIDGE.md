# fw13 bridge: login shell → full desktop

First boot after `README.md`. Chezmoi does ~90% of the work; this is the
ordered path. Bitwarden is the single root of trust: rbw holds the GitHub
credential-free clone needs (none — the repo is public), the kopia secrets,
and everything restored later.

1. Login as `cjmnuss`. Network first: `nmtui` for wifi (NetworkManager is
   enabled by the install) or plug ethernet.
2. `sudo pacman -S --needed rbw git chezmoi`
3. Configure + unlock rbw (self-hosted vault — the two config values are
   memorized, they are the bootstrap):
   ```sh
   rbw config set base_url <vault-url>
   rbw config set email <account-email>
   rbw unlock        # if pinentry is missing: sudo pacman -S pinentry
   ```
4. Clone + apply the dotfiles — public repo, **no credential needed**:
   ```sh
   chezmoi init --apply https://github.com/clementnuss/dotfiles.git
   ```
   The `run_onchange` package script runs on this first apply and installs
   the whole desktop stack (it will prompt for the sudo password mid-apply —
   normal): official packages, then `yay-bootstrap` builds `yay-bin` from
   the AUR, then the AUR list.

   **Push access** (after the apply: zshrc points `SSH_AUTH_SOCK` at rbw's
   agent, so new shells see the keys). The clone stays HTTPS: gitconfig's
   `pushInsteadOf` sends every `https://github.com/` push over SSH. A fresh
   `~/.ssh` has no `known_hosts`; GitHub's host keys come from its API over
   TLS, so nothing is accepted blind:
   ```sh
   mkdir -p -m 700 ~/.ssh
   curl -fsSL https://api.github.com/meta | python3 -c 'import json,sys; print("\n".join("github.com " + k for k in json.load(sys.stdin)["ssh_keys"]))' >> ~/.ssh/known_hosts
   ssh -T git@github.com
   ```
   `ssh -T` must greet you by username (it exits 1 by design: no shell).
5. Services: apply already enabled every unit in `.chezmoidata/units.yaml`
   (`run_after_units.sh.tmpl`); units whose package wasn't installed yet are
   warned as "not found" and get enabled by the next apply.
   kanata only works once the udev rule + groups from `.root/README.md` are in.
6. **Root-side manual pieces.** Apply installs the low-risk `.root/` files
   and enables every unit in `units.yaml` (snapper-cleanup, all ClamAV
   units); these stay manual because a mistake locks you out or hides a
   `.pacnew`. Background and undo: `.root/README.md`, one section each.

   **Autologin + hyprlock PAM** (without the first, boot stops at a tty
   login, as on 2026-12-22; without the second, 3 fumbled unlocks lock
   the account for 10 min):
   ```sh
   sudo install -D -m 644 ~/.local/share/chezmoi/.root/etc/systemd/system/getty@tty1.service.d/override.conf /etc/systemd/system/getty@tty1.service.d/override.conf
   sudo install -m 644 ~/.local/share/chezmoi/.root/etc/pam.d/hyprlock /etc/pam.d/hyprlock
   sudo systemctl daemon-reload
   ```
   Check: lock, mistype 3 times, then the right password unlocks at once.

   **Snapper** (`snap-pac.ini` and the cleanup timer come with apply;
   until this runs, pacman transactions get no rollback snapshots):
   ```sh
   sudo snapper -c root create-config /
   sudo install -m 600 ~/.local/share/chezmoi/.root/etc/snapper/configs/root /etc/snapper/configs/root
   sudo snapper -c root get-config | grep -E 'TIMELINE_CREATE|NUMBER_LIMIT'
   ```
   Expect `TIMELINE_CREATE no` and `NUMBER_LIMIT 20`. `create-config`
   also enables `snapper-timeline.timer`: the next `chezmoi apply` disables
   it again (`units.yaml`), printing `disable snapper-timeline.timer`. The next pacman
   transaction must add a pre/post pair to `sudo snapper list`. The
   one-time rollback test is in `.root/README.md` (Snapshots).

   **ClamAV `clamd.conf`** (the scan excludes + the on-access paths). The
   daemon needs the signature DB first: freshclam fetches it right after
   apply, ~1 GB. Check `ls /var/lib/clamav` shows `main.cvd`/`daily.cld`,
   then:
   ```sh
   sudo install -m 644 ~/.local/share/chezmoi/.root/etc/clamav/clamd.conf /etc/clamav/clamd.conf
   sudo systemctl restart clamav-daemon clamav-clamonacc clamonacc-notify
   systemctl is-active clamav-freshclam clamav-daemon clamav-clamonacc
   proof-antivirus --eicar
   ```
   The last line is the Drata evidence block; `--eicar` proves detection
   with the harmless test file and cleans up after itself.

   **Printer** (CUPS queue, driverless; at home, the printer's name must
   resolve — `print.md`):
   ```sh
   sudo lpadmin -p MFC-L8690CDW -E -v ipp://Brother-L8690CDW-ClemJul/ipp/print -m everywhere
   sudo lpoptions -d MFC-L8690CDW
   lpstat -v -d
   ```

   **sudo fingerprint** (optional): `fprintd-enroll` first, then follow
   `.root/README.md` (sudo fingerprint) with a root shell open; a broken
   sudo stack locks you out of sudo.

7. **Kopia** — all secrets from rbw, repository files stay machine-local.
   **Replacing a machine** (same hostname = same repo and snapshot sources):
   connect read-only, so the half-restored new machine can't snapshot over
   the old one's history while you migrate:
   ```sh
   kopia-connect --readonly
   ```
   `kopia-backup` then skips quietly (no hourly failure toast). When the new
   machine is the real one: `kopia repository set-client --read-write`, then
   `kopia-backup --force`. A brand-new machine (new hostname) just runs
   `kopia-connect`. Idempotent; prints `kopia repository status` on success. A brand-new
   machine with no repo yet does `kopia repository create webdav …` once
   instead — a deliberate human decision (repo password choice).
8. Data restore. Kopia holds exactly `kopia-backup`'s allowlist: `~/git`,
   `~/Documents`, `~/Pictures`, `~/.config` (browser profile included;
   `rbw/` excluded, step 3 stays manual), `~/.claude` (sessions, memory,
   english-log; login token excluded), `~/.kube`, `~/.atuin`, zoxide,
   opencode, and cliphist's clipboard history (on purpose).
   `kopia-restore`: fzf over the snapshots (newest first), then over the
   files in the one you pick; restores in place and **keeps existing files**
   (`--overwrite` to roll them back, `--to DIR` to restore elsewhere).
   **Not in kopia, by design**: `~/.ssh` and `~/.gnupg` (keys stay off the
   backup server). SSH keys live in rbw (its agent, `SSH_AUTH_SOCK` in
   zshrc), so `~/.ssh` only needs `known_hosts` (step 4). The GPG signing
   subkey comes from its own export: `gpg.md`, "New machine".
9. `reboot` → autologin on tty1 (step 6) → `~/.zprofile` execs
    `uwsm start hyprland-uwsm.desktop` → the boot chain from AGENTS.md.
10. Smoke checklist (the AGENTS.md gotchas as a test list): bar + toasts
    render, SUPER+P screenshot lands in `~/Pictures/Screenshots`,
    SUPER+CTRL+V clipboard picker (and the redact timer), SUPER+, clears
    notifications, fuzzel pickers at full width, xdg-open'd files steal
    focus, SUPER+SHIFT+E exits and autologin respawns the session.

Not automated, deliberately: browser logins, GPG key import (`gpg.md`, not
kopia), rbw first-boot config (step 3), GitHub's `known_hosts` (step 4).