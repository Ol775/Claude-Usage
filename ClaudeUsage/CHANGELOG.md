# Changelog

Versions follow `MAJOR.MINOR.PATCH` and are currently **beta**. Bump `VERSION` (use `./bump.sh`) with every change:
**minor** for new features, **patch** for fixes and polish. The build number is the git commit count and rises automatically.

## 0.16.21 – beta (2026-12-22)
- ChatGPT (Codex) limits are no longer labelled experimental
- Fixed: a stuck `claude` or `codex` command could stop all refreshing until you restarted the app; they now have a time limit
- Fixed: a saved history file that couldn't be read was overwritten; it is now kept aside under a new name
- Fixed: if installing an update failed partway, the old version wasn't put back properly

## 0.16.20 – beta (2026-11-06)
- Fix 'Sign in to see limits' when the keychain holds two Claude Code items: look up the login by your user name first

## 0.16.19 – beta (2026-10-16)
- README gallery: the extra screenshots are now short GIFs; no app changes

## 0.16.18 – beta (2026-10-16)
- README GIFs re-encoded at 25 fps for smoother motion; no app changes

## 0.16.17 – beta (2026-10-16)
- README: slim brand banner at the very top; no app changes

## 0.16.16 – beta (2026-10-16)
- Repo housekeeping: rebuildable README visuals (docs/visuals), roadmap B5 marked done, Sponsor button; no app changes

## 0.16.15 – beta (2026-10-16)
- Docs: diagrams for update trust, privacy, releasing and contributing, drawn by docs/make-diagrams.py; no app changes

## 0.16.14 – beta (2026-10-16)
- Roadmap page: self-updating progress graphic drawn from the roadmap checklist by a GitHub Action; no app changes

## 0.16.13 – beta (2026-10-16)
- README trimmed to cut information overload: quick install line, feature highlights with the full list collapsed, security and privacy merged into short links; no app changes

## 0.16.12 – beta (2026-10-16)
- README: fix the Buy me a coffee badge showing as raw text; no app changes

## 0.16.11 – beta (2026-10-16)
- README sections restyled: nav bar, grouped features, collapsible FAQ and build-from-source, callouts for notes and warnings across the docs; no app changes

## 0.16.10 – beta (2026-10-16)
- Docs polish: back-to-README header on every doc, sync-flow diagram in the Windows guide, restyled issue and PR templates with a contact-links chooser; no app changes

## 0.16.9 – beta (2026-10-16)
- Repo visuals refresh: new social-preview banner, feature GIFs (themes, menu bar, ChatGPT) and a restructured README tour; no app changes

## 0.16.8 – beta (2026-10-16)
- README: new animated hero (docs/hero.gif) touring Overview, Reports, Insights and Usage; no app changes

## 0.16.7 – beta (2026-10-14)
- Faster refresh: day grouping of the log scan is cached per 15-minute bucket instead of recomputed for every record; update verification no longer memory-maps files

## 0.16.6 – beta (2026-10-14)
- Fix a rare crash when a log file couldn't be read right after startup (logs are no longer memory-mapped)

## 0.16.5 – beta (2026-10-14)
- Fix HTTP 429 on usage limits: back off for Retry-After (default 5 min) instead of re-hitting the endpoint

## 0.16.4 – beta (2026-10-13)
- Fixed: a limit window whose reset time wobbled across the hour could be drawn as two windows (a gap in the Reports lines, duplicate peak bars, skewed Insights averages)

## 0.16.3 – beta (2026-10-13)
- Model prices now update themselves: a daily job on GitHub reads Anthropic's pricing page and updates the price list the app already fetches once a day, so new models and price changes appear without an app update
- Fixed: Sonnet 5.5's cache price, and Opus 4 / 4.1 (now $15/$75 per million tokens) were estimated too low; older Opus 4.x and Haiku 3.5 now have their own prices
- Fixed: a finished day's saved history can no longer shrink when Claude Code deletes some of its old log files; updated prices now refresh saved costs

