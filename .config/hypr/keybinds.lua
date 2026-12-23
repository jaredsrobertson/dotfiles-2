-- =============================================================================
-- keybinds.lua — Keybindings
--
-- Key strings are '+'-separated: "SUPER + SHIFT + left".
-- Bind flags go in the options table:
--     { repeating = true }   repeats while held
--     { locked = true }      also works on the lock screen
--     { mouse = true }       mouse bind
--
-- This file is also the data source for the SUPER+/ overlay
-- (KeybindsOverlay.qml reads `hyprctl binds -j`). Use the local bind() helper:
--
--     section("Windows")
--     bind(keys, dispatcher, "Label")                 -- listed under Windows
--     bind(keys, dispatcher, "Label", opts)           -- with bind flags
--     bind(keys, dispatcher, "Label", opts, "Shown")  -- override displayed combo
--     bind(keys, dispatcher)                          -- bound, not listed
--
-- Overlay order = order in this file. Loops (arrows, 1-0) list one row for the
-- whole group via the "Shown" override and leave the rest unlisted.
-- =============================================================================

local MOD  = "SUPER"
local HOME = os.getenv("HOME")
local S    = HOME .. "/.config/scripts/"
local BIN  = HOME .. "/.local/bin/"

local SECTION = "Other"
local function section(name) SECTION = name end

local function bind(keys, dispatcher, label, opts, shown)
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    if label then
        o.desc = SECTION .. "|" .. label .. (shown and ("|" .. shown) or "")
    end
    return hl.bind(keys, dispatcher, o)
end

local function exec(cmd) return hl.dsp.exec_cmd(cmd) end
-- GUI apps get their own unit under uwsm (session.lua); scripts/IPC stay plain
local app = require("session").app
local function run(cmd) return exec(app(cmd)) end
-- QuickShell actions: Hyprland global shortcuts (shell.qml GlobalShortcut,
-- appid "shell"). In-process — no `quickshell ipc` client per key press.
local function qs(name) return hl.dsp.global("shell:" .. name) end

-- Hyprland refuses to pin a tiled, maximized or fullscreen window, without a
-- word on screen: restore and float it first, and say what happened. Unpinning
-- puts a window that was tiled back into the tiles of the current workspace.
local tiledBeforePin = {}               -- window address -> true
local function togglePin()
    local w = hl.get_active_window()
    if not w then return end
    local pin = not w.pinned
    if pin then
        if w.fullscreen > 0 then        -- 1 maximized, 2 fullscreen
            hl.dispatch(hl.dsp.window.fullscreen({
                mode = w.fullscreen == 1 and "maximized" or "fullscreen", action = "unset", window = w }))
        end
        tiledBeforePin[w.address] = not w.floating or nil
        hl.dispatch(hl.dsp.window.float({ action = "enable", window = w }))
    end
    hl.dispatch(hl.dsp.window.pin({ action = pin and "enable" or "disable", window = w }))
    if not pin and tiledBeforePin[w.address] then
        tiledBeforePin[w.address] = nil
        hl.dispatch(hl.dsp.window.float({ action = "disable", window = w }))
    end
    hl.dispatch(exec("quickshell ipc call shell osdText 󰐃 " .. (pin and "Pinned" or "Unpinned")))
end

local DIRECTIONS = { "left", "right", "up", "down" }

-- =============================================================================
section("Apps")
-- =============================================================================
bind(MOD .. " + Q",         run("kitty"),                                         "Terminal")
-- Scratchpads: first toggle launches the app (rules.lua workspace.created)
bind(MOD .. " + grave",     hl.dsp.workspace.toggle_special("dropdown"),          "Dropdown terminal")
bind(MOD .. " + Z",         hl.dsp.workspace.toggle_special("tmux"),              "Tmux")
bind(MOD .. " + E",         run("dolphin"),                                       "File manager")
bind(MOD .. " + SHIFT + E", run("kitty -e yazi"),                                 "Terminal file manager")
bind(MOD .. " + B",         run("env MOZ_APP_REMOTINGNAME=zen-default zen-browser"), "Browser")
bind(MOD .. " + A",         hl.dsp.workspace.toggle_special("ai"),                "Claude")
bind(MOD .. " + SHIFT + A", exec(BIN .. "agent --ptt"),                         "Voice agent: talk (push-to-talk)")
bind(MOD .. " + M",         qs("music"),                                          "Music panel")
bind(MOD .. " + SHIFT + M", hl.dsp.workspace.toggle_special("music"),             "Spotify app")

