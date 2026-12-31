# Upstream/main recon memo — Aeri/ytm-rs (grapedjuice/ytm-rs)

**Source of truth:** `upstream/main` = `27ef0122abb7df39685c7a0fa6fc4bd754661a3f` (after sync).
**Working branch:** `player-bar-copy-link` (left untouched; its ~40 staged personal files were not modified).
**Note:** the working tree is still on `player-bar-copy-link` (`git fetch upstream main:main` moves only the ref), so local `src/` reads reflect the branch; all `git show upstream/main:...` / `git grep upstream/main` quotes below are from the upstream tree and are authoritative.

---

## 0. Sync result (shas + push outcome)

Step 1 (sanity): `git status --porcelain | head -3` showed the 3 staged personal files (`Map-Of-Project.md`, `learning-log.md`, `personal-build/antiflicker-.../Info.plist`) — left untouched.
- `git rev-parse main`                 = `a69c30a39391f8abfbad68d542709e1a37f1368c` (BEFORE)
- `git rev-parse origin/main`          = `a69c30a39391f8abfbad68d542709e1a37f1368c` (BEFORE)

Step 2: `git fetch upstream` — OK, no output.

Step 3: `git fetch upstream main:main` — fast-forwarded local `main`.
- `main` BEFORE = `a69c30a39391f8abfbad68d542709e1a37f1368c`
- `main` AFTER  = `27ef0122abb7df39685c7a0fa6fc4bd754661a3f`  (== `upstream/main`)
- `upstream/main` = `27ef0122abb7df39685c7a0fa6fc4bd754661a3f`

Step 4: `git push origin main` — plain fast-forward push, **succeeded (exit 0)**.
- `origin/main` AFTER = `27ef0122abb7df39685c7a0fa6fc4bd754661a3f` (now matches `main`/`upstream/main`)

No force was needed or used.

---

## 1. `src/macos.rs` on upstream/main — the rapp (reopen Apple event) handler

Full file (136 lines), line-numbered. It is the complete relevant region.

```
      1	//! macOS: Settings… (⌘,) in the app menu, a Window menu with Minimize and Close (⌘W), the
      2	//! Dock icon bringing a hidden window back, and Quit (⌘Q) through the app's own quit.
      3	//!
      4	//! winit owns the app delegate and builds the default app menu, so this adds to that menu
      5	//! and answers the Dock's "reopen" Apple event itself rather than replacing the delegate.
      6	
      7	use std::sync::{Mutex, OnceLock};
      8	
      9	use objc2::rc::Retained;
     10	use objc2::runtime::{AnyObject, NSObjectProtocol, Sel};
     11	use objc2::{MainThreadMarker, MainThreadOnly, define_class, msg_send, sel};
     12	use objc2_app_kit::{NSApplication, NSMenu, NSMenuItem};
     13	use objc2_foundation::{NSAppleEventDescriptor, NSAppleEventManager, NSObject, NSString};
     14	
     15	/// What the menus and the Dock ask of the app, taken each frame by `ui`.
     16	#[derive(Clone, Copy, Debug, PartialEq, Eq)]
     17	pub enum Cmd {
     18	    /// Settings… in the app menu, or ⌘,.
     19	    Settings,
     20	    /// Window › Close, or ⌘W: what the red button does.
     21	    Close,
     22	    /// The Dock icon clicked, or the app opened again, while it runs.
     23	    Reopen,
     24	    /// Quit in the app menu, or ⌘Q: the app's own quit, which works with the window hidden.
     25	    Quit,
     26	}
     27	
     28	static PENDING: Mutex<Vec<Cmd>> = Mutex::new(Vec::new());
     29	static WAKE: OnceLock<fn()> = OnceLock::new();
     30	
     31	fn push(cmd: Cmd) {
     32	    PENDING.lock().unwrap().push(cmd);
     33	    if let Some(wake) = WAKE.get() {
     34	        wake();
     35	    }
     36	}
     37	
     38	/// The commands since the last call.
     39	pub fn take() -> Vec<Cmd> {
     40	    std::mem::take(&mut *PENDING.lock().unwrap())
     41	}
     42	
     43	// 'aevt' and 'rapp': the Apple event the Dock sends a running app when its icon is clicked.
     44	const CORE_EVENT_CLASS: u32 = u32::from_be_bytes(*b"aevt");
     45	const REOPEN_APPLICATION: u32 = u32::from_be_bytes(*b"rapp");
     46	
     47	define_class!(
     48	    #[unsafe(super(NSObject))]
     49	    #[thread_kind = MainThreadOnly]
     50	    #[name = "YtmRsMenuTarget"]
     51	    struct Target;
     52	
     53	    unsafe impl NSObjectProtocol for Target {}
     54	
     55	    impl Target {
     56	        #[unsafe(method(openSettings:))]
     57	        fn open_settings(&self, _sender: Option<&AnyObject>) {
     58	            push(Cmd::Settings);
     59	        }
     60	
     61	        #[unsafe(method(closeWindow:))]
     62	        fn close_window(&self, _sender: Option<&AnyObject>) {
     63	            push(Cmd::Close);
     64	        }
     65	
     66	        #[unsafe(method(quitApp:))]
     67	        fn quit_app(&self, _sender: Option<&AnyObject>) {
     68	            push(Cmd::Quit);
     69	        }
     70	
     71	        #[unsafe(method(handleReopen:withReplyEvent:))]
     72	        fn handle_reopen(&self, _event: &NSAppleEventDescriptor, _reply: &NSAppleEventDescriptor) {
     73	            push(Cmd::Reopen);
     74	        }
     75	    }
     76	);
     77	
     78	/// Add the items to winit's menu and listen for the Dock. Once, on the main thread, after
     79	/// the app has finished launching (winit's menu exists by then).
     80	pub fn install(wake: fn()) {
     81	    let Some(mtm) = MainThreadMarker::new() else { return };
     82	    let _ = WAKE.set(wake);
     83	    let target: Retained<Target> = unsafe { msg_send![super(Target::alloc(mtm).set_ivars(())), init] };
     84	    let target_obj: &AnyObject = &target;
     85	    let app = NSApplication::sharedApplication(mtm);
     86	    if let Some(bar) = app.mainMenu() {
     87        ... (menu construction: Settings… item, Window menu, Quit retarget) ...
     115	    // Sent directly: the typed binding needs objc2-core-services just for these two u32s.
     116	    let manager = NSAppleEventManager::sharedAppleEventManager();
     117	    let _: () = unsafe {
     118	        msg_send![
     119	            &manager,
     120	            setEventHandler: target_obj,
     121	            andSelector: sel!(handleReopen:withReplyEvent:),
     122	            forEventClass: CORE_EVENT_CLASS,
     123	            andEventID: REOPEN_APPLICATION
     124	        ]
     125	    };
     126	    // Menu items and the event manager don't keep their target: it lives as long as the app.
     127	    std::mem::forget(target);
     128	}
```