## 0.16.2 – beta (2026-10-13)
- Security review fixes: token counts from logs are kept to a sane range and entries dated far in the future are ignored, so a crafted or corrupted log (for example in a synced folder) can't crash the app or pollute saved activity; the Windows helper refuses a destination inside Claude Code's own log folder

## 0.16.1 – beta (2026-10-13)
- Settings → Data → Other computers links to the Windows helper guide. The guide (windows/README.md) explains setup step by step; the helper script now asks for the folder if you don't give one and copies every 5 minutes by default (-IntervalMinutes to change)

## 0.16.0 – beta (2026-10-13)
- Count Claude Code usage from other computers: Settings → Data → Other computers adds a log folder (for example a synced Windows .claude/projects) whose tokens and costs are included. Folders are only read; the setting isn't part of settings export. A PowerShell helper for Windows (`windows/Sync-ClaudeLogs.ps1`) copies Claude Code's logs into a folder that syncs to your Mac, once or every 15 minutes

## 0.15.4 – beta (2026-10-13)
- Reports: saved limit history now loads at launch, so the Day, Week and Month limit charts no longer sit empty until the first successful Claude fetch (e.g. after a login-expired or offline start)

## 0.15.3 – beta (2026-10-12)
- Cost estimates now price Claude Haiku 5.5 ($0.10 in / $0.50 out per M tokens, x5 for prompts over 100k)

## 0.15.2 – beta (2026-10-07)
- Fixes from a hands-on test pass: Edit menu (⌘A, ⌘C, ⌘V, ⌘X, ⌘Z now work in text fields) and ⌘W closes the window; Settings search opens the first match and Escape clears it; Export Settings now saves every setting (it used to save only the ones you had changed); colour theme and mode tiles work with VoiceOver again; settings rows follow your font and text size; more of Settings is translated; costs show as $8,042 / $0.65 and big totals as 1.1B; '5-hour windows' instead of 'sessions' where limit windows are meant; model names without release dates; the warning line on the limit chart is labelled

## 0.15.1 – beta (2026-10-07)
- Security review fixes: “Copy install command” now copies the official installer instead of a developer path, and imported settings are kept within their normal ranges

## 0.15.0 – beta (2026-10-07)
- Accessibility: every switch, stepper, colour picker and text field now has a name for VoiceOver; the menu bar menu’s usage bars, charts and account row are read aloud; on-screen banners are announced; selected tiles say they’re selected; decorative icons are skipped; animations respect Reduce Motion; cards get stronger borders with Increase Contrast; and a custom accent colour is adjusted until it’s readable (WCAG AA)

## 0.14.0 – beta (2026-10-07)
- Settings and the menu bar menu are translated into German, French and Spanish (they follow your Mac’s language, or the per-app language in System Settings → General → Language & Region)

## 0.13.0 – beta (2026-10-07)
- Settings → Data: choose how long daily activity and limit readings are kept, and export or import your settings as a file. Limit alerts have Open Dashboard and Snooze 1 Hour buttons, and quiet hours hold alerts back overnight. Settings → About: Get beta versions offers test releases early

## 0.12.0 – beta (2026-10-07)
- Settings → Data: Delete all my data button

## 0.11.2 – beta (2026-10-07)
- Fixes: the settings choices (text size, card corners and the chart range pickers) now fit inside their cards at any font or text size, and colour theme tiles wrap instead of breaking words; the update progress bar appears once (above the window) instead of twice; update notices, the restart prompt and the what's-new notice now stay inside the app as banners instead of system notifications or pop-ups

## 0.11.1 – beta (2026-10-07)
- Screenshot tests use the Appearance settings pane (the About pane changes with every release)

## 0.11.0 – beta (2026-10-07)
- Personalisation: five fonts including a built-in OpenDyslexic, four text sizes, a custom accent colour, card corner styles, your own greeting name, and a menu bar icon in any colour. Your profile picture now shows in the sidebar (transparent margins are trimmed so it fills the circle). Changing the accent colour now updates every chart and bar instead of leaving some in the old colour

## 0.10.4 – beta (2026-10-07)
- Test runs can freeze the clock so the screenshot tests don't depend on the time of day (the shipped app always uses the real clock)

