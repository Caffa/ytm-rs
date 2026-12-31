# Build plan: GURL (kAEGetURL) open-URL handler for Aeri/ytm-rs

> For the builder wave. Inputs: WORKING.md (design intent, /Users/caffae/Local-Projects-2026/Finicky-Aeri-URLs/WORKING.md),
> research/upstream-main-recon.md (current upstream code shapes), research/gurl-api-pattern.md (API pattern).

## Assumptions (verified)
1. Local `main` = `27ef0122` = `upstream/main`, already pushed to origin — branch off `main`.
2. `link::parse` and `deeplink::push` are already `pub` — no visibility changes needed.
3. Fresh-launch coverage is NOT in this PR's scope (companion issue is about the running-instance case). Minimal registration inside `install()` is the chosen approach; a scope note in the PR body covers the fresh-launch caveat.

## Steps for the builder

### 1. Worktree (the only command allowed to change git state)
```sh
cd /Users/caffae/Local-Projects-2026/Forks/ytm-rs
git status --porcelain | head     # staged personal files exist; LEAVE THEM ALONE
git worktree add /Users/caffae/Local-Projects-2026/Forks/ytm-rs-gurl -b gurl-open-handler main
cd /Users/caffae/Local-Projects-2026/Forks/ytm-rs-gurl && git status   # must be clean @ 27ef0122
```
NEVER touch: main worktree's staged/untracked files; /Applications/ytm-rs.app and her RUNNING instance; `macos/Info.plist` / any CFBundleURLTypes; Cargo.toml / Cargo.lock (gates are `--locked`).

### 2. `src/macos.rs` — constants
After the existing `REOPEN_APPLICATION` constant (~line 45), same `//` comment style as the `aevt`/`rapp` comment (~line 43):
```rust
INTERNET_EVENT_CLASS = u32::from_be_bytes(*b"GURL")   // Launch Services handing the app a URL opened on its behalf
GET_URL = u32::from_be_bytes(*b"GURL")
```
(If live verification shows the handler never fires, try lowercase `*b"gurl"` — Apple headers are inconsistent; research recommends uppercase first.)

### 3. `src/macos.rs` — handler selector
Inside the existing `impl Target`, right after `handle_reopen`:
`#[unsafe(method(handleGetURL:withReplyEvent:))] fn handle_get_url(&self, event: &NSAppleEventDescriptor, _reply: &NSAppleEventDescriptor)`
Body rules — all `if let` / `let else`, NO `unwrap`/`panic!` (main thread; a panic kills the app):
- Extract direct object: raw `msg_send![event, paramDescriptorForKeyword: u32::from_be_bytes(*b"----")]` (typed method is core-services-gated; repo does NOT enable objc2-core-services — keep it that way, match house style).
- `None` → log + skip.
- URLs: try `direct.stringValue()` first (normal single-URL case); if `None`, loop `0..direct.numberOfItems()` → `descriptorAtIndex(i)` → `stringValue()`; `continue` on any `None`; one bad URL must not abort the rest.
- Per URL: `crate::link::parse(&url)` → `Some(link)` = `crate::deeplink::push(link)`; `None` = log + skip that URL only.
- After the loop WAKE: `if let Some(wake) = WAKE.get() { wake(); }` — `deeplink::push` alone has no waker (the deeplink socket listener pairs push+wake); an idle window must repaint to drain the queue.
- Logging: grep src/ for the macro actually used (log::warn! or similar) and match it; do NOT add a new dep; `tr!` not needed for plain logs.

### 4. `src/macos.rs` — registration
In `install()`, immediately after the `rapp` msg_send (~line 125) and BEFORE `std::mem::forget(target)`: a second
`msg_send![&manager, setEventHandler: target_obj, andSelector: sel!(handleGetURL:withReplyEvent:), forEventClass: INTERNET_EVENT_CLASS, andEventID: GET_URL]`
reusing the existing `manager` binding. Different (class,id) key so `rapp` is not displaced. Never re-register the rapp selector.

### 5. `src/macos.rs` — module doc
Extend the `//!` block by one clause: the module also answers a URL opened for the app while it runs. ONLY `src/macos.rs` changes.

### 6. Test
`#[cfg(test)] mod` in `macos.rs`: assert `INTERNET_EVENT_CLASS == u32::from_be_bytes(*b"GURL")`, same for `GET_URL`, and the `'----'` direct-object code decodes as expected (a four-char-code typo is a silent never-fires bug). Do not duplicate upstream's own link-parse tests.

### 7. Gates
In the gurl worktree, wrap long builds in `timeout` (e.g. `timeout 1200 cargo ...`):
- `cargo clippy --locked --all-targets -- -D warnings`
- `cargo test --locked`

### 8. Commit + push
- ONE commit, `git add src/macos.rs` only (never `-A`), message (upstream style — no FEAT:, no PR-number suffix, no other-app names):
  `Links: a URL opened on macOS loads in the running app`