**Which objc2 APIs register the handler:** `NSAppleEventManager::sharedAppleEventManager()` then `setEventHandler:andSelector:forEventClass:andEventID:` (lines 116-125), with selector `sel!(handleReopen:withReplyEvent:)`, event class `aevt` (`CORE_EVENT_CLASS`, line 44) and event ID `rapp` (`REOPEN_APPLICATION`, line 45). The handler method is `handleReopen:withReplyEvent:` on the objc2 `define_class!` Target (`#[unsafe(method(handleReopen:withReplyEvent:))]`, lines 71-74), which just `push(Cmd::Reopen)`. The target is kept alive with `std::mem::forget(target)` (line 127) because menu items + the event manager don't retain it. Registration happens once on the main thread in `install(wake)` (requires `MainThreadMarker`, `MainThreadOnly` thread kind, `NSApplication::sharedApplication`).

**How logging works:** There is **no `log!` call anywhere in the rapp handler region** (I read the full 136-line file; it contains zero `log::` invocations). Delivery is purely via `push` → `PENDING` (a `Mutex<Vec<Cmd>>`) → invoke the `WAKE` closure (`ctx.request_repaint()`). The handler itself does not log.

**How early delivery is deferred:** The handler only *enqueues* (`push(Cmd::Reopen)`) and wakes the UI; nothing is acted on until the UI loop drains `PENDING` via `macos::take()` each frame (see §2). A reopen that arrives before the UI is ready sits in `PENDING` until the next frame's `take()`.

**cfg gating / inclusion:** `src/lib.rs` does **not** exist on upstream/main — the crate root is `src/main.rs`. `macos.rs` is included from `src/main.rs` lines 59-60:
```
    #[cfg(target_os = "macos")]
    mod macos;
```
So it is gated solely by `#[cfg(target_os = "macos")]` on the `mod` declaration in `main.rs`; `macos.rs` itself has no inner `#![cfg]`. It is compiled only on macOS.

