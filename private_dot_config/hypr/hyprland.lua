-- https://wiki.hypr.land/Configuring/Start/

local term     = "GTK_IM_MODULE=simple ghostty" -- until a re-login confirms uwsm/env exports it
local launcher = "omni-shell-ipc launcher toggle"
local browser  = "chromium"
local bin      = "/home/cjmnuss/.local/bin/"
local mainMod  = "SUPER"

hl.config({
    input = {
        kb_layout  = "us",
        kb_options = "compose:caps",
        touchpad = {
            tap_to_click   = true,
            natural_scroll = true,
        },
    },
    misc = {
        force_default_wallpaper    = 0,
        disable_hyprland_logo      = true,
        background_color           = "rgba(eff1f5ff)",
        allow_session_lock_restore = true, -- lets a crashed hyprlock be re-run from a TTY
        focus_on_activate          = true, -- xdg-open'd files focus the already-open app
    },
    general = {
        gaps_in  = 3,
        gaps_out = 8,
    },
    animations = {
        enabled = false,
    },
    render = {
        cm_auto_hdr = 0, -- fullscreen Slack/Chromium flipped the ASUS into HDR (blackout + resync)
    },
})

-- global so ~/.local/bin/keybinds can run an action: hyprctl eval 'hl.dispatch(keybinds["Terminal"])'
keybinds = {}
local function bind(keys, action, opts)
    if opts and opts.description then keybinds[opts.description] = action end
    hl.bind(keys, action, opts)
end

bind(mainMod .. " + Return",    hl.dsp.exec_cmd(term), { description = "Terminal" })
bind(mainMod .. " + D",         hl.dsp.exec_cmd(launcher), { description = "Launcher" })
bind(mainMod .. " + Space",     hl.dsp.exec_cmd(launcher), { description = "Launcher" })
bind(mainMod .. " + period",    hl.dsp.exec_cmd("rofimoji --selector fuzzel --typer wtype --clipboarder wl-copy --action type copy --skin-tone neutral --prompt emoji"), { description = "Emoji picker" })
bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd("uwsm stop"), { description = "Log out (stop the session)" })
bind(mainMod .. " + Q",         hl.dsp.window.kill(), { description = "Close window" })
bind(mainMod .. " + F",         hl.dsp.window.fullscreen({ action = "toggle" }), { description = "Fullscreen" })
bind(mainMod .. " + V",         hl.dsp.window.float({ action = "toggle" }), { description = "Float / tile window" })
bind(mainMod .. " + B",         hl.dsp.exec_cmd(browser), { description = "Browser" })
bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd(term .. " -e btop"), { description = "System monitor (btop)" })
bind(mainMod .. " + SHIFT + F", hl.dsp.exec_cmd("strata"), { description = "File manager (Strata)" })
bind(mainMod .. " + C",         hl.dsp.exec_cmd("omni-shell-ipc control toggle"), { description = "Control center" })
-- logind ignores the key only while power-key-inhibit.service runs
bind("XF86PowerOff",           hl.dsp.exec_cmd("omni-shell-ipc control toggle"), { description = "Control center" })
bind(mainMod .. " + comma",     hl.dsp.exec_cmd("omni-shell-ipc control clearNotifications"), { description = "Clear notifications" })
bind(mainMod .. " + CTRL + V",  hl.dsp.exec_cmd(bin .. "clipboard-pick"), { description = "Clipboard history" })
bind(mainMod .. " + P",         hl.dsp.exec_cmd(bin .. "screenshot region"), { description = "Screenshot: region" })
bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd(bin .. "screenshot window"), { description = "Screenshot: window" })
bind(mainMod .. " + S",         hl.dsp.exec_cmd(bin .. "present stage"), { description = "Present: stage the focused window" }) -- focused window → projector
bind(mainMod .. " + M",         hl.dsp.exec_cmd(bin .. "present mirror"), { description = "Present: mirror the laptop screen" })
bind(mainMod .. " + G",         hl.dsp.exec_cmd(bin .. "english check"), { description = "English: check clipboard" }) -- not E: SHIFT+E is uwsm stop
bind(mainMod .. " + SHIFT + G", hl.dsp.exec_cmd(bin .. "english live"), { description = "English: live check" })
bind(mainMod .. " + T",         hl.dsp.exec_cmd(bin .. "english translate"), { description = "English: translate clipboard" })
bind(mainMod .. " + slash",     hl.dsp.exec_cmd(bin .. "keybinds"), { description = "Shortcut finder" })

hl.window_rule({
    name   = "english",
    match  = { class = "^local\\.english$" },
    float  = true,
    size   = "monitor_w*0.5 monitor_h*0.6",
    center = true,
})

-- SDL windows always float (a tile rule loses to their fixed-size request): a visible border to drag
hl.window_rule({
    name         = "freerdp",
    match        = { class = "^com\\.freerdp\\.client\\..*$" },
    border_size  = 7,
    border_color = "rgba(8839efff) rgba(bcc0ccff)", -- Latte mauve focused, surface1 not
})

for i = 1, 9 do
    bind(mainMod .. " + " .. i,         hl.dsp.focus({ workspace = i }), { description = "Workspace " .. i })
    bind(mainMod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }), { description = "Move window to workspace " .. i })
end

for _, dir in ipairs({ "left", "right", "up", "down" }) do
    bind(mainMod .. " + " .. dir,         hl.dsp.focus({ direction = dir }), { description = "Focus " .. dir })
    bind(mainMod .. " + SHIFT + " .. dir, hl.dsp.window.move({ direction = dir }), { description = "Move window " .. dir })
end

bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true, description = "Drag window" })
bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize window" })

bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(bin .. "brightness-step up"),   { locked = true, repeating = true, description = "Brightness up" })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(bin .. "brightness-step down"), { locked = true, repeating = true, description = "Brightness down" })
bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true, description = "Volume up" })
bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true, description = "Volume down" })
bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, description = "Mute" })

-- hypridle, udiskie, kanata, drata-agent and seadrive are systemd user units
hl.on("hyprland.start", function()
    hl.exec_cmd("PATH=" .. bin .. "omni-shim:$PATH omni-shell") -- shim: control-center slider drives the DDC monitor
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")
    hl.exec_cmd("swaybg -i /home/cjmnuss/Pictures/waves-light.jpg -m fill")
    hl.exec_cmd("wl-paste --type text --watch " .. bin .. "cliphist-next store")
end)

-- present mode (~/.local/bin/present): the flag file holds the external output.
-- Runs on config.reloaded so it overrides hyprmoncfg's workspace plan, which loads after this.
hl.on("config.reloaded", function()
    local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "") .. "/present/output", "r")
    if not f then return end
    local out = f:read("l")
    f:close()
    if not out or out == "" then return end
    for i = 1, 10 do
        hl.workspace_rule({ workspace = tostring(i), monitor = "eDP-1" })
    end
    hl.workspace_rule({ workspace = "name:present", monitor = out, default = true })
    hl.window_rule({
        name  = "present-mirror",
        match = { title = "^present-mirror$" },
        workspace = "name:present",
        fullscreen = true,
        no_initial_focus = true,
        no_focus = true,
        no_follow_mouse = true,
    })
end)

-- Added by hyprmoncfg: its generated monitor rules load last, so nothing before this can override the applied layout.
do local path = os.getenv("HOME") .. "/.config/hypr/hyprmoncfg-monitors.lua"; local file = io.open(path, "r"); if file then file:close(); dofile(path) end end
