# hyprland-dots

```bash
git clone https://github.com/realizer5/hyprland-dots
```

## Shell

`configs/quickshell` is the PulsarShell-derived shell reduced to the parts in
use: the bar (with its flyouts), notifications, and the app launcher. Auth
(polkit prompts), lock screen, wallpaper picker, and the audio OSD are not
included. `scripts/startup.sh` installs it into `~/.config/quickshell`, and
`configs/pulsar_shell_theme/current_theme.json` into
`~/.config/pulsar_shell_theme`.

- Hyprland config is Lua: `configs/hypr/hyprland.lua` (matches the live
  `~/.config/hypr/hyprland.lua` style). It starts Quickshell, sets the wallpaper
  (`chwal`), and starts the polkit agent on `hyprland.start`.
- `Super + R` opens the app launcher (`qs ipc call launcher toggle`).
- `Super + Alt + B` toggles the bar on/off (`qs ipc call bar toggle`). The
  hidden state is remembered in `~/.local/state/pulsar_shell/settings.json`;
  there is no on-screen button, only the shortcut.
- Window controls: `Super + mouse:272` move, `Super + mouse:273` resize (drag),
  and `Super + Ctrl + H/J/K/L` resize by keyboard (like the old config).
- The launcher has only the **Apps** tab, styled after the rofi setup: a centered
  550×440 near-black translucent window with 12px corners, no border, a flat
  `::` prompt, soft pink selection, 32px app icons, and the same 7px row
  spacing. Search stays keyboard-first.
- The bar keeps a status-notifier tray that appears only when an app registers
  an icon, plus a temperature ring styled like the existing CPU/RAM meters.
- The audio flyout uses rofi-like tabs: **Audio** and **Mic**. The tabs
  share one flat pink treatment (no borders, no color swap on selection — just
  a pink underline), and the page area keeps a fixed height so switching tabs
  never makes the panel jump.
  - **Audio** shows output volume and the actual **routes** on your sound card
    (e.g. `Speakers` / `Headphones`) under "Outputs". Clicking a route switches
    it with `pactl set-sink-port`; the active one is marked **Active**. Separate
    output nodes (Bluetooth headsets, HDMI, USB) can be set as default with
    `pactl set-default-sink` and active playback streams are moved to the new
    output. Bluetooth devices are prefixed `Bluetooth – …` so a headset named
    "Headphones" is never confused with the built-in headphone jack.
  - **Now playing** (inside Audio) lists every app producing audio, each with
    its own volume slider and mute toggle.
  - **Mic** shows input volume, input routes, apps using the mic, and a
    **Default input** list with **Set default**.
  Bluetooth devices appear once paired/connected with `blueman`.
- One theme is installed: **Solarized Pink** — near-black background, cyan/red
  meters, and a softened pink temperature accent.
- Notifications are handled by Quickshell's own D-Bus daemon; don't run dunst
  or another notification daemon at the same time.