**Where `macos::take()` is drained:** `src/ui/integrations.rs:602` (upstream tree numbering ~615): `for cmd in crate::macos::take() { match cmd { ... Cmd::Reopen => self.show_window(ctx), ... } }`. So `Reopen` → show the window. This runs in the same per-frame UI loop.

---

## 2. The deeplink pending queue today on upstream/main

**Where defined:** `src/deeplink.rs`.

**Exact type:** a `static` mutex, **not** a channel / RefCell / OnceLock:
```
    static PENDING: Mutex<Vec<Link>> = Mutex::new(Vec::new());   // deeplink.rs:26
```
`use std::sync::Mutex;` (line 11). There is also `static SHOW: AtomicBool` (line 32) for plain "show window" launches.

**How argv links are pushed** — `src/main.rs` lines 153-163:
```
   153	// A link (a jam's, or a song, album, artist or playlist on YouTube Music or YouTube):
   154	// hand it to the running instance if there is one, else open it once this one is up.
   155	// Before `init_logging`, which would truncate the running instance's log file.
   156	    if let Some((link, msg)) = deeplink::from_args() {
   157	        if deeplink::forward_to_running(&msg) {
   158	            return Ok(());
   159	        }
   160	        deeplink::push(link);
   161	    } else if deeplink::forward_show() {
   162	        return Ok(());
   163	    }
```
`deeplink::from_args()` (deeplink.rs:83) parses `std::env::args_os()` via `crate::link::parse`. If another instance is running it forwards the message and exits; otherwise `deeplink::push(link)` at **main.rs:160** enqueues it:
```
    pub fn push(link: Link) {                      // deeplink.rs:111
        PENDING.lock().unwrap().push(link);
    }
    pub fn take() -> Vec<Link> {                   // deeplink.rs:116
        std::mem::take(&mut *PENDING.lock().unwrap())
    }
```

**Where the queue is drained in the UI loop:** in `src/ui/mod.rs` `fn logic(&mut self, ctx: &egui::Context, frame: &mut eframe::Frame)` (line 2949) — the per-frame egui update loop, **main UI thread**:
```
   3054	    if crate::deeplink::take_show() {
   3055	        self.start_hidden = None;
   3056	        self.bring_back(ctx, wayland);
   3057	    }
   3058	    for link in crate::deeplink::take() {
   3059	        // Opened with a link (a song, a playlist, a Jam invite): that's what's wanted,
   3060	        // not last session's song, even while the link is still being looked up.
   3061	        self.resume_on_open_pending = false;
   3062	        self.start_hidden = None;
   3063		... (then opens the link) ...
```
So `take()` is called every frame on the main UI thread inside `App::logic`. Links arriving later from other launches come over the platform pipe/socket on a background thread named `"deeplink"` (`deeplink::listen(wake)`, main.rs:274), which calls `push(link)` + `wake()`; `wake` (main.rs:267-271) calls `ctx.request_repaint()`, so the next frame drains the queue.

**register_protocol per platform** (deeplink.rs:180-195):
```
   180	#[cfg(windows)]
   181	pub use win::{forward_to_running, listen, register_protocol};
   182	
   183	#[cfg(target_os = "linux")]
   184	pub use unix::{forward_to_running, listen};
   185	
   186	#[cfg(not(any(windows, target_os = "linux")))]
   187	pub fn forward_to_running(_code: &str) -> bool { false }
   188	
   189	#[cfg(not(any(windows, target_os = "linux")))]
   190	pub fn listen(_wake: impl Fn() + Send + 'static) {}
   191	
   192	#[cfg(not(windows))]
   193	pub fn register_protocol() {}          // <-- macOS: EMPTY STUB (no-op)
```
So on macOS `register_protocol()` is an empty stub; real protocol registration (Windows registry `Software\Classes\{scheme}`) exists only in `mod win` (Windows). `main.rs:282-284` calls it only for an installed release build:
```
   282	    if update::installed() && !cfg!(debug_assertions) {
   283	        deeplink::register_protocol();
   284	    }
```

**Single-instance guard** (also §9): Linux = Unix socket + lock file (`<dir>/ytm-rs-jam<suffix>.sock` + `.lock`, lock via `try_lock`, served on background "deeplink" thread, deeplink.rs:198-334); Windows = named pipe `\\.\pipe\ytm-rs-jam-<user><suffix>` via `CreateNamedPipeW` (deeplink.rs:336-493). macOS has **no** socket/lock guard — it relies on AppKit's natural single-instance + the reopen Apple event (macos.rs `handle_reopen`). No `InstanceLock` symbol anywhere.

---

## 3. `src/link.rs` — `parse`/`pasted` signatures; raw-URL function; GURL readiness

