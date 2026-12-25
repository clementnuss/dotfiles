# Upstream improvements to contribute / watch

Third-party behavior we work around locally (each has a matching workaround or
note in AGENTS.md or our configs). Contribute a fix/docs where possible; delete
the entry once upstream ships it and drop the local workaround.

## To contribute (issue / PR / docs)

- **omni-shell — hardcoded lowercase screenshot save path.**
  `NotificationService.qml:36` saves satty screenshots to `$HOME/pictures/...`
  (lowercase); it should use `$HOME/Pictures` or the XDG pictures dir so
  case-sensitive filesystems don't need the `~/pictures → ~/Pictures` symlink
  workaround.
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — no IPC target to open the notification center.**
  Extensions can't reach package singletons (NotificationService et al.), and
  there is no IPC hook, so the center can only be opened via the bar bell;
  expose an IPC target so keybinds/launchers can open it (draft in the Issue drafts section).
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — bell module visibility.**
  The bell only renders when history > 0 or DND is on; an always-visible bell
  with a blue unread state needs upstream module changes (draft in the Issue drafts section).
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — empty workspace shows only a tiny corner number.**
  `modules/Workspaces.qml` draws the workspace id as a top-left badge at
  `xsFontSize`, sized for a pill full of icons; an empty pill is just that
  badge, so the number reads like a subscript (draft in the Issue drafts section).
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — clock format is hardcoded (no seconds).**
  `modules/Clock.qml` hardcodes `"dd MMM HH:mm"` with `SystemClock.Minutes`;
  a `clockFormat` config key would allow seconds (draft in the Issue drafts section).
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — bar tooltips sized off `xsFontSize`.**
  `BarTooltip.qml` uses `xsFontSize * 1.5`, so with a small `fontSize` the
  hover text is larger than the bar text it describes. Local workaround:
  `xsFontSize` set to 2/3 of `fontSize` in config.json (8 → 12px). Should
  follow `Theme.fontSize`.
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — Control Center tiles can't be hidden.**
  `ControlCenter.qml` hardcodes `["wifi", "bluetooth", "vpn", "dnd"]`; the VPN
  tile drives Proton VPN (`proton0`) and is dead weight with WireGuard. A
  `hiddenTiles` config key would fix it (draft in the Issue drafts section).
  https://git.macocian.com/radumaco/omni-shell

- **omni-shell — no way to hide the bar.**
  No IPC target or config key toggles the bar's `PanelWindow`s, and Hyprland
  can't hide another client's layer surface; killing quickshell also kills
  the launcher, toasts and clipboard history (draft in the Issue drafts section).
  https://git.macocian.com/radumaco/omni-shell

- **extrakto — Wayland clipboard auto-detection.**
  Auto-detection only checks `XDG_SESSION_TYPE == "wayland"`, which tmux session
  env often reports as `tty`, silently falling back to a missing `xclip` (exit
  127); prefer `wl-copy` when `WAYLAND_DISPLAY` is set.
  https://github.com/laktak/extrakto

- **tmux-tilish — document the smart-splits v3 backend split.**
  `@tilish-smartsplits` passthrough depends on the `@pane-is-vim` pane option,
  which smart-splits v3 core no longer sets — it now comes from the separate
  `smart-splits-nvim/backend-tmux` plugin; a note in the README would prevent
  silent breakage for v3 upgraders.
  https://github.com/jabirali/tmux-tilish

- **smart-splits.nvim — migration warning for `@pane-is-vim` consumers.**
  The v2→v3 migration guide should warn that removing built-in multiplexer
  support silently breaks `@pane-is-vim` integrations (tilish smartsplits mode,
  vim-tmux-navigator-style passthroughs).
  https://github.com/smart-splits-nvim/smart-splits.nvim

- **fuzzel — silent theme fallback on `rrggbb` colors.**
  Theme colors must be `rrggbbaa`; bare `rrggbb` silently falls back to the
  stock yellowish theme instead of erroring (or parsing both).
  https://codeberg.org/dnkl/fuzzel

- **wifitui — light/dark auto-detection inside tmux.**
  The `[light,dark]` auto-detection fails inside tmux, forcing a manual
  `--theme` override alias; make detection terminal-agnostic.
  https://github.com/shazow/wifitui

