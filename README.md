# hyprland-dots

> Solarized Pink Pulsar — a Hyprland + Quickshell desktop setup (bar, flyouts, launcher, notifications) with a matching shell/terminal/theme config.

<p align="center">
  <b>Hyprland</b> · <b>Quickshell</b> · <b>PipeWire</b> · <b>Foot</b> · <b>Solarized Pink</b>
</p>

---

## ✨ What's included

- **Hyprland** (Lua config) — tiling, keybinds, rules, autostart.
- **Quickshell shell** (PulsarShell-derived, trimmed to what’s used):
  - top bar (workspaces, window title, clock, tray, temp, CPU/RAM, volume, wifi, BT, battery)
  - flyouts (audio/mic, wifi, bluetooth, power, date)
  - centered app launcher (`Super + R`)
  - notifications (Quickshell D-Bus daemon)
- **Audio** — PipeWire + rnnoise virtual mic (`Mic`) + per-app volume control.
- **Bluetooth** — click-driven `bluetoothctl` flow (trust/pair/connect, A2DP profile) with a real agent session during pairing.
- **Terminal / shell** — foot, starship, fastfetch (custom ASCII), btop.
- **Theming** — GTK 3/4 settings, JetBrainsMono Nerd Font, Solarized Pink theme values.
- **Optional (installer prompt)** — QEMU/KVM + virt-manager stack, and the repo nftables firewall config.

> Not included on purpose: lock screen, wallpaper picker UI, auth/polkit UI, audio OSD, and machine-specific bootloader/kernel/GPU/firmware setup.

## 🚀 Quick install (Arch Linux)

```bash
git clone https://github.com/realizer5/hyprland-dots
cd hyprland-dots
./install.sh
```

The installer is interactive and asks before each major step:

1. **Install packages** from `scripts/package.lst` (repo + AUR)
2. Pick an **AUR helper** (`yay` or `paru`) if you don’t have one
3. **Copy configs** into `~/.config` (backs up existing `~/.config/quickshell`)
4. (optional) Install **QEMU/KVM + virt-manager** VM stack
5. (optional) Install **nftables** firewall config

Non-interactive (installs packages + configs, skips VM/nftables):

```bash
./install.sh --yes
```

> Review `scripts/package.lst` before running on a new machine. The script does **not** install kernel/bootloader/GPU drivers.

## 📦 Packages

- `scripts/package.lst` — curated desktop package list (Hyprland + Quickshell + PipeWire + foot + apps).
- `scripts/vm.lst` — optional QEMU/KVM/virt-manager packages.

The installer splits repo vs AUR packages automatically and uses `yay` or `paru` for AUR.

## ⌨️ Keybinds (highlights)

| Key | Action |
|---|---|
| `Super + Enter` | Terminal (foot) |
| `Super + R` | App launcher |
| `Super + Alt + B` | Toggle bar (state remembered) |
| `Super + Q` | Close window |
| `Super + F` | Fullscreen |
| `Super + Space` | Toggle floating |
| `Super + Shift + P` | Pin floating window (shows on all workspaces) |
| `Super + H/J/K/L` | Focus left/down/up/right |
| `Super + Shift + H/J/K/L` | Move window |
| `Super + Ctrl + H/J/K/L` | Resize window (hold to repeat) |
| `Super + mouse:272` | Move window (drag) |
| `Super + mouse:273` | Resize window (drag) |
| `Super + 1..0` | Workspaces 1..10 |

> Full config: `configs/hypr/hyprland.lua`

## 🔊 Audio & Mic

- **Audio tab**: output volume, output routes/devices (Speakers / Headphones / Bluetooth), per-app “Now playing” volume & mute.
- **Mic tab**: input volume, input routes, apps using mic, and **Default input** selection.
- Bluetooth devices show as `Bluetooth – <name>` and are kept distinct from built-in audio.
- Switching to a **Bluetooth mic** selects the HSP/HFP profile (needed for BT mic) — BT audio quality drops in HSP/HFP (Bluetooth limitation). Switch back to the BT output (A2DP) for high quality.
- Mic noise suppression is provided by PipeWire rnnoise filter: `configs/pipewire/pipewire.conf.d/99-input-denoising.conf` (source name: `Mic`).

##  Bluetooth

- The Bluetooth flyout is **click-driven** (no background agent/scan/connect loop).
- Connect/Pair uses a real `bluetoothctl` agent session (`NoInputNoOutput`) via `configs/quickshell/scripts/bt-action.sh`, then trusts the device and applies an A2DP profile so it shows up as an audio output.
- If a device gets stuck after a bad pairing attempt: **Forget** it in the flyout, then **Pair & connect** again.

## 🔥 nftables (optional)

The repo includes the current nftables config at `configs/system/nftables.conf` (and the installer can install it to `/etc/nftables.conf`). It’s a simple desktop firewall:

- default **drop** inbound, **accept** outbound
- allows loopback, established/related, ICMP/ICMPv6, IGMP
- allows DHCP/DNS from `virbr0` (libvirt VMs) and forwards `virbr0` traffic

Install manually:

```bash
sudo cp configs/system/nftables.conf /etc/nftables.conf
sudo systemctl enable --now nftables
```

## 🖥️ Virtual machines (optional)

`scripts/vm.lst` + the installer option installs QEMU/KVM/libvirt/virt-manager:

```bash
# if you skipped it in the installer
sudo pacman -S --needed qemu-desktop libvirt virt-manager edk2-ovmf dnsmasq iptables-nft
sudo systemctl enable --now libvirtd
sudo usermod -aG libvirt,kvm $USER
# then log out/in
```

## 🧩 Config layout

```text
configs/
  hypr/           Hyprland Lua config
  quickshell/     bar / launcher / notifications / flyouts / services
  pipewire/       rnnoise mic filter
  foot/           terminal
  fastfetch/      fastfetch + custom ASCII
  gtk-3.0/ gtk-4.0/  GTK settings
  system/         nftables.conf (optional)
scripts/
  startup.sh      interactive installer
  package.lst     curated package list
  vm.lst          optional VM packages
install.sh        entrypoint (logs to startup.log)
```

## 📝 Notes

- Notifications: Quickshell owns the D-Bus notification daemon — don’t run `dunst` alongside it.
- `playerctl` is used for media keybinds.
- `chwal` is referenced by Hyprland for wallpaper switching but is a local script (not in the package list).
- If tray icons don’t show, install a tray app (e.g. `nm-applet`, `blueman-applet`) — the tray only appears when an app registers.
- After editing Quickshell QML, restart: `pkill -x quickshell; quickshell &`

## Credits

Built by **realizer** & **syn**. Quickshell shell pieces derived from PulsarShell.