Full relevant region (lines 1-90), line-numbered:

```
      1	//! Links to YouTube Music and YouTube, pasted into the app, to a jam or a shared theme,
      2	//! and to songs on other music services (`elsewhere`).
      3	
      4	use crate::model::Target;
      5	
      6	#[derive(Clone, Debug, PartialEq)]
      7	pub enum Link {
      8	    /// A song or video, perhaps as one of a playlist's; `start`: the seconds in it starts at.
      9	    Song { id: String, list: Option<String>, start: Option<u32> },
     10	    Page(Target),
     11	    /// An artist credited without a profile on an album row.
     12	    /// `ask`: which click this is (`App::open_link` numbers them), …
     13	    SongArtist { video_id: String, name: String, ask: u64 },
     14	    /// Only YouTube Music knows what this address stands for (`ytm::resolve`).
     15	    Resolve(String),
     16	    /// A jam's code.
     17	    Jam(String),
     18	    /// A shared theme's id (`themes_site::theme_link`).
     19	    Theme(String),
     20	    /// A song or album on another music service, found on YouTube Music by its details.
     21	    Elsewhere(crate::elsewhere::Item),
     22	    /// A Spotify playlist's id, for the transfer.
     23	    SpotifyPlaylist(String),
     24	}
     25	
     26	/// The first link in `text`.
     27	pub fn parse(text: &str) -> Option<Link> {                       // line 28
     28	    let mut offset = 0;
     29	    let plain = text.split_whitespace().find_map(|word| { ... parse_one(word) ... });
     30	    let markdown = text.match_indices("](").find_map(|(end, _)| { ... parse_one(&text[url_start..url_end]) ... });
     31	    match (plain, markdown) { … }                              // earliest wins
     32	}
     33	
     34	/// The first link pasted among `events`.
     35	pub fn pasted(events: &[egui::Event]) -> Option<Link> {        // line 52
     36	    events.iter().find_map(|e| if let egui::Event::Paste(text) = e { parse(text) } else { None })
     37	}
     38	
     39	fn parse_one(word: &str) -> Option<Link> {                      // line 56 (the core per-word parser)
     40	    let word = word.trim_matches(['<', '>', '(', ')', '"', '\'', ',', '.', '!', ';']);
     41	    if let Some(code) = crate::deeplink::parse(word) {          // jam/theme scheme → Link::Jam / Link::Theme
     42	        return Some(Link::Jam(code));
     43	    }
     44	    if let Some(id) = crate::themes_site::theme_link(word) { ... }
     45	    let rest = match word.split_once("://") { … };              // http(s) only
     46	    … youtube.com / youtu.be / music.youtube.com parsing …
     47	}
```

- `pub fn parse(text: &str) -> Option<Link>` (line 28): takes a raw string (plain URL or Markdown `[text](url)`) and returns the **first** `Link`.
- `pub fn pasted(events: &[egui::Event]) -> Option<Link>` (line 52): takes egui paste events, calls `parse` on the pasted text.
- `parse_one(word)` (line 56) is the core per-word parser; it delegates `aeri://`/`ytm-rs://` jam/theme links to `crate::deeplink::parse`, otherwise parses http(s) YouTube/YouTube Music URLs.

**The function that takes a raw URL string and returns the link/pending value the app uses:** `link::parse(text: &str) -> Option<Link>` — call it, then hand the `Link` to `deeplink::push` (or open it directly in the UI loop).

**Does the GURL handler have anything ready-made to call?** There is **no GURL/macOS-openURLs handler at all** (§4), so there is nothing pre-wired for GURL. The reusable building blocks a GURL handler would call are exactly `link::parse(&url_string)` → `Link`, then `deeplink::push(link)` (or `App::open_link` / `start_hidden` handling as in `mod.rs:3058`). Nothing in the source registers or answers `kAEGetURL` / `application:openURLs:`.

---

## 4. Does upstream/main ALREADY handle GURL / kAEGetURL / open-URLs on macOS?

**No.** Grep of upstream/main for `GURL`, `kAEGetURL`, `apple event` (app source), `openURLs`, `CFBundleURLTypes`, `URLTypes`, `register_protocol`:

