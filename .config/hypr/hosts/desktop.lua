-- =============================================================================
-- Host: desktop  "mainframe"  (AMD 9800X3D + Nvidia RTX 3080 Ti)
--
-- Selected at runtime by hyprland.lua (hw.isLaptop false).
-- No touchpad / gestures on desktop.
-- =============================================================================

-- GPU pick. The 9800X3D's iGPU (AMD) has no display attached, but aquamarine
-- will still pick it as the primary renderer when it is enabled in firmware:
-- black screen, or every frame copied across GPUs. Pin to NVIDIA when present
-- (same rule as the SDDM greeter). No NVIDIA card -> aquamarine's default.
do
    local hw   = require("hw")
    local card = hw.cards()
    if card.nvidia then
        hl.env("AQ_DRM_DEVICES", hw.card(card.nvidia))
    end
end

-- Any display. `highrr` = highest refresh at the best resolution, read from
-- EDID, so no hardcoded 144-vs-165 to drift. Plain `preferred` follows the
-- EDID preferred-mode flag, which on many panels is 60 Hz.
-- Scale is a user preference, not hardware-detectable, so it stays explicit.
-- Add an explicit hl.monitor({ output = "<connector>", ... }) ABOVE this if
-- you attach a second display needing different settings.
hl.monitor({
    output   = "",
    mode     = "highrr",
    position = "auto",
    scale    = 1,
})

-- What Gaming mode does on the laptop, always on here. No toggle:
--   full power      power-mode.sh restore, at login
--   free GPU        llama-swap unloads an idle model by itself
--   tearing         only for fullscreen games that ask for it (VSync off), so
--                   video and everything else stays in sync
--   no idle         while a window is fullscreen: controller input does not
--                   count as activity
hl.config({ general = { allow_tearing = true } })

hl.window_rule({
    name  = "fullscreen-no-idle",
    match = { class = ".*" },
    idle_inhibit = "fullscreen",
})
