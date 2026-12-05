# omarchy-omen

A native [Omarchy](https://omarchy.org/) shell bar plugin (`nmyers217.omen`) that replaces HP's OMEN Gaming Hub on Linux for HP OMEN and Victus laptops.

Follows your live Omarchy theme, pops out of the top bar with full keyboard navigation, and stays completely quiet when closed.

![OMEN Control panel in Omarchy](assets/screenshot.png)

## Features

- **Performance Mode Switcher (`Quiet` / `Balanced` / `Performance`)** — drives `power-profiles-daemon` and `hp-wmi` (`platform_profile`) directly with arrow-key + Enter support.
- **Live NVIDIA GPU Telemetry** — wattage bar scaled to your GPU's max TGP, current/max power limit, graphics clock, GPU load, GPU & CPU (`k10temp` / `coretemp`) temperatures, VRAM usage, and NVIDIA shader cache size.
- **Cooling & Dynamic Boost Controls** — live `hp-wmi` Fan 1 & Fan 2 RPMs, **Fans: Auto / Max** toggle (`pwm1_enable`), and **Dynamic Boost** (`nvidia-powerd`) toggle.
- **Right-Click Live Bar Readout** — right-click the bar icon to cycle between icon-only, live GPU wattage (`95W`), and live temperature (`73°`).

## Requirements

- Omarchy Linux with `omarchy-shell`
- `power-profiles-daemon` + Linux `hp-wmi` driver supporting your laptop's DMI board ID (`/sys/firmware/acpi/platform_profile`)
- Optional: NVIDIA driver (`nvidia-smi`, `nvidia-powerd`) for GPU telemetry and Dynamic Boost controls

## Install

```bash
omarchy plugin add https://github.com/nmyers217/omarchy-omen.git --enable
```

### Optional: Passwordless Fan & Dynamic Boost Toggles

Performance mode switching is passwordless out of the box via D-Bus. By default, **Fans: Max** and **Dynamic Boost** prompt via `pkexec`. To make them instant one-click toggles, install the scoped `omen-ctl` helper (restricted strictly to `fan-auto`, `fan-max`, `powerd-on`, `powerd-off`):

```bash
sudo ~/.config/omarchy/plugins/nmyers217.omen/install-omen-ctl.sh
```

### Optional: Hyprland Hotkey

Add a shortcut to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + ALT + O", "OMEN Control", { panel = "nmyers217.omen" })
```

Then reload Hyprland:

```bash
hyprctl reload && hyprctl configerrors
```

## Removal

```bash
omarchy plugin remove nmyers217.omen
```

If you installed the optional passwordless `omen-ctl` helper, remove it as well:

```bash
sudo rm -f /usr/local/bin/omen-ctl /etc/sudoers.d/omen-ctl
```

## License

MIT
