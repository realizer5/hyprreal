# HYPRREAL art

> HYPRREAL — a Hyprland + Quickshell desktop setup (bar, flyouts, launcher, notifications) with a matching shell/terminal/theme config.

<p align="center">
  <b>Hyprland</b> · <b>Quickshell</b> · <b>PipeWire</b> · <b>Foot</b> · <b>HYPRREAL</b>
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
- **Power** — circular battery meter with charging, plugged-in, and on-battery status.
- **Bluetooth** — click-driven `bluetoothctl` flow (trust/pair/connect, A2DP profile) with a real agent session during pairing.
- **Notifications** — the Theme flyout can toggle notification popups over fullscreen applications.
- **Terminal / shell** — foot, starship, fastfetch (custom ASCII), btop.
- **Theming** — GTK 3/4 settings, JetBrainsMono Nerd Font, HYPRREAL theme values.
- **Optional (installer prompt)** — QEMU/KVM + virt-manager stack, and a check of your existing nftables firewall.

> Not included on purpose: lock screen, wallpaper picker UI, auth/polkit UI, audio OSD, and machine-specific bootloader/kernel/GPU/firmware setup.

## 💿 Fresh Arch installation

For a new machine, `installer/` contains a separate low-memory Rust installer.
Run it from an Arch ISO booted in UEFI mode. It has an 80-column keyboard
selection panel, detects the current system, installs CPU microcode and UEFI
boot support, sets `en_IN.UTF-8`, and creates a standard Btrfs layout
(`@`, `@home`, `@log`, `@cache`, and `@snapshots`). It requires typing `ERASE`
before partitioning the selected disk. Read `installer/README.md` first.

## 🚀 Quick install (Arch Linux)

```bash
git clone https://github.com/realizer5/hyprland-dots
cd hyprland-dots
./install.sh
```

The installer is interactive and asks before each major step:

1. **Install packages** from `scripts/package.lst` (repo + AUR)
2. Pick an **AUR helper** (`yay` or `paru`) if you want one
3. **Copy configs** into `~/.config` (backs up existing `~/.config/quickshell`)
4. (optional) Install the **rnnoise denoised virtual microphone**
5. (optional) Install **QEMU/KVM + virt-manager** VM stack
6. (optional) Check and enable your existing **nftables** firewall (never overwritten)

Non-interactive (installs packages + configs, skips VM/nftables):

```bash
./install.sh --yes
```

> The script never copies or changes the filesystem, and does not install a kernel, bootloader, GPU drivers, or Neovim. It only installs the essentials in `scripts/package.lst`.

Optional unattended features:

```bash
./install.sh --yes --mic --vm --firewall --aur-helper=paru
```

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

- The Bluetooth flyout scans for **10 seconds** when opened. Press **Rescan** for another ten-second scan; **click any available device** to connect.
- Paired devices use plain `bluetoothctl connect`. First-time pairing uses `configs/quickshell/scripts/bt-action.sh`, a real `bluetoothctl` agent session (`NoInputNoOutput`), trust, and then connection. An A2DP profile is selected when available.
- If a device gets stuck after a bad pairing attempt, remove it manually with `bluetoothctl remove <address>`, then scan and click it again.

## 🔥 nftables (optional)

The repository does **not** ship firewall rules. This avoids silently publishing or overwriting a policy that may be unsafe for a particular machine. With `--firewall`, the installer installs nftables if needed, validates your existing `/etc/nftables.conf`, and enables the service. It never creates or replaces that file.

```bash
sudo nft -c -f /etc/nftables.conf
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

## 🥷 Sekiro GRUB theme (optional)

The installer can install the included Sekiro theme without changing the
bootloader installation:

```bash
./install.sh --yes --grub-theme
```

It backs up `/etc/default/grub` and any existing Sekiro theme directory, then
regenerates `/boot/grub/grub.cfg`. It requires GRUB to already be installed.

## 🧩 Config layout

```text
configs/
  hypr/           Hyprland Lua config
  quickshell/     bar / launcher / notifications / flyouts / services
  pipewire/       rnnoise mic filter
  foot/           terminal
  fastfetch/      fastfetch + custom ASCII
  gtk-3.0/ gtk-4.0/  GTK settings
  hyprreal_theme/  HYPRREAL Quickshell theme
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

Built and maintained by **hyprreal**. Quickshell shell pieces derived from PulsarShell.
