-- =============================================================================
-- autostart.lua — session start
--
-- Everything here is inside hl.on("hyprland.start", ...): Lua has no
-- exec-once, and a bare hl.exec_cmd() runs on every config parse (every
-- reload, including each theme switch).
--
-- Long-running daemons are systemd user units (~/.config/systemd/user, plus
-- the units hypridle and hyprpolkitagent ship): restart on failure, logs in
-- the journal (journalctl --user -u <unit>), stopped with the session
-- (PartOf=graphical-session.target).
--
-- One rule: no session unit is enabled. All are started here, after the
-- environment import, so they see the same environment as Hyprland's
-- children, with or without uwsm.
-- =============================================================================

local HOME  = os.getenv("HOME")
local S     = HOME .. "/.config/scripts/"
local app   = require("session").app
local STATE = HOME .. "/.local/state"

local units = {
    "quickshell",
    "hypridle", "hyprpolkitagent",
    "cliphist@text", "cliphist@image",
    "cachy-update-tray",
}

if require("hw").isLaptop() then
    units[#units + 1] = "easyeffects"   -- speaker DSP preset
    units[#units + 1] = "edgepad"       -- touchpad edge controls
end

-- computer-agent's voice loop, on a machine that opted in (its install.sh
-- --enable-voice writes this file; --disable-voice removes it).
local voice = io.open(STATE .. "/computer-agent/voice-autostart")
if voice then
    voice:close()
    units[#units + 1] = "agent-voice"
end

hl.on("hyprland.start", function()
    -- Login lock (autologin setups): first, before anything else is on screen.
    -- Does nothing unless `dots autologin on` was run on this machine.
    hl.exec_cmd(S .. "login-lock.sh")

    -- One ordered chain:
    --   1. hand Hyprland's environment (WAYLAND_DISPLAY, QT_*, cursor, …) to
    --      systemd + dbus
    --   2. wait for the login lock, if there is one
    --   3. wallpaper daemon, then (first login only) generate the theme files:
    --      theme-switch paints the wallpaper, so awww must be up first
    --   4. start the other units
    hl.exec_cmd([==[sh -c '
        dbus-update-activation-environment --systemd --all
        ~/.config/scripts/login-lock.sh wait
        systemctl --user start awww-daemon
        [ -f "$1/quickshell/theme-wallpaper.png" ] && [ -f ~/.config/hypr/theme/colors.lua ] \
            || ~/.local/bin/theme-switch "$(cat "$1/dotfiles/theme" 2>/dev/null || echo tokyo-night)"
        shift
        systemctl --user start --no-block "$@"
    ' sh ]==] .. STATE .. " " .. table.concat(units, " ") .. " >/dev/null 2>&1")

    -- Power mode: re-apply the saved mode's system side (ppd profile,
    -- nvidia-powerd, scx). The Hyprland side is read with the config.
    hl.exec_cmd(S .. "power-mode.sh restore")

    -- Session window
    hl.exec_cmd(S .. "login-lock.sh wait; " .. app("kitty --title boot-terminal"))
end)
