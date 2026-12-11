# macOS Desktop Control for an AI Coding Agent (December 2026)

Scope: controlling native macOS apps (not web pages) from Claude Code or a similar agent. All versions/dates checked 2026-12-08. Environment used for primary checks: macOS 27.2.1 (build 26B131), Peekaboo 4.9.5 installed via nix.

## Peekaboo 4.x: architecture, background input, permissions, limits

### Takeaway
Peekaboo 4.x is the most complete local macOS control layer for a coding agent: an Accessibility-first CLI plus MCP server, with a signed menu-bar app acting as a TCC "bridge host" and a warm daemon. Its differentiator is background delivery (AX actions without activating the app), explicit foreground consent, and producer-bound snapshots that fail closed. It is also the most complex option to set up, and background control is not universal.

### Cited Findings

**Version and project state**
- Latest release is **4.9.11, dated 2026-12-05**; 4.9.10 was 2026-11-20, 4.9.9 2026-11-15, 4.9.8 2026-11-05, 4.9.7 2026-10-23, 4.9.6 2026-10-20, 4.9.5 2026-10-16, 4.9.2 2026-10-12 — [GitHub releases](https://github.com/openclaw/Peekaboo/releases).
- Locally installed build: `Peekaboo 4.9.5 (HEAD/260fc3532, built 2026-10-17)` from `/etc/profiles/per-user/illusion/bin/peekaboo`; `peekaboo permissions` reports `Source: Peekaboo Bridge`, with Screen Recording, Accessibility, and Event Synthesizing all Granted (local check, 2026-12-08).
- A third-party repo snapshot at the v4.9.2 release reports 5,298 stars, 411 forks, 48 contributors, Swift 89.6%, MIT, and 3,616 commits by Peter Steinberger — [Reddit r/BestGitHubRepos](https://reddit.com/r/BestGitHubRepos/comments/1x54aqe/peekaboo_mac_automation_that_sees_the_screen_and/).
- Requires **macOS 15.0+** for the released CLI and app; source builds need Swift 6.2+, Node 22.13+ for helpers — [platform-support](https://peekaboo.sh/platform-support.html).

**Architecture (CLI, daemon, bridge, MCP)**
- Four surfaces: CLI, menu-bar app, MCP server, Swift library. Components are Core, CLI, Bridge, Daemon, Visualizer — [docs home](https://peekaboo.sh/).
- **CLI**: runs services in one invocation but normally routes to a compatible daemon or GUI host, reusing warm state and existing TCC grants; `--no-remote` forces local execution — [ARCHITECTURE](https://peekaboo.sh/ARCHITECTURE.html).
- **Daemon**: reusable warm runtime (snapshots, tracking, browser state) that owns its process's TCC grants; communicates over `daemon.sock` or a build-scoped socket — [ARCHITECTURE](https://peekaboo.sh/ARCHITECTURE.html). Managed on demand with `peekaboo daemon start|status|stop`; there is no upstream launchd service documented — local `peekaboo daemon --help` and [ARCHITECTURE](https://peekaboo.sh/ARCHITECTURE.html).
- **Bridge**: authenticated host/client transport over `bridge.sock` with request validation, capability negotiation, operation receipts, exclusive listener leases, and atomic socket publication. It exists so the CLI can run permission-bound operations (Screen Recording, Accessibility, Event Synthesizing) via a host app that already holds the grants — [ARCHITECTURE](https://peekaboo.sh/ARCHITECTURE.html), [bridge help](https://peekaboo.sh/commands/bridge.html).
- **MCP**: runs inside the MCP client process, stdio only, owns its services, and has **no Bridge listener**; HTTP/SSE flags are recognized but unimplemented — [MCP docs](https://peekaboo.sh/MCP.html). `peekaboo mcp` shuts down its embedded daemon on SIGTERM/SIGINT (4.9.11) — [releases](https://github.com/openclaw/Peekaboo/releases).
- **launchd**: not documented as part of the upstream architecture (the architecture page never mentions it). On this Mac a nix-home-manager LaunchAgent `org.nix-community.home.peekaboo` has `RunAtLoad`/`KeepAlive` and execs `Peekaboo.app/Contents/MacOS/Peekaboo` (local `plutil -p ~/Library/LaunchAgents/org.nix-community.home.peekaboo.plist`). Treat "launchd agent" as packaging around the menu-bar app, not a Peekaboo protocol component.
- Routing rule: a concrete snapshot routes only to its unique authenticated producer; missing, unreachable, ambiguous, or incompatible owners are refused before dispatch. Snapshots are not interchangeable across processes — [ARCHITECTURE](https://peekaboo.sh/ARCHITECTURE.html).

**Tool set**
- 26 MCP tools locally (`peekaboo tools`): action, agent, analyze, app, browser, capture, click, clipboard, dialog, dock, drag, image, inspect_ui, menu, paste, permissions, press, scroll, see, select_text, set_value, sleep, space, type, verify_state, window.
- MCP docs list observation (`image`, `see`, `inspect_ui`, `capture`, `analyze`), interaction (`click`, `scroll`, `type`, `press`, `set_value`, `select_text`, `action`, `paste`, `drag`), and utilities (`app`, `window`, `menu`, `clipboard`, `permissions`, `sleep`) — [MCP docs](https://peekaboo.sh/MCP.html).
- `move` is excluded from the background MCP catalog; `set_value`/`action` appear only when the input strategy supports action invocation — [MCP docs](https://peekaboo.sh/MCP.html).
- Agent runs require a configured model provider; direct CLI/MCP commands do not — [docs home](https://peekaboo.sh/).
- Named input strategies: `actionFirst`, `synthFirst`, `actionOnly`, `synthOnly` (`peekaboo --help`). The automation docs do not define their precedence; the names imply AX-action-first vs synthetic-event-first (inference).

**Background vs foreground input (documented)**
- Default is background when a process target exists: "exact semantic or typed delivery without activating the app." Background element/query/coordinate clicks complete through Accessibility alone — [automation](https://peekaboo.sh/automation.html).
- Background `type`/`paste` require `--app`, `--pid`, or supported snapshot process metadata; raw `press` requires a fresh exact-window/snapshot receipt. App-only or targetless raw presses are refused — [automation](https://peekaboo.sh/automation.html).
- Foreground must be requested explicitly; focus flags "do not silently change delivery mode." Foreground "focuses the target first, then sends normal/global input" — [automation](https://peekaboo.sh/automation.html).
- Foreground is mandatory for: app-only raw chords; targetless/smooth/delayed wheel input; cross-window or cross-app drops; modifiers; `move`; long-press clicks; Space/focus modifiers; dialog keyboard/file flows; forced Escape; coordinate fallback; Cmd-W fallback — [automation](https://peekaboo.sh/automation.html), [focus](https://peekaboo.sh/focus.html).
- Snapshot-scoped dragging stays inside one window without cursor movement or activation (protocol 1.39), but dispatch is unverified and retry-unsafe — [automation](https://peekaboo.sh/automation.html).
- Menu actions, dialog listing/button presses, window close, and minimized-window restore normally use Accessibility in the background — [automation](https://peekaboo.sh/automation.html).
- Observation is background-first: `see` and `capture` do not focus targeted apps by default; web-content focus recovery is opt-in via `--web-focus` — [automation](https://peekaboo.sh/automation.html).
- Focus model: automatic focus detects the target window's Space but will not switch or move it without `--space-switch` or `--bring-to-current-space`; a Space switch adds roughly 200–500 ms — [focus](https://peekaboo.sh/focus.html).
- Minimized windows cannot be focused directly and must be restored first. Multi-display use is "optimized for single display setups"; full-screen apps may have limited Space mobility; Stage Manager support is experimental — [focus](https://peekaboo.sh/focus.html).

**Observation model (`see`)**
- Returns `snapshot_id`, `semantic_scope`, `snapshot_reusable`, `mutation_targeting_available`, `ui_map`, `ui_elements` (flattened AX nodes with role, title, label, value, identifier, enabled/selected, actionability, value-settable, shortcut, bounds, selected-text range), optional `focused_element`, counts, capture mode, performance data — [see docs](https://peekaboo.sh/commands/see.html).
- Defaults: depth 12, 1,000 elements, 250 children per node. Pixel output limited to 8192 px per edge and 64 MP; artifact reads limited to 256 MiB; default timeout 20 s (60 s with `--analyze`) — [see docs](https://peekaboo.sh/commands/see.html).
- Snapshot references are `ps1_` + 32 lowercase hex chars (128 random bits); legacy timestamp IDs are refused as action references. A short-lived AX cache of ~1.5 s may be reused — [see docs](https://peekaboo.sh/commands/see.html).
- `--ocr` adds Vision text as `staticText`, but OCR rows are **non-actionable and cannot be element targets**; `see` must run before element-targeted actions — [see docs](https://peekaboo.sh/commands/see.html), [MCP docs](https://peekaboo.sh/MCP.html).
- Pixels and AX data are not acquired atomically and can disagree during updates; `application_partial` results are explicitly non-interactive (`snapshot_id: null`, `interactable_count: 0`) — [see docs](https://peekaboo.sh/commands/see.html).

**Permissions (documented)**
| Permission | Required | What it enables |
|---|---|---|
| Screen Recording | Yes | CGWindow capture, multi-app automation, fast window enumeration, background captures |
| Accessibility | Yes | Window/menu/dialog/action automation, element and query automation, background clicks, foreground focus help |
| Event Synthesizing | Optional | Process-targeted background keyboard (type/paste/press), wheel events for opaque WebKit scroll targets, bounded background drag, foreground synthetic pointer actions |
| Apple Events | No | Peekaboo does not require Automation permission |

Source: [permissions](https://peekaboo.sh/permissions.html).

- macOS 26: Accessibility is under Privacy & Security → Accessibility. macOS 27+: the section is Privacy & Security → **Device Control and Data Access**. Event Synthesizing has no separate Settings row; on macOS 27 its request dialog is titled "Device Control and Data Access (Events)" — [permissions](https://peekaboo.sh/permissions.html).
- **TCC identity is the main operational trap.** Version 3.9.6 changed the signing identity to `Developer ID Application: OpenClaw Foundation (FWJYW4S8P8)`; macOS treats the newly signed CLI as a distinct TCC client, so Screen Recording and Accessibility must be re-granted. Homebrew upgrades can move the binary to a new Cellar path, leaving a stale grant — [permissions](https://peekaboo.sh/permissions.html).
- If `peekaboo permissions status` says `Source: Peekaboo Bridge`, grants must be given to the Bridge host process, not the launching shell. For SSH/LaunchAgent/background launchd sessions, prefer the Bridge path; CoreGraphics may otherwise return only wallpaper or a redacted image — [permissions](https://peekaboo.sh/permissions.html).
- 4.9.5 avoids hosts that lack required Accessibility or Event Synthesizing capabilities; 4.9.4 updated macOS 27 permission labels and stopped an ungranted daemon from downgrading a granted host's permissions — [releases](https://github.com/openclaw/Peekaboo/releases).

**Reliability per app type**
- **Native AppKit/SwiftUI**: AX trees are the primary path. Some SwiftUI tab buttons return from `AXPress` before selection is confirmed; Peekaboo reports the accepted press as indeterminate and does **not** issue a second synthetic click — [automation](https://peekaboo.sh/automation.html).
- **WebKit/Safari**: targeted scroll prefers the element's AX scroll action. Eligible visible WebKit/Safari apps can receive window-routed wheel events, but that path is retry-unsafe and never falls back to the shared cursor — [automation](https://peekaboo.sh/automation.html).
- **Apps that re-exec**: if the PID becomes invalid, recovery requires one unambiguous matching live process; ambiguous identities stay unavailable — [automation](https://peekaboo.sh/automation.html).
- **Text fields without stable element IDs**: snapshot-based coordinate typing only sets Accessibility focus and types; it does not click, select, or activate the app — [automation](https://peekaboo.sh/automation.html).
- **Electron/Chromium**: Peekaboo docs do not publish an Electron matrix, and a GitHub issue search for "electron" returned four closed issues with no Electron-specific descriptions (clipboard timing, stuck modifiers, 1x Retina capture, overlapping-window click) — [issue search](https://github.com/openclaw/Peekaboo/issues?q=is%3Aissue+electron). Platform-level caveat from Cua (competitor) engineering: Chromium's Blink can pause AX tree updates when a window is occluded unless a private remote-aware SPI is used — [Cua writeup](https://github.com/trycua/cua/blob/main/blog/inside-macos-window-internals.md).
- **Firefox/Zen**: no Peekaboo Firefox/Zen documentation; an issue search returned only unrelated closed issues. Cua states "Firefox remains uncovered" for its driver and lists it as a known limitation — [Cua writeup](https://github.com/trycua/cua/blob/main/blog/inside-macos-window-internals.md). Treat custom-drawn Firefox/Zen chrome as AX-poor and pixel/foreground-dependent (inference).
- **Games/CAD/canvas**: Cua reports Blender GHOST, Unity, and games reject per-process input and only accept events from `cghidEventTap` with a leading `mouseMoved`, so background control breaks and the cursor warps; it calls this the one category where the no-focus-steal promise is broken — [Cua writeup](https://github.com/trycua/cua/blob/main/blog/inside-macos-window-internals.md). Peekaboo's coordinate fallback and foreground synthetic-pointer rules are consistent with this — [automation](https://peekaboo.sh/automation.html).

**Weaknesses (documented)**
- **Setup burden**: a signed app plus CLI plus three TCC grants; the Bridge host, not the shell, must hold them. Re-grants are required after signing-identity or Homebrew-path changes — [permissions](https://peekaboo.sh/permissions.html).
- **Background is conditional, not universal**: app-only raw chords, targetless/smooth scroll, `move`, cross-window drag, and modifiers require foreground — [automation](https://peekaboo.sh/automation.html).
- **AX quality is a hard ceiling**: SwiftUI presses can be indeterminate; canvas/game apps need pixels and often foreground — [automation](https://peekaboo.sh/automation.html), [Cua writeup](https://github.com/trycua/cua/blob/main/blog/inside-macos-window-internals.md).
- **No published success-rate benchmarks** for app categories; no Electron or Firefox/Zen compatibility matrix — [platform-support](https://peekaboo.sh/platform-support.html).
- **macOS 15+ only**, and multi-display is optimized for single-display setups; Stage Manager is experimental — [platform-support](https://peekaboo.sh/platform-support.html), [focus](https://peekaboo.sh/focus.html).
- **Documentation is organized by component**, not by task; a community comment calls it "dogshit documentation organization" — [Reddit](https://reddit.com/r/myclaw/comments/1tb7ptd/peter_officially_shipped_peekaboo_v3_openclaws/).

**Community signal**
- Peekaboo v3 was received as "OpenClaw's Mac-native computer use layer... much more action-first, using native macOS accessibility where possible, with better snapshots... fewer rough edges" (77 upvotes, 94% ratio) — [Reddit r/myclaw](https://reddit.com/r/myclaw/comments/1tb7ptd/peter_officially_shipped_peekaboo_v3_openclaws/).
- Same thread: top comment complains about "dogshit documentation organization"; another commenter argues models "are still not good enough" and notes Codex is moving screenshots to accessibility — community opinion, not verified — [Reddit](https://reddit.com/r/myclaw/comments/1tb7ptd/peter_officially_shipped_peekaboo_v3_openclaws/).
- The Show HN for the Peekaboo CLI (2026-03-31) got 1 point and 0 comments — [HN 47587244](https://news.ycombinator.com/item?id=47587244). HN traction is low; Reddit/OpenClaw community is the main audience.

### Inferences
- Peekaboo's engineering quality is unusually high for this category: receipts, producer-bound snapshots, fail-closed routing, and explicit foreground consent are reliability primitives most competitors lack.
- The practical failure mode is rarely "Peekaboo cannot click"; it is stale TCC grants, a Bridge host that lacks a grant, or an app whose AX tree is poor. Budget setup/debug time for permissions, not for the tool.
- Background control covers native AX-rich apps well. It degrades exactly where the platform degrades: custom-drawn canvases, occluded Electron trees, and app-only raw chords.
- The launchd "agent" in this environment is a nix packaging choice. Do not attribute it to Peekaboo upstream.

### Gaps
- No published success-rate benchmark for Peekaboo on app categories (native, Electron, Firefox/Zen). Claims are qualitative.
- No upstream documentation of launchd integration; only the local nix LaunchAgent was observed.
- Input strategy precedence (`actionFirst` vs `synthFirst`) is undocumented; names are the only evidence.
- Whether `see --tree --no-screenshot` avoids Screen Recording entirely is not stated.

## Anthropic computer use in the Claude desktop app (`mcp__computer-use__*`)

### Takeaway
Anthropic's computer use is a first-party product feature inside the Claude desktop app: zero setup beyond a toggle, per-app approval, background-by-default on macOS 15+, and hard app tiers. It is safer and easier than Peekaboo, but it is screenshot-first, not scriptable from Claude Code CLI, and blocks typing into browsers and terminals by policy.

### Cited Findings
- Two tool families: `mcp__computer-use__*` in the desktop app, and `mcp__remote-devices__computer_*` when a cloud session is linked to the person's computer. It works only while Computer use is on in Settings → System → Computer use (or Settings → Capabilities) — [Anthropic computer-use skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md). The support article below frames the feature under Cowork; the skill documents the same capability as desktop-app computer use.
- Background tools have `app_` in the name (`app_screenshot`, `app_click`, `app_type`, `app_menu`) and act on a granted app without taking the screen. Full-screen tools (`computer_batch`, clipboard, `screenshot`, `left_click`, `type`) take the screen. Claude prefers background tools unless the person prefers full-screen control — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md).
- Access flow: one `request_access` call with the app list (desktop), or `computer_resolve_access` then `computer_request_access` (cloud). The person approves each app explicitly; Claude waits — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md).
- App tiers: browsers → **read** (visible, clicks/typing blocked; use Claude in Chrome or the built-in browser for navigation); terminals and IDEs → **click** (left-click and scroll allowed; typing, key presses, right-click, modifiers, drag-drop blocked); everything else → **full**. The tier is enforced by the frontmost-app check and by the app the call acts on — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md).
- Availability: paid plans only. Pro, Max, Ultra; Team and Enterprise beta with owner enablement. Requires the desktop app open and the computer awake. macOS 14+; on macOS 15+ background operation is the default, Claude works in separate windows, the pointer and keyboard remain available, and it usually pauses while you type. It requests approval before first taking over the full screen; "Full control" is a setting — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).
- App access specifics: browsers and many investing/trading/crypto apps are view-only; terminals and code editors allow clicking and scrolling but not typing (a click can still run code); most others are fully accessible. Music, video-streaming, and e-book apps cannot be used. Users and organizations can block more apps — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).
- Grants: first use needs confirmation, then each app requires approval. The grant persists for the session, expiring after two idle hours or at 24 hours. With "Enable computer use" on, Claude may inventory installed/open apps to ask for the right one; that alone gives no screen access — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).
- Safety model: Claude interacts "without an isolation layer"; approved apps can alter or delete files outside connected folders; screenshots may contain sensitive data and are stored with the session; "Automatically approve" runs an automated review that may see the latest screenshot and may retain a copy. Claude is instructed to avoid trading and entering passwords/card numbers, and to treat screen content as data. Per-app approval, blocklists, prompt-injection scanning, and confirmation of unclear actions are described as imperfect — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).
- Usage is token-based; multi-step tasks consume more than quick questions — [Cowork article](https://support.claude.com/en/articles/13345190-get-started-with-computer-use).
- Background with the Mac locked: Claude can view approved apps until the display sleeps, but cannot click or type — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).

**Weaknesses (documented)**
- **Not callable from Claude Code CLI**: the tools exist in the desktop app or a cloud session linked to the computer, not in a terminal agent — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md).
- **Hard policy blocks**: browsers are read-only, terminals/IDEs cannot be typed into, and music/video/e-book apps are unusable — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md), [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).
- **Screenshot-first**: the documented tools are screenshots, clicks, typing, scrolling, and menus; no accessibility-tree element IDs are exposed — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md).
- **No isolation layer**: approved apps can alter or delete files outside connected folders, and screenshots are stored with the session — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).
- **Availability constraints**: paid plans only; Team/Enterprise in beta; desktop app must be open and the computer awake — [support article](https://support.claude.com/en/articles/14128542-let-claude-use-your-computer-in-cowork).

### Inferences
- Anthropic's model is **policy-first, not API-first**: it optimizes for a non-technical user's safety, not for an agent that needs to drive an arbitrary app repeatedly. The browser/terminal typing ban is sensible for safety and crippling for dev workflows.
- It is not a substitute for Peekaboo inside Claude Code CLI. The desktop feature is for the desktop app/Cowork/remote-device sessions; a terminal coding agent cannot call `mcp__computer-use__*`.
- Screenshot-first plus app tiers means lower precision and higher token cost than AX element targeting, but far less setup and a stronger approval story.
- The absence of OS-level permission detail in the support article is a real gap: users will still hit macOS TCC prompts, and the article does not explain them.

### Gaps
- No public pricing or per-action quota; only "paid plans" and token-based usage.
- No documented macOS TCC requirements for the desktop app's helper (Accessibility/Screen Recording). The support article describes in-app approval only.
- No latency or success-rate numbers.
- Whether app tiers are configurable by the user (beyond blocklists) is not stated.

## Native automation: AppleScript/System Events, AXUIElement, Shortcuts, Hammerspoon, cliclick

### Takeaway
Native automation is better than Peekaboo when the target app has a scripting dictionary or a stable, simple UI and the task is deterministic: it is faster, cheaper, and has no model in the loop. It is worse for exploratory work and for apps with poor AX. Its failure modes are TCC identity, stale element references, and focus stealing.

### Cited Findings
- **AppleScript/JXA via a host app**: scripts execute under the privileges of the app hosting the MCP server. Automating another app requires Automation permission; UI actions through System Events require Accessibility. Errors `-1743` and `-10004` commonly indicate missing access; the server cannot grant permissions itself — [macos-automator-mcp](https://github.com/steipete/macos-automator-mcp).
- That server is **archived (2026-09-13)** and read-only; npm package requires macOS and Node 24+ — [macos-automator-mcp](https://github.com/steipete/macos-automator-mcp).
- **Error -1719, reported as "Invalid Index"**: a System Events script that worked on Sonoma 14.6.1 and Ventura 13.6.6 failed on Ventura 13.6.9 with `System Events got an error: Can't get group 1 of window 1 of process "Mail". Invalid Index`, at `tell first window` → `group 1` → `scroll area 1` — [Stack Overflow 78983765](https://stackoverflow.com/questions/78983765/applescript-receiving-system-error-system-events-got-an-error-cant-get-group). The script also used `set frontmost to true`, i.e. it steals focus before UI scripting.
- **Error 1002**: `System Events got an error: osascript is not allowed to send keystrokes. (1002)` when an app runs `osascript` without the responsible process holding Accessibility. Answers: add `/usr/bin/osascript` to Accessibility, and/or use `NSAppleScript`; the reporter also had to add `NSAppleEventsUsageDescription` for non-System-Events scripting — [Stack Overflow 57639834](https://stackoverflow.com/questions/57639834/error-1002-in-applescript-that-uses-key-code-when-called-from-macos-app).
- Same thread: permissions behaved inconsistently across runs; Script Editor had to be re-checked in Accessibility repeatedly; a commenter notes the child process inherits the launching app's authorization context, so the *launching app* may need the grant — [Stack Overflow 57639834](https://stackoverflow.com/questions/57639834/error-1002-in-applescript-that-uses-key-code-when-called-from-macos-app).
- **Hammerspoon**: `hs.eventtap` can send a keystroke to "an optional hs.application object", i.e. targeted keyboard input; the docs do not state whether events enter the system-wide HID stream and do not list required permissions beyond secure-input detection — [hs.eventtap docs](https://www.hammerspoon.org/docs/hs.eventtap.html).
- **cliclick**: requires Accessibility ("permission to control the computer") for Terminal/iTerm; cannot run before login or control the login window; clicks are not recognized in Citrix Viewer; background-window clicking is not documented — [cliclick](https://github.com/BlueM/cliclick).
- **Direct AXUIElement**: not fetched as a primary Apple doc in this pass. Behavior is documented indirectly by Peekaboo (AX actions, element IDs, background clicks) and Cua (AX trees per app type, occlusion, canvas exceptions) — [Peekaboo automation](https://peekaboo.sh/automation.html), [Cua writeup](https://github.com/trycua/cua/blob/main/blog/inside-macos-window-internals.md).
- **Shortcuts**: no primary source fetched in this pass. Treat the claim that Shortcuts is workflow-oriented rather than an agent-callable UI-control API as an inference, not a cited fact.

### Inferences
- **When native beats Peekaboo**: Finder/Mail/Safari/OmniFocus/Excel-style tasks with scripting dictionaries; bulk operations; anything where the app exposes a semantic command (`move file`, `send mail`, `set cell`). AppleScript avoids pixel and AX brittleness and runs in milliseconds.
- **When Peekaboo beats native**: apps with no dictionary, unknown UI state, one-off exploratory tasks, or when the agent must discover what is on screen. It also avoids Apple Events prompts entirely, which is a major setup advantage over AppleScript.
- The three native failure modes are structural, not bugs:
  1. **TCC identity** — grants attach to the responsible process/bundle, so Terminal, osascript, a launchd agent, and an app each need their own grant (1002 is the canonical symptom).
  2. **Stale UI references** — System Events indexes (`group 1 of window 1`) are positional and break when the hierarchy changes; -1719 is the canonical symptom.
  3. **Focus stealing** — `set frontmost to true` / `activate` raises the window; System Events keystrokes go to the frontmost app, so background work is not possible without AX actions.
- cliclick and Hammerspoon are glue, not semantic control. They are best for hotkeys, window management, and deterministic click sequences on a known layout.
- Shortcuts is best for user-authored, repeatable workflows; it is not a general third-party UI automation surface (inference, unverified).

### Gaps
- No December 2026 primary source reviewed for Shortcuts' UI-automation capabilities.
- No direct Apple AXUIElement documentation fetched; AX error constants and `AXIsProcessTrustedWithOptions` behavior are not cited here.
- No measured comparison of AppleScript vs Peekaboo latency or reliability.

## Vision-based agents: UI-TARS, OmniParser, Agent-S, Open Interpreter

### Takeaway
Vision agents are the right fallback for canvas-only or AX-hostile apps, but they remain slow, token-heavy, and inaccurate in absolute terms. In December 2026 the flagship UI-TARS desktop repo is archived, OmniParser grounding is still below 40% on ScreenSpot Pro, and Agent-S's own newer benchmark shows a 21.3% pass rate on OSWorld V2.

### Cited Findings
- **UI-TARS Desktop**: ByteDance's native GUI agent, Windows/macOS/browser, uses UI-TARS and Seed-1.5-VL/1.6 models, screenshots plus visual recognition then mouse/keyboard actions; no accessibility-API mode documented. UI-TARS Desktop v0.2.0 released 2025-06-12; Agent TARS CLI v0.3.0 released 2025-11-05; **repository archived 2026-11-09**, read-only — [UI-TARS-desktop](https://github.com/bytedance/UI-TARS-desktop).
- **OmniParser**: a screenshot parser, not an agent. YOLOv9-E detects interactive regions/icons; a caption model describes them; an external VLM grounds actions. V2.0 (Feb 2025) claims **39.5% on ScreenSpot Pro**; a July 2026 update retrained the detector and moved detection+caption weights to MIT. It parses and grounds; it does not supply action policy — [OmniParser](https://github.com/microsoft/OmniParser).
- **Agent-S**: Simular's Apache-2.0 framework, screen observation plus GUI input, macOS/Windows/Linux; installers only for Apple Silicon macOS 14+ and Windows 10/11 x64. Agent S3 claims **72.60% on OSWorld** ("first system to exceed human performance"); Agent S4 claims **21.3% on OSWorld V2** (strict binary scoring) with Qwen3.8-27B, versus GPT-5.5 13.0% and Claude Opus 4.8 20.6%. The repo page is internally inconsistent: installer links target v0.3.17, newest dated note is v0.3.8 on 2026-11-27 — [Agent-S](https://github.com/simular-ai/Agent-S).
- **Open Interpreter**: rewritten in Rust, derived from OpenAI Codex, terminal coding agent for Kimi/GLM-class models; no built-in macOS GUI control. Interface testing delegates web apps to `agent-browser` and native apps to `trycua`. Original Python project is now a separate community fork — [Open Interpreter](https://github.com/OpenInterpreter/open-interpreter).
- **macOS-use** (browser-use spin-off): natural-language macOS control via OpenAI/Anthropic/Gemini, claims "any macOS app interaction"; security warnings in README; community project — [Reddit r/MacOS](https://reddit.com/r/MacOS/comments/1ic1zsr/i_built_an_ai_agent_that_lets_you_control_your/).

### Inferences
- Vision's advantage is coverage: it works on canvas/WebGL/games and cross-platform, with no AX dependency. Its cost is precision and speed; every step is a screenshot plus a model call.
- The benchmark spread matters: 72.6% on OSWorld (S3) versus 21.3% on OSWorld V2 (S4) shows how sensitive these numbers are to benchmark strictness. Do not quote a single number without its benchmark version.
- UI-TARS being archived is a maintenance red flag for anyone building on it in December 2026.
- For a coding agent, vision should be the last resort after AX and AppleScript, not the default. Peekaboo's hybrid (AX first, screenshot/OCR as evidence, foreground pixels as fallback) is the better architecture.
- Open Interpreter is no longer a desktop-control option; it is a terminal agent that outsources GUI work.

### Gaps
- No head-to-head reliability data for vision agents versus Peekaboo on the same macOS apps.
- No latency or token-cost measurements per step.
- UI-TARS archive reason is not stated on the page.
- **OpenAgents** was not reviewed separately. The name is ambiguous: xlang-ai/OpenAgents is a language-agent platform, not a documented macOS GUI driver. Do not treat it as a drop-in desktop-control option without a separate check.

## Other macOS-control MCP servers and drivers

### Takeaway
Most "desktop" MCP servers are not GUI automation: Desktop Commander is terminal/files, and macos-automator is AppleScript/JXA (now archived). The interesting new entrants are background drivers (Cua Driver) and AX-first CLIs (agent-desktop), but both are early. None adds a capability Peekaboo lacks; several are better treated as complements for scriptable apps or as fallbacks.

### Cited Findings
- **Desktop Commander MCP**: terminal commands, process/session management, file search/edit, in-memory Python/Node/R, Excel/PDF/DOCX. It does **not** document native macOS app or GUI automation. Not a sandbox by default; directory restrictions apply only to file operations; command blocking is bypassable; logs can contain unredacted arguments — [DesktopCommanderMCP](https://github.com/wonderwhy-er/DesktopCommanderMCP).
- **macOS Automator MCP**: `get_scripting_tips` + `execute_script` for AppleScript/JXA, 60 s default timeout, host app owns TCC grants, Automation/Accessibility required, -1743/-10004 indicate missing access. Archived 2026-09-13 — [macos-automator-mcp](https://github.com/steipete/macos-automator-mcp).
- **Cua Driver**: background computer-use driver for macOS 14+, CLI-first, "v0.1 and in early preview" (Show HN, 2026-04-28). Uses AX element-indexed clicks for hidden/occluded windows, SkyLight `SLEventPostToPid` for Chromium pixel clicks, yabai's focus-without-raise pattern, and an off-screen primer click at (-1,-1). Known limits: Chromium converts synthetic right-clicks to left-clicks; canvas apps (Blender/Unity/games) require frontmost activation and warp the cursor; Firefox uncovered — [HN Show HN](https://news.ycombinator.com/item?id=47936312), [Cua writeup](https://github.com/trycua/cua/blob/main/blog/inside-macos-window-internals.md).
- **agent-desktop**: Rust CLI, 53 commands, JSON output (Show HN, 2026-05-02), AX-first with progressive skeleton traversal (depth 3 initially, drill down with `--root @e3`), deterministic `@eN` refs, mouse synthesis as fallback. Author claims 78–96% token reduction versus full-tree dumps in Slack/VS Code/Notion. It is a CLI, not an MCP server — [HN Show HN](https://news.ycombinator.com/item?id=47982708).
- **GhostCUA**: early community project, background automation via native Accessibility APIs instead of simulated mouse/keys, MCP integration, currently supports Gemini and Meta AI — [Reddit r/ClaudeCode](https://reddit.com/r/ClaudeCode/comments/1xqf38y/i_got_tired_of_ai_agents_taking_over_my_mac_so_i/). Self-promotional and unverified; treat as a signal of demand, not a recommendation.

### Inferences
- Desktop Commander is complementary, not competitive: it gives the agent shell/file power, which Claude Code already has natively.
- macos-automator's value is the scripting knowledge base; its archive status makes it a dependency risk. The same capability can be had by shelling out to `osascript` directly.
- Cua Driver is the most credible challenge to Peekaboo's background-control niche, but at v0.1 with private SPI dependencies and no Firefox support it is not yet a safer default.
- agent-desktop's progressive traversal is a good idea for token control; Peekaboo's `see` already limits depth/elements and returns a flattened AX map, so the gap is smaller than the author implies.

### Gaps
- No independent benchmarks for Cua Driver, agent-desktop, or GhostCUA.
- No evidence that any of these MCP servers handles TCC identity as carefully as Peekaboo's Bridge/daemon design.
- AppleScript MCP variants beyond macos-automator were not reviewed.

## Verdict: Peekaboo 4.x against the alternatives

### Takeaway
For a Claude Code-style agent that must control arbitrary native macOS apps in the background, Peekaboo 4.9.x is the best default in December 2026. Anthropic's built-in computer use is better for non-technical users inside Claude Desktop; native automation is better for scriptable apps; vision agents are a fallback for canvas-only apps.

### Comparison

| Dimension | Peekaboo 4.x | Anthropic computer use | Native (AppleScript/AX/Hammerspoon/cliclick) | Vision agents |
|---|---|---|---|---|
| Control substrate | AX tree + element IDs; screenshots/OCR as evidence; synthetic input fallback | Screenshots + `app_*` tools; policy tiers | AX actions / app scripting dictionaries / HID events | Pixels only |
| Background | Yes, default for AX-addressable apps; explicit foreground consent | Yes on macOS 15+, separate windows, pauses while typing | AX yes; System Events keystrokes and cliclick no | No; screen takeover |
| Setup | Signed app + CLI + 3 TCC grants; Bridge/daemon routing | Toggle + per-app approval | Per-app Automation/Accessibility grants; code | App install + model/API key |
| Scriptable from Claude Code | Yes (CLI + MCP, stdio) | No (desktop app/cloud sessions only) | Yes (shell) | Varies; usually separate app |
| Precision | High on AX-rich apps | Medium; screenshot grounding | Highest on scriptable apps | Low–medium |
| Safety model | Receipts, producer-bound snapshots, `--allow-foreground` opt-in | Per-app tiers, approvals, blocklists, prompt-injection checks | OS TCC only | Minimal; full screen control |
| Cost | Free/MIT; optional model provider for `agent`/`analyze` | Paid plans; token-based | Free | Model/API costs, often high |
| Best for | Agent-driven native app control, background automation | End-user desktop tasks in Claude Desktop | Deterministic, repeatable tasks on scriptable apps | Canvas/games/AX-hostile apps |

### Cited Findings
- Peekaboo's background claims are documented per command, not blanket: clicks work via Accessibility; `type`/`press` need a target/snapshot; raw app-only chords require foreground — [automation](https://peekaboo.sh/automation.html).
- Anthropic's app tiers are enforced: browsers read-only, terminals/IDEs click-only, most apps full — [skill](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md).
- Native automation's TCC failures are reproducible and well documented: 1002 for keystrokes, -1719 for stale UI indices, -1743/-10004 for missing Automation/Accessibility — [SO 57639834](https://stackoverflow.com/questions/57639834/error-1002-in-applescript-that-uses-key-code-when-called-from-macos-app), [SO 78983765](https://stackoverflow.com/questions/78983765/applescript-receiving-system-error-system-events-got-an-error-cant-get-group), [macos-automator](https://github.com/steipete/macos-automator-mcp).
- Vision grounding remains the bottleneck: OmniParser V2 claims 39.5% on ScreenSpot Pro; Agent-S S4 claims 21.3% on OSWorld V2 — [OmniParser](https://github.com/microsoft/OmniParser), [Agent-S](https://github.com/simular-ai/Agent-S).

### Inferences
- **Choose Peekaboo as the primary macOS control layer** when the agent runs in a terminal (Claude Code) and needs to drive native apps repeatedly. Its AX-first design is the right abstraction; its background delivery is the feature that makes it usable alongside a human.
- **Keep native automation as the first choice inside that setup** for scriptable apps. A one-line `osascript` call is more reliable and cheaper than clicking through Finder or Mail. Peekaboo should be the fallback, not the first resort.
- **Use Anthropic computer use** when the operator is a person in the Claude desktop app who wants guardrails more than precision, or when the task is exploratory and the app tiers do not block it. Do not expect it to replace a CLI toolkit.
- **Use vision** only for canvas/WebGL/games or apps with no usable AX tree, and budget for retries and token cost.
- **Operational recommendation**: run Peekaboo.app as the Bridge host (launchd/KeepAlive is fine), grant Screen Recording + Accessibility + Event Synthesizing to the app, keep `--allow-foreground` off by default in MCP, prefer `actionFirst`, and use `see` before every element-targeted action. Re-check grants after every Peekaboo update.

### Gaps
- No public benchmark compares Peekaboo, Anthropic computer use, and native automation on the same task set.
- Pricing for Anthropic computer use beyond "paid plans" and token-based usage is not published.
- Firefox/Zen reliability for Peekaboo is undocumented; the strongest evidence is competitor Cua's statement that Firefox is uncovered, plus the absence of Peekaboo Firefox docs.
- The exact behavior of `actionFirst` vs `synthFirst` is undocumented; the recommendation is based on names and the documented background rules.
