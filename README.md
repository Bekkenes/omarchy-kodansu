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
| Right-click | Menu: Hide, Next animation, Reset size and position, About |

### Bar widget

A mini Konata in the bar dances along while she is on screen and stands still,
dimmed, while she is hidden.

- **Click:** show or hide her
- **Right-click:** panel with the animation picker, size and speed sliders, "Move to this monitor", Reset and "Add your own animation…"

Add it later with `omarchy plugin enable io.github.bekkenes.kodansu --section right`.

Position, size, speed, animation, monitor and visibility are remembered in
`~/.local/state/kodansu.json`.

### Your own animations

Konata is the default, and you can add your own dancers. Each animation is a
folder in `~/.config/kodansu/animations/`, and the folder name is what the
picker shows (`cool-cat` becomes "Cool cat"). Put one of these in it:

- **A GIF or WebP**, e.g. `~/.config/kodansu/animations/cool-cat/cat.gif`
- **PNG frames**, numbered in play order: `1.png`, `2.png` … `10.png` or
  `000.png`, `001.png` … (numbers sort as numbers)

A transparent background looks best. The size is taken from the first frame,
and the speed slider sets the playback speed for every animation. New folders
show up in the picker as soon as they are created. "Add your own animation…" in
the bar panel creates the folder and opens it; if you made it by hand while the
shell was running, run `omarchy-shell kodansu rescan` once.

A folder with the same name as a built-in one (e.g. `konata`) replaces it. If
the chosen folder is empty, Konata dances until you pick again.

### Commands

```bash
omarchy-shell kodansu toggle   # show / hide
omarchy-shell kodansu show
omarchy-shell kodansu hide
omarchy-shell kodansu here     # move her to the focused monitor
omarchy-shell kodansu reset    # default size, speed and corner
omarchy-shell kodansu next     # switch to the next animation
omarchy-shell kodansu animation cool-cat   # pick an animation by folder name
omarchy-shell kodansu animations           # list them
omarchy-shell kodansu rescan   # look for new animation folders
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
