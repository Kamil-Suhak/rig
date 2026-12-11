# Machine & Environment Profile

Factual baseline of the developer's daily-driver Linux workstation so assistant sessions don't need to re-discover hardware, dotfiles, or known quirks.

---

## Hardware
- **Laptop:** HP Pavilion x360 2-in-1 Laptop 14-ek0xxx (Board `8A34`, Intel Core i5-1235U, 15 GiB RAM, Intel Iris Xe `i915`).
- **Displays (Hyprland Lua config):**
  - `HDMI-A-1`: `2560x1440@144`, `position = "0x0"`, `scale = 1.25` (logical `2048x1152`).
  - `eDP-1`: `1920x1080@60`, `position = "304x1152"`, `scale = 1.333333` (logical `1440x810`).
- **Wireless (`0000:03:00.0` / `0bda:b00c`):** Realtek RTL8822CE combo M.2 Key-E card (2×2 antennas, socketed), `rtw88_8822ce` + `btusb` (Bluetooth 5.1, no LE Audio).
- **Peripherals:**
  - **Headphones:** JBL Tune 730BT (`34:51:6F:32:A5:BC`) — supports `a2dp-sink` (AAC), `a2dp-sink-sbc_xq`, `a2dp-sink-sbc`.
  - **Mouse / Touchpad:** Logitech Bolt USB Receiver (`046d:c548`); laptop touchpad `syna32c7:00-06cb:cecd-touchpad` uses `adaptive` accel while mice use `flat`.

---

## OS, Desktop & Tooling Stack
- **Distro & Packages:** EndeavourOS (Arch Linux), `pacman` + `yay`, plus `aur-safe` (`~/.local/bin/aur-safe`) for pre-build `gemini-decision-1` AUR `PKGBUILD` audits.
- **Compositor & Shell:** Hyprland (Lua config at `~/.config/hypr/hyprland.lua` + `keybinds.lua`, launched via `greetd` / `start-hyprland`), `zsh` + Starship, `ghostty` + `pty-ring`, `micro` (`EDITOR`/`VISUAL`).
- **Desktop Services:** Quickshell (Bar, Popovers, CommandDock, Notifications, OSD, LockScreen, Greeter via `cage` + `greetd`), `hyprpaper`, `hypridle`.
- **Audio & Portals:** PipeWire + WirePlumber (`pipewire-pulse`), `xdg-desktop-portal-hyprland` + `xdg-desktop-portal-gtk`.
- **Dotfiles & Knowledge Base:**
  - Repo source of truth: `~/code/projects/rig` (`personal` workspace, synced via `rig apply`).
  - Obsidian vault: `~/notes` (`wiki/Projects/<repo>/`, continuous `obsidian-sync.service`).
  - Secrets: `GEMINI_API_KEY` stored in `~/.config/environment.d/rig.conf`.

---

## Known Quirks & Active Workarounds
- **RTL8822CE Wi-Fi/BT coexistence:** Sharing the RF path with active Wi-Fi can cause Bluetooth audio tearing and occasional `rtw88` firmware hangs (`failed to leave lps state` / `failed to get tx report from firmware`).
  - Active overrides: `/etc/modprobe.d/rtw88.conf` (`disable_lps_deep=y`, `disable_aspm=y`, `disable_msi=y`) and `/etc/NetworkManager/conf.d/wifi-powersave.conf` (`wifi.powersave = 2`).
- **Brave Wayland:** `~/.config/brave-flags.conf` sets `--ozone-platform-hint=auto` (managed via `rig`).
- **Antigravity Remote Control:** Restart via `agy remote-control stop && agy remote-control start` (bare `systemctl --user restart antigravity-cli-daemon.service` fails with `not signed in`).