- `git push -u origin gurl-open-handler`
- Confirm the gurl worktree `git status` is clean after (untracked research files live only in the MAIN worktree).

### 9. Verification (dev bundle; installed app untouched)
Full path for lsregister: `/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister`
```sh
cargo build --release                       (timeout 1800)
sh macos/bundle.sh target/release/ytm-rs "$(grep -m1 '^version' Cargo.toml | cut -d'"' -f2)" target/release
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.dev.ytmrs.test" target/release/ytm-rs.app/Contents/Info.plist
codesign --force --deep -s - target/release/ytm-rs.app
xattr -cr target/release/ytm-rs.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f target/release/ytm-rs.app
open -a target/release/ytm-rs.app           # start dev instance (temp bundle id keeps LaunchServices from routing to her installed app)
open -a target/release/ytm-rs.app 'https://music.youtube.com/watch?v=XdOJGVe1G94'   # with dev running: song must load in the dev window
```
Notes:
- KEEP `Contents/Resources/portable.txt` in the built bundle if bundle.sh bakes one — portable mode means the dev instance writes settings next to the bundle, NOT into her shared config dir.
- The dev instance will start playing the test song (brief audio; expected).
- If the dev instance misbehaves, quit ONLY the dev instance (its own bundle id/path), never `/Applications/ytm-rs.app`.
- /Applications/ytm-rs.app is never killed, replaced, or re-signed. Record for "Checked": `sw_vers`, the two `open` commands + observed result, and that focus may have shifted once.
- If any step fails (bundle.sh, codesign, event not delivered): record the exact output and behavior; do not improvise beyond the plan's fallbacks (lowercase `gurl` retry is the ONLY sanctioned code fallback).

### 10. Companion issue (open FIRST, via gh), then PR
Issue (≤8 lines, no other-app names):
> **Title:** macOS: a URL opened for the app is dropped while it runs
> On macOS a URL sent to the app (`open -a`, or from a launcher) arrives as a GURL Apple event, never as a command-line argument.
> The app reads links only from argv and from pasted text, so a URL delivered while the app is already running is silently dropped — no song, no window change, no log line.
> Expected: the URL opens in the running app, the same way a pasted link does.

PR: `gh pr create -R grapedjuice/ytm-rs --base main --head Caffa:gurl-open-handler --title "Links: a URL opened on macOS loads in the running app" --body <template-filled>`:
- **Kind:** New or changed: a feature
- **Changes:** A URL opened for the app (macOS hands it a GURL Apple event, not an argument) now loads in the running instance: new handler in `src/macos.rs` reads the event's direct object, parses it with `link::parse`, and enqueues it through `deeplink::push` + repaint — the same path pasted and argv links take. / Registered next to the existing reopen handler in `macos::install`; no dependency or Info.plist changes.
- **Checked:** clippy + test gates (with real durations/skus if CI reports them later); Ran the app on: macOS (sw_vers output); Account state from the dev run; What I tried: the two `open` commands above + observed result.
- **Not covered:** fresh-launch delivery — a URL sent while the app is still launching can arrive before this handler is registered (registration happens in `macos::install` during window setup) and is then dropped by macOS; registering earlier is a small follow-up. No scheme registration (no CFBundleURLTypes), so default-browser / Finder associations are unchanged.
- `Refs <issue#>` linking the companion issue (do NOT use "Fixes" — it is one part of the picture).
- Fill checkboxes exactly per the real run; never write something not actually done.

## Risks / traps (top 6)
1. Four-char-code typo (GURL vs gurl, '----') = silent never-fires → constants unit test + uppercase-first with sanctioned lowercase retry.
2. Second `setEventHandler` must not displace `rapp` → keys differ (aevt/rapp vs GURL/GURL); one registration block, two (class,id) pairs; never re-register rapp's selector.
3. Missing wake after `deeplink::push` → idle window never drains the queue; the `WAKE.get()` + wake() is mandatory.
4. Clippy `-D warnings` on unsafe → mirror the file's exact existing `unsafe { msg_send! }` / `#[unsafe(method…)]` style; no new `unsafe fn`; no unused `Retained` bindings.
5. No Cargo.toml/Cargo.lock edits (–locked gates); no Info.plist/CFBundleURLTypes in committed source (the temp bundle-id edit happens only in the BUILT bundle under target/, never the repo file).
6. Scope creep: titlebar/flicker, refactors, her personal research files — none of it. Stage only src/macos.rs.

## Definition of done (build wave)
- [ ] Branch `gurl-open-handler` in worktree ytm-rs-gurl: one commit, only src/macos.rs changed
- [ ] clippy gate passes · cargo test --locked passes (constants test included)
- [ ] Dev-bundle live check recorded (running-instance `open -a` loads the song; installed app untouched)
- [ ] Branch pushed to origin
- [ ] Companion issue opened, PR opened against grapedjuice/ytm-rs main with template filled
- [ ] Reviews pending (next wave) — report PR/issue URLs + commit sha + gate outputs + live-test observations honestly
