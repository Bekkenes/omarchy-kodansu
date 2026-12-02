<p align="center"><img src="icon.png" width="128"><br>Konata dances on your Omarchy desktop~</p>

# KoDansu for Omarchy

An [Omarchy](https://omarchy.org) shell plugin that puts a small, transparent,
dancing Konata on your desktop. It is a port of
[KoDansu](https://github.com/UbeJelly/KoDansu) by UbeJelly (a Godot app) to a
native Omarchy shell service, so it needs no extra runtime and no window rules:
it runs inside `omarchy-shell` as its own layer surface above your windows.

![preview](preview.gif)

## Install

```bash
omarchy plugin add https://github.com/Bekkenes/omarchy-kodansu.git --enable
```

`add` asks where to put the bar widget (a mini Konata); skip it if you don't
want one. Update later with `omarchy plugin update io.github.bekkenes.kodansu`,
then run `omarchy restart shell` if the update adds new files.

## Use

| Action | What it does |
|---|---|
| Left-drag | Move her anywhere on the screen |
| Scroll | Make her bigger or smaller (50–200%) |
| Shift + scroll | Dance faster or slower (4–30 fps) |
| Right-click | Menu: Hide, Reset size and position, About |

### Bar widget

A mini Konata in the bar dances along while she is on screen and stands still,
dimmed, while she is hidden.

- **Click:** show or hide her
- **Right-click:** panel with size and speed sliders, "Move to this monitor" and Reset

Add it later with `omarchy plugin enable io.github.bekkenes.kodansu --section right`.

Position, size, speed, monitor and visibility are remembered in
`~/.local/state/kodansu.json`.

### Commands

```bash
omarchy-shell kodansu toggle   # show / hide
omarchy-shell kodansu show
omarchy-shell kodansu hide
omarchy-shell kodansu here     # move her to the focused monitor
omarchy-shell kodansu reset    # default size, speed and corner
```

### Keybinding

Add to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + SHIFT + K", "Toggle dancing Konata", "omarchy-shell kodansu toggle")
```

## Uninstall

```bash
omarchy plugin remove io.github.bekkenes.kodansu
```

## Credits

- [KoDansu](https://github.com/UbeJelly/KoDansu) by UbeJelly (MIT), which this ports.
- Inspired by *kona_dancer* by Izya (2007).
- Konata Izumi frames by [SrMecha](https://github.com/SrMecha) ([Desktop-Konata](https://github.com/SrMecha/Desktop-Konata)).
- Konata Izumi is a character from *Lucky Star* by Kagami Yoshimizu. This is a non-commercial fan project.

## License

Code: MIT (see `LICENSE`). Character artwork belongs to its respective owners.
