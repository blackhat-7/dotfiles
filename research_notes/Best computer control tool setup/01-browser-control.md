# Browser control options for Claude Code on macOS (state as of 8 December 2026)

Scope note: covers Claude in Chrome (`mcp__claude-in-chrome__*`), the Claude desktop app's built-in browser pane (`mcp__Claude_Browser__*` / `mcp__remote-devices__Claude_Browser__*`), Playwright MCP, Chrome DevTools MCP, browser-use, Stagehand, and plain Playwright scripts. "Documented" means first-party Anthropic/Google/Microsoft docs or the locally installed first-party skill files; "community" means Reddit/HN reports, which are anecdotal.

## How does each option work?

### Takeaway
All seven drive a real browser, but they split into three architectures: an extension inside your everyday Chrome (Claude in Chrome), a separate browser instance driven over CDP/Puppeteer (Playwright MCP, Chrome DevTools MCP, browser-use, Stagehand, plain Playwright), and a first-party pane inside the Claude desktop app (built-in browser). Only Claude in Chrome consumes your existing Chrome profile by default; Chrome DevTools MCP and Playwright MCP use dedicated profiles unless explicitly pointed at a running Chrome.

### Cited Findings

**Claude in Chrome (extension)**
- Acts in the person's real Chrome, in new tabs alongside their own, "with their existing sign-ins"; available only while Chrome runs with the extension connected — [Source: chrome-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md).
- "Claude opens new tabs for browser tasks and shares your browser's login state, so it can access any site you're already signed into. Browser actions run in a visible Chrome window in real time. When Claude encounters a login page or CAPTCHA, it pauses and asks you to handle it manually." — [Source](https://code.claude.com/docs/en/chrome).
- Requires extension v1.0.36+, Chrome/Edge or another Chromium browser (Brave, Arc, Vivaldi, Opera), a direct Anthropic paid plan (Pro, Max, Ultra, Team, Enterprise), and `/login`. API-key or `claude setup-token` auth keeps Chrome integration off even with `--chrome`; not available through Bedrock, Google Cloud Agent Platform, or Microsoft Foundry; not supported under WSL — [Source](https://code.claude.com/docs/en/chrome).
- Tools include navigation, `read_page`, `computer` (screenshot/click/type), `form_input`, `javascript_tool`, `read_console_messages` (regex `pattern`), `read_network_requests`, `gif_creator`, and tab tools (`tabs_context_mcp`, `tabs_create_mcp`, `tabs_close_mcp`) — [Source: chrome-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md).
- Tool definitions cost context even when idle: "Enabling Chrome by default increases context usage since the browser tools and their instructions are always loaded" — [Source](https://code.claude.com/docs/en/chrome).
- FFI path on macOS: a native messaging host file at `~/Library/Application Support/Google/Chrome/NativeMessagingHosts/com.anthropic.claude_code_browser_extension.json`; Chrome must be restarted after first install to pick it up — [Source](https://code.claude.com/docs/en/chrome).

**Built-in browser (Claude desktop app)**
- A tabbed browser in the desktop app's Code tab, opened with Cmd+Shift+B on macOS; it can preview local apps, and Claude can inspect the page, screenshot, click, fill forms — [Source](https://code.claude.com/docs/en/desktop.md).
- "The Browser pane uses a clean browser profile, separate from your personal browser, with none of your saved logins or history." — [Source](https://code.claude.com/docs/en/desktop.md).
- In Cowork and chat the pane keeps its own persistent profile across desktop-app sessions, and sign-ins Claude completes persist; it is not the person's Chrome — [Source: built-in-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/built-in-browser/SKILL.md).
- Reading is text-first: `get_page_text` and `read_page` are preferred over screenshots; `computer` with "screenshot" is for when layout is the point — [Source: built-in-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/built-in-browser/SKILL.md).
- Claude Code reserves the built-in server names `Claude Preview` and `Claude Browser`, "the built-in server that the Claude Code desktop app's preview pane uses" — [Source](https://code.claude.com/docs/en/mcp.md).

**Playwright MCP**
- Microsoft's MCP server; interaction is accessibility-tree snapshot plus element refs, "not pixel-based screenshots," so vision models are unnecessary for normal use; coordinate tools are opt-in via `--caps=vision` — [Source](https://github.com/microsoft/playwright-mcp).
- Headed by default (`--headless` to change); persistent browser profile by default, retaining logins, stored under the platform cache with a workspace-derived hash, overridable with `--user-data-dir`; `--isolated` keeps the profile in memory; `--storage-state` seeds cookies/local storage; `--extension` connects to a running Edge/Chrome and uses its logged-in session (Playwright Extension required; Edge/Chrome only) — [Source](https://github.com/microsoft/playwright-mcp).
- Latest release v0.0.86 on 18 Nov (year not printed on the releases page; cadence implies 2026), requiring Node.js 20+; v0.0.85 added background extension operation and `--no-tab-group`; v0.0.84 added isolated contexts and URL-parameter redaction; v0.0.82 added 60 fps video and WebMCP tools — [Source](https://github.com/microsoft/playwright-mcp/releases).
- Core tools: navigate, snapshot, click, type, fill_form, select_option, press_key, hover, drag, drop, file_upload, handle_dialog, evaluate, run_code_unsafe, tabs, console_messages, network_requests, wait_for, take_screenshot, resize, emulate_media, find — [Source](https://github.com/microsoft/playwright-mcp).
- Microsoft positions MCP for "persistent, stateful, exploratory, self-healing, or long-running browser workflows" and says CLI workflows are "more token-efficient for coding agents" — [Source](https://github.com/microsoft/playwright-mcp).

**Chrome DevTools MCP**
- Google's MCP server and CLI for automation, debugging, and performance analysis; Puppeteer-based actions with "automatic waiting"; records traces, extracts performance insights, can use CrUX field data; console messages carry source-mapped stack traces — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp).
- Latest v1.15.0 (2 Dec 2026); v1.14 (24 Nov) added a background-page option and service-worker network/console coverage; v1.12 (22 Oct) added parallel tool execution; v1.8 (25 Aug) made page IDs mandatory for page-scoped tools and added multi-file uploads — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp/releases).
- A launched browser does not use Chrome's normal profile: default data dir is `$HOME/.cache/chrome-devtools-mcp/chrome-profile`; `--isolated` uses a temporary dir cleaned on close; `--user-data-dir` overrides; `--browser-url http://127.0.0.1:9222` connects to an already-running debuggable Chrome (its profile/session); `--autoConnect` attaches to a local Chrome 144+ after remote debugging is enabled at `chrome://inspect/#remote-debugging` — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/main/docs/configuration.md).
- Official support is limited to "Google Chrome and Chrome for Testing only"; requires Node.js LTS; usage statistics are collected by default (`--no-usage-statistics` opts out) — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp).

**browser-use**
- MIT-licensed Python infrastructure: a model writes Python into a long-lived REPL that controls a real Chrome instance; available as library, CLI/MCP server, hosted API, and cloud browser — [Source](https://github.com/browser-use/browser-use).
- `Browser('chrome')` attaches to an already-open Chrome, retaining its logins (remote debugging must be enabled once); `Browser('chrome', profile='Work')` starts Chrome from a temporary copy of a named profile; `Browser()` defaults to Browser Use Cloud, stopped after the run — [Source](https://github.com/browser-use/browser-use).
- Version referenced throughout is 1.0.11 (no date given); requires Python 3.11+ and Pydantic AI; default model `bu-4.0` via the Browser Use gateway; "any LLM" supported including local OpenAI-compatible endpoints — [Source](https://github.com/browser-use/browser-use).
- Warns that local debugging ports lack authentication, so shared machines should use a container or cloud browser — [Source](https://github.com/browser-use/browser-use).

**Stagehand**
- MIT SDK in TypeScript, Python, and Go with a "Playwright-style" API plus natural-language `act`, `observe`, and `extract`; `observe` returns concrete selectors, `act` self-heals when sites change, `extract` returns schema-validated data; uses accessibility-tree trimming for token efficiency — [Source](https://github.com/browserbase/stagehand).
- Supports local real Chrome sessions with persistent cookies via a user-data directory, and Browserbase cloud sessions; docs reference v4 (Go pinned to v4.0.0) — [Source](https://github.com/browserbase/stagehand).
- Hosted Browserbase MCP server exposes `navigate`, `act`, `observe`, `extract` and requires a Browserbase API key; without a key it points to the `browse` CLI and skill — [Source](https://github.com/browserbase/stagehand).

**Plain Playwright scripts via Bash**
- No MCP schema at all: Claude writes and runs a script, so page content never enters context except as printed output. Microsoft's own README concedes CLI workflows are more token-efficient than MCP for coding agents — [Source](https://github.com/microsoft/playwright-mcp).

### Inferences
- Plain Playwright via Bash is the cheapest option per action in tokens (only stdout returns), but it is not interactive: no self-correction loop unless the script prints diagnostics, and login state must be injected (`storageState`) or the profile copied.
- Stagehand is effectively "Playwright with LLM fallbacks": closer to a developer library than a drop-in agent tool, and its hosted MCP path locks you into Browserbase.
- browser-use is an agent framework, not a tool server; it is the only option where the model writes executable code into a persistent REPL, which raises both capability and risk.

### Gaps
- No published latency or token benchmark from Anthropic, Microsoft, or Google comparing these options head-to-head.
- browser-use and Stagehand release dates are not shown on their READMEs; only version strings (1.0.11 and v4) are verifiable.

## Do they use the real Chrome profile, background or foreground, and what can't they do?

### Takeaway
Only Claude in Chrome uses your everyday Chrome profile with all your logins, and it is foreground (visible tabs, your Chrome). The built-in browser is a separate clean profile inside the desktop app. Playwright MCP and Chrome DevTools MCP default to dedicated profiles and only reach your real session through explicit attach modes (Playwright Extension, `--browser-url`/`--autoConnect`).

### Cited Findings
- Claude in Chrome: real Chrome, real sign-ins, new tab group per session, actions "run in a visible Chrome window in real time"; it pauses at login pages and CAPTCHAs rather than solving them — [Source](https://code.claude.com/docs/en/chrome).
- Tab-group lifecycle: `/clear` closes the group unless work that survives the clear is running; `/resume`, exit, or `/clear` with background work closes it only if it holds nothing but empty new tabs — [Source](https://code.claude.com/docs/en/chrome).
- Built-in browser (Claude Code desktop): clean profile, no saved logins or history; local dev servers and project files need no site approval, external sites do — [Source](https://code.claude.com/docs/en/desktop.md).
- Built-in browser (Cowork/chat): "cannot open `file://` URLs or `localhost` servers that Claude starts itself" — [Source: built-in-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/built-in-browser/SKILL.md).
- Built-in browser in SSH sessions: HTML files can be previewed, but "SSH sessions do not give Claude the Browser pane tools," and browser cookies are lost when Desktop quits — [Source](https://code.claude.com/docs/en/desktop.md).
- Playwright MCP: persistent profile by default but a tool-owned one, one instance per profile; `--extension` is the route to a running Edge/Chrome session and only exists for Edge/Chrome; Docker supports headless Chromium only — [Source](https://github.com/microsoft/playwright-mcp).
- Chrome DevTools MCP: launched browser uses its own cache profile, not Chrome's normal one; real logins only via `--browser-url` or `--autoConnect` — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/main/docs/configuration.md).
- Playwright MCP v0.0.85 added "background extension operation" and `--no-tab-group`; v0.0.86 added resumable extension tab groups — [Source](https://github.com/microsoft/playwright-mcp/releases).
- Chrome DevTools MCP v1.14 added a "background-page option" — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp/releases).
- Multiple tabs: Claude in Chrome has tab tools and tab groups; Playwright MCP has `browser_tabs`; the built-in browser has tabs and `preview_start(url)` returns a `tabId` — [Source](https://github.com/microsoft/playwright-mcp), [Source: built-in-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/built-in-browser/SKILL.md).
- Uploads (Claude in Chrome): max 10 MB total per upload; only files the session may `Read`; refuses files with multiple hard links (common in `node_modules`); refuses `.env`, `.pem`, `.key`, `.ssh` names, from v2.1.293 — [Source](https://code.claude.com/docs/en/chrome).
- Downloads (Claude in Chrome): supported — the extension can "download files," and its permission list includes downloads — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome).
- Native dialogs (Claude in Chrome): Claude must not trigger `alert`/`confirm`/`prompt`, because "those dialogs block all further browser events, so the extension stops receiving commands"; it can use `javascript_tool` to dismiss an existing dialog, and otherwise asks the person to dismiss it manually — [Source: chrome-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md).
- Playwright MCP handles dialogs explicitly via `browser_handle_dialog`; v0.0.83 fixed navigation-dialog and download crashes — [Source](https://github.com/microsoft/playwright-mcp).
- CAPTCHAs: Claude in Chrome pauses for the human; the built-in browser "will not purchase items, create accounts, or bypass CAPTCHAs without your input" — [Source](https://code.claude.com/docs/en/desktop.md).
- Playwright MCP is explicitly "not a security boundary"; origin allow/blocklists "do not affect redirects" — [Source](https://github.com/microsoft/playwright-mcp).

Comparison table (documented defaults):

| Option | Profile by default | Logged-in sessions | Runs where |
|---|---|---|---|
| Claude in Chrome | Your real Chrome profile | Yes, all sites | Visible Chrome, same machine |
| Built-in browser (desktop) | Clean, separate profile | No (you sign in anew) | Claude desktop pane, Cmd+Shift+B |
| Playwright MCP | Tool-owned persistent profile | Only with `--extension` or `--storage-state` | Headed browser window by default |
| Chrome DevTools MCP | `~/.cache/chrome-devtools-mcp/chrome-profile` | Only with `--browser-url`/`--autoConnect` | Chrome window |
| browser-use | Cloud by default; `Browser('chrome')` attaches | Yes, with `Browser('chrome')` | Chrome via CDP |
| Stagehand | Local Chrome with user-data dir, or Browserbase | Yes, via user-data dir | Local or cloud |
| Playwright via Bash | Whatever the script configures | Only if script injects state | Headless or headed |

### Inferences
- `chrome://` and `chrome-extension://` pages are effectively closed to every option that drives Chrome through the extension API or CDP page targets (extensions and DevTools protocols cannot script browser-internal pages). This is a platform rule, not an Anthropic policy; no vendor doc states it explicitly.
- PDFs are a weak spot for all text-first tools: `read_page`/`get_page_text` would return the PDF viewer shell, not the document text, and none of the seven documents text extraction from Chrome's PDF viewer. Playwright MCP's `browser_pdf_save` only prints a page to PDF. Treat PDF reading as unreliable in every option.
- Cross-origin iframes are only first-class in Playwright (frame locators) and Chrome DevTools MCP; extension `read_page` and the built-in browser's text readers likely miss iframe content, but no doc confirms this.
- Claude in Chrome is foreground by design ("visible Chrome window in real time"); it will move your tab bar and steal focus. Playwright MCP and DevTools MCP can run headless or in the background, which matters for long or parallel work.

### Gaps
- No official documentation on `file://` URL handling, PDF reading, or cross-origin iframe support for Claude in Chrome.
- Contradiction between Anthropic's own docs on browser support: Claude Code's page says Edge and other Chromium browsers (Brave, Arc, Vivaldi, Opera) work — [Source](https://code.claude.com/docs/en/chrome) — while the support article (dated 30 Oct 2026) says "Chrome desktop only... not supported on other Chromium-based web browsers or mobile devices" — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome). Community reports say it works in Edge — [Source](https://news.ycombinator.com/item?id=49889405).
- No doc says whether the built-in browser supports downloads or file uploads at all.

## Reliability and speed in practice

### Takeaway
Documented design favors accessibility-tree/text snapshots over pixel coordinates, which cuts token cost and improves determinism; Claude in Chrome adds a screenshot/coordinate path for canvas-style apps. Community reports converge on one theme: Claude in Chrome is the most convenient for logged-in sites but the slowest and flakiest per action, while Playwright MCP is the most predictable and debuggable, at the cost of a separate browser and no shared logins.

### Cited Findings
- Claude in Chrome prefers `read_page` (text/structure) and reserves `computer` screenshots for visual work — [Source: chrome-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md); the built-in browser does the same — [Source: built-in-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/built-in-browser/SKILL.md).
- Computer use (screen fallback) downscales a 3456×2234 Retina capture to roughly 1372×887 before the model sees it — [Source](https://code.claude.com/docs/en/computer-use).
- Context cost of tool definitions, single Google.com task: Claude in Chrome ~15.4k tokens (7.7% of context, 16 tools) vs Chrome DevTools MCP ~19.0k tokens (9.5%, 26 tools); the report's own recommendation is Playwright MCP as primary testing tool, DevTools MCP for debugging, Claude in Chrome situationally — [Source](https://github.com/shanraisshan/claude-code-best-practice/blob/main/reports/claude-in-chrome-v-chrome-devtools-mcp.md). Community, undated.
- Playwright MCP tools loaded on demand and the ones used took about 2k tokens; same 3-bug shop task: Playwright MCP 1m52s, $0.64 API-equivalent, 27.6k chars of page text sent; Agent Browser 2m29s, $0.74, 33.5k chars; both found all 3 bugs — [Source](https://reddit.com/r/ClaudeCode/comments/1xsfn3i/agent_browser_vs_playwright_mcp_in_claude_code/).
- Slow real-world Claude in Chrome runs: 5 minutes and 34 steps to copy one Gmail item into Google Calendar — [Source](https://reddit.com/r/ClaudeAI/comments/1r9vfjc/chrome_extension_process_nice_but_slow/); over 2 hours and 237 steps to edit a 3-page Google Doc — [Source](https://reddit.com/r/ClaudeAI/comments/1udj9qv/am_i_doing_it_wrong_speeding_up_claude_chrome/).
- Flakiness: "It works maybe 1 out of 10 times," with tool-not-loaded and missing permission popups — [Source](https://reddit.com/r/ClaudeAI/comments/1ta78wg/is_it_just_me_or_is_the_claude_chrome_extension/); extension connection drops mid-session, fixed by reconnect (`/chrome`), with service-worker idle a documented cause — [Source](https://code.claude.com/docs/en/chrome).
- Debuggability: Playwright "shows me exactly what happened—screenshots, traces, the actual failure state," while Claude Code browser control "just tells you it didn't work"; same poster says Claude in Chrome required disabling browser plugins — [Source](https://reddit.com/r/ClaudeAI/comments/1qic7ys/claude_code_browser_control_vs_playwright_mcp_my/). Single-user anecdote.
- Tab-group clutter: separate identically named "Claude" groups per tab and tabs not ungrouped on exit (extension, pre-CLI behavior) — [Source](https://reddit.com/r/ClaudeAI/comments/1wp5dn3/claude_in_chrome_extension_tab_group_behavior_is/). Community.
- Claude Code sometimes picks Playwright MCP even when told to use the Chrome extension — [Source](https://news.ycombinator.com/item?id=47664395). Community.
- Chrome DevTools MCP positions itself on performance work (traces, Core Web Vitals, CrUX) rather than general automation — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp).

### Inferences
- Latency is dominated by model round trips, not browser speed: each click/read is a full inference step. Claude in Chrome's screenshot path and per-step DOM reads make it the most token-hungry per completed task; Playwright MCP's compact a11y snapshots plus auto-waiting reduce retries.
- Google Docs is the clearest case where Claude in Chrome beats Playwright MCP: Docs renders on canvas, so the a11y tree is thin, while Claude in Chrome can type and use JS (`javascript_tool`). The 237-step report shows it still works badly, just more than the alternatives.
- Chrome DevTools MCP is complementary, not a primary driver: it is the only option with real performance tracing and source-mapped console stacks.

### Gaps
- No vendor-published success-rate or latency numbers for any option; all comparative timings are single-run community tests.
- No data on how the built-in browser performs versus the extension in the same task; the desktop docs describe capability, not speed.

## Permission and security model

### Takeaway
Claude in Chrome is the highest-exposure option: it holds broad Chrome permissions (debugger, all-site host access, downloads) and operates inside the browser where you are logged in. The built-in browser and the CDP tools reduce blast radius by using separate profiles, but all of them expose page content to the model, so indirect prompt injection is the shared risk.

### Cited Findings
- Claude in Chrome installation requests broad permissions: side panel, local storage, page scripting, "browser control via debugger," tabs/tab groups, alarms, notifications, screen dimensions, web navigation, host-access network requests, native messaging, and downloads — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome).
- Per-site approval is required before Claude acts; a declined site is not retried; in auto mode, when the classifier approves a call, the extension can skip its own per-site check "unless your permission rules deny any site to Claude in Chrome" — [Source](https://code.claude.com/docs/en/chrome).
- Admins can allowlist/blocklist sites; the side panel starts in "Automatically approve" mode, reviewing actions and pausing when approval is needed; high-risk sites trigger intervention — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome).
- Data the model sees: page content, active and grouped tabs, DOM state, console errors, network requests, screenshots or selected screen regions, uploaded images — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome).
- With 1Password beta on macOS, biometric approval fills credentials "without exposing the password or one-time code to Claude" — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome).
- HIPAA orgs: Claude in Chrome is off by default and an Owner must enable it; the BAA "doesn't cover data sent to third-party sites through Claude in Chrome" — [Source](https://code.claude.com/docs/en/chrome). Zero Data Retention orgs cannot use it at all — same source.
- Project settings cannot turn Chrome on: `CLAUDE_CODE_ENABLE_CFC` in a repo's `.claude/settings.json` is ignored, "because those files are stored in the project directory, and a repository you check out must not be able to connect Claude to your browser" — [Source](https://code.claude.com/docs/en/chrome).
- Built-in browser: local dev servers and project files need no approval, but external sites require Allow once / Allow for this session (up to 24 hours) / Always allow; auto-mode classifiers review Claude's write actions in every permission mode, and outside Auto/Bypass a domain allowlist check applies — [Source](https://code.claude.com/docs/en/desktop.md).
- Built-in browser can be restricted by managed settings: `browserExternalPageTools` (disable tools on external pages), `disableBrowserExternalNavigation` (block external navigation entirely), `disableRemotePreviewScripts` — [Source](https://code.claude.com/docs/en/desktop.md).
- Playwright MCP: "not a security boundary"; file-access restrictions are "a convenience guardrail"; `browser_run_code_unsafe` executes arbitrary JavaScript in the server process and is "RCE-equivalent" — [Source](https://github.com/microsoft/playwright-mcp).
- Chrome DevTools MCP warns that "browser content is exposed to MCP clients, so sensitive data should not be shared," and collects usage statistics by default — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp).
- Computer use, the screen-control fallback, needs macOS Accessibility plus Screen Recording; per-app approval is per session; the terminal is excluded from screenshots — [Source](https://code.claude.com/docs/en/computer-use). No equivalent macOS permission is documented for Claude in Chrome or the built-in browser, which run through app/browser APIs instead.
- Prompt-injection concern around the extension is community-level: a security vendor built a visibility layer specifically because of "indirect prompt injection risks, about which Simon Willison has written in great detail" — [Source](https://news.ycombinator.com/item?id=46614015).
- Practitioner friction: the extension still prompts and blocks trivial actions "even when you are in bypass permissions mode" — [Source](https://reddit.com/r/ClaudeCode/comments/1xmp54n/is_there_an_unleashed_claude_mcp_extension_for/). Community.

### Inferences
- The extension's debugger permission is functionally total control of any tab it is allowed on: it can read DOM, inject script, and intercept network. That is the same power a malicious extension would want, so the trust decision is "do I trust Anthropic's agent loop with my whole logged-in web life," not "can it click a button."
- The built-in browser's clean profile is a deliberate containment: a task that goes wrong cannot touch your Gmail, bank, or GitHub session. The cost is that it cannot do the tasks where those logins are the point.
- Playwright MCP's "not a security boundary" disclaimer means any site allowlist configured there should be treated as guidance, not enforcement, especially with redirects.

### Gaps
- No documented statement on whether Claude in Chrome reads all open tabs or only tabs it creates and groups. The skill says `tabs_context_mcp` shows "which tabs it can use, not every tab the person has open," which implies scoping, but the mechanism is undocumented — [Source: chrome-browser SKILL.md](/Users/illusion/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md).
- No public incident report or CVE for the Claude Chrome extension was found in these sources; the HN speculation about a vulnerability is not evidence of one — [Source](https://news.ycombinator.com/item?id=46344931).

## Which option does Anthropic recommend, and what changed in 2026?

### Takeaway
Anthropic's Claude Code docs name Claude in Chrome as the browser path and rank tools by precision: MCP server first, Bash second, Claude in Chrome third, computer use last. Playwright is not mentioned anywhere in Claude Code's MCP documentation, so it is a community-standard choice rather than an Anthropic recommendation. In 2026 Anthropic added a second first-party browser (the desktop Browser pane) and shipped a steady stream of Claude in Chrome fixes; Microsoft and Google shipped frequent Playwright MCP and Chrome DevTools MCP releases through November/December 2026.

### Cited Findings
- Tool selection order, documented verbatim: "If you have an MCP server for the service, Claude uses that. If the task is a shell command, Claude uses Bash. If the task is browser work and you have Claude in Chrome set up, Claude uses that. If none of those apply, Claude uses computer use." — [Source](https://code.claude.com/docs/en/computer-use).
- Claude Code's MCP page does not mention Playwright or any browser MCP install example; it only reserves `claude-in-chrome`, `computer-use`, `Claude Preview`, and `Claude Browser` as built-in server names — [Source](https://code.claude.com/docs/en/mcp.md).
- Claude in Chrome is positioned for authenticated apps: "interact with Google Docs, Gmail, Notion, or any app you're logged into without API connectors," plus form filling, uploads, GIF recording, and console debugging — [Source](https://code.claude.com/docs/en/chrome).
- Built-in browser is positioned for the opposite case: clean profile for building/testing and sites that don't need identity; "use Claude in Chrome when Claude needs to act as you in your logged-in browser sessions" — [Source](https://code.claude.com/docs/en/desktop.md).
- Claude in Chrome plan gating: Pro, Max, Ultra, Team, Enterprise; requires `/login`; disabled for API keys, ZDR orgs, and third-party providers — [Source](https://code.claude.com/docs/en/chrome).
- Support article (30 Oct 2026) confirms paid plans, the Cowork side panel, 1Password beta on macOS, and that Claude "can now read browser console output" — [Source](https://support.claude.com/en/articles/12012173-getting-started-with-claude-in-chrome).
- Claude Cowork existed by mid-January 2026 (a 14 Jan 2026 HN post says "Anthropic released Claude CoWork yesterday" and shows a browser-use Chromium extension in the launch video) — [Source](https://news.ycombinator.com/item?id=46614015).
- Claude Code version gates in the docs: v2.1.287+ auto-connects in VS Code; before v2.1.290 "Reconnect extension" only opened the page without restarting a failed connection; v2.1.293+ adds credential-name upload refusals — [Source](https://code.claude.com/docs/en/chrome).
- 2026 Playwright MCP trajectory: v0.0.80 (1 Sep) recording, v0.0.82 (18 Sep) WebMCP + video, v0.0.84 (31 Oct) isolated contexts, v0.0.85 (9 Nov) background extension operation, v0.0.86 (18 Nov) resumable tab groups + Node 20 minimum — [Source](https://github.com/microsoft/playwright-mcp/releases).
- 2026 Chrome DevTools MCP trajectory: ~biweekly minor releases, v1.8 (25 Aug) through v1.15.0 (2 Dec 2026), adding parallel tool execution, background pages, service-worker coverage, and idle daemon shutdown — [Source](https://github.com/ChromeDevTools/chrome-devtools-mcp/releases).
- Practitioner summary of the split: Playwright MCP as primary testing tool, Chrome DevTools MCP for technical debugging/performance/CI, Claude in Chrome "only situationally" for human-in-the-loop checks with an authenticated session — [Source](https://github.com/shanraisshan/claude-code-best-practice/blob/main/reports/claude-in-chrome-v-chrome-devtools-mcp.md). Community, undated.
- Constraint reported in practice: the extension works only for agents on the same machine, and only one claude.ai account can be signed in at a time — [Source](https://news.ycombinator.com/item?id=50675831).

### Inferences
- Anthropic's implicit recommendation for Claude Code is two-tier: Claude in Chrome when identity matters, the desktop Browser pane when it does not. Playwright MCP fills the gap Anthropic leaves — headless, CI, deterministic scripts — which is why practitioners standardize on it despite no first-party endorsement.
- "Claude in Chrome is the best primary browser tool" is only true for logged-in, human-in-the-loop work. For repeatable testing, scraping, or anything unattended, Playwright MCP or plain Playwright is the better primary, with Claude in Chrome as the escalation path.
- The absence of a GA/version announcement plus the steady fix cadence (reconnect behavior only fixed in v2.1.290) suggests Claude in Chrome is still maturing operationally even though it is sold as a normal paid feature.

### Gaps
- No explicit GA announcement or launch-to-GA timeline for Claude in Chrome was found. The support page (Oct 2026) carries no beta label, and an HN discussion of `claude.com/chrome` dates to 21 Dec 2025 — [Source](https://news.ycombinator.com/item?id=46344931) — but that is suggestive, not confirmation.
- No Anthropic statement comparing the built-in browser to Playwright MCP, or recommending one for testing.
- Linux behavior beyond "WSL unsupported" and the native-messaging config path (`~/.config/google-chrome/NativeMessagingHosts/...`) is undocumented for Claude in Chrome — [Source](https://code.claude.com/docs/en/chrome).
