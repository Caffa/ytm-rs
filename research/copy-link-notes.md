# Research Notes for Adding Copy Link Song-Menu Item

## 1. Song-menu construction & action wiring
- **Song-menu construction**: Defined in `src/ui/widgets.rs`:
  - `pub fn song_menu(ui: &mut Ui, t: &Track, album: Option<&str>, liked: bool, remove: Option<&PlaylistRemove>, queued: Option<usize>, acts: &mut Vec<Action>)` (line 1754)
  - Helper `pub fn song_actions(ui: &mut Ui, t: &Track, album: Option<&str>, liked: bool, remove: Option<&PlaylistRemove>, queued: Option<usize>, acts: &mut Vec<Action>)` (line 1760) builds the actual menu items.
- **Now playing song menu**: Built in `src/ui/shell.rs` function `bar_song_menu(app: &mut App, ui: &mut Ui, t: &Track, liked: bool, remove: Option<&widgets::PlaylistRemove>)` (line 2900) which calls `widgets::song_menu`.
- **Song-row right-click handling**: In `src/ui/widgets.rs` function `track_row_with_artist_links(ui: &mut Ui, t: &Track, o: &RowOpts, video_id: Option<&str>, acts: &mut Vec<Action>)` (line 2354). The context menu is attached via:
  - `context_popup(&resp).close_behavior(egui::PopupCloseBehavior::CloseOnClickOutside).show(|ui| song_menu(ui, t, None, o.liked, o.remove.as_ref(), o.queue_remove, acts));` (line 2614)
  - Additionally, a "more" button (three dots) opens the same menu via `menu_popup(&more)...` (line 2607).
- **Shared menu builder**: Yes, the queue rows and now playing menu both use `widgets::song_menu` (via `song_actions`) for the core song menu items. The now playing menu adds a sleep timer row afterward (see `bar_song_menu`).

## 2. Clipboard precedent
- **Primary mechanism**: 
  - Action::Share sets `app.share_pending = Some(share_url(...))` in `src/ui/actions.rs` line 356.
  - In `src/ui/mod.rs` line 2877: `if let Some(url) = self.share_pending.take() { ctx.copy_text(url); }` copies to clipboard using egui's `ctx.copy_text` (enabled via eframe's "clipboard" feature).
  - User feedback: Toast `crate::tr!("status-link-copied")` is shown immediately after setting `share_pending` (line 357 in actions.rs).
- **Other direct clipboard writes** (all use `ui.ctx().copy_text(text)`):
  - `src/ui/pages.rs` line 5024: copies version string (toasts "settings-version-copied").
  - `src/ui/dialogs.rs` line 747: copies invite link (toasts "dialog-invite-copied").
  - `src/ui/karaoke.rs` lines 1514, 1518: copies lyric lines or full lyrics (no toast visible in snippets).
  - `src/ui/transfer.rs` line 1683: copies transfer list text (toasts "transfer-list-copied").
  - `src/ui/jam.rs` lines 1127, 1132: uses `share_pending` for jam link and jam code (toasts "status-link-copied" and "jam-code-copied").
- **Dependencies**: 
  - `Cargo.toml` shows `eframe = { version = "0.37", features = [..., "clipboard", ...] }` (line 16). No separate clipboard crate; uses egui's clipboard integration.
- **Relevant API call**: `ctx.copy_text(url);` (egui Context method).

## 3. Canonical URL helper
- **Function signature**: `fn share_url(target: &Target, plain: bool) -> String` in `src/ui/actions.rs` line 1040.
- **Song ID field**: `Track.id` (line 1043: `format!("https://{host}/watch?v={}", t.id)`).
- **URL-encoding helpers**: None; the ID is interpolated directly. YouTube video IDs are alphanumeric plus `-` and `_`, which are safe in URL query parameters without encoding (though not strictly percent-encoded).
- **User-uploaded songs**: `Track.id` is a required `String` (see `src/model.rs` line 60). Uploaded songs are identified via `ytm::upload_entity(&t.id)` or artist/album IDs; they still possess a video ID.

