# omarchy-diva-eq

An [Omarchy](https://omarchy.org/) Quickshell bar widget (`jwh.diva-eq`) rendering a live audio spectrum analyser driven by a local Unix socket (`$XDG_RUNTIME_DIR/diva/state.sock`).

## Features

- Reacts live to voice/mic frequency bands while speaking or listening
- Smooth scanner sweep while thinking, and a calm idle sine ripple (or flat/hidden) when quiet
- Automatically adapts to horizontal or vertical bar orientations and your active Omarchy theme

## Install

```bash
omarchy plugin add https://github.com/JoeHarding/omarchy-diva-eq.git --enable
```

## Configuration

Customize via `omarchy bar set jwh.diva-eq <key> <value>` or `~/.config/omarchy/shell.json`:

| Option | Default | Description |
| --- | --- | --- |
| `barCount` | `13` | Number of spectrum bars (3–32) |
| `barWidth` | `2` | Bar width in pixels |
| `barGap` | `2` | Gap between bars in pixels |
| `idleMode` | `"pulse"` | Behavior when silent: `pulse`, `flat`, or `hide` |
| `scale` | `1.0` | Overall size multiplier (0.5–2.0) |

## License

MIT
