-- =============================================================================
-- Hyprland configuration (Lua; needs Hyprland >= 0.57)
--
-- Entry point. Hyprland sets package.path to
--     <configdir>/?.lua ; <configdir>/?/init.lua ; <system paths>
-- and watches every require()'d file, so editing any module below reloads the
-- config. A reload clears package.loaded for these modules: they run again.
--
-- One config for every machine. The host is detected at runtime (hw.lua);
-- hosts/laptop.lua and hosts/desktop.lua hold GPU, monitor and input settings.
-- hosts/local.lua (untracked, optional) is this machine's own overrides.
-- =============================================================================

local HOST = require("hw").isLaptop() and "laptop" or "desktop"

-- Order matters.
require("env")
require("session")       -- uwsm detection; keybinds/autostart use .app()
require("appearance")    -- sets the theme colors first
require("transparency")  -- after appearance: overrides its opacity/blur base
require("hosts." .. HOST)

-- Per-machine overrides. Loaded only when the file exists, so an error inside
-- it is reported like any other config error instead of being swallowed.
if package.searchpath("hosts.local", package.path) then
    require("hosts.local")
end

require("keybinds")
require("rules")
require("power").apply()    -- last: Low Power overrides blur, Gaming adds rules
require("autostart")
