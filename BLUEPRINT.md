---
title: ytm-rs
one_liner: YouTube Music in a fast, native desktop app — built in Rust with egui and rodio, no Electron, ~130 MB while playing.
status: active
updated: 2027-01-01
discord_channel: https://discord.com/channels/1486966847810043924/1575787700148113408
---

## Where it stands

- Branch of upstream grapedjuice/aeri (origin Caffa/ytm-rs). Merged upstream PRs from this fork: #441 (verification window no longer steals keyboard focus on song change), #442 (challenge window centered on its screen), #578 (macOS 26 grey titlebar line — the traffic lights move, their strip does not; fixes #383), and #1612, the GURL link handler merged 2026-12-31 (a music.youtube.com URL opened on macOS loads in the running app; its maintainer added their own commit mid-review — never force-push an open PR branch whose remote has moved). Still open upstream: PR #1154 (titlebar separator + pill backing, @ e48fb70) and the white-hover-flash issue #1155.
- Daily driver: /Applications/ytm-rs.app = the 2026-12-31 combined build from branch `personal-0.5.2-gurl-buttons` @ 4f3f5ef (upstream e7f6da1 + gurl-open-handler + radio-beside-like + player-buttons = 9 commits; start-radio-beside-like + Copy link button + settings toggle), installed via personal-build/build-and-install.sh and smoke-tested OK by Pamela. Restore bundles: /Applications/ytm-rs.backup-2026-12-31-2.app (pre-combined) and /Applications/ytm-rs.backup-2026-12-31.app (pre-gurl nightly). The anti-flicker experiments stay parked on personal-flash-fix-1..5 (upstream #1155 pending; deleted locally in the branch trim, still on origin) — deliberately not in this build.
- Branch map (trimmed 2027-01-01, 21 → 5 local branches): `player-bar-copy-link` @ 60eb077 is the current working branch (the copy-link + radio features on their own lineage, pushed to origin, carrying the 2027-01-01 cleanup commits); `player-bar-copy-link-rebased` @ 6822de2 is the Dec-31 rebase preview of those patches onto fresher upstream — `git range-diff` shows its patches EVOLVED beyond the current branch's, so it is deliberately kept; `personal-0.5.2-gurl-buttons` @ 4f3f5ef is the installed app's source — was unpushed, now pushed to origin; `main` @ 27ef012 and `fork-blueprint-docs` (blueprint home) complete the five. All other local branches were deleted; GitHub origin keeps every removed branch as the archive (player-buttons, radio-beside-like, personal-0.5.1-buttons, titlebar-lights-not-strip, titlebar-macos26-line-and-backing = open PR #1154 head, personal/quiet-challenge, personal-flash-fix-1..5), and no remote branches were deleted. Rebuilds happen in a temporary worktree created for the task and removed after.
- Repo shape (single checkout since 2027-01-01): one repo at Forks/ytm-rs keeps the 5 active branches (the trimmed ones live on origin as the archive); the 4 worktree sibling folders (ytm-rs-copy-link, ytm-rs-gurl, ytm-rs-player-buttons, ytm-rs-start-radio) are removed — worktree-per-parallel-task is the transient-workspace pattern, they may reappear when parallel build tasks run again. Project docs are tracked (Map-Of-Project.md, learning-log.md, research/*.md, commit 60eb077); personal-build/ is local-only — .gitignore keeps only personal-build/build-and-install.sh in git (f5b72fc) and the dated .app snapshots live on this Mac; that install script hardcodes VERSION=0.5.1.1 and references no branch names, so the branch trim breaks no rebuild path. BLUEPRINT.md stays on .git/info/exclude; its updates commit on branch `fork-blueprint-docs` (`git add -f`, or temp-index plumbing while another branch is checked out, as the 2026-12-31 and 2027-01-01 updates did). Feature-branch rebases are proven with union conflict resolution + `git range-diff`, gated on `cargo clippy -D warnings` + `cargo test --locked`; delete `locales/.DS_Store` when it reappears (breaks the i18n test), never commit it.
- Self-updater (open durability question): the playbook from learning-log.md (verified 2026-12-19, still applies) — custom builds are wiped by self-update unless YTM_VERSION exceeds the latest stable AND the staged payload in /Applications/data/updates is deleted before each relaunch/swap. The 0.5.2-based personal build stays "current" only while upstream sits at 0.5.2; when upstream ships a stable > 0.5.2 it will replace the personal build again — pin/disable decision still pending.

## Log

### 2027-01-01 — Local branches trimmed 21 → 5; origin now the full-history archive

Second cleanup pass on the same day: every local branch that wasn't one of the five active ones was deleted — kept are `player-bar-copy-link` (current working branch, HEAD 60eb077, pushed), `player-bar-copy-link-rebased` (Dec-31 rebase preview, kept specifically because `git range-diff` shows its copy-link patches evolved beyond the current branch's), `personal-0.5.2-gurl-buttons` (the installed app's source — was unpushed, now pushed to origin), `main`, and `fork-blueprint-docs` (blueprint home). Nothing was lost: each deleted branch was already on origin or fully contained in kept/pushed lines, and no remote branches were deleted, so GitHub origin is now the archive holding the full branch history. personal-build/build-and-install.sh hardcodes VERSION=0.5.1.1 and references no branch names, so rebuilds are unaffected; the trim creates no commits.

Next: decide on self-updater durability before upstream ships a stable > 0.5.2 — pin the version or disable the updater — otherwise the next upstream stable will wipe the personal build again.

https://discord.com/channels/1486966847810043924/1588264463415517287

### 2027-01-01 — Repo cleanup: one checkout, personal-build now local-only

Removed the 4 worktree sibling folders (ytm-rs-copy-link, ytm-rs-gurl, ytm-rs-player-buttons, ytm-rs-start-radio) — the single checkout at Forks/ytm-rs keeps all 21 branches; worktree-per-parallel-task is the transient-workspace pattern, so they may reappear when parallel build tasks run again. The 4 dated .app backup snapshots from the removed player-buttons worktree are preserved in personal-build/, which is now local-only: .gitignore tracks only personal-build/build-and-install.sh (f5b72fc), and the project docs (Map-Of-Project.md, learning-log.md, research/*.md) moved into git (60eb077). Where-it-stands above rewritten to match.

Next: decide on self-updater durability before upstream ships a stable > 0.5.2 — pin the version or disable the updater — otherwise the next upstream stable will wipe the personal build again.

https://discord.com/channels/1486966847810043924/1588264463415517287

### 2026-12-31 — GURL link handler merged upstream (PR #1612); combined 0.5.2 gurl+buttons build installed

Upstreamed the GURL link handler: branch `gurl-open-handler` (src/macos.rs — a music.youtube.com URL opened on macOS loads in the running app) was rebased onto upstream e7f6da1 after the morning sync and went out as grapedjuice/aeri PR #1612, which MERGED; the maintainer added their own follow-up commit on the branch mid-review, so open PR branches never get force-pushed once their remote has moved. Rebased the three personal feature branches onto current upstream — `radio-beside-like` @ 980b539, `player-buttons` stacked on it @ c3a561b, and `player-bar-copy-link-rebased` @ 6822de2 (kept as an alternative, NOT installed: player-buttons' copy-link supersedes it) — with fidelity proven by union conflict resolution + `git range-diff`, gated on clippy + full cargo test after every step, two review passes APPROVE. The combined branch `personal-0.5.2-gurl-buttons` @ 4f3f5ef (9 commits, worktree ytm-rs-gurl) was installed to /Applications/ytm-rs.app via personal-build/build-and-install.sh and Pamela smoke-tested it OK — backups: /Applications/ytm-rs.backup-2026-12-31-2.app (pre-combined) and /Applications/ytm-rs.backup-2026-12-31.app (pre-gurl nightly). Finicky-Aeri-URLs/WORKING.md is fully updated (feature done, verification done; that folder is not a git repo).

Next: decide on self-updater durability before upstream ships a stable > 0.5.2 — pin the version or disable the updater — otherwise the next upstream stable will wipe the personal build again.

https://discord.com/channels/1486966847810043924/1588052324452925585

### 2026-12-27 — v0.5.1 buttons build ready: `personal-0.5.1-buttons` carries radio-beside-like + copy-link onto the Dec-26 release

Upstream's v0.5.1 (9edd79e, Dec 26 — 110 commits past v0.5.0, adds Recap, Aeri Link PC↔phone control, queue drag-reorder, a sign-in cookie fix) is now the base of branch `personal-0.5.1-buttons` (pushed, tip ba2e8fb): the 8 commits of `player-buttons` — start-radio-beside-like (song lists + player bar + 2 placement fixes) and Copy link (button + settings toggle + export/import fix) — cherry-picked with review-verified byte fidelity (3 union conflicts in shell.rs test imports and settings_file.rs sync keys, all clean); the copy-link width/extent logic (`left_transport_x`/`transport_half`) carried over intact. Gates pass: clippy -D warnings, cargo test --locked 2273 passed, fold tests green. A signed bundle (v0.5.1.1, identity ytm-rs-dev, codesign verified) was INSTALLED at /Applications/ytm-rs.app the same day (Pamela clicked install; old player quit, /Applications/data/updates verified empty, INSTALLED+RUNNING) — v0.5.1.1 is now the daily driver, with personal-build/copy-link-2026-12-19/ytm-rs.app (v0.4.2.6) as the restore fallback. Updater guard: the binary reports 0.5.1 = latest stable so it counts as current until upstream ships 0.5.2 (then rebase or launch with YTM_UPDATE_AS per the Dec-20 correction). Deliberately not carried: the anti-flicker experiments (still parked on personal-flash-fix-*, upstream #1155/#1154 pending) — the 0.5.1 stack may have changed enough that they need re-validation before anyone ports them. Upstream main is 7 commits past the tag (like-count hearts #1403 overlaps the radio work; expect conflicts if rebasing onto main instead of the tag).

Next: Pamela installs when ready and eyeballs the player bar (copy link at deep folds, radio placement); if upstream ships 0.5.2, rebase this branch onto the new tag and rebuild.

https://discord.com/channels/1486966847810043924/1586654355153748091

### 2026-12-20 — White flash root-caused to present pacing; flashfix4 (0.4.2.5) is the daily driver

A decisive control experiment root-caused the white flash as far as Pamela's side can go: it fires under a STATIONARY hover in every build ever tested, including the Dec-1 0.4.0 build remembered as flicker-free, while moving the mouse masks it completely and fullscreen is always clean — so "moving mouse = no flicker" had hidden it in every earlier verification run. Five experiment branches were pushed to origin as isolated A/B records (fix-1 CA actions + layer backing, fix-2 present knobs with a clean idle, fix-3 Fifo+global, fix-4 exponential settle backoff, fix-5 notification-driven sync, which regressed into a 21-moves/min correction ping-pong and was reverted), and the full matrix with the present-pacing findings, eliminated causes and remaining suspects (the eframe/winit present-compositing path on Tahoe; cf. egui#8043, ebiten#3478) is written up in upstream issue #1155's closing summary. The daily driver is now /Applications/ytm-rs.app v0.4.2.5, rebuilt from personal-build/flashfix4-2026-12-20/ytm-rs.app on personal-flash-fix-4 @ 56e693b (Fifo + latency 2 + one-time global presentsWithTransaction/dark layer backing + backoff + moves/min counter), installed via the learning-log updater trick (0.4.2.5 > stable 0.4.2, updates dir cleared), while PR #1154 stays open and orthogonal, its body now cross-referencing #1155.

Next: watch #1155 and #1154 upstream — the next personal rebuild happens only when one of them merges.

https://discord.com/channels/1486966847810043924/1583792708772827229

### 2026-12-19 — Self-update wiped the anti-flicker fixes; 0.4.2 personal rebuild made updater-proof, PR #1154 opened

Pamela's installed app silently auto-updated to the v0.4.2 release and lost the anti-flicker behavior: her merged PR #578 IS in v0.4.2, but the two unmerged local commits — 0735b9a (line/flash suppression) and f5fd781 (backing-follows-pill) — only existed in her Dec-1 personal build (0.4.0). Rebuilt the portable app on branch personal-0.4.2-antiflicker (v0.4.2 + cherry-picked, conflict-resolved fixes + review fixes: 725089a + 736d806, both pushed) and installed it at /Applications/ytm-rs.app stamped YTM_VERSION 0.4.2.1 with the staged update payload deleted — verified updater-proof via `update: 0.4.2.1 is current (latest v0.4.2, stable channel)`; fallbacks kept in personal-build/ and upstream-backup/ytm-rs-0.4.2-pre-antiflicker-2026-12-19.app, fresh bundle source personal-build/antiflicker-2026-12-19/ytm-rs.app. The same fixes were opened upstream as PR https://github.com/grapedjuice/ytm-rs/pull/1154 (branch titlebar-macos26-line-and-backing, commit e48fb70): macOS 26 direct NSTitlebarSeparatorView hiding + window backing follows the mini player pill, guarded macos_major() >= 26 so ≤25 behavior is unchanged; compiled clean, in review — Sukooo merged her #578 before and likes small reviewed PRs. Review loop: z-reviewer-analytic + z-reviewer caught a pill-CLEAR-unreachable blocker in 725089a, fixed in 736d806 with an all-PASS verification pass. Her renderer is wgpu (Metal), under which the pill is force-disabled, so pill fixes only show under Glow. The update-trick is documented in learning-log.md (2026-12-19 entry): YTM_VERSION must exceed the latest stable and /Applications/data/updates must be cleared before relaunching custom builds.

Next: watch PR #1154 for review — once it merges, the personal-build dance is no longer needed.

https://discord.com/channels/1486966847810043924/1583792708772827229

### 2026-12-01 — Grey line root cause found in the view tree; fixed, and sent upstream as PR #578

A live dump of the titlebar view tree (579f8ca, temporary debug on personal/side-screen) found the real cause of the grey top line: mac::sync shifts the whole titlebar container by (11, −12) to center the traffic lights, and Tahoe draws the displaced strip's edge as the bright line — maximizing the window hides chrome, which matches the #383 reports. The fix e7cda45 moves the light widgets instead and pins their strip at the top; it was installed and confirmed by Pamela ("the top line is finally gone") — and the wgpu/Metal renderer switch kills the flicker but not the line, because the line is chrome, which is now said plainly in #383 comments 7303845711 (Metal fixes flicker only) and 7307530076 (mechanism + PR link). The same fix went upstream as the fork's third contribution: branch titlebar-lights-not-strip off upstream/main (e9c2393) with 185bc37 (widget-move, version-gated to ≥ macOS 26 — older macOS keeps the container-move verbatim) + 3e8efed (Cargo.toml declares NSProcessInfo/NSObjCRuntime) + 3b113b2 (warn-once guard) = PR #578 "Title bar: the traffic lights move, their strip does not" (fixes #383); the PR-branch build was sanity-installed to /Applications/ytm-rs.app (SWAP-OK, running as 26308).

Next: on the next personal build, drop the temporary 579f8ca dump commit once the fix is confirmed stable.

https://discord.com/channels/1486966847810043924/1575787700148113408

### 2026-12-01 — Grey line is AppKit chrome after all: Tahoe's titlebar separator views are hidden by hand

Metal fixed only the white flicker — the grey main-window line survived, so the "renderer artifact" verdict earlier today was wrong for the line. A pixel-zoom of Pamela's screenshot pinned the real target: an ~11px leftover titlebar strip ending in a bright 2-3px separator hairline, and macOS 26 (Tahoe) ignores setTitlebarSeparatorStyle(.none) on this full-size-content window — which is why the 0735b9a styling fix never removed it. Commit b6936d4 on personal/side-screen walks the window view tree from contentView().superview() and setHidden(true) on every NSTitlebarSeparatorView (matched via NSClassFromString — the private class has no objc2-app-kit binding), re-hidden at mac::init, on lights-moved, and on backing-flips. Analytic review PASS; the deep-review items are runtime-only (relayout tells plus a private-API note; App Store policy is irrelevant for a personal build). Installed to /Applications/ytm-rs.app (SWAP-OK). The earlier #383 comment (7303845711) was corrected mid-session: Metal fixed the flicker only; the line is chrome.

Next: runtime watch — if the hairline returns after a specific interaction, that interaction is a missing re-hide trigger.

https://discord.com/channels/1486966847810043924/1575787700148113408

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
