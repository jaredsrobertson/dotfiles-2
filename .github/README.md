# dotfiles-2

CachyOS + Hyprland (Lua config) + QuickShell, shared by a laptop and a desktop. One repository, no per-machine branches: the host is detected at runtime.

| Host | Hardware |
|---|---|
| laptop | Lenovo Legion Pro 5, i7-13700HX, RTX 4070 Laptop (Hybrid/Discrete MUX) |
| desktop | 9800X3D, RTX 3080 Ti |

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/jaredsrobertson/dotfiles-2/main/.config/dotfiles/bootstrap.sh | bash
~/.local/bin/dots setup
```

`bootstrap.sh` clones a bare repo into `~/.dotfiles` and checks it out into `$HOME`; files in the way are moved to `~/.dotfiles-backup/`. Day to day the repo is used through the fish function `dotfiles` (`dotfiles status`, `dotfiles add <file>`; untracked files are hidden, add new ones explicitly).

## `dots`

| Command | Does | Root |
|---|---|---|
| `dots setup` | fresh machine: packages, system, apply, dns | asks |
| `dots update` | pull (refuses over local changes), then apply | no |
| `dots apply` | per-user steps: repo settings, theme files, links for Zen and the laptop preset, reload | no |
| `dots packages` | install `packages/base.txt` (+ `laptop.txt`) with paru | paru asks |
| `dots system` | build + install the `dotfiles-system` package | pacman asks |
| `dots dns [provider]` | system DNS for every network: show it, or switch (`adguard`, `cloudflare`, `google`, `quad9`, `auto`; `on` = AdGuard, `off` = auto) | helper |
| `dots autologin on\|off` | hyprlock as login screen on this machine | sudo |
| `dots agent` | clone or update `computer-agent`, run its installer | its installer asks |
| `dots doctor` | read-only health report | no |

Every command checks before it acts; re-running is safe.

## What runs as root

Only the `dotfiles-system` package (`.config/dotfiles/system/`), installed by pacman:

- `/usr/lib/dotfiles/power-helper`, `update-greeter`, `boot-windows`, `set-dns`: four helpers that accept fixed arguments only
- `/etc/sudoers.d/dotfiles`: passwordless rule for those four, group `wheel`
- `/etc/modprobe.d/legion-on-demand.conf`
- `mt7925-bluetooth.service` with its helper `unload-mt7925-bt`: at shutdown, unloads the driver of a MediaTek MT7925 Bluetooth chip, which can hang over a reboot. Does nothing on machines without that chip
- SDDM greeter: `/etc/sddm.conf.d/10-hyprland.conf`, theme `/usr/share/sddm/themes/hypr-greeter/`, and the Hyprland config the greeter runs in (`/var/lib/sddm/.config/hypr/`)

`pacman -R dotfiles-system` removes these files. Run `dots dns off` and `dots autologin off` first. What the helpers and `dots` wrote later belongs to no package and stays: `/etc/sddm.conf`, `/etc/NetworkManager/conf.d/dotfiles-dns.conf`, the `/etc/resolv.conf` link and the greeter's `theme.conf`. Nothing in `$HOME` is ever run as root.

DNS is one system-wide choice, AdGuard by default: `dots dns <provider>` and the DNS picker on the Wi-Fi page set the same thing (`/usr/lib/dotfiles/set-dns` writes `/etc/systemd/resolved.conf.d/dotfiles-dns.conf`). Lookups are encrypted (DNS over TLS) and never fall back to plain DNS, so a network that blocks port 853 has no DNS until `auto` is chosen. `auto` hands DNS back to each network, unencrypted, which some public Wi-Fi login pages need too. The choice is remembered per machine.

## Layout

| Path | What |
|---|---|
| `.config/dotfiles/` | setup material: `bootstrap.sh`, package lists, system package, ignore file |
| `.local/bin/dots` | setup command |
| `.config/hypr/` | Hyprland Lua config; `hosts/` per machine, `hosts/local.lua` untracked override |
| `.config/quickshell/` | bar, control center, launcher, clipboard, keybinds, themes, music panel, animated wallpaper |
| `.config/scripts/` | runtime glue called by keybinds, hypridle and QuickShell |
| `.local/bin/theme-switch` | theme engine: one JSON per theme → every app |

State lives in `~/.local/state/dotfiles/`, never in the repo.

## Related

`computer-agent`: the local AI agent, its own repository. This repo holds only its settings (`.config/computer-agent/config.toml`), a keybind and the bar's AI page (voice, model, link to the chat page).
