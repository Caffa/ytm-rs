---
title: ytm-rs
one_liner: YouTube Music in a fast, native desktop app — built in Rust with egui and rodio, no Electron, ~130 MB while playing.
status: active
updated: 2026-12-01
discord_channel: https://discord.com/channels/1486966847810043924/1575787700148113408
---

## Where it stands

- Fork of upstream grapedjuice/ytm-rs (origin https://github.com/Caffa/ytm-rs); both upstream PRs are merged — #441 stops the lyrics-verification window stealing keyboard focus on song change, #442 opens the challenge window centered on its screen. The maintainer kept this fork's centering/frame-delta math in the #442 merge but dropped the side-screen placement and YTM_HIDE_CHALLENGE, adding macOS points-based positioning and a Linux saturating_sub instead.
- Upstream main has moved past the sync point (a69c30a → 36fce02, ~20 commits), none touching src/turnstile.rs — nothing new to port there; the merged PR branches are deleted on the fork, and personal/quiet-challenge is kept for history.
- Renderer, not AppKit chrome, turned out to be the culprit for the main-window symptoms: on macOS 26 the Glow/OpenGL path draws a grey line at the top-bar bottom edge and white flashes on hover, while the wgpu (Metal) renderer shows neither — Pamela switched to wgpu in Settings and both problems disappeared. The chrome commits 0735b9a (separator) + f5fd781 (backing) stay in the branch — harmless, and the opaque dark backing matches the theme — but were not the fix. Trade-off: the mini-player pill is gated to the OpenGL renderer (src/ui/pages.rs ~3130), so pill users must stay on Glow and accept the line/flash. Lesson: check the renderer first before chasing AppKit chrome on this app; research memos: `/Users/caffae/Local-Projects-2026/Content/research/ytm-rs-macos-grey-line-and-flicker-2026-11-30.md` (main-window grey line + white flicker), `/Users/caffae/Local-Projects-2026/Content/research/ytm-rs-turnstile-side-screen-extra-top-line.md` (extra top line diagnosis) and `/Users/caffae/Local-Projects-2026/Content/research/ytm-rs-focus-steal-on-song-change.md` (focus steal).
- Installed app /Applications/ytm-rs.app still runs the 5424928-era personal/side-screen build; the branch is now at 6edf498, which re-applies the borderless challenge window but is NOT installed — the installed challenge window stays titled. Personal layers on top of upstream main (a69c30a) for the eventual rebase: e8f7bfa side-screen placement, 0735b9a separator removal, f5fd781 mode-aware backing, 6edf498 borderless challenge window; Runtime watch on the installed build: no grey line, no flash (wgpu/Metal), challenge window Titled with a small grey band on the side screen (accepted trade). To update later: rebase personal/side-screen onto upstream main and rebuild, keeping the layers above.

## Log

### 2026-12-01 — Grey line and white flash were renderer artifacts, not AppKit chrome

The grey main-window line and the hover white-flash turned out to be artifacts of the app's Glow/OpenGL render path on macOS 26, not window chrome: Pamela switched the renderer to wgpu (Metal) in Settings and both problems disappeared. The system-chrome commits from 11-30 are kept — 0735b9a separator + f5fd781 backing are harmless and the dark backing matches the theme — but they were not what fixed it. Later in the session the borderless challenge window was re-applied as 6edf498 "Reapply 'Lyrics: the verification window is borderless'" on personal/side-screen — branch state only, not installed: the installed app remains the 5424928-era build with the titled challenge window. Two research memos now cover the grey-line + flicker investigation under /Users/caffae/Local-Projects-2026/Content/research/. Lessons: (1) on macOS 26 the Glow/OpenGL path draws a grey line at the top-bar bottom edge and white flashes on hover, wgpu/Metal does not; (2) the mini-player pill is gated to the OpenGL renderer (pages.rs ~3130), so pill users stay on Glow and accept the line/flash trade-off; (3) check the renderer first before chasing AppKit chrome on this app.

Next: rebase personal/side-screen onto upstream main before the next rebuild; the updated layer list is in Where it stands.

https://discord.com/channels/1486966847810043924/1575787700148113408

### 2026-12-01 — Borderless challenge window reverted; installed build is the agreed setup

Yesterday's "zoomed in" report was transient — a quit and restart cleared it, and nothing is stored (app.ron has zoom_factor 1.0). Pamela clarified her intent: the challenge window was never meant to be borderless, so 880a79f was reverted in 5424928 — she only wanted the main window's title-bar line gone, which stays (073b9a separator fix + f5fd781 pill-aware backing). The final agreed config on personal/side-screen (HEAD 5424928 = side-screen challenge window from e8f7bfa + the main-window line/flash fix, no borderless) was rebuilt, re-signed, and installed to /Applications/ytm-rs.app (SWAP-OK, running, portable data intact). Runtime watch: the grey line stays gone, the top row stays flash-free, and the challenge window is Titled again — a small grey band when it pops on the side screen is the accepted trade.

Next: rebase personal/side-screen onto upstream main before the next rebuild; the layer list is in Where it stands.

https://discord.com/channels/1486966847810043924/1575787700148113408

### 2026-11-30 — Main-window grey line and white flash fixed

The grey top line and white flicker Pamela reported on the MAIN music window (the challenge-window line fixed earlier the same day was a separate issue) got its own research memo (`/Users/caffae/Local-Projects-2026/Content/research/ytm-rs-macos-grey-line-and-flicker-2026-11-30.md`): the root cause is macOS 26 titlebar chrome drawn over the borderless window — the still-unfixed upstream issue grapedjuice/ytm-rs#383 — plus the light AppKit backing compositing under the GL surface. Fixed on personal/side-screen in two rounds: 0735b9a (separator None + opaque 12,12,12 backing), then f5fd781 after the deep review caught that the opaque backing killed the mini-player pill's transparency — the final fix is a mode-aware backing (opaque dark in window modes, NSColor::clearColor in pill mode, matching vendored winit's creation invariant), applied via set_backing with AtomicU8 change detection before the mask early-returns; the separator fix is unconditional. The build was installed to /Applications/ytm-rs.app (SWAP-OK, running). Upstream sits at 36fce02 and beyond with no turnstile or titlebar fixes, so nothing new to port and the rebase stays a later, feature-driven task.

Next: verify live that the pill is still see-through and the main window's top row renders flash-free.

https://discord.com/channels/1486966847810043924/1575787700148113408

### 2026-11-30 — Extra top line diagnosed; borderless challenge window installed

Upstream main gained ~20 commits (a69c30a → 36fce02), none touching src/turnstile.rs, so there are no new fixes to port there. The "extra line at the top" Pamela reported on her installed side-screen build was diagnosed (research memo at `/Users/caffae/Local-Projects-2026/Content/research/ytm-rs-turnstile-side-screen-extra-top-line.md`) as the window's own inactive macOS title bar plus hairline drawn over the transparent Turnstile page — always present upstream too, first visible in this build — and the positioning math was verified correct (both her displays are 2560×1440 @ 1.0; a latent mixed-scale tao quirk is noted in the memo). Fixed on personal/side-screen with commit 880a79f: `.with_decorations(false)` makes the challenge window borderless; the analytic review approved it and the child window auto-closes on all paths, so no close button was lost. The app was rebundled and installed to /Applications/ytm-rs.app (codesign strict pass, portable data intact).

Next: rebase personal/side-screen onto upstream main and rebuild when upstream changes make it worthwhile.

https://discord.com/channels/1486966847810043924/1575787700148113408

### 2026-11-27 — Both PRs merged upstream; personal side-screen build installed

Both upstream PRs landed: #441 (verification window no longer steals keyboard focus on song change) and #442 (challenge window centered on its screen). In the #442 merge the maintainer kept the centering and frame-delta math from this fork but dropped the side-screen placement and YTM_HIDE_CHALLENGE, adding macOS points-based positioning and a Linux saturating_sub instead. Fork hygiene followed: fork main was synced to upstream main (a69c30a) and the merged PR branches were deleted on the fork. A new personal-only branch personal/side-screen (e8f7bfa — upstream main plus side-screen placement only, no hide env) was built, bundled with portable.txt, ad-hoc signed, and installed to /Applications/ytm-rs.app, where the app is now running with its data in the /Applications/data portable dir; the installed build is a fork of official 0.4.0 with side-screen challenge-window placement. Old variant branch personal/quiet-challenge is kept for history.

Next: when upstream moves past 0.4.0, rebase personal/side-screen onto upstream main and rebuild the installed app.

https://discord.com/channels/1486966847810043924/1575787700148113408

Branch personal/quiet-challenge gained f0a36d9 (challenge window placed on the first non-primary screen as soon as it is created, always-on-top only if it is left on the primary or only screen, and YTM_HIDE_CHALLENGE=1 in the environment to keep the window hidden) and 3ca0ce0 (created at the final 360x160 size and centered on the runtime-measured outer-inner frame delta instead of the content box). The work is open upstream as PR #442 "Lyrics: the verification window moves to a side screen" (head branch side-screen-challenge-window on fork Caffa/ytm-rs), stacked on the still-open PR #441. The installed app at /Applications/ytm-rs.app was swapped to this personal build with a portable.txt marker and an ad-hoc re-sign — settings live in /Applications/data because portable_dir() resolves there, not in ~/Library/Application Support — and the upstream app is backed up in personal-build/upstream-backup/.

Next: watch PRs #441 and #442; merge or rebase as upstream review lands.

https://discord.com/channels/1486966847810043924/1575787700148113408

### 2026-11-27 — Forked ytm-rs and fixed the lyrics-window focus steal (PR #441)

Cloned grapedjuice/ytm-rs into `~/Local-Projects-2026/Forks/ytm-rs` and fixed the bug where the Cloudflare Turnstile lyrics-verification child window stole macOS focus on every song change (tao's `set_focus()` becomes `activateIgnoringOtherApps`, and a failed verify-turnstile exchange bypassed the challenge_failed backoff so the window could respawn per song). The fix makes `show()` display and float the window without taking focus and stamps the 15-minute backoff after a failed exchange — two commits (ab6cb54, 482bb64) on branch `lyrics-verification-window-focus`, with upstream PR https://github.com/grapedjuice/ytm-rs/pull/441 open. Learnings: `request_user_attention` is a no-op for Accessory apps with no Dock icon, so there is no non-stealing "notify" path on macOS.

Next: watch PR #441 for upstream review; merge or rebase once a decision lands.
