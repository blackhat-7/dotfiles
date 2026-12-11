# Evidence and Practice: What Works for LLM Computer Control (as of December 2026)

Scope note: "Documented" means a paper, vendor doc, or dated announcement. "Anecdotal" means HN/Reddit posts and self-reported vendor numbers. Vendor self-reported benchmark claims are marked. Where a benchmark number could not be retrieved directly (JS-rendered leaderboards), it is flagged in Gaps rather than guessed.

## Benchmark Results: Accessibility Tree vs Screenshot, Browser APIs vs Pixel Control

### Takeaway
Every major benchmark shows large headroom over human performance, and the strongest 2026 systems are hybrids: structured observation (accessibility tree / DOM / SoM) for grounding, selective vision for verification. Pure-pixel agents are consistently weaker on dense, high-resolution desktop UIs; browser-native or API-native interfaces beat pixel control on both success and cost.

### Cited Findings
- OSWorld (original paper, 369 real desktop tasks across Ubuntu/Windows/macOS): humans complete "over 72.36%" of tasks; the best model reached 12.24%; the paper attributes failure mainly to "GUI grounding and operational knowledge" — [OSWorld, arXiv 2404.07972](https://arxiv.org/abs/2404.07972)
- OSWorld's public site now exposes separate result views for "Screenshot", "A11y tree", "Screenshot + A11y tree", and "Set-of-Mark", i.e. the benchmark measures observation modality as a variable, not just model choice — [OSWorld site](https://osworld-v1.xlang.ai/)
- OSWorld-Verified (a cleaned task subset, announced in the repo's 2025-07-28 update) is the version cited by current papers — [OSWorld GitHub](https://github.com/xlang-ai/OSWorld)
- A December 2026 paper reports Qwen3.5-9B + Action Decision Models (ADM) reaching 60.1% success on OSWorld-Verified, and ADM decisions adding ~10 points on WebVoyager and +7.2% under stealth browsers — [Action Decision Models for Computer Use, arXiv 2612.11711](https://arxiv.org/abs/2612.11711)
- WindowsAgentArena (150+ Windows tasks, OSWorld framework adapted to Azure): the Navi multimodal agent scored 19.5% vs 74.5% for an unassisted human; a full benchmark run parallelizes to ~20 minutes — [Windows Agent Arena, arXiv 2409.08264](https://arxiv.org/abs/2409.08264)
- ScreenSpot-Pro (23 professional apps, 5 industries, 3 OSes, authentic high-resolution screenshots): best existing model at publication scored 18.9%; the training-free ScreenSeekeR cascade reached 48.1%; the paper names high-DPI screens, small targets, and complex professional UIs as the blockers, and shows narrowing the search region helps — [ScreenSpot-Pro, arXiv 2504.07981](https://arxiv.org/abs/2504.07981)
- By late 2025, specialized multi-stage grounding reached 73.18% on ScreenSpot-Pro (MEGA-GUI, coarse ROI selection then fine grounding) — [MEGA-GUI, arXiv 2511.13087](https://arxiv.org/abs/2511.13087)
- Coarse-to-fine cropping lets a general VLM actively zoom instead of predicting a click from one downscaled screenshot, achieving "up to 9.3 times the accuracy of direct grounding on ScreenSpot-Pro" — [GUI-Lens, arXiv 2608.03270](https://arxiv.org/abs/2608.03270)
- AndroidWorld: MobileUse reports 62.9% (and 44.2% on AndroidLab) with hierarchical reflection — [MobileUse, arXiv 2507.16853](https://arxiv.org/abs/2507.16853); V-Droid reports 59.5% with a verifier-driven design at 4.3 s per step, "6.1x faster" than prior agents — [V-Droid, arXiv 2503.15937](https://arxiv.org/abs/2503.15937); GUI-explorer reports 47.4% training-free — [GUI-explorer, arXiv 2505.16827](https://arxiv.org/abs/2505.16827)
- Web agents given structured/API interfaces beat HTML browsing in a controlled 4-shop testbed across GPT-4.1, GPT-5, GPT-5 mini and Claude Sonnet 4: mean F1 rose from 0.67 (HTML) to 0.75–0.77 (RAG/MCP/NLWeb), tokens per task fell from ~241k to 47k–140k, and runtime fell from 291 s to 50–62 s — [MCP vs RAG vs NLWeb vs HTML, arXiv 2511.23281](https://arxiv.org/abs/2511.23281)
- A production browser agent using "accessibility tree snapshots with selective vision" plus comprehensive browser tooling hit ~85% on WebGames (53 tasks) vs ~50% for prior browser agents and 95.7% for humans; the author's central claim is that "model capability does not limit agent performance; architectural decisions determine success or failure" — [Building Browser Agents, arXiv 2511.19477](https://arxiv.org/abs/2511.19477)
- Observation/action-space design alone moved WebArena results by 26.6 points (+161%) over comparable plain agents, and 9.8 points over the prior state of the art, with no new models or search strategies — [AgentOccam, arXiv 2410.13825](https://arxiv.org/abs/2410.13825)
- DOMs are large: real pages run "10,000 to 100,000 tokens"; programmatic pruning cut candidate elements 25x–50x and lifted low-level grounding accuracy from 46.8% to 88.28% — [Prune4Web, arXiv 2511.21398](https://arxiv.org/abs/2511.21398)
- Browser agents are still unreliable at structured page interpretation when the target is not handed to them: on A11yDetectBench (686 tasks on WebArena sites), browser-use-class agents degraded when scope widened or targets were not named in the prompt — [A11yDetectBench, arXiv 2611.35506](https://arxiv.org/abs/2611.35506)
- Hybrid DOM+vision probing (P2A) improved VisualWebArena from 54.1% to 61.2% for Gemini-3-Pro and 24.6% to 32.9% for Qwen3-VL-8B, while keeping ~1.2x the input context of action-only history instead of ~3x for full-observation history — [Probe to Act, arXiv 2609.33646](https://arxiv.org/abs/2609.33646)
- Anthropic's 2024 launch post reported Claude at 14.9% on OSWorld vs 7.7% for the next-best model, with humans at "generally 70-75%", and described computer use as "slow and often error-prone" — [Anthropic, Developing computer use](https://www.anthropic.com/news/developing-computer-use)
- Vendor claim (not independently verified): Simular says its Sai agent "hits 73% on OSWorld 2.0" and "outperformed Opus and GPT on OSWorld, costing fewer tokens" — [The New Stack](https://thenewstack.io/sai-agent-osworld-benchmark/); [HN launch post](https://news.ycombinator.com/item?id=50521067)

### Inferences
- The 12% → ~60% OSWorld jump from 2024 to 2026 came with hybrid observation and better scaffolds, not with pixel-only models catching up. Screenshot-only is the weakest configuration on desktop, and the gap widens on high-DPI screens.
- Accessibility trees are necessary but not sufficient: they are compact and cheap, yet can be stale, incomplete on canvas/custom widgets, and poisoned (see prompt-injection findings below). Selective vision is the correction layer, not the primary channel.
- Browser-native control (DOM/page APIs) beats pixel control on web tasks on success, tokens, and wall-clock time. The controlled MCP/RAG/NLWeb vs HTML result is the cleanest causal evidence available.

### Gaps
- The OSWorld leaderboard is JS-rendered; per-modality (Screenshot vs A11y tree vs both) verified scores could not be extracted. A widely repeated secondary summary (Claude Opus 4.5 ~66.3%, Sonnet 4.5 ~61.4%) could not be confirmed against a primary source and should not be treated as fact.
- "OSWorld 2.0" vs "OSWorld-Verified" vs "OSWorld v1" are used loosely by different sources; no single canonical cross-version table was found.
- WebArena and WebVoyager original baselines (WebArena: best GPT-4 agent ~14% vs human ~78%; WebVoyager: GPT-4V ~59% task success, judge-scored) were not re-fetched this session; treat as background, and note WebVoyager scores are judge-dependent and now saturated by self-reported claims.
- AndroidWorld human baseline and 2026 SOTA were not retrieved; the newest Android numbers cited are 2025 papers.
- No independent head-to-head of "browser-specific tool vs pixel-level control" on the same task set with the same model and step budget was found.

## Practitioner Reports: What Breaks in Real Use, and Which Setups Are Reliable

### Takeaway
The recurring failures are not model intelligence but environment friction: flaky or ambiguous clicks, dialogs and focus stealing, permission gates, stale page state, anti-bot and OTP flows, and context growth over long runs. Practitioners who report reliability converge on the same pattern: deterministic scripts or APIs for the repeatable path, an agent only for the parts that need judgment, and isolation from the real machine.

### Cited Findings
- A highly upvoted r/ClaudeAI post argues the default should be a sandboxed virtual computer, because agents "fail in weird ways... misunderstand context, take the wrong action, keep going when they should stop, or do something technically valid but dumb" on a machine holding passwords and API keys — [r/ClaudeAI](https://www.reddit.com/r/ClaudeAI/comments/1s839hp/)
- Anthropic's own computer-use docs call the capability "unique risks", require a sandboxed VM/container with minimal privileges, an internet allowlist, no sensitive data or credentials, and human confirmation for consequential actions — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- Anthropic's Chrome guidance tells the model to stop and ask after "2 or 3 attempts" of failing browser calls, no response from the extension, elements that do not respond to clicks, or pages that time out — an explicit acknowledgement that retry loops are a real failure mode — [chrome-browser skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md)
- Browser modal dialogs (alert/confirm/prompt) block all further browser events, so the extension stops receiving commands; Anthropic's guidance is to avoid triggering them and to warn the user first — [chrome-browser skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md)
- Focus stealing is addressed in Anthropic's desktop toolkit by preferring `app_*` "background" tools that act on a named app without taking the screen; full-screen tools are used only when the person asks or no background path exists — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- macOS permission friction is structural: computer use requires an explicit per-application grant before any action, and can require mid-task re-approval when a new app is needed; browsers are granted read-only (clicks/typing blocked) and terminals/IDEs click-only (typing blocked) — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- Claude in Chrome requires per-site permission, and a declined or pending site is not worked around; the model waits or moves on — [chrome-browser skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/chrome-browser/SKILL.md)
- Anti-bot, logins, and OTP are the named blockers in real checkout automation: AgentMall reports ~70% checkout success across 9 grocery merchants and says it must "grapple with anti bot, logins, OTP codes, and changing checkout structures" — [HN, AgentMall](https://news.ycombinator.com/item?id=50562508)
- Long-running computer-use tasks get stuck: ClawdTime was built specifically to FaceTime the user when an agent stalls and zoom into the relevant window — [HN, ClawdTime](https://news.ycombinator.com/item?id=50670940)
- QA agents are slow per cycle: "10-20 minutes per cycle", and every step used an expensive model until actions were cached in a local state graph; an invoice-reconciliation skill went from 4–5 hours to under 1 hour with replay — [HN, pandause](https://news.ycombinator.com/item?id=50786863)
- Heavy agent users report that Playwright scripts "save a lot of tokens" but are "quite brittle... agents will match string and needs to be updated all the time"; another records video plus a Playwright script so the run is replayable and reproducible — [HN thread on agent verification](https://news.ycombinator.com/item?id=50788601)
- "Usually you don't need computer use": one practitioner builds a rules harness plus UI tests instead, because probabilistic agents need non-probabilistic checks — [HN thread](https://news.ycombinator.com/item?id=50788601)
- Prompt injection is not theoretical in production browser agents; the production postmortem concludes general-purpose autonomous browsing is "fundamentally unsafe" and recommends specialized tools with programmatic constraints — [Building Browser Agents, arXiv 2511.19477](https://arxiv.org/abs/2511.19477)

### Inferences
- Most "flakiness" reports reduce to state assumptions: the agent clicks based on a stale observation, or a dialog/permission prompt changes the state machine. Structured observation plus explicit waits and verification reduces this more than model upgrades.
- Permission prompts are the dominant macOS-specific breakage because they interrupt the middle of a run and cannot be scripted around. Background app-scoped tools avoid both the prompt frequency and the focus theft.
- "Reliable in 2026" looks like: MCP/API for known apps, a real browser API for web, deterministic scripts for repeatable sequences, and computer use only for native apps with no API — matching the HN consensus and Anthropic's routing tiers.

### Gaps
- No quantitative survey of Claude Code users on reliability by setup was found; evidence is qualitative posts plus vendor docs.
- Rate-limit breakage (API 429s, per-site throttling) is barely documented in the sources found; the closest evidence is anti-bot/OTP friction and general retry guidance.
- macOS Sequoia/Tahoe-specific permission regressions in 2026 were not documented in any primary source found.

## Cost and Latency: Tokens per Action, Resolution Effects, Step Counts

### Takeaway
Screenshots are cheap per image but expensive per task because they repeat every step; text/DOM observations are large per page but prunable and often cheaper overall, and API/MCP interfaces are the cheapest and fastest. Resolution is a direct accuracy lever: more pixels help grounding until the model's image-token cap, then downscaling silently destroys small targets.

### Cited Findings
- Anthropic's docs: screenshots cost "roughly 1,000–1,800 input tokens each" and accumulate quickly in long loops; image tokens follow `ceil(width/28) × ceil(height/28)` — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- Current toolset models accept up to 2,576 px on the long edge and 4,784 visual tokens total (~3.75 MP); earlier models cap at 1,568 px and ~1.15 MP; the API does not downscale for you and rejects oversized images — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- Recommended display sizes are 1024×768 or 1280×720 general, 1280×800 or 1366×768 for web apps, with "avoid resolutions above 1920×1080 to prevent performance issues"; macOS Retina captures at 2x and must be downscaled or coordinates halved — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- More than 20 images in one request triggers a stricter per-side limit, which is a practical cap on screenshot history — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- DOM observations are far larger than screenshots per observation: 10k–100k tokens per page, reducible 25x–50x by programmatic pruning — [Prune4Web, arXiv 2511.21398](https://arxiv.org/abs/2511.21398)
- End-to-end per-task cost: ~241k tokens and 291 s for HTML browsing vs 47k–140k tokens and 50–62 s for MCP/RAG/NLWeb interfaces, averaged over tasks and four models — [MCP vs RAG vs NLWeb vs HTML, arXiv 2511.23281](https://arxiv.org/abs/2511.23281)
- Context management dominates long runs: full-observation history costs ~3x the input context of action-only history; selective probing holds it to ~1.2x — [Probe to Act, arXiv 2609.33646](https://arxiv.org/abs/2609.33646)
- Per-step latency: V-Droid reports 4.3 s per step, 6.1x faster than prior mobile agents — [V-Droid, arXiv 2503.15937](https://arxiv.org/abs/2503.15937)
- Task-level latency in production: QA cycles of 10–20 minutes, and a monthly invoice-reconciliation skill of 4–5 hours cut to under 1 hour by replaying cached actions instead of calling a model each step — [HN, pandause](https://news.ycombinator.com/item?id=50786863)
- Anthropic advises batching actions and ending a batch with a screenshot to save a round trip, and setting an iteration limit to avoid runaway API costs — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- Resolution is an accuracy variable, not just a cost one: ScreenSpot-Pro attributes failures to high-DPI, small targets and dense UIs, and cropping/zooming recovers large gains (up to 9.3x for GUI-Lens) — [ScreenSpot-Pro](https://arxiv.org/abs/2504.07981); [GUI-Lens](https://arxiv.org/abs/2608.03270)

### Inferences
- Cost per action should be evaluated per completed task, not per observation. A 1,200-token screenshot taken 40 times costs ~48k tokens; a single 60k-token DOM snapshot with 30 steps costs more, but a 3k-token pruned tree plus 10 steps is cheaper than either.
- The dominant cost driver in long GUI runs is re-sending history. Pruning screenshots, keeping structured notes, and replaying deterministic steps are the highest-leverage savings.
- Downscaling a 4K desktop to fit a 2,576 px cap is the most likely silent accuracy killer on macOS Retina and high-DPI Windows machines; per-region zoom is the mitigation.

### Gaps
- No public measurement of median steps per real task by task class (booking, form fill, settings change) was found.
- No independent token accounting for Claude-in-Chrome-style DOM tools per action (as opposed to screenshots) was found; Anthropic states DOM-aware tools are "much faster than clicking pixels" but gives no token figure.
- Rate-limit and retry costs (failed actions, 429 backoff) are not quantified in any source found.

## Anthropic Guidance: Routing Between Chrome, Computer Use, and App MCPs; Safety

### Takeaway
Anthropic's current guidance is an explicit three-tier router: dedicated app MCP first, browser tools second, desktop computer use last for native apps and cross-app work. Safety is layered: site/app permissions, confirmations for high-risk actions, blocked categories, classifiers, and hard prohibitions on financial actions and link-clicking via computer use.

### Cited Findings
- Routing tiers, verbatim intent: (1) "Dedicated MCP for the app... API-backed tools are fast and precise"; (2) browser tools, because "both are DOM-aware, much faster than clicking pixels"; (3) computer use "for native desktop apps... and cross-app workflows" — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- A dedicated MCP tool that errors should be debugged or reported, "rather than silently retrying via a slower tier" — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- Anthropic's API docs point the same way for web tasks: "the browser use tool is the closer fit: its member tools read and act on the page itself, and it doesn't need a full desktop environment" — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- Bash and text editor tools are recommended alongside computer use, not as replacements; Claude "typically uses [them] alongside computer use" — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)
- The built-in browser has an explicit preference for text over pixels: `get_page_text` and `read_page` are preferred over screenshots "because they return the page's actual text and structure rather than pixels of the visible viewport" — [built-in-browser skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/built-in-browser/SKILL.md)
- Chrome safety posture: autonomous mode attack success fell from 23.6% to 11.2% with safeguards across 123 cases in 29 scenarios; on four browser-specific attack types, mitigations cut success "from 35.7% to 0%" — [Claude for Chrome](https://claude.com/blog/claude-for-chrome)
- Claude in Chrome "asks users before taking high-risk actions like publishing, purchasing, or sharing personal data"; financial-services, adult-content and piracy sites are blocked; admins can allowlist/blocklist — [Claude for Chrome](https://claude.com/blog/claude-for-chrome)
- Anthropic's Chrome pilot explicitly seeks testers whose setups are not safety-critical and advises avoiding sites with "financial, legal, medical, or other types of sensitive information" — [Claude for Chrome](https://claude.com/blog/claude-for-chrome)
- Computer use has strict rules for links: "Never click web links with computer-use tools"; links in email/messages are suspicious by default and must be opened through the browser after URL inspection — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- Financial rule: Claude "does not execute trades or move money" and always asks the person to perform trades, orders, transfers, or money sends themselves, even in full-tier finance apps — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- Anthropic's 2024 warning still applies: internet-connected screenshots expose the model to prompt injection, and beta users were told to take "relevant precautions" — [Anthropic, Developing computer use](https://www.anthropic.com/news/developing-computer-use)
- Independent attack evidence is harsher than vendor numbers: a 2026 study got unauthorized OAuth grants or webhook registrations in all 73 undefended runs, and an instruction telling the model only the user's task authorizes a grant still left 7 of 10 consent attacks succeeding; only a server-side "authority envelope" check stopped completion — [The Agent Clicks Approve, arXiv 2610.15138](https://arxiv.org/abs/2610.15138)
- Accessibility trees are themselves an injection surface: adversarial HTML triggers in the a11y tree hijacked a BrowserGym/Llama-3.1 agent, including credential exfiltration and forced ad clicks — [arXiv 2507.14799](https://arxiv.org/abs/2507.14799)
- Anthropic's own security guidance for computer use: dedicated VM/container, minimal privileges, no sensitive data or logins, internet allowlist, human confirmation for consequential actions — [Anthropic computer use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/computer-use-tool)

### Inferences
- The routing hierarchy is not a preference; it is a correctness and cost hierarchy. Escalating to computer use when an MCP exists adds latency, tokens, and attack surface for a task the API does better.
- Anthropic's safety model assumes the interface can enforce constraints. Browser site-permissions and MCP scopes can; pixel control cannot, which is why the docs push isolation and human confirmation there.
- The vendor's 11.2% residual attack success and the independent 73/73 result together imply that model-level instruction defenses are not a security boundary. Server-side or code-level authorization checks are.

### Gaps
- No published Anthropic document ranks the three routes by measured cost or success; the hierarchy is stated qualitatively ("much faster", "fast and precise").
- No Anthropic guidance specific to tiered financial apps beyond the blanket no-trades/no-transfers rule was found.
- The relationship between "Claude in Chrome" and "browser use tool" (API) as product surfaces is not documented in one place; they appear to be distinct implementations of the same tier.

## Emerging 2026 Patterns: Hybrid Routing, App-Specific Tools, GUI as Last Resort

### Takeaway
The 2026 consensus is convergence on a router, not a winner: MCP/API/CLI for anything with a programmatic interface, browser-native control for web UI, computer use for native apps and cross-app glue, with deterministic replay for repeated work. Pure GUI clicking is treated as the fallback of last resort, and often as a sandboxed one.

### Cited Findings
- Anthropic's production guidance is a tiered router with an explicit anti-pattern: do not silently fall back to a slower tier when a dedicated tool fails — [computer-use skill, local](file:///Users/illusion/dotfiles/.claude/skills/synced/c3e4c2f7-0e7f-49dc-afb3-5a839d2439c2_165c8606-8a99-4921-a909-1ddb9f299565/computer-use/SKILL.md)
- The strongest independent architectural result: a production browser agent beat prior agents by ~35 points on WebGames using hybrid a11y-tree + selective vision, and the author concludes that specialized tools with "programmatic constraints" should replace general browsing intelligence — [Building Browser Agents, arXiv 2511.19477](https://arxiv.org/abs/2511.19477)
- Controlled evidence that the interface, not the model, drives efficiency: MCP/RAG/NLWeb beat HTML on F1, tokens, and runtime with the same four models — [arXiv 2511.23281](https://arxiv.org/abs/2511.23281)
- Practitioners independently converge on the same stack: MCP traces for MCP work, Playwright scripts for web apps ("saves a lot of tokens"), computer use only for mobile/emulator testing — [HN thread](https://news.ycombinator.com/item?id=50788601)
- Deterministic replay as the scaling mechanism: cache actions in a state graph, skip the LLM when an action repeats, use a fast decision model for near-matches, and only call a heavy model for novel steps — [HN, pandause](https://news.ycombinator.com/item?id=50786863)
- Recording a video and a Playwright script in the same session gives both visual verification and a cheap deterministic rerun path — [HN thread](https://news.ycombinator.com/item?id=50788601)
- Isolation is becoming the default deployment pattern for GUI agents: cloud/remote desktops marketed specifically so agents do not occupy the user's machine — [HN, Simular box](https://news.ycombinator.com/item?id=50521067); [r/ClaudeAI](https://www.reddit.com/r/ClaudeAI/comments/1s839hp/)
- Task-specific harnesses are replacing GUI checks where possible: rules-based validation for CAD, UI tests for apps, evals for agent harnesses — [HN thread](https://news.ycombinator.com/item?id=50788601)
- Skill/procedure libraries are emerging as the way to make GUI agents improve without retraining: evolving skill packages with backup localization and failure-recovery rules gained +16.2% on MobileWorld, +6.0% on AndroidWorld, +10.5% on OSWorld — [EvoSkill-GUI, arXiv 2609.17653](https://arxiv.org/abs/2609.17653)
- Benchmark gaming is now a practical concern: self-reported WebVoyager runs claim 99.84% with a separate judge model, submitted to a third-party leaderboard, which illustrates why vendor and self-judged numbers should be discounted — [HN, AutoCua](https://news.ycombinator.com/item?id=50801818)

### Inferences
- "Hybrid routing" is the durable pattern: the router decides per step, not per task, because a single task often mixes an API call, a page read, and a native dialog.
- GUI automation is becoming the compatibility layer for apps that lack APIs, not the general-purpose interface. Where it remains, it is wrapped in deterministic replay and isolation.
- The economic argument reinforces the architectural one: MCP-style interfaces cut tokens ~2–5x and latency ~5x versus HTML browsing, so GUI control must justify itself with coverage, not convenience.

### Gaps
- No standard or open-source reference router implementing the MCP → browser → computer-use hierarchy was found; implementations are vendor-specific.
- No 2026 longitudinal data on how often real tasks require each tier (the routing mix) was found.
- The claim that GUI automation is "last resort" is a synthesis of vendor guidance and practitioner consensus, not a measured outcome.
