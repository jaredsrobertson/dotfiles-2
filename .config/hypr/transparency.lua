-- =============================================================================
-- transparency.lua — window transparency presets (solid / blur / glass)
--
-- All windows (saved in ~/.local/state/quickshell/transparency-mode):
--   apply(mode)      set it, nothing else. Runs on every config load with the
--                    saved mode, so a reload or a login comes back right
--   set(mode)        save and apply it. Also drops every window's own look, so
--                    "all" means all. QuickShell's tile calls this
--   cycle()          solid -> blur -> glass -> solid (SUPER+G)
--
-- Focused window only, until it closes:
--   cycleWindow()    auto -> solid -> blur -> glass -> auto (SUPER+SHIFT+G);
--                    auto = follows the mode of all windows
-- =============================================================================

local osd = require("osd")

local M = {}

M.PRESETS = {
    solid = {
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        blur = { enabled = false },
    },
    blur = {
        active_opacity   = 0.97,
        inactive_opacity = 0.90,
        blur = { enabled = true, xray = true, passes = 2 },
    },
    glass = {
        active_opacity   = 0.95,
        inactive_opacity = 0.85,
        blur = { enabled = false, xray = false, passes = 1 },
    },
}

local STATE_FILE = (os.getenv("HOME") or "") .. "/.local/state/quickshell/transparency-mode"

function M.current()
    local f = io.open(STATE_FILE, "r")
    if not f then return "solid" end
    local mode = (f:read("*l") or ""):match("^%s*(%a+)")
    f:close()
    return M.PRESETS[mode] and mode or "solid"
end

function M.apply(mode)
    if not M.PRESETS[mode] then mode = "solid" end
    hl.config({ decoration = M.PRESETS[mode] })
end

local NEXT = { solid = "blur", blur = "glass", glass = "solid" }
local ICON = { solid = "󰈈", blur = "󰂵", glass = "󰌵", auto = "󰑓" }

-- Window props. opacity has no "unset": plain factors of 1.0 (no `override`)
-- leave the opacity of all windows untouched, which is the same thing.
local OWN = {
    auto  = { opaque = "unset", opacity = "1.0 1.0 1.0" },
    solid = { opaque = "1",     opacity = "1.0 1.0 1.0" },
    blur  = { opaque = "0",     opacity = "0.90 override 0.80 override 1.0 override" },
    glass = { opaque = "0",     opacity = "0.94 override 0.86 override 1.0 override" },
}
local OWN_NEXT = { auto = "solid", solid = "blur", blur = "glass", glass = "auto" }
local own = {}                      -- window address -> its mode, unless auto

local function setOwn(w, mode)
    for prop, value in pairs(OWN[mode]) do
        hl.dispatch(hl.dsp.window.set_prop({ window = w, prop = prop, value = value }))
    end
end

-- Renamed into place: QuickShell reads the file when it changes
local function save(mode)
    local f = io.open(STATE_FILE .. ".tmp", "w")
    if not f then return end
    f:write(mode, "\n")
    f:close()
    os.rename(STATE_FILE .. ".tmp", STATE_FILE)
end

function M.set(mode)
    save(mode)
    -- Every window, not only those in `own`: that list is gone after a reload
    for _, w in ipairs(hl.get_windows()) do setOwn(w, "auto") end
    own = {}
    M.apply(mode)
    osd(ICON[mode], "Transparency, all windows: " .. mode)
end

function M.cycle() M.set(NEXT[M.current()]) end

function M.cycleWindow()
    local w = hl.get_active_window()
    if not w then return end
    local mode = OWN_NEXT[own[w.address] or "auto"]
    own[w.address] = mode ~= "auto" and mode or nil
    setOwn(w, mode)
    osd(ICON[mode], "Transparency, " .. w.class .. ": " .. (mode == "auto" and "follows all" or mode))
end

M.apply(M.current())

return M
