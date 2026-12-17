-- =============================================================================
-- env.lua — environment variables
--
-- hl.env(name, value)          sets the variable for Hyprland and its children
-- hl.env(name, value, true)    also pushes it to systemd --user and the dbus
--                              activation environment
--
-- hl.env is reload-safe: when the value is unchanged it does nothing.
-- Session units get the whole environment once at login (autostart.lua runs
-- dbus-update-activation-environment --systemd --all), so the third argument
-- is only needed for values that must reach units started before that.
-- =============================================================================

-- --- NVIDIA ---
-- LIBVA_DRIVER_NAME and __GLX_VENDOR_LIBRARY_NAME stay unset: libva and glvnd
-- pick the driver of the GPU in use (Intel in Hybrid, NVIDIA otherwise).
-- NVD_BACKEND is read only by nvidia-vaapi-driver; harmless elsewhere.
-- The GPU pick (AQ_DRM_DEVICES) is in hosts/*.lua.
hl.env("NVD_BACKEND", "direct")

-- --- Cursor ---
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- --- Wayland / toolkits ---
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("CLUTTER_BACKEND", "wayland")

-- --- Session ---
hl.env("XDG_CURRENT_DESKTOP", "Hyprland", true)
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
