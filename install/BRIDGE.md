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
5. Services: apply already enabled every unit in `.chezmoidata/units.yaml`
   (`run_after_units.sh.tmpl`); units whose package wasn't installed yet are
   warned as "not found" and get enabled by the next apply.
   kanata only works once the udev rule + groups from `.root/README.md` are in.
6. **Kopia** — all secrets from rbw, repository files stay machine-local.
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
7. Data restore. Kopia holds exactly `kopia-backup`'s allowlist: `~/git`,
   `~/Documents`, `~/.config` (browser profile included; `rbw/` excluded,
   step 3 stays manual), `~/.kube`, `~/.atuin`, zoxide, opencode.
   `kopia-restore`: fzf over the snapshots (newest first), then over the
   files in the one you pick; restores in place and **keeps existing files**
   (`--overwrite` to roll them back, `--to DIR` to restore elsewhere).
   **Not in kopia, by design**: `~/.ssh`, `~/.gnupg` (keys stay off the
   backup server), and `~/Pictures`. Copy those straight from the old
   machine while it still exists (LocalSend, or a USB stick), or make new
   SSH keys and add them on GitHub. A machine whose predecessor is gone
   gets new keys.
8. `reboot` → login on tty1 → `~/.zprofile` execs
    `uwsm start hyprland-uwsm.desktop` → the boot chain from AGENTS.md.
9. Smoke checklist (the AGENTS.md gotchas as a test list): bar + toasts
    render, SUPER+P screenshot lands in `~/Pictures/Screenshots`,
    SUPER+CTRL+V clipboard picker (and the redact timer), SUPER+, clears
    notifications, fuzzel pickers at full width, xdg-open'd files steal
    focus, SUPER+SHIFT+E exits and autologin respawns the session.

Not automated, deliberately: browser logins, GPG key import (from the old
machine, not kopia), rbw first-boot config (step 3), push access to the
dotfiles repo (old machine's `~/.ssh`, or a new key added on GitHub).