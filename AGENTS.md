# Clément Nussbaumer's dotfiles

Multi-machine chezmoi repo. This README stays in the source only
(`.chezmoiignore` keeps it out of the target home).

## Machines

- **fw13-cjmnuss** — Framework 13 (AMD Ryzen AI 300), Arch Linux, Hyprland.
  Minimal, explainable, Catppuccin **Latte** (light). This section documents it.

`profile` (chezmoi data, prompted once: `work`/`personal`) is the only
machine switch. fw13 is `work`; `personal` drops the drata-agent package and
unit (`.chezmoiignore`), everything else is shared. Change it with
`chezmoi init --promptChoice Profile=<work|personal>`.

## Boot chain (fw13)

LUKS → getty@tty1 **autologin** (root override, see `.root/README.md`) →
zsh login shell → `~/.zprofile` (`uwsm check may-start` guard) →
`uwsm start hyprland-uwsm.desktop` → Hyprland (Lua config) → autostart.

Consequences: SUPER+SHIFT+E (`uwsm stop`) drops out, agetty respawns,
autologin fires, the session **restarts within seconds** — to get a plain
shell, log in on tty2. The lock screen is the security boundary when the
machine is idle/suspended; the LUKS passphrase is the boot boundary.

Bare-metal reinstall lives in `install/` (source-only, `.chezmoiignore`):
`fw13.json` is the proven manual runbook expressed as archinstall data
(LUKS2 + btrfs `@`+`@home`, swapless, sd-boot, `umask=0077` ESP),
`README.md` is the day-zero guide, `BRIDGE.md` is shell → this boot chain.
`vm-test.sh` is the VM proof (qemu + OVMF, unattended archinstall via
archiso's `script=` hook, then a hand-typed boot): run it with the ISO the
USB carries before wiping real hardware.

## Session components

| Component | Config (all chezmoi-managed) | Notes |
|---|---|---|
| Hyprland (Lua config) | `~/.config/hypr/hyprland.lua` | binds, input (`compose:caps`), `resize_on_border` + a 3px Latte-mauve border rule on sdl-freerdp3 only (SDL windows always float: a `tile` window rule loses to their fixed-size request), tight gaps (3 in / 8 out), misc (Latte bg color, no animations, `focus_on_activate` so xdg-open'd files steal focus, `allow_session_lock_restore`), `render.cm_auto_hdr = 0` (fullscreen Slack/Chromium kept flipping the ASUS into HDR: blackout + resync), autostart. The `dofile` include from hyprmoncfg **must stay last** |
| hyprlock | `~/.config/hypr/hyprlock.conf` | required — v0.9.6 does NOT fall back to /usr/share |
| hypridle | `~/.config/hypr/hypridle.conf` + `~/.config/systemd/user/hypridle.service` + `~/.local/bin/idle-guard` | dim 9min (1min warning); **10min: on battery → suspend (locks first); plugged in + docked (external DP/HDMI) → screen off, no lock (coffee-proof); plugged in, no external screen → lock** — hypridle has no conditional config, so idle-guard decides at fire time; 20min: docked lock (screen wakes first); 30min: suspend (plugged in). All listeners respect systemd inhibitors (always-on tile, `present`, browser wake locks). Runs as a **supervised systemd user service** (Restart=always) — an autostart line left it silently dead once (2026-10-27, after the hyprlock SIGABRT cascade); now a crash is a 3s respawn |
| kanata | `~/.config/kanata/main.kbd` + `~/.config/systemd/user/kanata.service` | home-row mods (a/s/d/f = ctrl/alt/meta/shift, mirrored on j/k/l/;). systemd user service (`default.target`). Hooks ONLY the internal keyboard via `linux-dev-names-include` **whitelist** — the old exclude list leaked the Kyria's Consumer/System-Control interfaces and the whole Unifying set (the MX Keys was getting home-row mods!). Compose stays with Hyprland's xkb `compose:caps` — kanata no longer does compose (mac setup removed). Needs uinput access: `.root/` udev rule + `input`/`uinput` groups (see `.root/README.md`) |
| omni-shell (quickshell) | `~/.config/omni-shell/config.json` (+`extensions/`) | bar, control center, toasts, notifications. `radius: 0`: square corners, like the blog; `fontSize` is global (no bar-only size). Launched via autostart **with the shim PATH** (see gotchas) |
| power button | `~/.config/systemd/user/power-key-inhibit.service` + `XF86PowerOff` bind in hyprland.lua | short press toggles the control center. The unit holds a logind `handle-power-key` **block inhibitor** (polkit allows it for the active session, no root); session gone → inhibitor gone → logind's default poweroff returns (fail-safe). Not a `locked` bind: on the lock screen the press does nothing. Firmware long-press hard-off still works |
| shortcut finder | `~/.local/bin/keybinds` (SUPER+/) + `bind()` in hyprland.lua | fuzzel list of every described bind (`hyprctl binds -j`), Enter runs it. Every bind goes through `bind()`, which stores the action in the global `keybinds` table keyed by `description`; the script runs `hyprctl eval 'hl.dispatch(keybinds["…"])'`. Replaying keys with wtype does **not** work: Hyprland ignores binds from its virtual keyboard. A bind without a `description` stays out of the finder |
| omni-launcher | `~/.config/omni-launcher/config.json` | SUPER+D / SUPER+Space toggle |
|  always-on tile | `~/.config/omni-shell/extensions/always-on.qml` | "Always-on": toggles a `sleep:idle` systemd inhibitor (blocks suspend + all hypridle actions). Nerd Font glyph, not the ☕ emoji (rendered in color); sorts before battery, so the two share row 3 |
| battery tile | `~/.config/omni-shell/extensions/battery.qml` | % + time left/watts (or status) in the Control Center, polled every 30s; time left = `charge_now`/`current_now`, so it moves with the load. Stand-in for the bar's Battery module, which hardcodes `BAT0` (this machine has `BAT1`) and hides itself — delete the tile once upstream globs `BAT*` |
| notifications | config.json keys | toast size = `fontSize`/`padding` (live-watched, no restart); `colors.glassBorder` draws the toast outline — the default is 10% white, invisible on Latte. Center opens via the **bar bell**, left-click (bell only appears when history > 0 or DND is on). SUPER+, clears toasts + history via `omni-shell-ipc control clearNotifications`. Keyboard-open and always-visible/blue-on-unread bell are both blocked on upstream — two issue drafts ready (IPC target + bell module behavior) |
| Wallpaper | `~/Pictures/waves-light.jpg` (NOT chezmoi-managed) | `swaybg -m fill` in autostart; solid Latte base color underneath as fallback |
| Brightness | `~/.local/bin/brightness-step` + `~/.local/bin/omni-shim/brightnessctl` | Fn keys → brightnessctl (internal, floored 10%) + ddcutil-service (ASUS over DDC/CI). The shim sits in quickshell's PATH so the control-center slider drives the ASUS; falls back to the internal panel when no DDC display. Both scripts validate the D-Bus reply's **status field** (busctl exits 0 even on daemon errors) and self-heal a stale ddcutil-service display map (forced `Detect` + one retry); the slider's 2s poll Detects only on `-3029` (cached display unplugged: each call otherwise retries ~3s), never on `-3020` (no display: would probe-loop undocked) |
| ddcutil-service | no config (session D-Bus, auto-activates; `pkill -x ddcutil-service` + any call respawns it) | needs `i2c_dev` at boot (`.root/etc/modules-load.d/i2c-dev.conf`, installed). Caches its display map from activation — races the monitor's boot handshake and can serve a stale/empty map (see gotchas) |
| ghostty | `~/.config/ghostty/config` | Nerd Font 8pt, `catppuccin-latte` theme (written by ghostty's in-app picker), padding, compose works via uwsm env |
| chromium | `~/.config/chromium-flags.conf` + `~/.local/share/applications/chromium-{work,private}.desktop` | VA-API video decode/encode on the Radeon 890M (read by Arch's launcher; webapp `.desktop` files too, they exec `/usr/bin/chromium`). Without it Meet decoded in software and the fan never stopped. Check: `chrome://gpu` → Video Acceleration Information (Mesa ≥26 bundles the VA driver into `libgallium`, so there's no `drv_video` in the process maps). Launchers: Work = `Profile 1` (VictoriaMetrics icon, the vmui favicon, Apache-2.0), Private = `Default`. All windows share the `chromium` app id: the bar shows one icon for both |
| uwsm env | `~/.config/uwsm/env` | `GTK_IM_MODULE=simple` — GTK 4.20+ dropped its Wayland compose/dead-key fallback without an IME; this restores it for every GTK4 app (delete if ever installing fcitx5/ibus). **Needs `export`** — uwsm sources the file; the bare assignment never reached Hyprland or systemd (fixed 2026-11-06). hyprland.lua still prefixes ghostty with it: drop the prefix once a re-login shows it in `systemctl --user show-environment` |
| btop | `~/.config/btop/btop.conf` (source: `modify_btop.conf`) + `themes/catppuccin_latte.theme` | SUPER+SHIFT+T system monitor, catppuccin-latte theme. btop rewrites `btop.conf` on exit, so a modify script pins only `color_theme` (the file was never managed: a fresh install came up "Default", dark) |
| fuzzel | `~/.config/fuzzel/fuzzel.ini` | Catppuccin Latte + JBMono 10pt; renders rofimoji's emoji picker and clipboard-pick's dmenu (SUPER+CTRL+V). Colors must be `rrggbbaa` — bare `rrggbb` silently falls back to the stock yellowish theme |
| wifitui | `~/.config/wifitui/theme.toml` + zshrc alias | single-color Catppuccin Latte theme (its `[light,dark]` auto-detection fails inside tmux); emoji icons need noto-fonts-emoji |
| slk | `~/.config/slk/themes/catppuccin-latte-light.toml` + `modify_config.toml` | Slack TUI. Custom all-light theme "Catppuccin Latte Light" (mauve primary): the built-in "Catppuccin Latte" has a dark Mocha sidebar. `config.toml` is **app-written** (workspace team IDs, `:suppress` rules, Alt+y's per-workspace theme) and stays out of the repo: the modify script only prepends `[appearance] theme` when the file has no `[appearance]` section. A per-workspace `theme` wins over it. Running slk rereads themes on `pkill -USR1 -x slk` |
| neomd | `~/.config/zsh/functions/neomd{p,w}` + `~/.config/neomd/config.toml` (personal) + `~/.config/neomd-work/config.toml` (work Gmail, `work` profile only) | terminal mail client, one config per account: `neomdp` = Infomaniak (rbw `Infomaniak-clement@n8r.ch`, field `imap-password`), `neomdw` = work Gmail app password (rbw `clement@victoriametrics`, field `app-password`). Each passes it as `NEOMD_PASSWORD` (config: `password = "$NEOMD_PASSWORD"`) — rbw is the one vault, no Secret Service keyring (tty1 autologin would leave it locked, prompting every boot). Separate configs because `[folders]` is global in neomd and Gmail needs `[Gmail]/…` names; neomd names its cache dir after the config dir (`~/.cache/neomd-work`). `lists/` (screener lists = correspondents' addresses) stays out of this public repo. Compose buffers (`/tmp/neomd/neomd-*.md`, nvim `lua/config/autocmds.lua`): diagnostics off (the `# [neomd: …]` headers trip markdownlint), `spelllang=en,fr`. Bare `neomd`, a mailto handler or a `-headless` unit skip the functions: no password |
| yazi | `~/.config/yazi/theme.toml` (+ `Catppuccin-latte.tmTheme`) | terminal file browser (run `yazi` in a terminal; SUPER+SHIFT+F now opens Strata). catppuccin/yazi latte-**mauve** (accent matches omni-shell); the `.tmTheme` gives Latte syntax colors in the preview pane |
| screenshots | `~/.local/bin/screenshot` | SUPER+P region, SUPER+SHIFT+P focused window (`region|window|all`). grim → `~/Pictures/Screenshots` + clipboard + thumbnail toast; toast click → satty via omni-shell's category-`screenshot` map |
| screen sharing | `~/.config/hypr/xdph.conf` + `~/.local/bin/share-picker` | xdph's `custom_picker_binary` → wrapper around `hyprland-share-picker` that replays the last pick for 10s: Chromium/Electron (Meet, Slack) open ~3 ScreenCast sessions per share and each one prompted. Cost: sharing again within 10s reuses the old choice. Restart `xdg-desktop-portal-hyprland` after config edits |
| screen recording | `~/.local/bin/screenrecord` | gpu-screen-recorder toggle (`region|window|screen`), 60fps GPU MP4 → `~/Videos`, run again to stop. No bind by design; add `-a default_output` for desktop audio |
| signature | `~/.local/bin/signature-png IN [OUT] [COLOR]` | photo/scan of a signature on white paper → cropped transparent 300-dpi PNG, default `~/Documents/signature/signature.png` (0600, kopia-backed). Flat-fields phone-photo shadows (divide by blur). **The PNG itself never enters this public repo** |
| passphrase | `~/.local/bin/passphrase [-l en\|fr] [-n WORDS] [-s SEP]` | diceware passphrase, default 6 French words (~78 bits), `secrets` CSPRNG. 7776-word lists (EFF for en, Tails/Tor for fr: ASCII-only, safe on the US-layout LUKS prompt) downloaded once to `~/.local/share/passphrase/`, sha256-pinned (fr also commit-pinned): offline after that. Prints to stdout: run it in a plain terminal, never where output is logged |
| English help | `~/.local/bin/english [check\|live\|translate]` + `~/.config/nvim/lua/config/english.lua`; SUPER+G check, SUPER+SHIFT+G live, SUPER+T translate | clipboard → floating ghostty + nvim (window rule on class `local.english`): your text on top, `claude -p` below. **check**: mistakes + corrected version, you fix the top pane yourself, `:w` copies it and re-checks; a draft's first check is logged to `~/.claude/english-log.md` (background call scoped to Read/Edit of that one file — `//` = absolute path in a permission rule). **live**: starts empty (no clipboard), re-checks 1s after typing stops (only if the text changed; the last answer stays until the new one streams in), tolerates an unfinished last sentence; logs on the first `:w` only, so mid-sentence drafts never reach the log. **translate**: any language → English + ≤3 learning notes, the translation is copied when it arrives. Calls run Sonnet at low effort (~3s; Opus same quality with 7s outliers, Haiku no faster: the floor is the round trip); answers stream into the pane (`--output-format stream-json --include-partial-messages`, first words ~1s), a newer `:w` kills the running call. **Inside nvim**: `:English [check|live|translate]` on the buffer or a range (`:'<,'>English`) opens the same answer pane below; `:w` re-runs, closing the pane ends it, no clipboard copy; neomd buffers drop their headers and quoted mail first; cwd = `stdpath('run')` so a repo's CLAUDE.md stays out. The answer calls run `--setting-sources project`: the user CLAUDE.md's English-note rule otherwise overrides the output format |
| presenting | `~/.local/bin/present` (`mirror|stage|off [OUTPUT]`; SUPER+S = stage the focused window, SUPER+M = mirror) + a `config.reloaded` hook in hyprland.lua | the external screen gets one dedicated `present` workspace. **mirror** (default): wl-mirror of eDP-1, fullscreen (3:2 → letterboxed 16:9) — live demos. **stage**: the focused window goes there fullscreen (slidev's audience view; presenter view stays on the laptop); on exit it returns to the laptop's current workspace, un-fullscreened. Same mode again = off, other mode = switch. Why: with no saved profile, hyprmoncfg defaults to sequential groups of 3 (1–3 laptop, **4–6 external**, 7–9 laptop), so SUPER+5 would change what the audience sees. Flag file `$XDG_RUNTIME_DIR/present/output` makes hyprland.lua pin workspaces 1–10 to the laptop and put a `present` workspace on the external screen — **overrides hyprmoncfg's workspace plan** (later rules win; the hook re-applies after every reload, hyprmoncfg's included). The mirror window is no_focus/no_follow_mouse; existing workspaces are moved off the external screen at start. Holds a `sleep:idle` inhibitor (docked idle-guard would blank the screen at 10min) and turns DND on, restoring the previous state. Teardown (off, or wl-mirror exiting on unplug) removes the flag and reloads (config-only) → the hyprmoncfg plan returns. Test without a projector: `hyprctl output create headless X` (hyprmoncfg rewrites its file for it and restores it on `hyprctl output remove X`) |
| kopia | `~/.local/bin/kopia-connect` (`--create` for a fresh repo, `--readonly` for a machine migration — `kopia-backup` skips until `kopia repository set-client --read-write`; sets zstd-fastest compression unless read-only) + `~/.local/bin/kopia-backup` + `~/.local/bin/kopia-restore` (fzf: snapshot → file/dir → restore in place, existing files kept) + `kopia-snapshot.{service,timer}` (systemd user) + `.kopiaignore` in `~/.config` and `~/git` | **allowlist**: the paths to back up are listed in `kopia-backup` (never `~`; `.ssh`/`.gnupg` stay out by design: SSH keys live in rbw, the GPG subkey has its own export, `gpg.md`; cliphist's clipboard history is in on purpose). Don't use `kopia snapshot create --all` — it retries every source ever snapshotted, dead ones included. **Daily on AC**: the timer fires hourly, the unit is `ConditionACPower` (battery = silent skip), and the script exits early if the last success stamp (`~/.local/state/kopia-backup/last-success`) is <23h old; `kopia-backup --force` ignores the stamp. Failure → critical toast. `.kopiaignore` uses gitignore syntax relative to the file's own dir; a mid-path `/` anchors, so any-depth patterns need `**/`. Check scope with `kopia snapshot estimate <path>`. Connect: connects kopia to the Synology WebDAV repo: url/username/password from the `syno-nuss-roy` rbw item, repo password from `kopia-password`, path `/backup/kopia-<hostname>/` — one public script serves every machine. `~/.config/kopia/*` stays machine-local and must NEVER be chezmoi-managed (public repo; kopia writes its own files on connect). Idempotent; verifies with `kopia repository status` |
| printing | CUPS queue `MFC-L8690CDW` + `cups.socket` | driverless IPP Everywhere to the Brother MFC-L8690CDW (`ipp://Brother-L8690CDW-ClemJul/ipp/print`); system default via /etc/cups/lpoptions; web UI :631 auth = PAM/wheel (no cupsd accounts, no edits made). **ghostscript is load-bearing** (optdep of cups-filters). Full setup + recovery: `print.md` |
| scanning | scan-to-FTP from the printer (primary); sane-airscan + simple-scan (optional pull-scan) | **Primary: scan-to-FTP** — printer-initiated, configured on the MFC's console, nothing on this machine. PC pull-scan works **zero-config** (airscan built-in WS-Discovery, no avahi, proven by a live test scan); the deterministic WSD/IPv4 entry is archived in `.root/` but NOT installed — add it only if discovery ever flakes. airscan ignores `~/.config/sane.d/`; the /etc file is package-owned and upgrade-clobbered. Verify: `scanimage -L` |
| removable media | udisks2 + udiskie (`systemd/user/udiskie.service`) | automounts USB/SD to `/run/media/cjmnuss/<label>` **as the user's uid** (vfat uid=1000 — files owned by you, no root-owned card); internal disks excluded by udiskie's built-in `!is_external` rule (nvme/ESP never automount); devices already present at startup get mounted too; explicit `--automount --notify` (mount toasts via omni-shell). Runs as a supervised systemd user service, hypridle-style — a manually-started udiskie died silently with a broken env once. No config file; flags + defaults suffice. FAT labels matter: no label ⇒ UUID mountpoint (fix: `fatlabel`) |
| SeaDrive | `~/.config/systemd/user/seadrive.service` | `seadrive-gui` (spawns the FUSE daemon, mounts `~/SeaDrive`) as a supervised unit `WantedBy=graphical-session.target`; `Restart=on-failure` so quitting from the tray stays quit; `ExecStopPost` lazy-unmounts a crashed mount so the restart can remount |
| system updates | `unattended-update.timer` (`.root/`) + `proof-updates` | **Drata "auto-update"**: weekly Sun 18:00, AC-only, guarded — checkupdates-gated, **keyring first**, full `pacman -Syu`, journal = audit evidence, outcome toast always (with `.pacnew` count + post-run failed-units smoke check), fires **before** the 20:00 AV scan so the fresh system is scanned same evening. AUR/yay deliberately excluded (unattended PKGBUILD = code-exec risk). Curated `.root/etc/pacman.d/mirrorlist` + a first-mirror `lastsync` >48h abort (a stale first mirror froze the sync DB, 2026-11-22). Arch has no supported unattended mechanism — this is the honest guarded approximation (gotcha below) |
| snapshots | snapper + snap-pac (`.root/etc/snapper/configs/root`, `.root/etc/snap-pac.ini`) | pre/post pair around EVERY pacman transaction (snap-pac 3 hooks, config "root"; pre hook AbortOnFail = uninsurable transactions abort); hourly count cleanup (`snapper-cleanup.timer`, 20 regular / 10 important); kernel pairs tagged important; timeline + boot snapshots + qgroups deliberately OFF (pacman = the change vector); **rollback = `sudo snapper rollback <n>` + reboot**; @home = kopia's domain. Scoping gotcha below; install/verify/undo + rollback test: `.root/README.md` |
| drata agent | AUR `drata-agent` + `drata-agent.service` (systemd user) | compliance reporter (Electron tray app + bundled osqueryi) — package ships NO Linux autostart (menu entry only), and this session has no XDG-autostart processor anyway (gotcha below). Autostart = supervised unit `WantedBy=graphical-session.target`, `Restart=always` — a crash self-heals in 3s, deliberate for a compliance agent (ghostty ships the same architecture vendor-side). The agent's in-app login toggle is broken on Arch (Electron `setLoginItemSettings` → junk `electron.desktop`, Exec = bare system electron — deleted; leave the toggle off, it would rewrite the junk). Cost: `PartOf=graphical-session` — no agent in pure-tty sessions |
| hyprlock PAM | `/etc/pam.d/hyprlock` (`.root/`) | pam_unix-only stack replacing the stock `auth include login` — Arch's system-auth faillock (compiled defaults deny=3/unlock_time=600; faillock.conf fully commented) made 3 fumbled unlock attempts lock the **account** for 10 min: correct password refused at hyprlock, TTY and sudo alike (2026-11-02, hit for real). sudo/su/TTY keep faillock, at **deny=6** (`.root/etc/security/faillock.conf`, auto-installed; 3 bit sudo for real 2026-11-25) — the lockscreen is not a login surface (LUKS = data boundary, tty1 autologin = login path). Break-glass: `sudo faillock --user cjmnuss --reset`, or reboot → autologin. Install/undo + upgrade-pacnew note: `.root/README.md` |
| fingerprint | `fprintd` + `auth:fingerprint` in hyprlock.conf + `/etc/pam.d/sudo` (`.root/`) + `/usr/local/bin/lid-open` (auto-installed) | Goodix 27c6:609c, match-on-chip (firmware 01000334 via fwupd). **hyprlock**: fingerprint always on, parallel to the password (fprintd D-Bus, not PAM); only the hint label checks the lid — gating at lock time would miss lock-before-suspend → open lid. **sudo**: `pam_exec lid-open` skips `pam_fprintd` when the lid is closed (docked: password at once); lid open: 2 tries / 10 s, then password. Enroll: `fprintd-enroll`. polkit untouched |
| AV (Drata) | clamav: `clamav-freshclam` + `clamav-daemon` services; weekly `clamav-scan.timer` (`.root/`) | compliance AV at near-zero cost: resident clamd (idle CPU ≈ 0; RAM holds the signature set), freshclam = conditional GET every 2h, weekly full scan **AC-only** (`ConditionACPower` — never on battery). **On-access = `~/Downloads` + SeaDrive's `file-cache` only** (clamonacc, detection-only drop-in, `--fdpass`; `clamonacc-notify` toasts FOUND lines) — whole-home on-access is the battery drainer we avoid. `/.snapshots/` excluded from the weekly scan: snapper's full copies of / made it run 12h+ (2026-11-08). `NotifyClamd` auto-reloads clamd after DB updates; scan excludes live in the repo-managed **full clamd.conf** (`.root/etc/clamav/clamd.conf` — clamd has no conf.d/include; edit → re-install → restart clamd; pacnew to reconcile on package upgrades). Install order + EICAR verify: `.root/README.md`. Drata evidence: `~/.local/bin/proof-antivirus` — transcript-style proof block (installed/running/enabled/timer/DB freshness), `--eicar` adds the detection proof with self-cleaning. **Detection → critical toast**: scan unit `OnFailure=` → `clamav-notify` (`/usr/local/sbin`, `.root/`) classifies detections-vs-error from the journal and toasts via runuser — no sudoers, no VirusEvent |
| WireGuard | templates in `.root/etc/wireguard/*.conf` + `~/.local/bin/wg-sync` | brought up by hand (`sudo wg-quick up <name>`); NetworkManager only adopts the interface (volatile profile in `/run`). Templates are public; secrets are `@rbw:item[:field]@` placeholders (item `wg-<name>`: password = PrivateKey, fields `preshared-key` and `peer-public-key`; both plan63 configs share `wg-plan63`). Peer public keys stay out of the repo on purpose: a handshake needs the responder's key (MAC1), so without it the endpoint silently ignores probes and floods — `wg-sync [name…]` renders them in a 0700 tmpdir and sudo-installs root:600, reports unmanaged files, never restarts a tunnel. Not run by `chezmoi apply` (needs an unlocked rbw). Tab completion (`~/.config/zsh/functions/_wg-quick`, also `wg-sync`): `/etc/wireguard` is root-only, so the template lists the configs from `.root/` at apply time; `down` lists live tunnels. Full tunnel `plan63-catchall` (`plan63` = split, same keys): `::/0` in AllowedIPs (IPv6 fails closed, no v6 address on the tunnel), exclusive `DNS=` via **openresolv** (NM `rc-manager=resolvconf`, `.root/`), and a kill switch — own `inet wg-killswitch` table while up: only the tunnel, wg's fwmarked packets, DHCP, NDP and the `talos*` qemu bridges leave (the LAN too: log in to captive portals **before** up). Stale table after an unclean exit blocks everything: `sudo nft destroy table inet wg-killswitch` |
| zot | `~/.config/containers/systemd/zot.container` (quadlet) + `~/.config/zot/config.json` + `~/.config/zot/talos-mirrors.yaml` | pull-through cache for offline Talos demos, `:5000`, UI included. **On demand, not at boot** (no `[Install]`): `systemctl --user start zot`. Each upstream lives under its own prefix (`/v2/registry.k8s.io/…`) — two upstreams can share a repo name (`coredns/coredns`). Talos ≥1.12 uses it via `--config-patch @$HOME/.config/zot/talos-mirrors.yaml` (`overridePath`, `skipFallback` so a cache miss fails loudly). Images pushed directly live unprefixed. Data = named volume `zot-data` (out of kopia, it's a cache). **`gc` off**: digest-pinned images (Cilium's Helm chart) are stored untagged, and gc deletes untagged manifests — the offline demo would lose them; they also don't show in the UI (it lists tagged images only), check `/v2/_catalog` instead. Reset = `podman volume rm zot-data`. **DNS is frozen at container start** (pasta copies the host resolv.conf once): after a network change or VPN up/down, upstream syncs hang until `systemctl --user restart zot` |
| Windows VM (DALI) | `~/.config/containers/systemd/windows.container` (quadlet) + `.root/etc/udev/rules.d/70-dali-usb.rules` | dockur/windows 6.06 = Windows 10 LTSC (`VERSION=10l`, evaluation) in QEMU/KVM, for Tridonic's DALI Cockpit + the **Lunatone DALI USB** (`17b5:0020`, HID). **On demand** (no `[Install]`): plug the adapter in **first** (usb-host only grabs devices present at start), `systemctl --user start windows`, then `http://127.0.0.1:8006` (noVNC) or RDP: `sdl-freerdp3 /v:127.0.0.1 /u:Docker /p:admin /cert:ignore /dynamic-resolution +clipboard` (freerdp, `vms` group; `/cert:ignore` is fine: the ports are bound to localhost only, and the password is dockur's default). Passthrough: `ARGUMENTS=-device usb-host,vendorid=0x17b5,productid=0x0020` + `/dev/bus/usb`; rootless needs rw on the node → the udev rule's `uaccess` tag (auto-installed). Disk on `/scratch/windows` (ext4: no fuse-overlayfs, out of kopia and the ClamAV scan); `~/Documents/dali` = Windows' `Shared` folder / `Z:` (installers in, exports out, kopia-backed). First start: ~5 GB from Microsoft + unattended install, 15–30 min. Reset = `rm -rf /scratch/windows` |
| containers | rootless podman + `podman-docker` CLI shim; kind via `KIND_EXPERIMENTAL_PROVIDER=podman` (zshrc) | daemonless fork/exec — no root, no docker socket (nothing ≡ root). pasta userspace networking: **never touches nftables** — needs the `tun` module at boot (`/etc/modules-load.d/tun.conf`, `.root/`). kind nodes run as user-namespace containers. Containers do NOT inherit the session: rbw/gpg-agent/Wayland sockets + `~` are invisible unless explicitly mounted — the mount list is the policy. Residual risk = kernel escape only; agent-sandbox escalation (gVisor `runsc` for that one container, or a minimal qemu VM for a disposable kernel — rootful podman inside is fine, the VM kernel is the boundary) is deliberate **phase 2**. **Storage**: all-btrfs machine → kernel overlay can't use btrfs as upperdir → `fuse-overlayfs` (`~/.config/containers/storage.conf`, chezmoi-managed); tax = image pulls + rootfs small-file writes (~2–3x); **named volumes + bind mounts bypass FUSE entirely** — hot caches belong in volumes. Escalation on measured pain: ext4 loop-image via `.root/` fstab (kernel overlay, native). The native btrfs graph driver is rootful-only (subvol ioctls are denied in userns) |

## Root-owned pieces → `.root/README.md`

- getty@tty1 autologin override — **installed** ✓
- `/etc/modules-load.d/i2c-dev.conf` — **installed** ✓
- kanata udev rule + uinput module-load — **installed** ✓
- `/etc/modules-load.d/tun.conf` (pasta/podman networking) — **installed** ✓
- battery charge limit 70%: **EC firmware** (`framework_tool --charge-limit`), no
  `/etc` file; the `cros_charge_control` route lost to the EC's own limit (2026-12-23)
- `/etc/nftables.conf` firewall — **installed** ✓
- zram swap (half of RAM, zstd) + zswap off + zram sysctls — **installed** ✓
- `/etc/pam.d/sudo` fingerprint (lid-gated) — **installed** ✓ (finger enrolled 2026-12-23)
- hyprlock PAM stack, snapper config, clamd.conf — **installed** ✓ (BRIDGE step 6)
- `lock-settle.service` (0.5s pause before suspend so hyprlock reaches the panel) — **installed** ✓

## Operational gotchas (learned the hard way)

- **Restarting omni-shell must keep the shim**:
  `pkill -x quickshell; setsid -f sh -c 'PATH=$HOME/.local/bin/omni-shim:$PATH omni-shell'`
- omni-shell's extension watcher: the extensions dir must exist at shell
  start; editing an extension file reliably needs a shell **restart**
  (same-name swaps don't always trigger its rescan).
- A quickshell watcher dies silently if a watched config file is missing at
  launch — recreate the file, then restart the shell.
- hyprlock CRIT-exits without a user config; hypridle the same pattern.
- **hyprlock 0.9.6 SIGABRTs on `dpms off` while locked** (hyprwm/hyprlock#984/#991/#953) — invariant since 2026-11-02: hypridle's dpms-off (idle-guard docked branch, 10min) runs **unlocked only**, and every lock path (20min docked listener, after_sleep_cmd) wakes the screen first. Suspend darkens the screen by sleeping. Recovery from a TTY: `hyprctl eval 'hl.clear_crashed_lockscreen()'`, or just re-run `hyprlock` — allowed by `allow_session_lock_restore` in hyprland.lua. Beware: the crash-warning overlay can outlive the actual lock state (the session may already be unlocked).
- ddcutil VCP writes cost monitor NVRAM cycles — keep slider drags
  human-paced; the Fn keys use NO_VERIFY (single write).
- **ddcutil-service caches its display map from first activation** — it can
  race the monitor's boot handshake, enumerate an **empty** map, and then
  serve `status -3020 DDCRC_INVALID_DISPLAY` forever (6,830 failed calls
  over one boot here; keys silently dead because `busctl` **exits 0** on
  those — the error rides inside the reply). Validate the reply's status
  field (2nd-to-last word, `0` = OK), never the exit code. Self-heal:
  `busctl --user call com.ddcutil.DdcutilService /com/ddcutil/DdcutilObject
  com.ddcutil.DdcutilInterface Detect u 0`, then retry — built into
  brightness-step and the slider's set path; the slider's 2s poll
  Detects only on `-3029` (the cached display was unplugged), never on
  `-3020` (no display at all: it would probe-loop on an undocked laptop).
  Drop the workaround when upstream self-recovers (UPSTREAM.md).
- **Weekly-scan triage (2026-11-03): "11 infected" = 11 explained, zero real** —
  2 eicar test files (/tmp, deleted), 5 Txt.Exploit.CopyFail hits in the
  owner's own CVE-research PoC repo, 4 Heuristics.Zip.OverlappingFiles
  in klauspost/compress's upstream fuzz fixtures. Recurring known-benign
  flags get ExcludePath'd (the research repo; Go module-cache `*.zip` —
  extracted module code stays scanned); the SeaDrive mount is excluded
  (reading it downloads the whole drive); its local cache
  `~/.seadrive/data/file-cache/` holds fetched files whole and stays IN scope. Alert fatigue is how AV dies: a weekly
  "5 detections" toast that's always the same PoCs trains you to ignore
  the real one. Scan noise is benign — "Not supported file type" on
  sockets, `cli_realpath` warnings, clamav's own racing /tmp temp files;
  "Total errors" ≠ detections.
- **Scan time is scope, not speed (2026-11-03)**: first full scan 26 min
  for ~900k files. Excluded (~451k → ~13 min, Drata-defensible):
  lockfile-pinned dependency trees (node_modules 156k, go/pkg/mod 133k,
  .pub-cache 37k, .cargo/registry 13k) and three zero-value cache
  subtrees (.cache/kopia 65k — AES-encrypted backup chunks, byte-verified
  ciphertext ClamAV cannot read; go-build 29k + gopls 18k — deterministic
  artifacts of scanned source). Deliberately kept IN scope: chromium 64k
  + yay 11k caches (real ingress: web content, AUR PKGBUILDs), all
  system/source/data. Caveat: any excluded path is a possible malware
  hideout — compensated by tool-owned high-churn dirs (kopia prunes, go
  evicts), inert binaries without persistence hooks (hooks live in
  scanned places: autostarts, rc files, systemd units), and the
  clamonacc lever if the threat model ever escalates. Brute-force
  alternative: `MaxThreads` in clamd.conf.
- **Arch has no supported auto-update** — Drata's toggle presumes
  Windows/macOS semantics. `unattended-update` is the guarded
  approximation: checkupdates-gated (pacman-contrib), keyring-first,
  AUR/yay excluded (unattended PKGBUILD = code-exec risk), failure
  toast + journal transcript, `.pacnew` count in the success toast
  (run pacdiff when it fires). Unattended upgrades still carry real
  risk — news-level manual interventions won't be read; the true
  safety net is btrfs snapshots (snapper — live since 2026-11-03, row
  above).
- **Snapshot domain scoping (snapper)** — snapshots cover @ only. The
  ESP (kernel + initramfs, separate vfat partition) is OUTSIDE the
  snapshot domain: rolling back @ after a kernel-updating Sunday can
  pair old `/usr/lib/modules` with the new vmlinuz/initramfs — the
  mismatch class. Rescue = ISO chroot + matching kernel reinstall;
  cheap standing fix = add `linux-lts` as a second kernel (backlog).
  systemd-boot has no snapshot boot menu (grub-btrfs is grub-only):
  `snapper rollback` needs a bootable system — the unbootable class
  stays with the Phase-3 ISO break-glass card. Timeline + boot
  snapshots + qgroups deliberately off (pacman pre/post is the change
  vector; chezmoi owns configs, kopia owns home).
- **XDG autostart is dead on this machine** — Arch's systemd ships no
  `systemd-xdg-autostart-generator` (a Debian patch, not upstream) and
  uwsm implements none: `~/.config/autostart/*.desktop` entries NEVER
  launch. Session autostart = systemd user units
  `WantedBy=graphical-session.target` (hypridle, udiskie, drata-agent, seadrive;
  ghostty ships a vendor unit on the same route). Electron "launch at
  login" toggles also misfire on Arch: `setLoginItemSettings` writes
  `Exec=process.execPath` = the SYSTEM electron binary, app argument
  lost — a launcher that launches nothing, generically named "electron"
  (drata-agent did exactly this, 2026-11-03; junk file deleted — the
  in-app toggle would rewrite it, leave it off).
- **Paste blocks must be comment-free** — zsh's interactive shell does
  NOT do `#` comments (interactive_comments is off by default in zsh
  and this config doesn't setopt it): an inline comment makes the
  whole line die as `bad pattern: #` without executing (2026-11-05:
  both nft reload lines silently skipped mid-install). Commentary
  belongs outside the fence. (`setopt interactive_comments` would fix
  the shell side — deliberately left to the user, paste robustness
  shouldn't depend on the reader's shell options.)
- **TUI background autodetection (OSC 11) was dead inside tmux** — claude
  code "detected a black background" on an all-Latte terminal: tmux doesn't
  answer pane OSC 11 queries by default (needs the `background` terminal
  feature, never auto-set for xterm-ghostty) and apps fall back to dark on
  silence. Fix in tmux.conf: `set -as terminal-features
  ',xterm-ghostty:background'` + `set -g allow-passthrough on`, then
  **re-attach** (tmux probes the outer terminal at client attach; options
  alone don't fire it). Probe from a pane: `printf '\e]11;?\a'` — a reply
  like `\e]11;rgb:efef/f1f1/f5f5` (latte) means tmux answered; a reply in a
  bare ghostty window only proves ghostty. OSC replies carry no newline —
  a line-buffered `read` after the probe reads back empty (the reply
  echoes then sits in the queue; C-u to clear).
- **clamd logs `panicked at …zune-jpeg/src/upsampler/avx2.rs` during scans**
  (clamav 1.5.4): an upstream bug in the bundled JPEG decoder (image fuzzy
  hashing) on some JPEG. clamd survives (0 restarts); that one file's scan is
  lost. If it gets noisy: `ScanImageFuzzyHash no` (loses only image-fuzzy-hash
  signatures), or wait for an upstream fix.
- **A detection makes `clamav-scan.service` end "failed" (exit 1)** —
  that's clamdscan's documented exit code for "infected found", not a
  broken unit; the FOUND lines in `journalctl -u clamav-scan` are the
  evidence Drata wants. Detection-only by design: no `--move`/`--remove`
  in the unit — nothing quarantines or deletes; a human triages. The
  failure fires a **critical toast** since 2026-11-03
  (`OnFailure=clamav-notify.service` → `/usr/local/sbin/clamav-notify`
  → runuser → session bus, no sudoers entry, unlike the wiki's
  VirusEvent recipe). Manual clamdscan runs do NOT toast — only the
  weekly unit's failure. **Exit 2 was every clean week** (2026-12-06):
  clamdscan counts sockets/FIFOs ("Not supported file type") and clamd's
  racing `/tmp/clamav-*.tmp` as errors, and a `/` scan always meets some —
  so every week ended "failed" with a "scan failed" toast. The unit now runs
  `/usr/local/sbin/clamav-scan`, which maps exit 2 → 0 only when the
  benign lines account for **all** of "Total errors" (any other error, or
  no summary at all, stays 2).
- **Router DNS serves flat names, never `.lan` FQDNs** —
  `Brother-L8690CDW-ClemJul` resolves (→ 192.168.63.30), `….lan` doesn't;
  avahi/mDNS is deliberately off. If the flat name ever flakes after a
  router reboot: `/etc/hosts` pin, or a DHCP reservation for `.30`. The
  scanner entry pins the IPv4 directly (print.md).
- **`ghostscript` is an optdep of cups-filters — driverless printing dies
  with `gstoraster filter failed` without it** (plus `gsfonts`). Failed
  jobs park in the queue: `cancel <queue>-<id>` before reprinting.
- **sane-airscan ignores `~/.config/sane.d/`** — only `/etc/sane.d/airscan.conf`
  counts, and that file is package-owned and NOT in the backup array:
  package upgrades silently clobber it → re-install from `.root/` (that
  pattern exists for exactly this class of problem).
- **hyprlock fail-locked the account via Arch's login chain** — stock
  `auth include login` → system-auth's pam_faillock (defaults: 3 fails
  within 15 min → 10-min lockout of the *correct* password, account-wide
  across hyprlock/TTY/sudo). Fixed with the pam_unix-only stack in
  `.root/etc/pam.d/hyprlock`; `faillock --user cjmnuss` shows state,
  `sudo faillock --user cjmnuss --reset` clears it. Sudo/TTY still
  faillock, raised to deny=6 (2026-11-25, after 3 fumbled sudos locked
  the account): 6 fumbles → the same 10-min lockout (accepted — the
  break-glass is the reset command or a reboot → autologin; `sudo` itself
  is locked, so the reset needs an already-root shell). `faillock.conf` is
  in pam's backup array: upgrades leave a `.pacnew`, the install script
  keeps `/etc` in sync with `.root/`.
- **LUKS blocks TRIM by default** — the crypt mapping showed `DISC-MAX 0B`
  and `fstrim --quiet-unsupported` (the stock fstrim.service) skipped `/` and
  `/home` without a word; only the ESP was ever trimmed. Fixed 2026-11-28 with
  the persistent LUKS2 flag (`cryptsetup refresh --allow-discards
  --persistent`), no kernel cmdline change; `run_after_luks-discards.sh`
  re-asserts it on every apply, so a new machine gets it on first apply.
- **A kernel upgrade deletes the running kernel's modules** (pacman keeps
  one version): until reboot, `modprobe` can't load anything (2026-11-21:
  couldn't reload amd_pmf). `kernel-modules-hook` keeps them until the next
  boot; `linux-modules-cleanup.service` prunes them. Unload without the
  files: `rmmod` (`modprobe -r` needs them).
- **A logged-in spare VT is a standing lockscreen bypass** — 2026-11-02:
  a days-old tty2 session allowed a wedged hyprlock to be killed from its
  shell, no password asked. (The 08:27:56 "hyprlock crash" in coredumpctl
  is that deliberate kill — SIGABRT — not a bug: kill -6/ABRT leaves a
  core that looks like a crash later; **kill -9 leaves no core** — use it
  for deliberate kills so the forensics stay honest.) Rule: log out of
  spare VTs; the rescue path for a wedged lock screen is a *fresh* tty
  login (password-gated — a rescue, not a bypass), then kill hyprlock.
- **Firewall = plain nftables** (`/etc/nftables.conf`, source in `.root/`):
  default-deny inbound, outbound free — global-IPv6 networks make the laptop
  directly addressable, so keep it. The config owns exactly one table and has
  **no `flush ruleset`** on purpose: reloads must not nuke docker/kind's
  ip-family rules in the same netns (reload is idempotent via
  `destroy table inet filter` first). FORWARD is policy-accept: not a router,
  and a drop policy on the same hook would double-block docker's FORWARD
  accepts. Unsolicited mDNS is accepted only as LocalSend peer
  announcements (`ip daddr 224.0.0.251 udp sport 5353 udp dport 5353`) —
  multicast has no conntrack reverse tuple, so it can't ride the
  established rule — and LocalSend's transfer API (tcp 53317) is scoped
  by the `localsend_nets` set: **empty = blocked by default** (2026-12-02 —
  used a few times a month, so closed on every network is cheaper than
  guessing "home": an SSID is spoofable). `sudo localsend-mode home` opens
  192.168.0.0/16, `open` any connected network — both for 45min, then back
  to blocked (toast; in-flight transfers survive reverts); the device
  still announces either way; reload/boot resets to blocked — the file is
  truth. Cost of open: hostile-wifi peers reach the LocalSend API —
  LocalSend's require-PIN is the compensating control. v6-only peers are
  discoverable but can't transfer.
  `systemctl is-active nftables` reports **inactive even when
  loaded** — the unit is oneshot without RemainAfterExit; the ruleset itself
  is the ground truth (`sudo nft list table inet filter`).
- **cliphist v0.7.0 silently ignores unknown flags** — `cliphist wipe -h`
  is a full wipe (learned the hard way). Probe capabilities with
  `-db-path` on a scratch DB, never the live one. Upstream master (merged,
  unreleased) adds `list -fields id,timestamp` and proper flag errors; until
  the distro ships it, the autostart watcher and cliphist-redact use
  `~/.local/bin/cliphist-next` (master build, pinned sha, built by the
  run_onchange package script). Delete it once the distro cliphist has
  `-fields` — the scripts fall back to `cliphist` automatically. Note:
  `go install ...@latest` still gets v0.7.0; the sha pin is load-bearing.
- **One OOM kill used to end the whole session** (2026-12-08): apps launched
  from Hyprland live in `wayland-wm@hyprland-uwsm.desktop.service`, and
  systemd's default `OOMPolicy=stop` stops the entire unit when the kernel
  kills any process in it: one Chromium renderer → Hyprland, the bar, every
  window gone, and autologin restarts the session. Fixed with
  `OOMPolicy=continue` (`systemd/user/wayland-wm@.service.d/oom.conf`) and
  zram swap (`.root/`). The trigger was Chromium (~9 GiB) plus seadrive-gui's
  AUR rebuild, whose PKGBUILD hardcodes `make -j$(nproc)` (12 compiles,
  ~4 GiB). A Hyprland SIGSEGV in coredumpctl right after an OOM kill is a
  side effect of the teardown, not the cause.
- **`kopia restore --skip-existing` is not "keep what's there"** (kopia
  0.23.1, tested 2026-12-22): it skips files identical to the snapshot and
  **replaces edited ones**, in single-file and directory restores alike.
  Keeping local files takes `--no-overwrite-files --no-overwrite-symlinks
  --ignore-errors` (each kept file is reported as an "already exists"
  error); `kopia-restore` does that and filters those lines.
- **A `uaccess` udev rule must sort before `73-`** (2026-12-23): systemd's
  `73-seat-late.rules` turns the tag into the logged-in user's ACL, so a
  `99-…rules` file tags the device too late. `udevadm info` then shows
  `TAGS=:uaccess:` while `getfacl` shows no user entry. Name such rules `70-…`.
- `pkill -f` patterns match your own shell's command line — a compound
  command containing the pattern kills its own shell mid-run (happened
  twice). Kill by exact name (`pkill -x wl-paste`) or restart in a
  separate command from the pattern you're matching.
- **zsh ties lowercase `path` to `$PATH`** (`typeset -T path PATH`): using
  `path` as a scratch variable (e.g. `read -r a b path c`) silently rewrites
  PATH, and every later external command in the script fails with "command
  not found" (bit me while diagnosing tmux panes; `path` is an ordinary
  name in bash).
- **tmux panes keep their birth env forever**: the server was started from
  a TTY (no `WAYLAND_DISPLAY`), so panes born before the first in-session
  attach never see it — `update-environment` only repairs the global env
  for NEW panes. Fix stale panes with
  `export WAYLAND_DISPLAY=wayland-1 DISPLAY=:0` (the Hyprland socket is
  `wayland-1`, never `wayland-0`), or just open a new pane. The conf
  already lists both vars in update-environment.
- **`~/pictures` is a symlink to `~/Pictures`** — omni-shell's package QML
  hardcodes satty's save path as `$HOME/pictures/...` (lowercase,
  NotificationService.qml:36). We don't patch package files; the symlink
  makes their code write to the real directory. Delete it if upstream ever
  fixes the path.
- **omni-shell extensions cannot reach package singletons** (NotificationService
  & co.): a `file:` URL directory import resolves the *type* — every member
  reads `undefined` (verified with a typeof diagnostic in the log); single-file
  `file:` imports are rejected outright; `qs.*` maps to quickshell's bundled
  library, not the config root. Extensions are data + `activate()` + Process
  only. This is why a keybind that opens the notification center needs an
  upstream IPC target (issue drafted).
- quickshell mirrors its log to
  `/run/user/1000/quickshell/by-id/<id>/log.qslog` — read extension load
  errors there instead of restarting blind.
- **`kill` with an empty/unresolved pid is self-destruction**: `pid=$(systemctl
  show -p MainPID --value unit)` without `--user` queries PID 1's manager,
  returns 0 for a user unit, and `kill -9 0` signals your own process group —
  the shell dies mid-command. Guard pid reads (`[ "$pid" -gt 0 ]`) and remember
  the `--user` scope.
- **`sudo systemctl --user …` never works**: sudo's env-reset strips
  `$DBUS_SESSION_BUS_ADDRESS` and `$XDG_RUNTIME_DIR`, so systemctl can't
  reach the user bus ("Failed to connect to user scope bus…"). User units
  never need sudo — plain `systemctl --user`. And ddcutil-service isn't a
  unit at all: it's D-Bus auto-activated — `pkill -x ddcutil-service` plus
  any busctl call respawns it fresh.
- **gpg-agent preset passphrases are capped by `max-cache-ttl`** (2h default) —
  overnight suspends burned them, which is why gpg-unlock kept needing re-runs.
  The gpg-preset-passphrase(1) "don't expire" wording is misleading; the TTL
  cap wins (and a SIGHUP/`gpgconf --reload gpg-agent` flushes presets too —
  re-run gpg-unlock after changing agent options). Raised to 30d in
  `~/.gnupg/gpg-agent.conf` ≈ "until reboot"; still RAM-only.
- Compose key = **Caps Lock** (Caps + ' + e → é). Works in GTK apps only
  thanks to the uwsm env above; Chromium/Qt do their own.
- **Desktop flashed on lid open before hyprlock** (2026-12-11): hypridle
  (`inhibit_sleep` auto → lock-notify) releases its sleep inhibitor as soon
  as Hyprland reports the session locked, i.e. a lock frame was *rendered*,
  not necessarily *scanned out* — the panel resumed with the pre-lock
  buffer. Fix: `lock-settle.service` (`.root/`, `Before=sleep.target`, 0.5s)
  plus hyprlock `fadeIn` off so that first frame is the complete lock screen.
- `hyprmoncfg-monitors.lua` is intentionally NOT chezmoi-managed — the
  daemon rewrites it.
- **hyprmoncfgd must live and die with the session** — the package unit is
  `WantedBy=default.target`, so it outlived a Hyprland restart (2026-12-08)
  and polled the dead instance's socket for ~22h: no profiles applied, no
  crash, so no restart. `systemd/user/hyprmoncfgd.service` shadows it with
  `PartOf`/`WantedBy=graphical-session.target`. Existing machines needed a
  one-time `systemctl --user reenable hyprmoncfgd` (units.yaml only checks
  "enabled", not which target).
- chezmoi ignores the dot-entry `.root/`; `run_onchange_after_install-root-files.sh.tmpl`
  sudo-installs its low-risk files on apply. PAM, the getty override,
  clamd.conf, the snapper config and airscan.conf stay manual (`.root/README.md`).

## Packages

`.chezmoidata/packages.yaml` holds the lists (official + AUR), grouped;
a group with `profiles:` installs only there. `run_onchange_install-packages.sh.tmpl`
renders them, so editing the list changes the script's hash and the next
`chezmoi apply` re-runs it — `--needed`, idempotent. It also marks every listed
package `--asexplicit`: the list is the source of truth for install reason,
so a listed package never shows up as an orphan.

The script only adds. **`pkg-drift`** reports the rest: explicitly installed
but unlisted, listed but missing, orphans; `--prune` removes orphans not on
the list (pacman confirms). Retiring a package = drop it from the list +
`sudo pacman -D --asdeps <pkg>` → it becomes an orphan → `pkg-drift --prune`.
AUR `-debug` split packages are off via `~/.config/pacman/makepkg.conf`
(`OPTIONS+=(!debug)`).

## Units

`.chezmoidata/units.yaml` declares which systemd units are enabled (user and
system) and which are kept disabled, grouped like packages.yaml.
`run_after_units.sh.tmpl` converges on **every** apply: it only touches drifted
units (sudo only then), and starts only what it newly enables — a unit stopped
on purpose stays stopped. A new unit file isn't done until it's on the list
(kopia's timer sat unenabled 2026-11-12 → 11-28, no backups). Package-preset
units (pipewire & co.) stay with their packages. Retiring a unit = drop it
from the list and disable it by hand (or move it to `disabled:`).

## Commits

The owner commits — agents never do. No `git commit`, no push, no PRs,
no comments: leave changes staged or unstaged and summarize what's pending.