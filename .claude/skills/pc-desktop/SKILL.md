---
name: pc-desktop
description: See and control the Linux PC's Hyprland desktop - screenshots, clicks, typing, keys, opening and focusing windows. Use when a task needs a GUI app on the PC, or the user asks to look at or click something on the PC screen. On the Mac use the Peekaboo MCP instead.
---

# PC desktop (Hyprland)

Run these on the PC. From the Mac, wrap each in `ssh pc 'bash -lc "..."'` and first set:

```bash
export XDG_RUNTIME_DIR=/run/user/1000
export HYPRLAND_INSTANCE_SIGNATURE=$(ls -t /run/user/1000/hypr | head -1)
export WAYLAND_DISPLAY=$(ls /run/user/1000 | grep -m1 '^wayland-[0-9]$')
```

## Background first

- Prefer a background route: browser tools for web pages, CLI/DBus/API for apps, `grim` for screenshots, `hyprctl clients` for window state.
- `ydotool` is foreground: it moves the real pointer and sends input to the focused window. Use it only when the app has no background route, and say why before you do.
- Never change focus silently. Check `hyprctl activewindow -j` first; if it is not the target, stop.

## See

- Screenshot: `/usr/bin/grim /tmp/shot.png`, then read the image. Use `/usr/bin/grim` only; Hyprland blocks screen capture from other paths.
- One monitor: `grim -o <name>` (names from `hyprctl monitors`).
- Windows with position and size: `hyprctl clients -j`. Focused window: `hyprctl activewindow -j`.

## Act

- Open an app: `hyprctl dispatch 'hl.dsp.exec_cmd("kitty --title foo")'`. The config is Lua; old `dispatch exec ...` syntax fails.

### Input (foreground)

`ydotool` moves the real pointer and sends input to the focused window. Use it only when the app has no background route.

- Move the mouse: `ydotool mousemove -a -x X -y Y` (layout pixels from `hyprctl`).
- Click: `ydotool click 0xC0` left, `0xC1` right.
- Type text: `ydotool type "text"`.
- Keys use Linux keycodes as `code:1` (down) `code:0` (up): Enter `28`, Esc `1`, Ctrl `29`, Shift `42`, Alt `56`, Super `125`, Tab `15`. Example Ctrl+L: `ydotool key 29:1 38:1 38:0 29:0`.

## Lock screen

- The DMS lock screen eats all input. Check with `dms ipc call lock isLocked`.
- If it is locked, ask the user before unlocking. Then `dms ipc call lock unlock`, do the task, and `dms ipc call lock lock` when done.

## Safety

- Input goes to whatever window has focus. Before typing or pressing keys, check `hyprctl activewindow` shows the window you expect. If not, stop.
- Take a screenshot after each step that changes the screen, and check it before the next step.
- If `ydotool` fails to connect, check `systemctl --user status ydotoold`.
