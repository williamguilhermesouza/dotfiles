# Quickshell bar

A standalone Quickshell bar inspired by Omarchy Quattro's workspace, media, audio, launcher, and clock widgets. It uses Quickshell's Hyprland integration and does not depend on `omarchy-shell` or Omarchy plugins.

## Run

```sh
quickshell -p ~/.config/quickshell/shell.qml
```

The Linux dotfiles setup copies this directory to `~/.config/quickshell`. To use it at login, replace the Waybar autostart command in `config/hypr/hyprland.lua` with:

```lua
hl.exec_cmd("pkill quickshell; quickshell")
```

Then reload Hyprland. The bar's launcher tries `hyprlauncher` and falls back to Wofi. Media controls need `playerctl`; network status uses NetworkManager (`nmcli`); volume display uses `wpctl` (WirePlumber) and clicking it opens `pavucontrol`. Battery status reads `/sys/class/power_supply`. Missing optional commands only affect their widget.
