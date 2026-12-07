# Standby for Omarchy

A holographic **System Standby** display for [Omarchy](https://omarchy.org) powered by Quickshell — featuring **5 side-scrolling 3D sci-fi visualizations** on the upper half and **anchored, privacy-safe live system & AI telemetry** on the lower half.

![Standby preview](preview.png)

## Features

* **5 Side-Scrolling Panoramic Scenes** (28-second hold + smooth horizontal glide with subtle parallax):
  1. **`01 · SCHEMATIC`** — Rotating dual-shell 3D CAD turbine wireframe with a sweeping laser scan plane, concentric structural gauges, live axial load spectrum, and rotor cross-section.
  2. **`02 · ORBITAL`** — Depth-shaded 3D wireframe globe with surface beacon pings, 3 tilted satellite orbits with trails, Mercator ground-track map, and sky-dome azimuth plot.
  3. **`03 · NEURAL`** — Heavy mechanical rings over a 28-node 3D neural sphere with firing synaptic impulses, 4-layer routing graph, dual resonance dials, and interference waves.
  4. **`04 · MOLECULAR`** — Wide rotating 3D double-helix lattice with glowing atomic bond nodes.
  5. **`05 · SIGNAL`** — Sweeping tactical radar with target locks paired with a 5-layer harmonic waterfall spectrogram.
* **Real, Privacy-Safe Telemetry (Bottom Half):**
  * 12-hour Clock, Day & Date, and OS Version
  * Live CPU % + scrolling waveform graph, Memory, CPU Thermal (°C), and Root Storage
  * Battery % & status, Network status (`Online · Wi-Fi` / `Ethernet` — **no IP address or SSID exposed**), and live **Gemini** & **Codex** 5-hour + weekly usage bars (read from Omarchy's local usage cache when present)
* **Bar Widget + Quick Scene Picker:**
  * **Left-click** the bar icon to launch Standby immediately
  * **Right-click** the bar icon to jump directly to any of the 5 scenes
  * Press any key, click, or move the pointer to dismiss cleanly
* **Lightweight:** Pure QML/Canvas at ~22 FPS with zero background timers or processes when Standby isn't running.

## Requirements

* Omarchy Linux with `quickshell`, `jq`, and `JetBrainsMono Nerd Font` (all included with Omarchy)

## Installation

### 1. Install the Omarchy Shell Plugin

```bash
omarchy plugin add https://github.com/TL-kls/omarchy-standby.git --enable
```

Add the **Standby** button to your bar (optional — if not placed automatically):

```bash
omarchy bar put io.github.tl-kls.standby --section right
```

### 2. Optional: Add a Keyboard Shortcut

Add a keybinding to `~/.config/hypr/bindings.lua` and run `hyprctl reload`:

```lua
o.bind("SUPER + ALT + J", "Standby", "omarchy-shell shell call io.github.tl-kls.standby launch")
```

### 3. Optional: Use Standby as Your Automatic Idle Screensaver

By default, installing the plugin does **not** touch your dotfiles or screensaver. If you also want Omarchy's idle timer to launch **Standby** automatically, run the included user-space hook script:

```bash
~/.config/omarchy/plugins/io.github.tl-kls.standby/install-idle-hook.sh
```

What the script does (safely and reversibly):
* Writes a Standby launcher wrapper at `~/.local/bin/omarchy-launch-screensaver` and records its SHA-256 checksum in `~/.local/state/omarchy/standby-idle-hook.sha256` (refuses to overwrite if a custom or modified file already exists there).
* Appends a marked `# >>> io.github.tl-kls.standby >>>` / `# <<< io.github.tl-kls.standby <<<` `PATH` block to `~/.bash_profile` and `~/.bashrc` (if `~/.local/bin` isn't already prepended) so Omarchy's idle service resolves the wrapper.

To revert everything and restore Omarchy's default ASCII screensaver anytime:

```bash
~/.config/omarchy/plugins/io.github.tl-kls.standby/uninstall-idle-hook.sh
```

`uninstall-idle-hook.sh` verifies the launcher's exact SHA-256 checksum / generated content before deleting it (preserving any locally edited launcher) and only rewrites `~/.bash_profile` / `~/.bashrc` when a complete matching pair of opening and closing markers is present.

## Removal

```bash
~/.config/omarchy/plugins/io.github.tl-kls.standby/uninstall-idle-hook.sh 2>/dev/null || true
omarchy plugin remove io.github.tl-kls.standby
```

## License

[MIT](LICENSE)
