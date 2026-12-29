-- =============================================================================
-- rules.lua — window, workspace and layer rules
--
--     hl.window_rule({ name = "...", match = { class = "...", title = "..." }, <effects> })
--
-- Sizes are fractions of the monitor, not pixels, so one rule fits the laptop
-- panel (2560x1600 at 1.33) and the desktop monitor (2560x1440 at 1.0) alike.
-- =============================================================================

-- Size as a fraction of the monitor: { "monitor_w*0.75", "monitor_h*0.75" }.
-- `size` takes one expression string per axis.
local function frac(w, h)
    return { "monitor_w*" .. w, "monitor_h*" .. h }
end

local SHARE = require("windows").LARGE
local LARGE = frac(SHARE, SHARE)    -- overlay-sized windows (also SUPER+X)
local FULL  = frac(0.985, 0.97)     -- scratchpads: the screen minus a small gap

local PORTAL = "^(xdg-desktop-portal-gtk)$"

-- Suppress maximize requests from all apps
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})

-- Fix XWayland drag issues
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- -----------------------------------------------------------------------------
-- Floating utility windows
-- -----------------------------------------------------------------------------
local FLOAT_BY_CLASS = {
    { name = "float-pavucontrol", class = "^(pavucontrol)$" },
    { name = "float-nm-editor",   class = "^(nm-connection-editor)$" },
    { name = "float-polkit",      class = "^(org.kde.polkit)$" },
}

for _, rule in ipairs(FLOAT_BY_CLASS) do
    hl.window_rule({
        name  = rule.name,
        match = { class = rule.class },
        float = true,
    })
end

hl.window_rule({
    name  = "float-dolphin-dialog",
    match = {
        class = "^(org.kde.dolphin)$",
        title = "^(Copy|Move|Delete|Rename|Properties|Progress)",
    },
    float = true,
})

hl.window_rule({
    name  = "float-pip",
    match = { title = "^(Picture-in-Picture)$" },
    float = true,
})

-- -----------------------------------------------------------------------------
-- Sized, centered windows
-- -----------------------------------------------------------------------------

-- File picker (open / save) of every app. Floating keeps it above the app.
hl.window_rule({
    name   = "file-picker",
    match  = { class = PORTAL },
    float  = true,
    size   = frac(0.5, 0.6),
    center = true,
})

-- On the AI scratchpad it also keeps the focus until closed: a click on Claude
-- would raise Claude, which covers the whole screen, above it.
hl.window_rule({
    name  = "file-picker-ai",
    match = { class = PORTAL, workspace = "special:ai" },
    stay_focused = true,
})

-- Terminal opened at login (autostart.lua)
hl.window_rule({
    name   = "boot-terminal",
    match  = { title = "^(boot-terminal)$" },
    float  = true,
    size   = LARGE,
    center = true,
})

-- Music panel as a real window (window button in the panel): starts floating
-- at the overlay's size; tile it or move it to any workspace like any window.
hl.window_rule({
    name   = "music-window",
    match  = { title = "^(Music - Quickshell)$" },
    float  = true,
    size   = LARGE,
    center = true,
})

-- Small fixed-size terminals the bar opens; they fit every monitor.
hl.window_rule({
    name   = "bar-terminals",
    match  = { title = "^(cachy-update|agent-activity)$" },
    float  = true,
    size   = { 1000, 600 },
    center = true,
})

-- =============================================================================
-- Scratchpads — special workspaces toggled straight by the keybind
-- (hl.dsp.workspace.toggle_special, keybinds.lua). The first toggle creates
-- the workspace empty; the workspace.created hook below then launches its app
-- once, so a toggle never runs a script or polls hyprctl. The window rule
-- keeps the app there, matched by class so title changes never break it.
-- Not "silent": the window opens on the shown scratchpad and takes focus.
--
-- One table drives both the rules and the launcher hook:
--     name = { class, cmd, size, exclusive }
-- =============================================================================

local app = require("session").app

local SCRATCHPADS = {
    dropdown = { class = "dropdown",             cmd = "kitty --class dropdown",                  size = frac(0.935, 0.58) },
    tmux     = { class = "tmux",                 cmd = "kitty --class tmux tmux new -As scratch", size = FULL },
    ai       = { class = "com.anthropic.Claude", cmd = "claude-desktop",                          size = FULL, exclusive = true },
}

for name, pad in pairs(SCRATCHPADS) do
    hl.window_rule({
        name      = "scratchpad-" .. name,
        match     = { class = "^(" .. pad.class:gsub("%.", "\\.") .. ")$" },   -- regex: literal dots
        workspace = "special:" .. name,
        float     = true,
        size      = pad.size,
        center    = true,
    })
end

-- workspace.created fires after the workspace is set up. The window check
-- keeps a workspace that was created by a window moving onto it (the app is
-- already running) from launching a second copy.
hl.on("workspace.created", function(ws)
    local name = ws and ws.name or ""
    local pad = SCRATCHPADS[name:match("^special:(.+)$") or ""]
    if not pad then return end
    for _, w in ipairs(hl.get_windows()) do
        if w.class == pad.class then return end
    end
    hl.exec_cmd(app(pad.cmd))
end)

-- exclusive = true: only the pad's own app may open there. Hyprland opens new
-- windows on the shown special workspace; any other window is moved to the
-- normal workspace underneath, which also hides the scratchpad and focuses it.
-- Portal dialogs (file picker) and the screen-share picker stay with the app.
hl.on("window.open", function(w)
    local ws = w and w.workspace
    local pad = ws and SCRATCHPADS[ws.name:match("^special:(.+)$") or ""]
    if not (pad and pad.exclusive) or w.class == pad.class then return end
    if w.class:find("^xdg%-desktop%-portal") or w.class == "hyprland-share-picker" then return end

    local target = w.monitor and w.monitor.active_workspace
    if target then
        hl.dispatch(hl.dsp.window.move({ workspace = target, window = w }))
    end
end)

-- Official Spotify client: audio engine for the music panel, kept out of sight.
-- SUPER+SHIFT+M shows it (needed for login and its settings).
hl.window_rule({
    name      = "spotify-hidden",
    match     = { class = "^(Spotify)$" },
    workspace = "special:music silent",
})

-- =============================================================================
-- Layer rules — QuickShell surfaces animate themselves (components/controls/
-- ShellPanel.qml); Hyprland's layer animation would play on top of it.
-- Namespaces: qs-bar, qs-menu, qs-overlay, qs-osd, qs-notif, qs-wallpaper.
-- =============================================================================

hl.layer_rule({
    name    = "quickshell-no-anim",
    match   = { namespace = "^qs-" },
    no_anim = true,
})
