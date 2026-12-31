# GURL (kAEGetURL) Apple-event handler research — Aeri / ytm-rs macOS

**Context (read-only, not re-researched):** Finicky launches via one-shot `open -a /Applications/ytm-rs.app <url>`; the URL reaches Aeri as a Launch Services `GURL`/`kAEGetURL` Apple event, never as argv (see `research/finicky-url-launch-mechanism.md` and `research/aeri-youtube-url-flicker.md`). `src/macos.rs` already registers an `NSAppleEventManager` handler for class `aevt`/ID `rapp` (reopen) — lines 44-75 — and mirrors it is the model. `deeplink.rs` `push(link)` (deeplink.rs:111) and `link::parse(text) -> Option<Link>` (link.rs:28) already exist and are `pub`, so they're callable from `macos.rs`. App: eframe 0.37 / egui 0.37 / objc2 0.6 / objc2-app-kit 0.3 / objc2-foundation 0.3 (Cargo.toml:127-129). Current branch: `player-bar-copy-link`. No prior `research/` coverage of GURL in the ytm-rs repo (only `start-radio-recon.md`, `copy-link-notes.md`).

---

## Q1 — Exact Rust pattern (objc2 API names + signatures + message form)

### Where the APIs live
Both `NSAppleEventManager` and `NSAppleEventDescriptor` are in **`objc2-foundation`** (not `objc2-app-kit`), gated on features `NSAppleEventManager` / `NSAppleEventDescriptor`. The app already enables both (Cargo.toml:129), and `src/macos.rs:13` imports them from `objc2_foundation`:

```rust
use objc2_foundation::{NSAppleEventDescriptor, NSAppleEventManager, ...};
```

docs.rs `objc2-foundation` 0.3.2 (Apple target) confirms:
- `NSAppleEventManager::sharedAppleEventManager() -> Retained<NSAppleEventManager>`
- `pub unsafe fn setEventHandler_andSelector_forEventClass_andEventID(&self, handler: &AnyObject, handle_event_selector: Sel, event_class: AEEventClass, event_id: AEEventID)` — **Apple + crate feature `objc2-core-services` only**
- `pub fn removeEventHandlerForEventClass_andEventID(&self, event_class: AEEventClass, event_id: AEEventID)` — same gating
- `NSAppleEventDescriptor::paramDescriptorForKeyword(&self, keyword: AEKeyword) -> Option<Retained<NSAppleEventDescriptor>>` — `objc2-core-services` only
- `NSAppleEventDescriptor::numberOfItems(&self) -> NSInteger` — not core-services gated
- `NSAppleEventDescriptor::descriptorAtIndex(&self, index: NSInteger) -> Option<Retained<NSAppleEventDescriptor>>` — not core-services gated
- `NSAppleEventDescriptor::stringValue(&self) -> Option<Retained<NSString>>` — `NSString` feature (enabled)

### What the app actually uses (rapp, the model to mirror)
Because `objc2-core-services` is NOT enabled (Cargo.toml:129 has `objc2-core-foundation`, not `objc2-core-services`), the existing code avoids the typed wrappers and uses raw `msg_send`, hardcoding the four-char codes as u32 (macos.rs:44-125):

```rust
const CORE_EVENT_CLASS: u32 = u32::from_be_bytes(*b"aevt");   // kCoreEventClass
const REOPEN_APPLICATION: u32 = u32::from_be_bytes(*b"rapp"); // kAEReopenApplication

#[unsafe(method(handleReopen:withReplyEvent:))]
fn handle_reopen(&self, _event: &NSAppleEventDescriptor, _reply: &NSAppleEventDescriptor) {
    push(Cmd::Reopen);
}

// registration (macos.rs:116-125):
let manager = NSAppleEventManager::sharedAppleEventManager();
let _: () = unsafe {
    msg_send![
        &manager,
        setEventHandler: target_obj,
        andSelector: sel!(handleReopen:withReplyEvent:),
        forEventClass: CORE_EVENT_CLASS,
        andEventID: REOPEN_APPLICATION
    ]
};
std::mem::forget(target);  // target lives as long as the app
```

