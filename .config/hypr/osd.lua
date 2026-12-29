-- =============================================================================
-- osd.lua — short message in the QuickShell OSD
--
--   require("osd")("󰐃", "Pinned")
-- =============================================================================

-- The text can hold a window's class: always one quoted word for the shell
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

return function(icon, text)
    hl.exec_cmd("quickshell ipc call shell osdText " .. quote(icon) .. " " .. quote(text))
end