-- =============================================================================
section("Shell")
-- =============================================================================
bind(MOD .. " + SPACE",     qs("launcher"),         "Launcher")
bind(MOD .. " + Escape",    qs("launcherCommands"), "Command palette")
bind(MOD .. " + O",         qs("menu"),             "Control center")
bind(MOD .. " + SHIFT + V", qs("clipboard"),        "Clipboard history")
bind(MOD .. " + slash",     qs("keybinds"),         "Keybind help")
bind(MOD .. " + SHIFT + O", qs("barPosition"),      "Flip bar position")

-- =============================================================================
section("Windows")
-- =============================================================================
bind(MOD .. " + C", hl.dsp.window.close(),                      "Close window")
bind(MOD .. " + F", hl.dsp.window.fullscreen(),                 "Fullscreen")
bind(MOD .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }), "Maximize (bar stays)")
bind(MOD .. " + V", hl.dsp.window.float({ action = "toggle" }), "Toggle floating")
bind(MOD .. " + SHIFT + P", togglePin,                          "Pin window on all workspaces")
bind(MOD .. " + J", hl.dsp.layout("togglesplit"),               "Toggle split")
bind("ALT + Tab",   hl.dsp.focus({ last = true }),               "Last window")

for i, dir in ipairs(DIRECTIONS) do
    bind(MOD .. " + " .. dir, hl.dsp.focus({ direction = dir }),
        i == 1 and "Focus window" or nil, nil, "Super + Arrows")
end
for i, dir in ipairs(DIRECTIONS) do
    bind(MOD .. " + SHIFT + " .. dir, hl.dsp.window.swap({ direction = dir }),
        i == 1 and "Swap window" or nil, nil, "Super + Shift + Arrows")
end

local RESIZE = { left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }
for i, dir in ipairs(DIRECTIONS) do
    local d = RESIZE[dir]
    bind(MOD .. " + CTRL + " .. dir, hl.dsp.window.resize({ x = d[1], y = d[2], relative = true }),
        i == 1 and "Resize window" or nil, { repeating = true }, "Super + Ctrl + Arrows")
end

-- One overlay row for both mouse binds
bind(MOD .. " + mouse:272", hl.dsp.window.drag(),   "Drag / resize window", { mouse = true }, "Super + LMB / RMB")
bind(MOD .. " + mouse:273", hl.dsp.window.resize(), nil,                    { mouse = true })

-- =============================================================================
section("Groups")
-- =============================================================================
bind(MOD .. " + I", hl.dsp.group.toggle(), "Toggle group")

for i, dir in ipairs(DIRECTIONS) do
    bind(MOD .. " + SHIFT + CTRL + " .. dir, hl.dsp.window.move({ into_group = dir }),
        i == 1 and "Move into group" or nil, nil, "Super + Ctrl + Shift + Arrows")
end

bind(MOD .. " + SHIFT + I",    hl.dsp.window.move({ out_of_group = true }), "Move out of group")
bind(MOD .. " + bracketright", hl.dsp.group.next(), "Next / previous in group", nil, "Super + [ / ]")
bind(MOD .. " + bracketleft",  hl.dsp.group.prev())

-- =============================================================================
section("Workspaces")
-- =============================================================================
-- i % 10 maps workspace 10 to key 0. Two loops so each label's row stays
-- next to its own group in the overlay.
for i = 1, 10 do
    bind(MOD .. " + " .. (i % 10), hl.dsp.focus({ workspace = i }),
        i == 1 and "Switch to workspace" or nil, nil, "Super + 1-0")
