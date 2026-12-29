# User memory (all projects)

## Me
Jared. Self-taught dev: Python, JS/TS, React, Firebase, Linux. Terse replies: no filler, fragments fine, exact technical terms. Decide before coding; ask when a choice is mine. YAGNI. Challenge my assumptions.

## Machine
- CachyOS (Arch), Hyprland 0.57 (Lua config only), QuickShell 0.3.x, kitty, uwsm session.
- Laptop: Lenovo Legion Pro 5 (i7-13700HX, RTX 4070 Laptop, Hybrid/Discrete MUX). Desktop: 9800X3D + RTX 3080 Ti. Same dotfiles, host detected at runtime.
- My interactive shell is **fish**: commands for me to paste must be fish-compatible. No heredocs in fish; multi-line bash → I copy it and run `wl-paste | bash`. Quote file names with parentheses.
- In fish, `grep`/`cat`/`du`/`top` are abbreviations for rg/bat/dust/btop (interactive only; scripts get the real tools).
- No `sudo` from you (denied). Give me the root command and say what it changes.

## Git
- Commits are mine: no co-author trailers, no generated-by lines, no tool names in commit messages, code comments or READMEs.

## Dotfiles
- Bare repo: `git --git-dir=$HOME/.dotfiles --work-tree=$HOME` (fish function `dotfiles`). Public on GitHub (jaredsrobertson/dotfiles-2): never commit secrets, tokens, Wi-Fi UUIDs.
- Untracked files are hidden (`status.showUntrackedFiles no`): add new files explicitly.
- Setup command: `dots` (`setup`, `update`, `apply`, `packages`, `system`, `dns [provider]`, `autologin on|off`, `agent`, `doctor`). Setup material in `.config/dotfiles/` (package lists, `system/` = the `dotfiles-system` pacman package: root helpers in `/usr/lib/dotfiles`, sudoers rule, modprobe conf).
- Layout: `.config/hypr/*.lua` (`hosts/` per machine, `hosts/local.lua` untracked override), `.config/quickshell/` (shell.qml, globals/, components/), `.config/scripts/` (runtime glue only), `.local/bin/theme-switch`.
- State lives in `~/.local/state/dotfiles/` and `~/.local/state/quickshell/`, never in the repo.
- Theme: `theme-switch` writes generated files (ignored): hypr/theme/colors.lua, hypr/theme/hyprlock-colors.conf, kitty current-theme.conf, drift/config.toml, qt6ct/qt6ct.conf and ~/.local/share/color-schemes/Dotfiles-*.colors (Qt and KDE apps), ~/.local/share/themes/Dotfiles-*/ (GTK 3 themes, which also color Zen through `.config/dotfiles/zen/`), resolved-colors.json and themes-index.json (QuickShell reads them live). Edit the generator, not the output. A theme is one JSON in `.config/themes/` with an `order` key; `glyphs` names its four fastfetch colors (kitty slots 17-20).
- Hyprland reloads on any edit to a required .lua file. Check with `hyprctl configerrors`.
- QuickShell reloads on save. Runs as user unit `quickshell` (`systemctl --user restart quickshell`, logs `journalctl --user -u quickshell`). QML in subdirectories must import globals with the right number of `../`.
- Session daemons are user units started by `hypr/autostart.lua`; none is enabled. Laptop-only units are added there by `hw.isLaptop()`. GUI apps launch through `uwsm app --` when `DOTFILES_UWSM=1` (hypr/session.lua).
- Local AI agent: separate repo `computer-agent`; this repo holds only `.config/computer-agent/config.toml`.

## Testing instructions for me
State preconditions up front (battery/AC, apps to close, mode/brightness), what a test script changes, and how it restores state.