## 0.10.3 – beta (2026-10-07)
- Saved screenshots for the regression tests are stored at a smaller size (the comparison scales both images to the same grid)

## 0.10.2 – beta (2026-10-07)
- Screenshot regression tests: the main screens are rendered with demo data and compared with saved images in CI

## 0.10.1 – beta (2026-10-07)
- Quality work: the app reads only the new part of a growing Claude Code log (same totals, less work), reads your limits from Claude's newer limits list if the older fields ever disappear, and the code is split into smaller files; GitHub Actions are pinned by commit with Dependabot updates

## 0.10.0 – beta (2026-10-06)
- Claude Usage is now beta. ChatGPT usage is labelled experimental; charts have spoken descriptions for VoiceOver and ⌘1–⌘5 switch tabs, ⌘R refreshes; fixed an alert that could repeat in the same window when the server's reset time wobbled; the app builds on older Swift compilers (found by new CI); CI now builds and tests on macOS 14, 15 and latest; the roadmap to 1.0 is published

## 0.9.14 – alpha (2026-10-06)
- Fixes a build error on older Swift compilers found by the new CI (a variable shadowed a function name); no behaviour change

## 0.9.13 – alpha (2026-10-06)
- Second security review fixes: update signatures are now bound to the version (an older signed image can't pass as a newer release), downloads have a time and size limit and only follow redirects to GitHub's hosts, versions must be plain x.y.z, the installer saved to Downloads never overwrites a file and is re-checked before it is opened. Diagnostics trimmed further (OS version only, no plan tier, no refresh time), the event log is mode 600 with hourly de-duplication, and the bug-report link is fully encoded

## 0.9.12 – alpha (2026-10-06)
- Diagnostics now include a few yes/no states (Claude Code found/signed in, which limits were read and why a fetch failed, update state, notifications, ChatGPT on/off and paid/free) and Settings → Help & Legal can preview exactly what is included before you copy it or report a bug. Nothing includes account details, file paths or usage numbers

## 0.9.11 – alpha (2026-10-06)
- Updates now show a progress bar for download, verification and install (in Settings → About, above every page and in the menu); copies that can't replace themselves (run from a disk image or a read-only folder) get a Download Update button that saves the verified installer to Downloads, with its own progress bar

## 0.9.10 – alpha (2026-10-06)
- Security hardening from an independent review: updates must carry a valid offline Ed25519 signature plus checksum (a hijacked GitHub account can no longer push an update), the source-build fallback and GitHub CLI use are gone, update downloads are validated and re-checked before install, only safely-owned claude/codex programs are run, app data folders are private, developer overrides are ignored in the shipped app. Added SECURITY.md

## 0.9.9 – alpha (2026-10-06)
- Self-tests now also cover Claude Code log parsing (44 checks)

## 0.9.8 – alpha (2026-10-06)
- Accessibility: VoiceOver reads limit cards, stat tiles and the menu bar item in words; deeper light-mode colours for better contrast. A one-time What's new notice after an update. A small local event log (no tokens or usage numbers) is included in Copy diagnostics and bug reports

## 0.9.7 – alpha (2026-10-06)
- Dev flag --refresh-pricing

## 0.9.6 – alpha (2026-10-06)
- First-run welcome card when Claude Code isn't set up or signed in; model prices can now be updated from pricing.json without an app release (checked daily, validated, cached)

## 0.9.5 – alpha (2026-10-06)
- Releases are now universal (Apple silicon and Intel); Homebrew install (brew install --cask Ol775/tap/claude-usage); the terminal installer verifies the checksum

## 0.9.4 – alpha (2026-10-06)
- Scanning large Claude Code histories uses less memory (log files are memory-mapped; peak down about 17% on 100 MB of logs)

## 0.9.3 – alpha (2026-10-06)
- Added built-in self-tests (--selftest) and a GitHub Actions build; if Claude or ChatGPT change their usage format the app now keeps the last reading and says so instead of going blank

## 0.9.2 – alpha (2026-10-06)
- Updates now download the release disk image and verify its checksum, so they work without developer tools (falls back to building from source)

## 0.9.1 – alpha (2026-10-06)
- ChatGPT is now hidden everywhere (Overview, menu bar menu, charts) on a free plan; Settings → Account explains that free plans aren't supported

## 0.9.0 – alpha (2026-10-06)
- Added optional ChatGPT (Codex) usage for paid plans: connect through OpenAI's Codex sign-in to see its limits on the Overview, in the menu bar menu, as a menu bar item and on the forecast and report charts. Free plans aren't supported
- Added a Buy me a coffee button in Settings → About

## 0.8.3 – alpha (2026-10-06)
- Fixed the extra weekly limit bars (Opus, Sonnet) showing blue instead of Claude orange in dark and OLED modes

## 0.8.2 – alpha (2026-10-06)
- Added a demo-data mode used to make the README screenshots

## 0.8.1 – alpha (2026-10-06)
- Update and error messages no longer mention a private repo; the repository is now public

## 0.8.0 – alpha (2026-10-06)
- Added Help & Legal in Settings (terms of use, accuracy and privacy notes, unofficial-app disclaimer) and a Report a Bug button that opens a pre-filled GitHub issue; Report a Bug also added to the menu bar menu

## 0.7.1 – alpha (2026-10-06)
- Test release for trying the background update download and restart prompt (no functional changes)

## 0.7.0 – alpha (2026-10-06)
- Updates download in the background and ask for a restart to finish (banner, menu item, notification with Restart Now)
- Full menu bar customisation: choose the items, label style, percentage colour and icon style, with presets and a live preview
- Fixed a false "on pace to hit your weekly limit" warning: a short busy stretch was being stretched across the whole week; the weekly forecast now uses the whole week plus your usual weekly pattern
- Fixed the menu bar menu being rebuilt while it was open, a second copy of the app adding a second menu bar icon, update notices being hidden when limit alerts were off, and "Allow…" not showing before macOS had been asked about notifications
- Grammar and wording fixes (1 response, 1 day…), a stale sign-in hint in the menu, and a Settings… menu item

## 0.6.1 – alpha (2026-10-06)
- Change log in About shows only the last 3 versions (full history on GitHub)

## 0.6.0 – alpha (2026-10-06)
- Change log in Settings → About (every version, newest first); repository renamed to Claude-Usage

## 0.5.0 – alpha (2026-10-06)
- In-app updates: Update Now downloads the new version from GitHub, builds it, swaps it in (keeping a backup) and relaunches; the update notification has an Update Now button

## 0.4.0 – alpha (2026-10-06)
- Notifies when a newer version is available on GitHub (Settings → About shows what's new; ../update.sh installs it); robot-themed stock avatars for the account picture

## 0.3.3 – alpha (2026-10-06)
- Dock icon is set from the bundled icon at launch, so a stale macOS icon cache can't show an old one

## 0.3.2 – alpha (2026-10-06)
- Dashboard now comes to the front when opened from the Dock or menu; README version heading stays in sync (bump.sh updates it)

## 0.3.1 – alpha (2026-10-06)
- Settings toggles are now switches like System Settings

## 0.3.0 – alpha (2026-10-06)
- Account moved into Settings; Settings redesigned like System Settings (categories list, search, grouped sections, appearance tiles); app icon now matches the menu bar bot (orange bot on a dark tile)

## 0.2.0 – alpha (2026-10-06)
- New original bot icon for the app and the menu bar (drop your own art at `assets/bot.png` to replace it)
- Menu bar now reads `D 00%  W 00%` (D = current session, W = weekly)
- Sidebar collapses to an icon rail instead of hiding, so the sections stay visible
- Notifications can be marked as important (Time Sensitive; on-screen banner stays until clicked)
- GitHub repository link in Settings, the menu and the About panel
- Version bump process: `bump.sh`, this changelog, and a commit check that requires a version bump with code changes

## 0.1.0 – alpha (2026-10-06)
- Renamed to Claude Usage; dashboard with Overview, Reports, Insights, Usage, Account and Settings
- Session and weekly limits with reset times and forecasts (weekly forecast learns from saved history)
- Light, Dark, OLED black and Follow system; six colour themes; saved activity history; CSV export