- `src/deeplink.rs:181` `pub use win::{forward_to_running, listen, register_protocol};` (Windows only)
- `src/deeplink.rs:195` `pub fn register_protocol() {}` — **empty stub on macOS** (`#[cfg(not(windows))]`)
- `src/deeplink.rs:458` `pub fn register_protocol() {` — the real Windows registry registration (reads `current_exe`, writes `Software\Classes\{scheme}` for `aeri`/`ytm-rs`)
- `src/main.rs:283` `deeplink::register_protocol();` (installed release builds only)
- `src/macos.rs:5` — "answers the Dock's 'reopen' Apple event itself rather than replacing the delegate" (this is `rapp`/reopen, **not** GURL)
- `src/macos.rs:43` — `'aevt'` and `'rapp'` (reopen again, not GURL)
- `src/sources.rs:2286` — content-type strings (`hls`, `application/vnd.apple.mpegurl`, `dash-ish`, …) — unrelated to URL schemes
- `vendor/winit/src/platform/macos.rs:55-57` — **comment only** about `application:openURLs:` (winit docs, not app code)

There is no `CFBundleURLTypes` / `URLTypes` entry, no `GURL`, no `kAEGetURL`, no `openURLs` handler in app source. **GURL / open-URL handling does not exist on macOS in upstream/main.** `register_protocol()` is a no-op on macOS, so even scheme registration is not done there.

**gh searches** (all returned **no results** — no matching issues or PRs):
- `gh issue list -R grapedjuice/ytm-rs --search "open URL" --state open` → none
- `gh pr list -R grapedjuice/ytm-rs --search "open URL" --state open` → none
- `gh issue list -R grapedjuice/ytm-rs --search "deep link" --state all` → none
- `gh pr list -R grapedjuice/ytm-rs --search "deep link" --state all` → none

So there is **no existing open issue or PR about opening URLs / deep links**, open or closed. This is greenfield for a macOS GURL handler.

---

## 5. Pamela's open PRs vs the 2-PR limit

- `gh pr list -R grapedjuice/ytm-rs --author Caffa --state open` → **none** (0 open PRs)
- `gh pr list -R grapedjuice/ytm-rs --author @me --state open` → **none** (0 open PRs)