end
for i = 1, 10 do
    bind(MOD .. " + SHIFT + " .. (i % 10), hl.dsp.window.move({ workspace = i }),
        i == 1 and "Move window to workspace" or nil, nil, "Super + Shift + 1-0")
end

bind(MOD .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), "Next / previous workspace", nil, "Super + Scroll")
bind(MOD .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
bind(MOD .. " + D",          exec(S .. "empty-workspace.sh"),                    "Next empty workspace")
bind(MOD .. " + TAB",        exec(S .. "overview.sh"),                           "Overview")
bind(MOD .. " + S",          hl.dsp.workspace.toggle_special("magic"),           "Scratchpad")
bind(MOD .. " + SHIFT + S",  hl.dsp.window.move({ workspace = "special:magic" }), "Move to scratchpad")

-- =============================================================================
section("Appearance")
-- =============================================================================
bind(MOD .. " + T",         exec(BIN .. "theme-switch next"),            "Next theme")
bind(MOD .. " + SHIFT + T", qs("themes"),                          "Theme picker")
bind(MOD .. " + W",         exec(S .. "wallpaper.sh new"),               "New wallpaper design")
bind(MOD .. " + SHIFT + W", qs("wallpaperCycle"),                        "Wallpaper: solid / still / animated")
bind(MOD .. " + G",         exec(S .. "transparency-toggle.sh global"),  "Cycle transparency (all)")
bind(MOD .. " + SHIFT + G", exec(S .. "transparency-toggle.sh window"),  "Cycle transparency (window)")

-- =============================================================================
section("Capture")
-- =============================================================================
bind("Print",               exec(S .. "screenshot.sh region"),    "Screenshot region")
bind(MOD .. " + Print",     exec(S .. "screenshot.sh screen"),    "Screenshot screen")
bind(MOD .. " + SHIFT + R", exec(S .. "screen-record.sh region"), "Record region (toggle)")
bind(MOD .. " + CTRL + R",  exec(S .. "screen-record.sh screen"), "Record screen (toggle)")
bind(MOD .. " + SHIFT + Print", exec(S .. "ocr.sh"),              "Copy text from region (OCR)")
bind(MOD .. " + SHIFT + C", exec("hyprpicker -a"),                "Pick color")

-- =============================================================================
section("Session")
-- =============================================================================
bind(MOD .. " + backspace", exec("loginctl lock-session"), "Lock")

-- =============================================================================
-- Media keys — bound, not listed in the overlay (labelled on the keyboard)
-- =============================================================================
local OSD_REPEAT = { locked = true, repeating = true }
local OSD_ONCE   = { locked = true }

-- Volume: wpctl only; the OSD follows PipeWire (components/osd/Osd.qml).
-- Brightness: brightness.sh up/down also feeds the OSD.
local SINK = "@DEFAULT_AUDIO_SINK@"
bind("XF86AudioRaiseVolume",  exec("wpctl set-volume -l 1.0 " .. SINK .. " 5%+"), nil, OSD_REPEAT)
bind("XF86AudioLowerVolume",  exec("wpctl set-volume " .. SINK .. " 5%-"),        nil, OSD_REPEAT)
bind("XF86AudioMute",         exec("wpctl set-mute " .. SINK .. " toggle"),       nil, OSD_ONCE)
bind("XF86AudioMicMute",      exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), nil, OSD_ONCE)
bind("XF86MonBrightnessUp",   exec(S .. "brightness.sh up"),   nil, OSD_REPEAT)
bind("XF86MonBrightnessDown", exec(S .. "brightness.sh down"), nil, OSD_REPEAT)

-- Through the music daemon (via QuickShell): it knows which player is active
-- (YouTube/mpv, Spotify on this computer or on another Connect device)
bind("XF86AudioPlay",  qs("mediaToggle"), nil, OSD_ONCE)
bind("XF86AudioPause", qs("mediaToggle"), nil, OSD_ONCE)
bind("XF86AudioNext",  qs("mediaNext"),   nil, OSD_ONCE)
bind("XF86AudioPrev",  qs("mediaPrev"),   nil, OSD_ONCE)
