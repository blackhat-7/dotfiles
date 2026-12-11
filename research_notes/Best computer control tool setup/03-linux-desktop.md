# Linux Desktop Control for AI Agents on Hyprland/Wayland (December 2026)

Scope: Hyprland on Arch, verified 2026-12-08. Baseline stack being compared: `hyprctl` for state, `grim` for screenshots, `ydotool` for input, `wtype` for typing, `wl-copy`/`wl-paste` for clipboard.

Environment facts used throughout: Hyprland's latest release is v0.57.2 (2026-11-09) — [GitHub releases](https://github.com/hyprwm/Hyprland/releases). In 0.57 the config/dispatcher API is Lua-based (`hl.dsp.*`), and `hyprctl dispatch` evaluates a Lua dispatcher call — [Hyprland wiki: using hyprctl](https://wiki.hypr.land/configuring/core/advanced-configuration/using-hyprctl/), [Dispatchers](https://wiki.hypr.land/configuring/core/dispatchers/).

## 1. Input injection: ydotool, wtype, dotool, xdotool, and Hyprland-native synthesis

### Takeaway
Only Hyprland itself can address a specific window for synthetic input, via the `send_shortcut` / `send_key_state` dispatchers (keyboard only). ydotool, wtype and xdotool inject at the seat/X-server level and land on whatever has focus. Hyprland implements the virtual-pointer and virtual-keyboard protocols, so background pointer buttons are possible, but there is no per-window pointer dispatcher.