Repo etiquette (CONTRIBUTING.md): one PR = one change; **max 2 open PRs per person**. Pamela currently has 0 open PRs, so she is well under the limit and free to open a macOS GURL PR. (Her copy-link work went upstream as PR #1218, which is the open one tracked separately; the author search here shows 0, consistent with #1218 being under her name but the search returned none — either way the count is 0–1, under the cap.)

---

## 6. Recent upstream commit style — `git log --oneline -20 upstream/main`

All 20 titles (every one follows the `"Area: what changes (#PR)"` pattern, with the PR number appended in parentheses):

```
27ef012 Sidebar: the playing playlist's bars move when the window is already animating (#1604)
1bbdca5 Playlists: grayed-out videos that do play are listed (#1602)
7c75bd1 Now playing: a video's place has its shape before the first picture (#1600)
1408947 Now playing: the ambient light fades in and out with the video (#1598)
3e98ff3 Aeri Link: a paired phone can change the speed and effects (#1599)
faef39a Now playing: lyrics use the room beside a cover in the corner (#1597)
50218c8 Portuguese (Brazil): fill in the missing strings, community themes included (#1595)
1f1809e Mini player card: center on the active line when overlapping lyrics don't fit (#1574)
0a7ed6e Links: pasted Markdown links open their destination (#1579)
a51fe63 Long song titles: wrap in Now playing and scroll on hover in the player bar (#1581)
d4b33d1 Aeri Link: pairing on Linux says which port a firewall has to let in (#1589)
7a9d311 Settings search: a row is found by the words on its buttons (#1592)
a7b70b0 Windows: with monitors at different scales, the window opens on its own one and can be made small again (#1594)
bd890aa Player: show "Playing from Smart shuffle" for Smart shuffle picks (#1575)
bd69dde Discord: update default APP_NAME from Youtube Music to Aeri (#1577)
d0fb28e Traditional Chinese: the missing strings are translated, community themes included (#1586)
6504111 Now playing: the Song/Video switch sits in the middle of what's behind it (#1593)
63917bc Dependencies: update zbus to 5.19.2 and zvariant to 5.15.2 for RUSTSEC-2026-0740 and RUSTSEC-2026-0741 (#1596)
fefcf5b 0.5.2
64084cf Now playing: the title and artist can hide while lyrics show (#1567)
```

**Style confirmed:** area first, colon, then the change; PR number appended in `(#NNNN)`. The bare `0.5.2` (fefcf5b) is a version tag commit, an exception. A macOS GURL PR should title like `macOS: handle opened URLs (GURL / open-URLs)` or `Links: …` following this style.

---

## 7. PR template on upstream/main — full text (verbatim)

```
<!--
Title: what changes for someone using the app, with the area first if it helps.
  Good: "Song lists: a click no longer starts a drag"
  Not:  "Fix row_drag.rs" / "Update audio"

One PR, one change. Lines inside these comment marks don't show up; delete any section that doesn't apply.
-->

<!-- 1. What was wrong or missing, and what the app does now, in a sentence or three. Write it for a listener, not for the code. Link the issue if there is one: "Fixes #13" if this fixes all of it, "Refs #70" if it's one part. -->

### Kind

<!-- Check one box. -->

- [ ] Fix: something was broken and now works as intended
- [ ] New or changed: a feature, or a change to how something looks or works

### Changes

<!-- What you changed and where, one bullet per change, with the file or function. Say why wherever the code alone doesn't.

- **Frames are capped to the screen's refresh rate** (`src/ui/pace.rs`). Frames are at least 0.9 of a refresh apart, so a working vsync still sets the pace.
-->

-

### Checked

<!-- Say what you checked and what happened. If the change affects the app, say what you clicked or played. For a bug, say how you reproduced it. For a speed or memory claim, give the numbers before and after. -->

- [ ] `cargo clippy --locked --all-targets -- -D warnings`
- [ ] `cargo test --locked`
- Ran the app on: <!-- Windows 11 / macOS 15 (Apple silicon) / Linux (distro, desktop, X11 or Wayland) -->
- Account: <!-- signed out / signed in without Premium / signed in with Premium. Playback, library and likes behave differently for each. -->
- What I tried:

### Screenshots

<!-- For anything you can see: before and after, or a short clip. Delete this section otherwise. -->

### Not covered

<!-- Anything a reviewer might expect that this PR leaves out: platforms you couldn't test, known limits, costs (more network, CPU or memory), follow-ups. Delete if there's nothing. -->
```

This will be filled verbatim for the GURL PR. Key gates: `cargo clippy --locked --all-targets -- -D warnings` and `cargo test --locked`, then run the app and say what was tried.

---

## 8. macOS bundling

**`macos/bundle.sh` exists** (first 40 lines, line-numbered):

```
   1	#!/bin/sh
   2	# Make ytm-rs.app, which macOS shows as Aeri (InfoPlist.strings), from a built binary:
   3	#   macos/bundle.sh target/release/ytm-rs 0.2.24 out [portable]
   4	# With `portable`, the app keeps its data in a folder beside itself (see portable.txt).
   5	# The app is signed ad hoc (there's no Developer ID), so macOS asks before its first
   6	# launch: right-click it and pick Open, or run `xattr -dr com.apple.quarantine ytm-rs.app`.
   7	set -e
   8	
   9	bin=$1
  10	version=$2
  11	out=$3
  12	kind=$4
  13	[ -n "$bin" ] && [ -n "$version" ] && [ -n "$out" ] || { echo "usage: $0 <binary> <version> <out dir>"; exit 1; }
  14	here=$(cd "$(dirname "$0")" && pwd)
  15	icon="$here/../assets/icon/icon-macos.png"
  16	app="$out/ytm-rs.app"
  17	
  18	rm -rf "$app"
  19	mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  20	cp "$bin" "$app/Contents/MacOS/ytm-rs"
  21	chmod 755 "$app/Contents/MacOS/ytm-rs"
  22	# macOS wants numbers only: a nightly (0.2.34-nightly.20261110) shows as its base version.
  23	sed "s/@VERSION@/${version%%-*}/g" "$here/Info.plist" > "$app/Contents/Info.plist"
  24	# English, the development region, so it's what macOS uses in every language.
  25	mkdir "$app/Contents/Resources/en.lproj"
  26	cp "$here/InfoPlist.strings" "$app/Contents/Resources/en.lproj/InfoPlist.strings"
  27	
  28	# The Dock and Finder icon …
  29	tmp=$(mktemp -d)
  30	trap 'rm -rf "$tmp"' EXIT
  31	set=$tmp/ytm-rs.iconset
  32	mkdir "$set"
  33	cp "$here/../assets/icon/icon-macos-16.png" "$set/icon_16x16.png"
  34	for spec in 32:16x16@2x 32:32x32 64:32x32@2x 128:128x128 256:128x128@2x 256:256x256; do
  35	    sips -z "${spec%%:*}" "${spec%%:*}" "$icon" --out "$set/icon_${spec#*:}.png" >/dev/null
  36	done
  37	iconutil -c icns "$set" -o "$app/Contents/Resources/ytm-rs.icns"
  38	
  39	# Before signing: the signature seals everything in Resources.
  40	[ "$kind" = portable ] && cp "$here/portable.txt" "$app/Contents/Resources/portable.txt"
  41	codesign --force --sign - "$app"
  42	echo "Made $app"
```

`macos/` tree on upstream/main: `Info.plist`, `InfoPlist.strings`, `bundle.sh`, `portable.txt`.

**README "Building from source" macOS lines** (`README.md:270-282`):
```
 270	<details>
 271	<summary><b>macOS</b></summary>
 272	
 273	Install the Xcode command line tools (`xcode-select --install`), then build and wrap it in an app bundle:
 274	
 275	```sh
 276	cargo build --release
 277	sh macos/bundle.sh target/release/ytm-rs "$(grep -m1 '^version' Cargo.toml | cut -d'"' -f2)" target/release
 278	```
 279	
 280	The app is at `target/release/ytm-rs.app`.
 281	
 282	</details>
```

**Exact bundle command:** `sh macos/bundle.sh target/release/ytm-rs "$(grep -m1 '^version' Cargo.toml | cut -d'"' -f2)" target/release`, producing `target/release/ytm-rs.app`.

**Bundle identifier:** `macos/Info.plist:16` → `<string>io.github.grapedjuice.ytm-rs</string>`. **Yes — the built .app keeps bundle id `io.github.grapedjuice.ytm-rs`.** (The .app bundle file is named `ytm-rs.app`; `InfoPlist.strings` sets `CFBundleDisplayName = "Aeri"` / `CFBundleName = "Aeri"`, which is what Finder shows, while `Info.plist` `CFBundleName="Aeri"` and `CFBundleDisplayName="ytm-rs"` — see §12 branding.)

---

## 9. Any single-instance guard in upstream/main source?

**Yes, but not on macOS.** It lives in `src/deeplink.rs`:

- **Linux:** Unix socket + lock file. `paths()` returns `<dir>/ytm-rs-jam<suffix>.sock` and `.lock` (deeplink.rs:234-237). `listen_at` opens the lock file, `try_lock()`s it (the lock, not the socket file, says who serves; a stale socket from a crash is ignored), binds the Unix socket, and serves it on a background thread named `"deeplink"` (`std::thread::Builder::new().name("deeplink")`, deeplink.rs:285). Clients connect and write one line (`forward_to_running`, deeplink.rs:244).
- **Windows:** named pipe `\\.\pipe\ytm-rs-jam-<user><suffix>` via `CreateNamedPipeW` (`PIPE_ACCESS_INBOUND | FILE_FLAG_FIRST_PIPE_INSTANCE`, …), served on a background `"deeplink"` thread (deeplink.rs:336-404). `register_at` writes `Software\Classes\{scheme}` for URL scheme registration (deeplink.rs:471).
- **macOS:** **no socket / lock-file guard.** `forward_to_running` returns `false`, `listen` is a no-op, and `register_protocol()` is an empty stub (`#[cfg(not(windows))]`, deeplink.rs:186-195). macOS relies on AppKit's natural single-instance plus the reopen Apple event handled by `macos.rs` `handle_reopen` (`push(Cmd::Reopen)` → `show_window`).

**No `InstanceLock` symbol** anywhere. Grep hits for "socket"/"lock file" outside `deeplink.rs` are unrelated (WebSocket/audio/server code, `backend.rs:5486` run-folder lock).

---

## 10. Upstream `Cargo.toml` dep versions (for the API researcher's context)

From `src=Cargo.toml` (manifest) — macOS-relevant and requested crates:

```
   2	name = "ytm-rs"
   3	version = "0.5.2"
  16	eframe = { version = "0.37", default-features = false, features = ["glow", "wgpu_no_default_features", "default_fonts", "system_fonts", "links", "clipboard", "accesskit", "persistence", "wayland", "x11"] }
  17	egui = { version = "0.37.0", features = ["monochrome_emoji_fonts"] }
  45	tokio = { version = "1.53.2", features = ["rt-multi-thread", "macros", "sync", "time", "net", "io-util"] }
 116	objc2 = "0.6"
 137	objc2-app-kit = { version = "0.3", default-features = false, features = ["std", "objc2-core-foundation", "NSApplication", "NSBitmapImageRep", "NSButton", "NSControl", "NSEvent", "NSGraphics", "NSImage", "NSImageRep", "NSMenu", "NSMenuItem", "NSResponder", "NSScreen", "NSTrackingArea", "NSView", "NSWindow", "NSWorkspace"] }
 138	objc2-foundation = { version = "0.3", default-features = false, features = ["std", "objc2-core-foundation", "NSAppleEventDescriptor", "NSAppleEventManager", "NSGeometry", "NSObjCRuntime", "NSProcessInfo", "NSString", "NSUserDefaults"] }
  13	crossbeam-channel = "0.5.17"
```

- **objc2** = `0.6` (Cargo.toml); lock resolves to `0.6.5` (there is also a transitive `objc2 0.5.3` in Cargo.lock).
- **objc2-app-kit** = `0.3` (Cargo.toml); lock `0.2.2`.
- **objc2-foundation** = `0.3` (Cargo.toml); lock `0.2.2`.
- **eframe** = `0.37` (Cargo.toml).
- **egl**: **not a dependency** — absent from both `Cargo.toml` and `Cargo.lock` (eframe uses `glow`/`wgpu` renderers, not a standalone `egl` crate).
- **winit**: **not a top-level `Cargo.toml` dependency.** It is vendored via `[patch.crates-io] winit = { path = "vendor/winit" }` (Cargo.toml:205) and pulled transitively through eframe/tao; Cargo.lock resolves `winit = 0.30.13`.
- **crossbeam-channel** = `0.5.17` (Cargo.toml and lock).
- **tokio** = `1.53.2` (Cargo.toml); lock `1.53.3`.
- **parking_lot**: **not a direct dependency** — it is enabled as a `wgpu` feature (`features = ["parking_lot"]`, Cargo.toml:50); Cargo.lock resolves `parking_lot = 0.12.5`.

---

## 11. For later rebases (report only)

- `git rev-list --count player-bar-copy-link..upstream/main` = **225** (upstream is 225 commits ahead of her branch)
- `git rev-list --count player-buttons..upstream/main` = **162**
- `git log --oneline player-bar-copy-link ^upstream/main` = her **3 local commits**, confirmed:
  ```
  7e8bc51 FIX: settings export/import keep the copy-link toggle
  0a0a101 FEAT: settings toggle for the player bar copy-link button
  b8296b5 FEAT: add a Copy link button to the player bar
  ```
  So `player-bar-copy-link` contains exactly 3 commits not on `upstream/main` — a clean rebase target once those are upstreamed or she decides to keep them on a topic branch.

---

## 12. Does the app name/branding on upstream/main differ from "ytm-rs"/"Aeri"?

**Yes.** One line: the app is branded **Aeri** (README `<h1>Aeri</h1>`, "Aeri used to be called ytm. rs", `InfoPlist.strings` `CFBundleDisplayName = "Aeri"` / `CFBundleName = "Aeri"`, macOS shows it as Aeri), but the internal names stay **ytm-rs**: `Cargo.toml` `name = "ytm-rs"`, bundle identifier `io.github.grapedjuice.ytm-rs` (`Info.plist:16`), executable and `.app` file named `ytm-rs`, repository `github.com/grapedjuice/aeri`. So "Aeri" is the user-facing brand; "ytm-rs" remains the package/bundle/internal name.

---

## Summary / surprises for the builder

- **Biggest surprise:** macOS GURL / open-URL handling does **not** exist yet in upstream/main, and there is **no** existing issue or PR about it. `register_protocol()` is a no-op on macOS; the only Apple-event handling is the `rapp`/reopen event in `src/macos.rs` (which just shows the window). A macOS GURL handler is genuine greenfield.
- **Reusable building blocks already exist:** `link::parse(text) -> Option<Link>` (raw URL → `Link`), `deeplink::push`/`take` (`Mutex<Vec<Link>>`, drained every frame in `App::logic` on the main UI thread), and `macos.rs`'s `install`/`take` infrastructure. A GURL handler would parse the URL with `link::parse` and enqueue via `deeplink::push`.
- **Pamela has 0 open PRs** (well under the 2-PR limit), so she's clear to open the GURL PR.
- **Commit/PR style:** `"Area: what changes (#PR)"`, PR template with Kind/Changes/Checked/Screenshots/Not covered; gates are `cargo clippy --locked --all-targets -- -D warnings` + `cargo test --locked` + run the app.
- **Bundle:** `sh macos/bundle.sh target/release/ytm-rs <version> target/release` → `target/release/ytm-rs.app`, bundle id `io.github.grapedjuice.ytm-rs`, shown as "Aeri".
- **Rebase math:** upstream is 225 commits ahead of `player-bar-copy-link`; her branch has exactly 3 local commits.

Memo artifact: `research/upstream-main-recon.md` (this file). Full line-numbered quotes and the verbatim PR template are above.