## 4. Command palette song actions
- **Location**: `src/ui/palette.rs` defines the command palette (Ctrl+K).
- **Entry structure**: Song actions are tuples `(Act, &'static str, char)` built by `fn song_acts(t: &Track, logged_in: bool, disliked: bool, file: SongFile) -> Vec<(Act, &'static str, char)>` (line 113).
- **CopyLink entry**: Already present at line 119: `out.push((Act::CopyLink, crate::tr!("ui-copy-link"), icon::LINK));`
- **Cost to add new song action**: Approximately 3 lines:
  1. Add enum variant to `Act` (if missing).
  2. Add line in `song_acts` (push to vector).
  3. Add match arm in `fn song_action(act: Act, t: Track, logged_in: bool, disliked: bool, file: SongFile) -> Option<Action>` (line 140).
  Since `Act::CopyLink` already exists (line 74), adding a similar entry would cost 2 lines (song_acts + song_action).

## 5. Locale key conventions
- **File**: `locales/en-US/interface.ftl` holds the string for `ui-copy-link`.
- **Existing key**: `ui-copy-link = Copy link` (line 101).
- **tr! call site**: Used as `crate::tr!("ui-copy-link")` (e.g., `src/ui/widgets.rs` line 1796).
- **New key recommendation**: Use the exact same key `ui-copy-link` (already defined) to maintain consistency.

## 6. Test placement
- **Style**: Unit tests are same-file `#[cfg(test)]` modules and `#[test]` functions (no separate `tests/` directory).
- **Example URL/link parsing test**: See `src/link.rs` for comprehensive tests of YouTube link parsing, e.g.:
  - `[test] fn a_song_keeps_the_playlist_its_link_names_but_not_a_radio() { ... }` (line 146)
  - Uses helper `fn song_link(id: &str, list: Option<&str>) -> Option<Link>` (line 125) to assert expected `Link::Song` variants.

## 7. Build/test/run on macOS
- **Building from source** (per README):
  - Install Xcode command line tools: `xcode-select --install`
  - Build: `cargo build --release`
  - Wrap in app bundle: `sh macos/bundle.sh target/release/ytm-rs "$(grep -m1 '^version' Cargo.toml | cut -d'"' -f2)" target/release`
  - Result: `target/release/ytm-rs.app`
- **Testing**: 
  - `cargo test --locked` (as used in `.github/workflows/tests.yml` line 59)
  - `cargo clippy --locked --all-targets -- -D warnings` (line 69)
- **Running**: `cargo run` suffices to try the app in debug mode.
- **Expected build time**: Not specified; typical release build on Apple Silicon takes a few minutes.
- **macOS-specific**: 
  - Bundle step required for distribution.
  - Workflows indicate tests run on `macos-latest` (Apple silicon) with Intel builds only in release job.

## 8. Repo style
- **Recent commit titles (6 examples)**:
  1. `d3fdab8 0.5.0`
  2. `a661f67 Lyrics: fetch lyrics from lyrics.aerimusic.app (#1209)`
  3. `25cd690 Listen together: connect to jam.aerimusic.app (#1210)`
  4. `f62e58b README: the theme marketplace, Sing, the command palette and other new features`
  5. `aab3301 Sources: play DASH FLAC, wait out busy sources, test a source, and switch to a slow source mid-song (#1207)`
  6. `f82d2dc Lyrics: instrumental dots blur with upcoming lines (#1196)`
- **Style**: `"Area: description"` (area first, then colon and change description). Often includes PR reference in parentheses.
- **Similar title for our change**: `Song menu: add copy link action` (or `Now playing: add copy link to song menu`).
- **Upstream issue/PR search**: Using `gh auth status` confirms authentication; searches for open issues/PRs with "copy link" returned no relevant results (e.g., `gh issue list --search "copy link"` and `gh pr list --search "copy link"` showed unrelated items). No open issue/PR specifically requesting copy-song-link found.
- **Pull request template**: `.github/pull_request_template.md` exists. Section headings:
  - `### Kind`
  - `### Changes`
  - `### Checked`
  - `### Screenshots`
  - `### Not covered`