The selector signature Apple requires (Apple `NSAppleEventManager` docs): `- (void)handleEvent:(NSAppleEventDescriptor *)event withReplyEvent:(NSAppleEventDescriptor *)replyEvent;`. In objc2 that's `#[unsafe(method(handleReopen:withReplyEvent:))] fn (&self, _event: &NSAppleEventDescriptor, _reply: &NSAppleEventDescriptor)`.

### GURL mirror (the handler to add)
`GURL`/`kAEGetURL` is in the **Internet** event class (`kInternetEventClass`), NOT `kCoreEventClass`/`aevt` like `rapp`. All Apple/Swift/ObjC sources register `forEventClass: kInternetEventClass, andEventID: kAEGetURL` (CSS-Tricks, Google Sign-In macOS docs, SO#16206671, SO#24080210, PyObjC). So:

```rust
// NOTE on case: Apple's pepas guide lists kAEInternetSuite = 'gurl' (lowercase),
// but the working PyObjC example explicitly warns the headers are wrong and uses
// b"GURL" (uppercase) for the class, calling it "GURL/GURL". Use uppercase as the
// primary; if the handler never fires at runtime, try lowercase *b"gurl".
const INTERNET_EVENT_CLASS: u32 = u32::from_be_bytes(*b"GURL"); // kInternetEventClass
const GET_URL: u32            = u32::from_be_bytes(*b"GURL");   // kAEGetURL

#[unsafe(method(handleGetURL:withReplyEvent:))]
fn handle_get_url(&self, event: &NSAppleEventDescriptor, _reply: &NSAppleEventDescriptor) {
    // extract URL(s), parse, push to deeplink queue — never panic (see Q8)
}

let manager = NSAppleEventManager::sharedAppleEventManager();
let _: () = unsafe {
    msg_send![
        &manager,
        setEventHandler: target_obj,
        andSelector: sel!(handleGetURL:withReplyEvent:),
        forEventClass: INTERNET_EVENT_CLASS,
        andEventID: GET_URL
    ]
};
```

`msg_send` equivalent of the handler invocation (runtime calls it; objc2 `#[unsafe(method(...))]` generates the binding): `msg_send![target_obj, handleGetURL:withReplyEvent:, event, reply]`.

### Extracting multiple direct-object URLs
Apple: a GURL event's direct object is the URL (Chromium `process_singleton_mac.mm`: "A GURL event's direct object is the URL as a descriptor with type TEXT"). Extraction via the direct-object keyword `keyDirectObject` = `'----'`:

```rust
// direct object (may be a single string or a list of strings)
let direct = event.paramDescriptorForKeyword(keyDirectObject); // needs objc2-core-services typed wrapper
// (without core-services, send `paramDescriptorForKeyword:` via raw msg_send with keyword '----')
```

Then:
- If `direct` is a single text descriptor: `direct.stringValue()` → the URL.
- If it's a list (descriptor type `typeAEList` / 'list'): `direct.numberOfItems()` → count; loop `direct.descriptorAtIndex(i)` for `i in 0..count`; `stringValue()` on each.
- `stringValue()` returns `Option<Retained<NSString>>`; convert to `&str`/`String` and `link::parse()`. If the direct object isn't text, coerce with `coerceToDescriptorType` (core-services gated) or read `.data()`/bytes.

### Which crate exposes what (Q2 folded in here)
- `NSAppleEventManager`, `NSAppleEventDescriptor`: `objc2-foundation` 0.3.x (app has it, features enabled). **Not** re-exported by `objc2-app-kit` in a way the app relies on; the app imports from `objc2_foundation`.
- Typed wrappers (`setEventHandler_andSelector_forEventClass_andEventID`, `paramDescriptorForKeyword`, `eventClass`, `eventID`) require the `objc2-core-services` feature on `objc2-foundation` (pulls the `objc2-core-services` crate). The app does **not** enable it; existing code uses raw `msg_send`. No new dependency or version bump is required either way — enabling a feature flag is not a new dep or bump.

---

## Q2 — Crate versions / options

| Symbol | Ships in | Feature-gated? | App already has it? |
|---|---|---|---|
| `NSAppleEventManager` | `objc2-foundation` 0.3 | `NSAppleEventManager` | Yes (Cargo.toml:129) |
| `NSAppleEventDescriptor` | `objc2-foundation` 0.3 | `NSAppleEventDescriptor` | Yes (Cargo.toml:129) |
| `setEventHandler_andSelector_forEventClass_andEventID` | `objc2-foundation` 0.3 | `objc2-core-services` | **No** (raw msg_send used instead) |
| `paramDescriptorForKeyword` / `eventClass` / `eventID` | `objc2-foundation` 0.3 | `objc2-core-services` | **No** |

Options if the app lacked it: (a) bump `objc2-foundation`/`objc2-app-kit` — unnecessary, app is on 0.3; (b) declare a new `objc2-core-services` dependency — unnecessary; (c) raw `msg_send` — what the app already does for `rapp`, zero `Cargo.toml` change.

**Recommendation: no new dependencies, no version bumps.** Mirror `rapp` exactly: raw `msg_send` for registration and for `paramDescriptorForKeyword:`. If you want typed wrappers, add `"objc2-core-services"` to the `objc2-foundation` feature list (one line, not a new dep).

---

## Q3 — Delivery semantics (thread, early delivery, ordering)

- **Thread:** `NSAppleEventManager` dispatches Apple events on the **main thread / main run loop**. The handler selector is invoked on the main thread (same as `rapp`). `push()` into `PENDING`/`WAKE` (macos.rs:31-36) is main-thread-safe and wakes the egui context.
- **Early delivery (before registration): events are LOST, not queued.** SO#16206671: "if the app is not yet running the same link will launch the app, but the handler will not be invoked — which makes sense since the handler had not yet been bound to the event." There is no replay of pre-registration events. So register **as early as possible** — `applicationWillFinishLaunching` (cadcraft pattern) or at least `applicationDidFinishLaunching`, before the run loop processes events. The existing `install()` runs inside eframe's `run_native` closure (main.rs:332), after window/GPU setup: covers the **running-instance** case (the Finicky scenario), but a **fresh-launch** `open -a` may deliver GURL before `install()` runs → missed unless registered earlier.
- **Ordering:** `oapp` (open application, at launch), `rapp` (reopen, Dock icon clicked while running), `GURL` (URL delivered) are independent `(class, id)` pairs in the same `aevt`-era dispatch table but different classes/IDs. `rapp` is `aevt`/`rapp`; `GURL` is `kInternetEventClass`/`kAEGetURL`. Registering one does not affect the other.

---

## Q4 — `open -a <explicit .app path> <url>` routing semantics

- **Target bundle at that path IS running:** LaunchServices activates the **running instance at that path** and delivers the `GURL` to it; it does **not** spawn a new instance. Verified in WORKING.md §2: "with Aeri already running, `open -a ...` starts **no new process** and the URL is silently dropped."
- **ANOTHER app with the SAME bundle id (`io.github.grapedjuice.ytm-rs`) is also running:** **Yes, this is a real redirect hazard.** macOS keys app identity by **bundle ID, not by path or filename** (MacDupl "How to Duplicate an App"; lapcatsoftware.com deep dive; agent-device PR#3889: "`open -b` opens the copy LaunchServices resolves the bundle id to... several builds of one bundle at different paths... that can be a stale build"). So `open -a <dev-build-path> <url>` can route the `GURL` to the **already-running same-id instance** (e.g. the installed `/Applications/ytm-rs.app`) instead of the dev build you launched. This is exactly why Q5's unique-bundle-id verification is required.
- Implication: for dev verification, the dev `.app` must have a **temporary unique `CFBundleIdentifier`** so `open -a <dev.app>` targets only the dev instance.

---

## Q5 — Verification trick (unique bundle id on the built dev bundle)

Safe and provable: build the dev `.app`, rewrite its built `Info.plist` `CFBundleIdentifier` to a temp unique id (e.g. `local.dev.ytmrs.test`), ad-hoc re-sign, force LaunchServices re-registration, then `open -a <dev.app> <url>`. Exact command sequence:

```bash
# 1. Build the release binary
cargo build --release

# 2. Bundle into a .app (produces target/release/ytm-rs.app)
macos/bundle.sh target/release/ytm-rs 0.5.2 target/release

# 3. Give the built bundle a temp unique bundle id
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier local.dev.ytmrs.test" \
    target/release/ytm-rs.app/Contents/Info.plist

# 4. Ad-hoc re-sign (changing CFBundleIdentifier invalidates the original signature)
codesign --force --deep -s - target/release/ytm-rs.app

# 5. Strip quarantine (a fresh/copied bundle may carry com.apple.quarantine)
xattr -cr target/release/ytm-rs.app

# 6. Gatekeeper sanity (ad-hoc signed, self-run — should be accepted)
spctl --assess -v -t exec target/release/ytm-rs.app

# 7. Force LaunchServices to re-register the bundle at the dev path (clears stale cache)
/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f target/release/ytm-rs.app

# 8. (optional) confirm the new id is registered at the dev path
lsregister | grep local.dev.ytmrs.test   # or lsregister -dump | grep

# 9. Test — should hit ONLY the dev instance (not the running /Applications copy)
open -a target/release/ytm-rs.app 'https://music.youtube.com/watch?v=XdOJGVe1G94'
```

**Gotchas:**
- **LaunchServices cache:** without `lsregister -f` (or a reboot), LaunchServices may still map the old bundle id at the old path. `lsregister -f` forces re-registration.
- **Quarantine:** a newly built/copied `.app` often carries `com.apple.quarantine`; `xattr -cr` strips it so the app can launch and receive events.
- **Ad-hoc signing invalidates the original signature** → must re-sign after editing `Info.plist`. `codesign --force --deep -s -` is sufficient for local dev; Gatekeeper won't block an ad-hoc-signed app you run yourself.
- **Changing `CFBundleIdentifier` makes LaunchServices treat it as a different app** — that's the point (avoids redirect to the installed same-id instance). Do NOT use the installed app's real bundle id for the dev build.
- The bundle must remain a proper `.app` (Contents/Info.plist + MacOS executable) for LaunchServices/kAEGetURL routing.
- Don't kill the running installed instance while iterating; on-disk replacement of the dev bundle is safe.

---

## Q6 — eframe/winit conflicts and registration timing

- **winit does NOT register any `NSAppleEventManager`/`kAEGetURL` handler.** Grep of `vendor/winit/src/platform_impl/macos/` (and the whole `platform_impl/`) for `NSAppleEventManager`, `kAEGetURL`, `kInternetEventClass`, `keyDirectObject`, `setEventHandler`, `application:openURLs` returned **nothing**. eframe wraps winit/tao and does not register Apple-event handlers either.
- **No conflict** with manually registering via the shared `NSAppleEventManager`: `NSAppleEventManager` dispatches independently of the `NSApplicationDelegate` methods. winit/tao owns the delegate and handles `application:openURLs:` (a *separate* path from the `GURL` Apple event — see tauri-apps/tao#1235 and tauri-apps/tauri#323). Per tauri#323, registering the `NSAppleEventManager` handler suppresses the delegate's `getURLs` method (they're mutually exclusive for the same URLs) but they do not crash or conflict.
- **Timing:** register after `NSApp` exists, **before the run loop starts processing** — ideally `applicationWillFinishLaunching` / `applicationDidFinishLaunching`, not after. The existing `install()` runs inside eframe's `run_native` closure at main.rs:332 (after window/GPU setup): fine for the running-instance case; for fresh-launch `GURL` coverage, register earlier (e.g. at `NSApplicationWillFinishLaunchingNotification`, as cadcraft does) or ensure `install()` runs before run-loop event processing.

---

## Q7 — Real-world Rust implementations to crib from

**1. storytold/cadcraft — closest Rust/objc2 prior art (queue + waker + early registration).**
Issue #158, comment by CasteSim (2026-11-10), patch against v0.19.0: a ~120-line `crates/macos-open` crate using objc2 0.6 / objc2-foundation 0.3 / objc2-app-kit 0.3 (all already in CADCraft's `Cargo.lock`, like ytm-rs). Registers an `NSAppleEventManager` handler for `kCoreEventClass`/`kAEOpenDocuments` at `NSApplicationWillFinishLaunchingNotification` "so it replaces Cocoa's default handler before Finder's launch event arrives. Paths go into a queue that is drained at creation and on every frame... A waker (`ctx.request_repaint()`) wakes an idle window when files arrive while running." Does **not** touch winit's `WinitApplicationDelegate`. This is the direct template to mirror for GURL (queue → `deeplink::push`, waker → existing `wake`).

URL: https://github.com/storytold/cadcraft/issues/158#issuecomment-6781035170 (and the parent issue https://github.com/storytold/cadcraft/issues/158)

**2. Tauri (tauri-apps/tauri) deep-link — historical `NSAppleEventManager` GURL handler.**
tauri-apps/tauri#323: "The way the plugin gathers the URLs is through registering a handler on `NSAppleEventManager`. This is the OLD way... the new way is to use `application:getURLs` [via tao]... once you register the event handler (the old way) the method on the delegate (the new way) will not be called anymore." Confirms `NSAppleEventManager` is the established macOS deep-link mechanism and that it's independent of the delegate path.

URL: https://github.com/tauri-apps/tauri/issues/323

**Supporting ObjC/Swift reference (the canonical `keyDirectObject` extraction):**
- SO#16206671 `getURL:withReplyEvent:`: `[[[event paramDescriptorForKeyword:keyDirectObject] stringValue] writeToFile:...]`
- Google Sign-In macOS (developers.google.com): registration in `applicationDidFinishLaunching`, `forEventClass: kInternetEventClass, andEventID: kAEGetURL`.

---

## Q8 — Failure modes to log-gracefully (never-panic is firm)

- **Unparseable URL:** `link::parse(text) -> Option<Link>` returns `None` for junk. Guard: `if let Some(link) = link::parse(url) { deeplink::push(link); } else { log::warn!(...) }`. Never `unwrap`/`panic` on a bad URL.
- **Multiple URLs in one event:** if the direct object is a descriptor list, iterate `0..numberOfItems()`, `descriptorAtIndex(i)`, `stringValue()` each. Parse and push each independently; if one fails, log and continue with the rest — don't abort the whole event.
- **Non-text direct object / missing keyword:** `paramDescriptorForKeyword`/`stringValue()` return `Option`; handle `None` (log, ignore). Coerce to text only if you enable `objc2-core-services` (`coerceToDescriptorType`); otherwise read `.data()`/bytes or skip.
- **Handler invoked during/after shutdown:** the handler target is leaked for the process lifetime (`std::mem::forget(target)`, same as `rapp`), so it won't be freed while the app runs. If registration is torn down, use `removeEventHandlerForEventClass_andEventID`. Don't access app state that may be dropped at teardown; guard with a flag or check `NSApp` is still running.
- **Reply event:** `GURL` typically needs no reply; the `_reply` parameter is unused. Don't dereference it unsafely.
- **Never panic:** the handler runs on the main thread under the Apple Event Manager; a panic would crash the app. Use `if let`/`match`/`log::warn` throughout, no `unwrap`/`expect`/`panic!`. (The release profile already uses `panic = "unwind` so a library/parser panic fails that request, not the app — but the handler itself must not panic.)

---

## Recommended implementation sketch (mirrors `rapp`)

Add to `src/macos.rs` (zero `Cargo.toml` change; raw `msg_send`):

```rust
// New constants (Internet event class, not 'aevt' — GURL is kInternetEventClass/kAEGetURL)
const INTERNET_EVENT_CLASS: u32 = u32::from_be_bytes(*b"GURL");   // verify at runtime; fallback *b"gurl"
const GET_URL: u32            = u32::from_be_bytes(*b"GURL");

#[unsafe(method(handleGetURL:withReplyEvent:))]
fn handle_get_url(&self, event: &NSAppleEventDescriptor, _reply: &NSAppleEventDescriptor) {
    let SCHEME_KEYWORD: u32 = u32::from_be_bytes(*b"----"); // keyDirectObject
    let Some(direct) = unsafe { msg_send![event, paramDescriptorForKeyword: SCHEME_KEYWORD] } else {
        log::warn!("gurl: no direct object");
        return;
    };
    let mut urls: Vec<String> = Vec::new();
    // A GURL direct object is usually one text descriptor, but defensively handle a list.
    if /* direct is a list */ false {  // detect via descriptorType if core-services enabled
        for i in 0..direct.numberOfItems() {
            let Some(item) = direct.descriptorAtIndex(i) else { continue };
            let Some(s) = item.stringValue() else { continue };
            urls.push(s.to_string()); // NSString -> String via objc2 helpers
        }
    } else {
        if let Some(s) = direct.stringValue() {
            urls.push(s.to_string());
        }
    }
    for url in urls {
        if let Some(link) = link::parse(&url) {
            deeplink::push(link);
        } else {
            log::warn!("gurl: unparseable url {url}");
        }
    }
}

// In install(), after the rapp registration:
let manager = NSAppleEventManager::sharedAppleEventManager();
let _: () = unsafe {
    msg_send![
        &manager,
        setEventHandler: target_obj,
        andSelector: sel!(handleGetURL:withReplyEvent:),
        forEventClass: INTERNET_EVENT_CLASS,
        andEventID: GET_URL
    ]
};
```

Notes:
- `link::parse` (link.rs:28) and `deeplink::push` (deeplink.rs:111) are already `pub` — callable from `macos.rs` with no visibility change.
- The `target` object already handles `rapp` on the same instance; add the `GURL` method to the same `define_class!` `Target` (or a second class). `std::mem::forget(target)` keeps it alive.
- For **fresh-launch** coverage, register earlier than `install()` (main.rs:332) — e.g. hook `NSApplicationWillFinishLaunchingNotification` like cadcraft — because pre-registration `GURL` events are lost (Q3). `install()` suffices for the running-instance Finicky case.
- Build: `cargo build --release` → `macos/bundle.sh ...`. Verify per Q5 with a unique temp bundle id so `open -a <dev.app>` doesn't redirect to the installed same-id instance (Q4).

Sources: docs.rs `objc2-foundation` 0.3.2 (`NSAppleEventManager`, `NSAppleEventDescriptor`); existing `src/macos.rs` (rapp pattern, main.rs:332 install call site); `research/finicky-url-launch-mechanism.md`, `research/aeri-youtube-url-flicker.md`, `Finicky-Aeri-URLs/WORKING.md`; Apple `NSAppleEventManager` docs; SO#16206671, SO#24080210, CSS-Tricks, Google Sign-In macOS docs, PyObjC PyDocURLProtocol, Chromium `process_singleton_mac.mm`; storytold/cadcraft#158 (CasteSim comment); tauri-apps/tauri#323; MacDupl + lapcatsoftware (bundle-id identity); agent-device PR#3889 (open -a redirect).