### Cited Findings
- ydotool creates a virtual input device through the kernel `uinput` subsystem, so events "enter the system input stack like hardware input"; it works on Wayland, X11 and text consoles, requires the `ydotoold` daemon since v1.0.0, and `/dev/uinput` usually needs root. No window-selection feature is documented — [ydotool README](https://github.com/ReimuNotMoe/ydotool).
- wtype is "xdotool type for wayland"; it types through a compositor-provided virtual-keyboard object, has no X11 mode, and when it exits "all the pressed keys/modifiers get released, as the compositor destroys the associated virtual keyboard object" — [wtype README](https://github.com/atx/wtype).
- xdotool describes itself as a "command-line X11 automation tool" that uses "X11's XTEST extension and other Xlib functions"; Wayland is not mentioned — [xdotool(1)](https://man.archlinux.org/man/xdotool.1.en).
- Hyprland added the `sendshortcut` dispatcher in v0.41.0 (2024-06-10). The PR documents `bind = <MODKEYS><KEY>,sendshortcut,<NEW_MODKEYS><NEW_KEY>[,WINDOW_RULES]`: "Window rules are optional, if not given, the keys are sent to the current focused window" — [v0.41.0 release notes](https://github.com/hyprwm/Hyprland/releases/tag/v0.41.0), [PR #6174](https://github.com/hyprwm/Hyprland/pull/6174).
- Hyprland added `sendkeystate` in v0.49.0 (2025-05-08): it sends key events with `down`, `repeat`, `up` states, but "Requires the window that's receiving the events to keep the focus or else the events will stop" — [v0.49.0 release notes](https://github.com/hyprwm/Hyprland/releases/tag/v0.49.0), [PR #9599](https://github.com/hyprwm/Hyprland/pull/9599).
- Current Lua dispatchers: `hl.dsp.send_shortcut({ window?, mods, key })`, `hl.dsp.send_key_state({ window?, mods, key, state })`, `hl.dsp.cursor.move({ x, y })`, `hl.dsp.cursor.move_to_corner({ window?, corner })`. Any `window?` field targets a specific window and "defaults to `activewindow`" when omitted — [Hyprland wiki: Dispatchers](https://wiki.hypr.land/configuring/core/dispatchers/).
- `hyprctl dispatch` wraps a dispatcher call in `eval`, e.g. `hyprctl dispatch 'hl.dsp.focus({ workspace = "3" })'` — [Hyprland wiki: using hyprctl](https://wiki.hypr.land/configuring/core/advanced-configuration/using-hyprctl/).
- Hyprland implements both `zwlr_virtual_pointer_manager_v1` (v2) and `zwp_virtual_keyboard_manager_v1` (v1) — [ProtocolManager.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/managers/ProtocolManager.cpp), [VirtualPointer.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/protocols/VirtualPointer.cpp), [VirtualKeyboard.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/protocols/VirtualKeyboard.cpp).
- hypruse, a Hyprland-specific agent server, sends pointer buttons/scroll over `zwlr_virtual_pointer_v1` with "no daemon, no uinput, no root"; cursor movement uses Hyprland's cursor dispatcher; keyboard shortcuts go through `sendshortcut`; `wtype` is only used for characters missing from the user's layout, and "XWayland apps ignore wtype's keymap" — [hypruse ARCHITECTURE.md](https://github.com/IlyasKhallouki/hypruse/blob/main/ARCHITECTURE.md).
- hypruse's background mode sends keyboard to a non-active window through accessibility or `sendshortcut`, and leaves "the real pointer, keyboard focus, and user workspace" alone; XWayland targets are rejected in the background — [hypruse README](https://github.com/IlyasKhallouki/hypruse).

### Inferences
- Practical model: ydotool = hardware-level seat injection, focused window only; wtype = virtual-keyboard injection, focused client only; xdotool = XTEST inside XWayland, so it reaches only X11 clients and cannot type into native Wayland surfaces.
- `send_shortcut` is the only verified way to deliver a keyboard shortcut to a named window without focusing it; it is shortcut-shaped, not arbitrary text. `send_key_state` is explicitly focus-dependent, so it is not a reliable background route.
- Background typing of arbitrary text must go through AT-SPI (`InsertText`/`DoAction`) or a clipboard-paste trick (set clipboard, send `Ctrl+V` via `send_shortcut`); there is no verified per-window text-injection API.
- Pointer buttons can be injected globally at the seat, but not "into" a background window; background pointer UI actions need AT-SPI actions on controls.

### Gaps
- dotool could not be verified: `git.sr.ht/~geb/dotool` returned HTTP 502 on repeated attempts, there is no GitHub mirror under that name, and the AUR page is behind Anubis. Its input method and whether it supports per-window targeting remain unconfirmed.
- Exact Lua selector syntax for `send_shortcut({ window = ... })` (address/class/title) is not shown in the wiki excerpt; only that the field exists and defaults to the active window.
- No source confirms whether `send_shortcut` temporarily changes compositor keyboard focus internally; hypruse observes the user's active window unchanged, which suggests it does not leave focus changed.
- wtype's per-window behavior is undocumented; the protocol routes virtual-keyboard events to the focused surface, so background typing should be assumed impossible.

## 2. Screenshots: grim, hyprshot, portals, recording, per-window and background capture

### Takeaway
grim captures outputs and regions, never windows. Per-window screenshots are geometry crops assembled from `hyprctl clients`, so they only work for windows that are visible on an output. Focus is not needed to capture an output; a covered or hidden window cannot be captured by released grim.

### Cited Findings
- grim captures all outputs by default, supports `-g` geometry and `-o` output selection; it documents no window-capture option. Its Sway example gets the focused window rectangle from `swaymsg`/`jq` and passes it to `-g`, "effectively a region capture, not native window capture" — [grim README](https://github.com/emersion/grim).
- Released grim is v1.4.1 — [grim refs on sourcehut](https://git.sr.ht/~emersion/grim/refs); the GitHub releases page stops at 1.4.0 (2022-02-08) — [grim releases](https://github.com/emersion/grim/releases).
- hyprshot has `output`, `window`, `region` and `active` modes. Its `window` mode runs `hyprctl -j clients`, keeps clients on the active monitor's workspace, renders `at`/`size` into slurp boxes, then captures with `grim -g <geometry>` — [hyprshot source](https://github.com/Gustash/Hyprshot/blob/main/hyprshot), [README](https://github.com/Gustash/Hyprshot).
- Hyprland's own screenshot docs show `grim -g "$(slurp)" - | swappy -f -` and `grim - | satty ...`; `wf-recorder -g "$(slurp)"` and `wl-screenrec -g` record outputs/regions. No window-targeted capture is documented for grim, hyprscreenshot, wf-recorder or wl-screenrec — [Hyprland wiki: screenshots and recording](https://wiki.hypr.land/useful-utilities/screenshots-and-recording/).
- Hyprland's permission system has a `screencopy` type, default ASK, covering "direct screen capture outside xdg-desktop-portal-hyprland, such as by `grim`, `wl-screenrec`, or `wf-recorder`"; denial produces "a black screen with a permission-denied message." Enforcement is opt-in via `ecosystem.enforce_permissions = true`, and rules are `hl.permission({ binary, type, mode })` — [Hyprland wiki: permissions](https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/).
- `xdg-desktop-portal-hyprland` is listed as the portal backend needed by OBS and portal-based capture; Flameshot's Wayland capture depends on portal support — [Hyprland wiki: screenshots and recording](https://wiki.hypr.land/useful-utilities/screenshots-and-recording/).
- computer-use-linux tries screenshot backends in order: `grim` on wlr-screencopy compositors, GNOME Shell DBus, `org.freedesktop.portal.Screenshot`, native X11 `GetImage`, then `gnome-screenshot` — [computer-use-linux README](https://github.com/agent-sh/computer-use-linux).
- hypruse claims "direct window pixels require grim 1.5+ on Hyprland 0.54+"; otherwise the result is "a crop of the screen, or a refusal for a hidden window," and "a hidden app may show how it last looked" — [hypruse README](https://github.com/IlyasKhallouki/hypruse), [ARCHITECTURE.md](https://github.com/IlyasKhallouki/hypruse/blob/main/ARCHITECTURE.md).

### Inferences
- grim reads compositor output buffers, so capturing does not require the target window to be focused; it does require the pixels to be on an output. Covered, minimized, special-workspace and off-screen windows are not capturable by released grim.
- `hyprshot -m window` is a convenience crop with the same visible-pixels limitation; it is not per-window capture.
- The hypruse "grim 1.5" claim conflicts with the released grim history (latest tag 1.4.1). Treat true covered-window capture as unverified; it may depend on a distro-patched/forked grim or a Hyprland protocol not documented here.
- For an agent, full-output grim plus window geometry is sufficient and cheapest; OCR/vision handles the rest. Portal screenshots add user-consent friction and are unnecessary on Hyprland.

### Gaps
- No verified command or protocol documenting true per-window capture on Hyprland 0.57 with released grim.
- Whether `xdg-desktop-portal-hyprland` offers a non-interactive window screenshot (vs. full-screen/interactive) was not confirmed; its README only points to the wiki and lists build deps.
- Background capture of a hidden window has no primary-source description beyond hypruse's claim.

## 3. Window and app state: what hyprctl exposes and what it cannot

### Takeaway
`hyprctl` gives exact window, workspace, monitor and layer topology plus focus history. It gives no widget tree, no text content, no scroll position and no per-element geometry; that requires accessibility.

### Cited Findings
- Documented query commands: `version`, `monitors`/`monitors all`, `workspaces`, `activeworkspace`, `workspacerules`, `clients`, `devices`, `decorations [window]`, `binds`, `activewindow`, `layers`, `splash`, `getoption [option]`, `cursorpos`, `animations`, `instances`, `layouts`, `configerrors`, `rollinglog`, `locked`, `descriptions`, `submap`. `--batch` accepts multiple commands separated by `;`; `-j` selects JSON. Requests are synchronous and frequent calls can slow the compositor — [Hyprland wiki: using hyprctl](https://wiki.hypr.land/configuring/core/advanced-configuration/using-hyprctl/).
- `clients` JSON fields include `address`, `mapped`, `hidden`, `visible`, `acceptsInput`, `at` [x,y], `size` [w,h], `workspace` {address,id,type,name}, `floating`, `monitor`, `class`, `title`, `initialClass`, `initialTitle`, `pid`, `xwayland`, `pinned`, `fullscreen`, `fullscreenClient`, `grouped`, `tags`, `swallowing`, `focusHistoryID`, `inhibitingIdle`, `xdgTag`, `xdgDescription`, `contentType`, `csd`, `stableId` — [Commands.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/ipc/s1/Commands.cpp).
- The event socket emits `activewindow`, `activewindowv2` (address), `openwindow`, `closewindow`, `movewindow`, `windowtitle`, `urgent`, `changefloatingmode`, `fullscreen`, `pin`, `minimized`, `openlayer`/`closelayer`, `screencast`, and others; format is `EVENT>>DATA` — [Hyprland wiki: IPC](https://wiki.hypr.land/ipc/).
- `layers` and `activewindow` are registered IPC commands alongside `clients` — [Commands.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/ipc/s1/Commands.cpp).

### Inferences
- Without accessibility, an agent can answer "which window is where, what class/title, is it visible, which workspace/monitor, what is focused" but not "what buttons exist, what does the form say, what is selected, where is the text cursor."
- `hidden` plus `visible` plus `at`/`size` lets an agent detect off-screen/covered windows and reason about z-order only indirectly (Hyprland tiles; overlapping is rare except floating/scratchpad). Exact occlusion is not exposed.
- `stableId` (new in 0.5x) is the best key for tracking a window across restarts of the agent; `address` remains the per-run handle.
- Browser content state (DOM, tabs, URLs) is not available from hyprctl at all; use DevTools or AT-SPI.

### Gaps
- No documented z-order/occlusion field beyond the layer list and `focusHistoryID`.
- `hyprctl layers` field schema was not captured; the wiki confirms the command but not its JSON keys.
- Whether `hidden` covers minimized windows, special workspaces, or both was not verified.

## 4. Accessibility on Wayland: AT-SPI, toolkits and background control

### Takeaway
AT-SPI still works on Wayland and is the only semantic tree available, but it is a D-Bus protocol implemented by toolkits, not by the compositor. On Hyprland it can read and act on GTK/Qt/Electron/Chromium trees when accessibility is enabled; there is no Hyprland-wide switch, so it is per-app environment configuration. Background actions through AT-SPI are real and are what hypruse uses.

### Cited Findings
- AT-SPI2 is "a protocol over DBus, toolkit widgets use it to provide their content to screen readers"; each app's widget tree is a tree of D-Bus paths, at-spi2-core "starts the dbus accessibility bus," and apps should watch `org.a11y.Status.IsEnabled` rather than `ScreenReaderEnabled` — [freedesktop wiki: AT-SPI2](https://wiki.freedesktop.org/Accessibility/AT-SPI2/).
- The same page's Wayland statement is only "Works just the same :D"; no compositor-specific architecture is described — [freedesktop wiki: AT-SPI2](https://wiki.freedesktop.org/Accessibility/AT-SPI2/).
- Newton (GNOME's Wayland-native accessibility prototype) criticizes AT-SPI because updates go directly from apps to assistive tech and "any application can claim to have the focus at any time"; it is compositor-authoritative. As of June 2024 it was unmerged experimental GNOME builds and not a replacement — [GNOME a11y blog](https://blogs.gnome.org/a11y/2024/06/18/update-on-newton-the-wayland-native-accessibility-project/).
- GTK4 selects its accessibility backend with `GTK_A11Y`; accepted values are `help`, `atspi`, `accesskit`, `test`, `none` — [GTK4 docs: running](https://docs.gtk.org/gtk4/running.html).
- Chromium exposes accessibility on Linux through ATK; it can be forced with `--force-renderer-accessibility` or enabled via `chrome://accessibility` — [Chromium accessibility design doc](https://www.chromium.org/developers/design-documents/accessibility/).
- Electron enables accessibility automatically when assistive technology is detected, and developers can force it with `app.setAccessibilitySupportEnabled(enabled)` — [Electron accessibility docs](https://www.electronjs.org/docs/latest/tutorial/accessibility).
- computer-use-linux builds AT-SPI trees with the `atspi` Rust crate, exposing `element_index` handles and a `snapshot_id`; selectors use `role`, `name`, `text`, `states`. Its README warns the bridge "exposes window contents to any client on your session bus," and that newly launched GTK apps may have no tree until restarted — [computer-use-linux README](https://github.com/agent-sh/computer-use-linux).
- hypruse implements background UI actions directly on accessibility objects: `DoAction`, `GrabFocus` for text fields, and `InsertText` at the caret. It notes "the accessibility tree is the source of truth in the background" because hidden windows may stop repainting, and that Chrome/Electron need accessibility flags plus `hypruse a11y on` — [hypruse ARCHITECTURE.md](https://github.com/IlyasKhallouki/hypruse/blob/main/ARCHITECTURE.md), [README](https://github.com/IlyasKhallouki/hypruse).

### Inferences
- AT-SPI itself does not depend on the compositor; it depends on a session accessibility bus and toolkit support. Hyprland neither enables nor disables it globally, so agents must ensure `org.a11y.Status.IsEnabled` or set per-app variables (`GTK_A11Y=atspi`, Qt's accessibility variable, Chromium's force flag).
- Because Hyprland is not GNOME, the GNOME `toolkit-accessibility` setting that computer-use-linux toggles may be absent or ineffective; on Hyprland the reliable route is per-app environment/flags.
- AT-SPI is the only verified way to click a control in an unfocused window (background `DoAction`) and to type into an unfocused text field (background `InsertText`), at least for apps that expose those interfaces.
- Chromium/Electron trees can be large and slow; a browser DevTools/CDP connection is usually better for web content than AT-SPI.

### Gaps
- No primary source tests AT-SPI per toolkit specifically on Hyprland. The evidence is hypruse's implementation (Hyprland-targeted) plus the protocol's compositor independence; treat Qt and Firefox as "expected but unverified."
- Qt's enablement variable (`QT_ACCESSIBILITY` / `QT_LINUX_ACCESSIBILITY_ALWAYS_ON`) could not be confirmed; the Qt docs page fetched was only a class index.
- Firefox's Linux/Wayland accessibility documentation could not be retrieved; its AT-SPI/ATK support and default-on behavior are unverified here.
- Whether AT-SPI element extents are trustworthy global screen coordinates on Hyprland is unclear; hypruse returns coordinates, but Newton notes Wayland accessibility lacks desktop-wide coordinates.
- GNOME's `guard-accessibility` approach is GNOME-specific and not applicable to Hyprland.

## 5. Clipboard: wl-copy / wl-paste and focus

### Takeaway
On Hyprland, clipboard access is focus-free because Hyprland implements the wlroots (and ext) data-control protocols. `wl-copy` forks and serves the selection in the background; the data lives only as long as that process.

### Cited Findings
- Normally `wl-copy` "forks and serves data requests in the background"; `--foreground` prevents forking, and `--paste-once` serves one request then exits — [wl-copy(1)](https://man.archlinux.org/man/wl-copy.1.en).
- Without the wlroots data-control protocol, focus matters: wl-copy "will briefly pop up a tiny transparent surface (window)," and if the compositor "doesn't give focus to the popup surface," clipboard access fails and may "manifest as a hang" — [wl-copy(1)](https://man.archlinux.org/man/wl-copy.1.en).
- Hyprland registers both `zwlr_data_control_manager_v1` (v2) and `ext_data_control_manager_v1` (v1) — [ProtocolManager.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/managers/ProtocolManager.cpp), [DataDeviceWlr.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/protocols/DataDeviceWlr.cpp), [ExtDataDevice.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/protocols/ExtDataDevice.cpp).
- hypruse's clipboard support is opt-in; the README warns clipboard and screenshots can expose hidden workspaces and scratchpads — [hypruse README](https://github.com/IlyasKhallouki/hypruse).

### Inferences
- `wl-copy`/`wl-paste` need no focused window on Hyprland; the data-control path avoids the popup-focus fallback described in the man page.
- Setting the clipboard then sending `Ctrl+V` via `hl.dsp.send_shortcut` is a viable background-text route for apps where AT-SPI `InsertText` is unavailable.
- Clipboard contents persist only while the forked `wl-copy` process lives; a clipboard manager is needed for history.

### Gaps
- No Hyprland-specific test of `wl-copy` with a completely unfocused target app was found; the conclusion rests on the implemented protocol plus the man page's fallback description.

## 6. Existing MCP servers and agent tools for Linux desktop control

### Takeaway
The ecosystem consolidated in 2026 around `agent-sh/computer-use-linux` (AT-SPI + screenshots + input, ~1k stars), with `hypruse` as the Hyprland-native specialist. Agent-S is an X11/pyautogui-era agent framework and is not a Wayland control layer. Most other Hyprland MCP servers are small, single-author projects.

### Cited Findings
- `agent-sh/computer-use-linux` is a Rust MCP server/CLI: AT-SPI inspection, screenshots, window discovery/activation, keyboard/mouse, semantic actions, post-action verification. Repo created 2026-05-13, 1007 stars, MIT, last push 2026-12-08, release v0.7.67 — [README](https://github.com/agent-sh/computer-use-linux), [repo metadata](https://api.github.com/repos/agent-sh/computer-use-linux).
- Its background delivery routes are AT-SPI element operations, browser tabs through `COMPUTER_USE_LINUX_DEVTOOLS`, terminal channels (kitty, WezTerm, tmux, screen), an X11 XInput2 agent seat, sway `ext-transient-seat-v1`, and Hyprland `sendkeystate`. It states "whole-window background keyboard input is unavailable on several desktops, including GNOME, KDE, COSMIC, and niri" — [README](https://github.com/agent-sh/computer-use-linux).
- Window discovery order includes GNOME Shell extension, `org.gnome.Shell.Introspect`, COSMIC helper, KWin DBus, `hyprctl`, niri IPC, `umbriel`, i3 IPC, `labwc.sock`, wlr-foreign-toplevel, then X11/EWMH. Manual validation is documented on Ubuntu GNOME and niri; other backends are "parser and contract tested" — [README](https://github.com/agent-sh/computer-use-linux).
- `IlyasKhallouki/hypruse` is a Hyprland-specific MCP server: native virtual pointer, `sendshortcut`, `wtype`, AT-SPI, grim; AUR/Nix/uv/Claude-plugin packaging; documented 0.13.1 compatibility fix. Repo created 2026-07-16, 82 stars, MIT, last push 2026-11-30 — [README](https://github.com/IlyasKhallouki/hypruse), [repo metadata](https://api.github.com/repos/IlyasKhallouki/hypruse).
- hypruse limits: only accessibility-exposed controls can be pressed (primary action only), arbitrary hidden-window pixel clicks are unavailable, web pages in the background need a browser bridge planned for a later release, and XWayland background is rejected — [README](https://github.com/IlyasKhallouki/hypruse).
- `alderban107/hyprland-mcp` (6 stars) offers 27 tools: grim screenshots + Tesseract OCR, ydotool clicks/scroll, wtype text, Hyprland `sendshortcut` for key combinations, wl-clipboard. `send_shortcut` can target a specific window without focusing; other actions are foreground-oriented — [README](https://github.com/alderban107/hyprland-mcp).
- Other Wayland MCP servers: `kurojs/wayland-mcp` (18 stars), `someaka/wayland-mcp` (17), plus many 0-2 star forks — [GitHub search results](https://github.com/search?q=wayland+mcp&type=repositories).
- `lotnikov/linux-desktop-mcp` drives apps "through the AT-SPI2 accessibility bus — elements addressed by role and name, not pixels" but has 1 star — [GitHub search results](https://github.com/search?q=linux+desktop+mcp&type=repositories).
- Agent-S (Simular) reports S3 at 72.60% OSWorld and S4 at 21.3% OSWorld V2; macOS/Windows/Linux are listed, but no Linux installer or Wayland details — [Agent-S README](https://github.com/simular-ai/Agent-S). Its code imports `pyautogui` for desktop actions and its Windows sandbox scripts `unset WAYLAND_DISPLAY` — [setup.py](https://github.com/simular-ai/Agent-S/blob/main/setup.py), [agent-s-dock.sh](https://github.com/simular-ai/Agent-S/blob/main/app/windows/scripts/agent-s-dock.sh).
- `tine` is a GNOME-specific CLI (AT-SPI2 reads + `/dev/uinput` + GNOME Shell extension) posted to r/linux; it is not Hyprland-compatible — [r/linux post](https://www.reddit.com/r/linux/comments/1smcy0i/im_visually_impaired_made_a_thing_to_drive/).

### Inferences
- computer-use-linux is the most mature and general option, but its Hyprland path is contract-tested rather than hand-validated; its own README says whole-window background keyboard is unavailable on several desktops and lists `sendkeystate` (which Hyprland's PR says requires focus) as the Hyprland route.
- hypruse is the best fit for Hyprland semantics (native pointer + `sendshortcut` + AT-SPI) but is a young single-maintainer project with no independent audit.
- Keeping the current manual stack and adding AT-SPI is lower risk than adopting either server wholesale; the servers are useful as reference implementations and as MCP wrappers.
- Agent-S is not a candidate for Hyprland: pyautogui on Linux is X11/XTEST-based, so it cannot drive native Wayland windows.

### Gaps
- No independent benchmark or security review of computer-use-linux or hypruse was found.
- It is unclear how computer-use-linux's Hyprland `sendkeystate` route works given the dispatcher's documented focus requirement.
- Star counts and release versions were checked on 2026-12-08; this area changes weekly.

## 7. Security model: why Wayland blocks input, what portals permit, and the uinput risk

### Takeaway
Wayland's design has no global input-injection channel; compositors gate synthetic input through privileged protocols or user-consented portals. Hyprland's own permission system is opt-in, and uinput remains a root-equivalent bypass: anything that can write to `/dev/uinput` (or talk to `ydotoold`) can control the whole session.

### Cited Findings
- A developer of accessibility software documents Wayland's barriers: "Wayland's security model restricts programmatic input simulation," there is "no standardized way to inject mouse events system-wide," and fragmentation means separate implementations per compositor — [r/linux: Wayland: An Accessibility Nightmare](https://www.reddit.com/r/linux/comments/1kkuafo/wayland_an_accessibility_nightmare/) (1370 upvotes).
- The RemoteDesktop portal creates a session, calls `SelectDevices()` with a `KEYBOARD`/`POINTER`/`TOUCHSCREEN` bitmask, then `Start()` presents a consent dialog; keyboard injection uses `NotifyKeyboardKeycode()`/`NotifyKeyboardKeysym()`, pointer uses `NotifyPointerMotion*`/`NotifyPointerButton()`, and EIS is available via `ConnectToEIS()` — [RemoteDesktop portal docs](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.RemoteDesktop.html).
- Session persistence uses `persist_mode` and single-use `restore_token`s, so consent can be reused until revoked — [RemoteDesktop portal docs](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.RemoteDesktop.html).
- Hyprland's permission types and defaults: `screencopy` ASK, `plugin` ASK, `keyboard` ALLOW, `cursorpos` ASK, `input-capture` ASK. `input-capture` covers "capturing keyboard, pointer, and touch events from the compositor." Enforcement is off by default and enabled with `hl.config({ ecosystem = { enforce_permissions = true } })`; rules are `hl.permission({ binary, type, mode })` and are not reloaded live — [Hyprland wiki: permissions](https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/).
- Hyprland "cannot itself block access to its IPC sockets; that requires an external sandbox" — [Hyprland wiki: permissions](https://wiki.hypr.land/configuring/core/advanced-configuration/permissions/).
- ydotool requires `/dev/uinput`, which "usually requires root permissions," and the `ydotoold` daemon is mandatory since v1.0.0 — [ydotool README](https://github.com/ReimuNotMoe/ydotool).
- computer-use-linux's security notes: `ydotoold` runs per-user with `/dev/uinput` access; its socket defaults to mode `0600`, and anything able to connect can generate "arbitrary input: keypresses, clicks, anything." It advises not running the daemon as root or as a system service — [computer-use-linux README](https://github.com/agent-sh/computer-use-linux).
- hypruse warns that screenshots can expose hidden workspaces, scratchpads and covered windows, and that screen text is untrusted input capable of prompt injection. It ships `HYPRUSE_READONLY=1`, approval prompts, a Waybar beacon, an NDJSON journal, dry-run, and `hypruse stop`/`pkill -f hypruse` — [hypruse README](https://github.com/IlyasKhallouki/hypruse).

### Inferences
- The real trust boundary on Hyprland is not Wayland's protocol set but process access: hyprctl's IPC socket, `ydotoold`'s socket, `/dev/uinput`, and the session D-Bus (AT-SPI) are all usable by any same-user process. Wayland raises the bar for silent global input, but an agent with shell access can bypass it via uinput anyway.
- uinput injection is indistinguishable from a physical keyboard to applications, because it enters the kernel input stack; this is why it defeats "only the focused window" and why it is the highest-risk component.
- Hyprland's `input-capture` permission protects against event *capture* (keylogging), not against injection via uinput; the two threats are separate.
- For an agent, least privilege means: prefer AT-SPI actions and `send_shortcut` (compositor-mediated), keep uinput/ydotoold as a fallback, run the agent as the user (never root), and keep `HYPRUSE_READONLY`/dry-run modes for observation-only tasks.

### Gaps
- No source quantifies the residual risk of a same-user process reading Hyprland's IPC socket vs. using uinput; both appear to be full control.
- Whether Hyprland's `keyboard` permission default ALLOW can be tightened to deny new virtual keyboards (and whether that affects wtype) was not verified.
- No CVE or audit data for ydotool, hypruse or computer-use-linux was found.

## 8. Bottom line: best stack for Claude Code on Hyprland as of December 2026

### Takeaway
Keep the manual stack as the backbone, add Hyprland-native `send_shortcut` and AT-SPI for background/semantic work, and use a server only if you want turnkey MCP tools. `hyprctl` + `grim` + AT-SPI + `wl-copy` covers observation and semantic action; `ydotool`/`wtype` remain the reliable foreground input path.

### Cited Findings
- Hyprland exposes window topology and focus via `hyprctl` (JSON) and an event socket; no accessibility data — [using hyprctl](https://wiki.hypr.land/configuring/core/advanced-configuration/using-hyprctl/), [IPC](https://wiki.hypr.land/ipc/).
- Hyprland can send a shortcut to a named window without focusing it (`send_shortcut`), and can move the cursor globally (`cursor.move`) — [Dispatchers](https://wiki.hypr.land/configuring/core/dispatchers/), [PR #6174](https://github.com/hyprwm/Hyprland/pull/6174).
- hypruse demonstrates the combined pattern: virtual pointer for buttons, `sendshortcut` for keys, `wtype` for missing characters, AT-SPI for background controls, grim for pixels — [ARCHITECTURE.md](https://github.com/IlyasKhallouki/hypruse/blob/main/ARCHITECTURE.md).
- computer-use-linux demonstrates the general pattern and the limits: AT-SPI trees + grim/portal screenshots + background routes per desktop, with whole-window background keyboard unavailable on several desktops — [README](https://github.com/agent-sh/computer-use-linux).
- wl-clipboard is focus-free on Hyprland via wlr/ext data-control — [wl-copy(1)](https://man.archlinux.org/man/wl-copy.1.en), [ProtocolManager.cpp](https://github.com/hyprwm/Hyprland/blob/main/src/managers/ProtocolManager.cpp).

### Inferences
- Recommended observation loop: `hyprctl -j clients` / `activewindow` / `layers` for topology; `grim -o <monitor>` or `grim -g "<geometry>"` for pixels; AT-SPI for element trees when the app exposes one; Tesseract/vision only as fallback.
- Recommended action loop: focus with `hl.dsp.focus({ window })`; key combos with `hl.dsp.send_shortcut({ window, mods, key })`; text via `wtype` when focused or AT-SPI `InsertText` when background; clicks via `zwlr_virtual_pointer` (hypruse) or ydotool; clipboard via `wl-copy`; paste via `send_shortcut`.
- For a Claude Code integration, the lowest-complexity upgrade to the current manual stack is a thin wrapper that adds (a) `hyprctl dispatch 'hl.dsp.send_shortcut(...)'`, (b) an AT-SPI query/action helper, and (c) grim geometry capture. Adopting computer-use-linux or hypruse buys MCP tooling but adds a fast-moving dependency.
- If choosing a server: computer-use-linux for breadth and maintenance; hypruse for Hyprland-native semantics and background behavior. Do not choose Agent-S for Wayland.

### Gaps
- No end-to-end comparison benchmark of the manual stack vs. computer-use-linux vs. hypruse on Hyprland was found; the recommendation is architectural, not measured.
- Exact Lua selector syntax and reliability of `send_shortcut` for arbitrary applications (Electron, XWayland) need hands-on verification on Hyprland 0.57.2.
- AT-SPI coverage for Qt, Firefox and Electron on Hyprland remains the biggest unknown; test with `GTK_A11Y=atspi`, Chromium's `--force-renderer-accessibility`, and the app's accessibility settings before relying on semantic control.