- **gnupg — `gpg-preset-passphrase --forget` broken?**
  `--forget` fails with "clearing passphrase failed: No inquire callback in
  IPC" on GnuPG 2.4.9 (`--preset` works fine); verify minimal repro and report.
  https://bugs.gnupg.org/ · https://github.com/gpg/gnupg

- **cliphist — cut a release for the merged entry-metadata work.**
  `list -fields id,timestamp`, `wipe -older-than` and proper unknown-flag errors
  (commit 673311f, closes #167) are on master while the latest tag is v0.7.0 —
  `go install go.senan.xyz/cliphist@latest` still builds v0.7.0 (verified), and
  the distro packages v0.7.0, so the README's expiry recipe can't work for
  users. Release-request draft in the Issue drafts section.
  https://github.com/sentriz/cliphist

- **cliphist — `contrib/cliphist-redact` recipe.**
  PR-ready: a python3 script that walks `list -fields id,timestamp` and deletes
  secret-shaped entries (API tokens, hex/numeric/base64 blobs, password shapes)
  with an `--min-age` grace window and `--dry-run`; fits the contrib/recipes
  ethos (pipes, not subcommands). Local copy: `~/.local/bin/cliphist-redact`.
  Draft in the Issue drafts section.
  https://github.com/sentriz/cliphist

- **wl-clipboard — release the clipboard-type propagation.**
  CLIPBOARD_TYPE / CLIPBOARD_STATE (PR #297) merged after v2.3.0 and still
  unreleased, so cliphist's MIME metadata + sensitive-clipboard handling is
  inert on any released wl-clipboard (distros ship 2.3.0). Release-request
  draft in the Issue drafts section.
  https://github.com/bugaevc/wl-clipboard

- **ddcutil-service — stale/empty display map, no self-recovery.**
  The daemon enumerates displays once at D-Bus activation, races the
  monitor's boot handshake (here: empty map one second after activation,
  then 6,830 failed calls over the whole boot), and never re-detects —
  every Get/SetVcp keeps answering status -3020 DDCRC_INVALID_DISPLAY
  (with busctl still exiting 0) until a forced `Detect` call. Ask: retry
  detection on demand, or invalidate on connectivity events.
  Local workaround: brightness-step and the slider set path force Detect
  and retry once (AGENTS.md gotchas); drop when fixed.
  https://github.com/digitaltrails/ddcutil-service

- **sane-airscan — no user-level config.** airscan reads only
  /etc/sane.d/airscan.conf; sane-backends itself supports
  $XDG_CONFIG_HOME/sane.d, and a root-owned file for a per-user scanner
  entry is overkill. Ask: honor the user config path too.
  Local consequence: the entry is root-side via `.root/` (print.md).
  https://github.com/alexpevzner/sane-airscan

- **cups-filters — ghostscript optdep makes driverless printing fail cryptically.**
  Every driverless queue that rasterizes dies with `gstoraster filter
  failed` until the optional ghostscript dependency is installed; the
  error names the filter, not the missing dep. Ask: hard dependency, or
  an actionable log line.
  https://github.com/OpenPrinting/cups-filters

- **hyprlock — stock PAM example inherits the whole login stack.**
  The shipped /etc/pam.d/hyprlock is `auth include login`; on distros
  where system-auth carries pam_faillock (Arch: deny=3, unlock_time=600),
  three fumbled unlock attempts DOS the owner account-wide for 10
  minutes. A lockscreen policy and a login policy shouldn't share a
  stack. Ask: ship or document a minimal pam_unix-only example for
  lock screens.
  https://github.com/hyprwm/hyprlock

- **drata-agent — "launch at login" toggle writes a broken autostart
  entry on Arch.** Electron's `setLoginItemSettings` uses
  `process.execPath`, which on Arch is the SYSTEM electron
  (`/usr/lib/electron44/electron` via the wrapper), so the generated
  `~/.config/autostart/electron.desktop` runs bare electron with no
  app — the agent never starts; and the file is generically named
  "electron", hiding its origin. Arch sessions also lack any
  XDG-autostart processor (no generator in Arch systemd, none in uwsm),
  so even a correct entry would never launch on Hyprland/uwsm. Ask
  (AUR + upstream): ship a systemd user unit like ghostty's
  `app-com.mitchellh.ghostty.service`
  (`WantedBy=graphical-session.target`) — the session's real autostart
  mechanism — plus crash supervision for free. Workaround:
  `drata-agent.service` in the dotfiles.

## Already reported upstream (watch, drop workarounds when fixed)

- **hyprlock — SIGABRT on `dpms off` while locked.**
  hyprwm/hyprlock#984 / #991 / #953; until fixed, hypridle deliberately has no
  dpms listener and the suspend timeout darkens the screen instead.
  https://github.com/hyprwm/hyprlock/issues/984

- **cliphist — `list -fields` merged but unreleased.**
  Upstream master adds `list -fields` and proper unknown-flag errors; the
  distro still ships v0.7.0, so we build the pinned master (`cliphist-next`)
  until a release lands.
  https://github.com/sentriz/cliphist

- **ghostty — general slowness on Hyprland.**
  Requires the `async-backend = epoll` workaround.
  https://github.com/ghostty-org/ghostty/discussions/3224

- **hypridle — silent death after the hyprlock crash cascade.**
  Found dead on 2026-10-27, hours after the 10:15:59 hyprlock SIGABRT window:
  no coredump, no log line, cause unrecoverable. Now under systemd supervision
  (Restart=always), so a recurrence is a 3s blip — if it does recur, capture
  `journalctl --user -u hypridle` + a core and report.
  https://github.com/hyprwm/hypridle

## Issue drafts (ready to paste)

### omni-shell — IPC target for the notification center

> **Title: IPC target for the notification center**
>
> The center is reachable only by clicking the bar bell — there's no
> IpcHandler for it, so keybinding it isn't possible. `shell.qml` already
> wires NotificationService into `control` for DND and clear; the same shape
> would round it out:
>
> ```qml
> IpcHandler {
>     target: "notifications"
>     function toggle(): void { NotificationService.toggle(); }
>     function open(): void { if (!NotificationService.centerVisible) NotificationService.toggle(); }
>     function close(): void { NotificationService.closeCenter(); }
>     function clear(): void { NotificationService.clear(); }
> }
> ```
>
> Bonus: `clearToasts()` is also unreachable from outside — useful for
> scripts even though toasts auto-dismiss.
>
> Context: extensions can't fill this gap either. From an extension file the
> package singletons resolve as types, not instances — a `file:` URL
> directory import gives `NotificationService` with every member `undefined`
> (verified with a typeof diagnostic), single-file `file:` imports are
> rejected, and `qs.*` maps to quickshell's bundled library rather than the
> config root. So an IPC target is the only compositor-adjacent door for
> keybinds and launchers.

### omni-shell — bell bar module: always-visible option + blue-as-unread color

> **Title: Bell bar module: always-visible option + blue-as-unread color**
>
> `modules/Notifications.qml` hides the bell until history is non-empty,
> which makes the notification center undiscoverable on a quiet system — the
> only way in is a bell that isn't there. Two related suggestions:
>
> **1. Always-visible option.** A config key (e.g. `notificationsAlwaysVisible`,
> default `false` to keep today's behavior):
>
> ```qml
> visible: Config.notificationsAlwaysVisible
>     || NotificationService.history.count > 0
>     || NotificationService.dnd
> ```
>
> **2. Color as unread state.** The bell renders `Theme.active` whenever
> it's visible, which reads as "you have notifications" even when there are
> none. Suggested: active only when there is something to read:
>
> ```qml
> color: NotificationService.dnd ? Theme.idle
>     : (NotificationService.history.count > 0 ? Theme.active : Theme.idle)
> ```
>
> Happy to send a merge request for either or both if the direction is
> agreeable.

### sentriz/cliphist — release request

> **Title: Please cut a release — entry metadata (`list -fields`) is merged but untagged**
>
> The entry-metadata work (commit 673311f, closing #167) has been on master
> since September: `list -fields id,timestamp` (unix epoch seconds, empty for
> pre-metadata entries), `wipe -older-than`, and proper unknown-flag errors.
> The latest tag is still v0.7.0:
>
> - `go install go.senan.xyz/cliphist@latest` builds v0.7.0 (verified — no
>   timestamps, no flag validation)
> - distros package v0.7.0 (Arch extra), so none of this reaches users
> - the README's "Expire old entries" recipe references the unreleased
>   `-fields` flag, so the documented recipe cannot work on any release
>
> Please tag a release when practical.
>
> Side note: v0.7.0's silent unknown-flag handling means `cliphist wipe -h`
> performs a full wipe rather than printing usage — the merged flag errors
> fix that footgun too, another reason a release would help.

### sentriz/cliphist — `contrib/cliphist-redact` recipe PR

> **Title: Add `contrib/cliphist-redact` — heuristic secret redaction for the history**
>
> A python3 recipe that walks `cliphist list -fields id,timestamp` and
> deletes entries that look like secrets before they linger in the history:
>
> - token shapes (`xoxb-…`, `ghp_…`, `sk_live_…`, JWTs, `BEGIN PRIVATE KEY` …)
> - hex ≥16 chars, digit runs ≥6, base64 blobs ≥24 chars
> - password-shaped strings (no whitespace, ≥12 chars, 3+ character classes,
>   no long lowercase runs, letter-heavy with high character diversity)
> - `--min-age SECONDS` grace window (needs the entry timestamps — the
>   metadata work on master) so a just-copied password survives briefly
> - `--dry-run`, and a scratch-DB capability probe
>
> Calibrated against real password-manager / OTP clip traffic with an 11-case
> regression battery (URLs, IPs, UUIDs, package names all survive; tokens,
> keys, passwords all die).
>
> Positioned as a README recipe alongside `cliphist-fzf-sixel` rather than a
> subcommand, consistent with cliphist's pipes-not-pickers design.
> Contributed under GPL-3 to match the repo. Local copy:
> `~/.local/bin/cliphist-redact` — attach as `contrib/cliphist-redact`.

### bugaevc/wl-clipboard — release request

> **Title: Please cut a release — clipboard type/state propagation (PR #297) is merged but unreleased**
>
> CLIPBOARD_TYPE / CLIPBOARD_STATE propagation for `wl-copy` /
> `wl-paste --watch` was merged after v2.3.0 and no release has carried it
> since. Downstream consumers depend on it: cliphist's README documents the
> dependency ("requires wl-clipboard PR #297, merged after v2.3.0") and uses
> it for MIME metadata and sensitive-clipboard handling — all of which is
> inert on any released version, since distros package 2.3.0.
>
> Please cut a 2.4.x release when practical.

### dnkl/fuzzel — warn on 6-digit color values

> **Title: config: warn when a theme color is not 8-digit `rrggbbaa`**
>
> Theme colors in `fuzzel.ini` must be `rrggbbaa`; a bare `rrggbb` value is
> silently ignored and the whole theme falls back to the default — which
> cost real debugging time before the format requirement was identified.
> Either accepting 6-digit values (alpha = ff) or emitting a one-line warning
> on invalid color lengths would prevent the silent fallback.

### drata-agent (AUR) — broken "launch at login" on Arch

> **Title: "Launch at login" writes a broken autostart entry on Arch**
>
> drata-agent 3.9.0-1, Arch, Hyprland session started via uwsm. With the
> agent's "launch at login" setting enabled, it wrote:
>
> ```
> $ cat ~/.config/autostart/electron.desktop
> [Desktop Entry]
> Type=Application
> Version=1.0
> Name=electron
> Comment=electronstartup script
> Exec=/usr/lib/electron44/electron
> StartupNotify=false
> Terminal=false
> ```
>
> Two separate problems:
>
> 1. `Exec` is `process.execPath` — on Arch that's the SYSTEM electron
>    binary (the package runs `electron /usr/lib/drata-agent/app.asar`
>    via /usr/bin/drata-agent), so the entry launches bare electron with
>    no app at all. The agent never starts, and the file is named
>    "electron", so nothing points back to it.
> 2. Even a correct `~/.config/autostart/*.desktop` would never launch on
>    this session: Arch's systemd doesn't ship
>    systemd-xdg-autostart-generator (Debian carries it as a patch), and
>    uwsm doesn't process XDG autostart either.
>
> The session's real autostart mechanism on Arch is a systemd user unit
> bound to graphical-session.target — ghostty ships exactly this
> (app-com.mitchellh.ghostty.service). Suggesting the package ship:
>
> ```
> [Unit]
> Description=Drata Agent
> PartOf=graphical-session.target
> After=graphical-session.target
>
> [Service]
> ExecStart=/usr/bin/drata-agent
> Restart=on-failure
>
> [Install]
> WantedBy=graphical-session.target
> ```
>
> That also gets crash supervision for free — a died agent restarts
> instead of quietly leaving the device dark in Drata. (Running this
> unit as a local workaround since 2026-11-03.)

### omni-shell — workspace number on an empty workspace

> **Title: Workspaces: center the number on an empty workspace**
>
> `modules/Workspaces.qml` always renders the id as a corner badge
> (`xsFontSize`, top-left, `topMargin: -2`). That works next to app icons,
> but an empty workspace (the focused one, typically) has no icons: the pill
> shrinks to `padding * 2` wide and the badge sits alone in its corner, like a
> subscript. Suggestion: when `toplevels.values.length === 0`, show the number
> centered at `Theme.fontSize` instead of the badge:
>
> ```qml
> readonly property bool empty: modelData.toplevels.values.length === 0
> implicitWidth: (empty ? wsLabel.implicitWidth : wsRow.implicitWidth) + Theme.padding * 2
>
> Text { id: wsNumber; visible: !wsItem.empty; /* badge, unchanged */ }
> Text {
>     id: wsLabel
>     visible: wsItem.empty
>     anchors.centerIn: parent
>     text: wsItem.modelData.id
>     color: Theme.active
>     font.family: Theme.fontFamily
>     font.pixelSize: Theme.fontSize
> }
> ```

### omni-shell — configurable clock format

> **Title: Clock: configurable format (e.g. seconds)**
>
> `modules/Clock.qml` hardcodes `"dd MMM HH:mm"` and `SystemClock.Minutes`.
> Suggestion: a `clockFormat` key in config.json (default unchanged), with the
> precision derived from it so seconds tick:
>
> ```qml
> SystemClock {
>     id: clock
>     precision: Config.clockFormat.indexOf("s") >= 0 ? SystemClock.Seconds : SystemClock.Minutes
> }
> Text { text: Qt.formatDateTime(clock.date, Config.clockFormat) /* … */ }
> ```
>
> Related: `BarTooltip.qml` sizes its text at `xsFontSize * 1.5`, so with a
> compact `fontSize` (12) the tooltip ends up larger than the bar; using
> `Theme.fontSize` there would keep them in step.

### omni-shell — hide built-in Control Center tiles

> **Title: Control Center: config key to hide built-in tiles**
>
> `tileIds` in `ControlCenter.qml` always includes wifi, bluetooth, vpn and
> dnd. The VPN tile only drives Proton VPN (`interfaceName: "proton0"`), so on
> a WireGuard or no-VPN machine it's a tile that does nothing — which the
> comment above `tileIds` says the grid should avoid. Suggestion: a
> `hiddenTiles` array in config.json (default `[]`), filtered last so
> extension ids can be hidden too:
>
> ```qml
> readonly property var tileIds: {
>     var t = ["wifi", "bluetooth", "vpn", "dnd"];
>     if (PowerProfileService.available)
>         t.push("powerprofile");
>     return t.concat(ExtensionService.visibleIds)
>             .filter(id => Config.hiddenTiles.indexOf(id) < 0);
> }
> ```
>
> Alternatively, show the VPN tile only when its backend is usable (like
> `PowerProfileService.available`).

### omni-shell — IPC target to show/hide the bar

> **Title: IPC target to toggle the bar**
>
> There's no way to hide the bar for a distraction-free screen: no IPC
> target, no config key. Everything else lives in the same process (launcher,
> toasts, clipboard history), so stopping quickshell isn't a workaround.
> Suggestion, next to the existing handlers in `shell.qml`:
>
> ```qml
> property bool barVisible: true
> IpcHandler {
>     target: "bar"
>     function toggle(): void { root.barVisible = !root.barVisible; }
>     function show(): void { root.barVisible = true; }
>     function hide(): void { root.barVisible = false; }
> }
> // in the Variants delegate:
> PanelWindow { visible: root.barVisible /* … */ }
> ```
>
> A hidden `PanelWindow` drops its exclusive zone, so tiled windows take the
> freed space.
