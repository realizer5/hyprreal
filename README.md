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

- `configs/hypr/startup.conf` starts Quickshell on login instead of Waybar.
- `Super + R` opens the app launcher (`qs ipc call launcher toggle`). If your
  live Hyprland config is Lua (`~/.config/hypr/hyprland.lua`), add
  `hl.bind("SUPER + R", hl.dsp.exec_cmd("qs ipc call launcher toggle"))`.
- `Super + Alt + B` toggles the bar on/off (`qs ipc call bar toggle`). The
  hidden state is remembered in `~/.local/state/pulsar_shell/settings.json`;
  there is no on-screen button, only the shortcut.
- The launcher has only the **Apps** tab, styled after the rofi setup: a centered
  550×440 near-black translucent window with 12px corners, no border, a flat
  `::` prompt, soft pink selection, 32px app icons, and the same 7px row
  spacing. Search stays keyboard-first.
- The bar keeps a status-notifier tray that appears only when an app registers
  an icon, plus a temperature ring styled like the existing CPU/RAM meters.
- The audio flyout uses rofi-like tabs: **Audio**, **Mic**, and **Now
  playing**. The three tabs share one flat pink treatment (no borders, no
  color swap on selection — just a pink underline), and the page area keeps a
  fixed height so switching tabs never makes the panel jump.
  - **Audio** shows the output volume and the actual **routes** on your sound
    card, not just the generic node name. For the built-in Realtek card that
    means `Speakers` and `Headphones` under "Outputs". Clicking a route switches
    it with `pactl set-sink-port`; the active one is marked **Active**.
  - **Mic** shows input volume, an explicit **Default input** list (built-in,
    Bluetooth/USB mics, the rnnoise virtual `Mic`) with **Set default**, plus
    the card's real input routes (`Internal Microphone`, `Microphone`) under
    "Input routes". Clicking an input route uses `pactl set-source-port`; choosing
    a default source uses `pactl set-default-source`.
  - Separate output nodes (Bluetooth headsets, HDMI displays, USB devices) are
    listed too, and clicking one sets the global default with
    `pactl set-default-sink` and moves active playback streams to the new output
    (dwm-titus behavior). Bluetooth devices are prefixed `Bluetooth – …` so a
    headset named "Headphones" is never confused with the built-in headphone
    jack; raw Bluetooth IDs are cleaned up too.
  - **Now playing** lists every app currently producing audio, each with its own
    volume slider and mute toggle. Apps recording through the mic appear under
    **Mic** as "Apps using the mic".
  Bluetooth devices appear once paired/connected with `blueman`.
- One theme is installed: **Solarized Pink** — near-black background, cyan/red
  meters, and a softened pink temperature accent.
- Notifications are handled by Quickshell's own D-Bus daemon; don't run dunst
  or another notification daemon at the same time.
