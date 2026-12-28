-- =============================================================================
-- power.lua — Hyprland side of the power modes (scripts/power-mode.sh)
--
-- Modes: low | balanced | max, persisted in ~/.local/state/quickshell/power-mode.
-- Gaming: flag file in $XDG_RUNTIME_DIR (gone after logout/reboot = always off
-- after a restart).
--
-- Read on every config load, like transparency.lua, so a reload or a login
-- always lands in the right mode. power-mode.sh writes the state, then runs
-- `hyprctl reload` only when the config side changes (to/from Low Power,
-- gaming on/off, panel rate).
--
--   panelHz()    laptop panel: 60 in Low Power, 120 in Balanced on battery (when
--                power-mode.sh found that the panel offers it), else nil = highest
--   animScale()  animation speed factor; < 1 = faster. Used by appearance.lua.
--   apply()      Low Power: blur + shadows off (after transparency.lua).
--                Gaming: tearing for fullscreen windows.
--                Called last from hyprland.lua.
-- =============================================================================

local M = {}

local MODE_FILE   = (os.getenv("HOME") or "") .. "/.local/state/quickshell/power-mode"
local GAMING_FILE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/gaming-mode"
local PANEL_FILE  = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/panel-hz"
local MODES       = { low = true, balanced = true, max = true }

function M.mode()
    local f = io.open(MODE_FILE, "r")
    if not f then return "balanced" end
    local mode = (f:read("*l") or ""):match("^%s*(%a+)")
    f:close()
    return MODES[mode] and mode or "balanced"
end

function M.gaming()
    local f = io.open(GAMING_FILE, "r")
    if not f then return false end
    f:close()
    return true
end

function M.panelHz()
    if M.mode() == "low" then return 60 end
    local f = io.open(PANEL_FILE, "r")
    if not f then return nil end
    local hz = f:read("*n")
    f:close()
    return hz
end

function M.animScale()
    return M.mode() == "low" and 0.7 or 1.0
end

function M.apply()
    if M.mode() == "low" then
        hl.config({
            decoration = {
                blur   = { enabled = false },
                shadow = { enabled = false },
            },
        })
    end

    if M.gaming() then
        -- pcall: a rejected key must not take the rest of the config down.
        -- Tearing needs the panel's GPU to support it: works in Discrete,
        -- likely not in Hybrid (panel on Intel).
        pcall(hl.config, {
            general = { allow_tearing = true },
        })
        pcall(hl.window_rule, {
            name      = "gaming-tearing",
            match     = { fullscreen = true },
            immediate = true,
        })
    end
end

return M
