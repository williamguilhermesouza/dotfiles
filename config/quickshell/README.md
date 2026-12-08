# Quickshell bar

A compact, centered Quickshell bar styled to match the local Waybar setup, with Omarchy-inspired controls and anchored dropdown widgets. The existing launcher and Hyprland workspace activation are preserved. Calendar, weather, keyboard layout, Bluetooth, Wi-Fi, sound, battery, and power controls open from the bar.

## Run

```sh
quickshell -p ~/.config/quickshell/shell.qml
```

The Linux dotfiles setup copies this directory to `~/.config/quickshell`. To use it at login, replace the Waybar autostart command in `config/hypr/hyprland.lua` with:

```lua
hl.exec_cmd("pkill quickshell; quickshell")
```

Then reload Hyprland. The launcher tries `hyprlauncher` and falls back to Wofi. The anchored panels use Quickshell's Bluetooth, NetworkManager, PipeWire, and UPower services for live device lists and direct controls. The battery panel also adjusts the display backlight through `brightnessctl`. Media uses `playerctl`; keyboard switching uses Hyprland. Weather reuses `~/.config/waybar/scripts/weather.sh` and `weather.conf`, so it needs Waybar's `curl` and `jq` dependencies. CPU and temperature indicators read Linux proc and hwmon files. The power menu asks for confirmation before restarting or shutting down.
