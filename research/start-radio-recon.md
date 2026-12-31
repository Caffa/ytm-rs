# Recon: "Start radio" next to the like button (player bar, queue, playlist rows)

Date: 2026-12-25 · branch `player-bar-copy-link` @ 7e8bc51 (HEAD = copy-link PR #1218 work)

## Headline

**The whole radio feature already exists end-to-end.** `Action::Radio(Track)` / `Action::Mix(Track, String)`
are implemented and reachable from the song context menu, the command palette, and collection header pills.
A "Start radio" button next to the like button is purely a **new UI surface** that pushes an existing action.
The exact sibling to copy is the Copy link player-bar button added in commits `b8296b5` + `0a0a101` + `7e8bc51`
(upstream PR #1218, still open).

**Framework correction: this is NOT a TUI.** It is a native GUI app: egui 0.37 / eframe 0.37
(Cargo.toml:16-19). Mouse clicks, hover tooltips, right-click context menus and keyboard focus are all
first-class. There is no ratatui/crossterm anywhere.

## 1. Where the like button lives

### (a) Song rows — shared renderer (queue, playlist page, library, related, …)
- `src/ui/widgets.rs:2350` `pub fn track_row(...)` → `:2354` `track_row_with_artist_links(...)` — every song row.
- **Like icon in a row: `src/ui/widgets.rs:2540-2580`** — heart slot at `:2546-2549` (`Rect::splat(26)`, `like_gesture`
  + `unlike_heart` `:2564`), click pushes `Action::RemoveLike` / `Action::Like(t, true)` `:2573-2579`. Dislike icon same slot.
- Row's per-song menu ("more" dots `:2601-2612` + right-click `:2613-2614`) → `song_menu` (`:1754-1757`) →
  `song_actions` (`:1760-1817`, like/dislike first) → `song_actions_rest` (`:1896-1940`) — **"Start radio" is already here at `:1915-1917`**
  (`menu_action(ui, Some(icon::RADIO), tr!("player-start-radio")) → Action::Radio(t)`).
- Queue view: `src/ui/shell.rs:3207` `pub fn queue_list(...)` renders rows at `:3270` via `track_row`; drawer `:3100`
  `queue_drawer`. Now playing › Up next tab reuses it (`src/ui/nowplaying.rs:902, :1750`). Mini player queue too.
- Queue data model: `src/ui/queue.rs` (Queue, `replace` :348, `play_next` :647, `enqueue` :686, `add_radio` :883).

### (b) Player bar (bottom bar)
- **Like heart: `src/ui/shell.rs:2602-2675`** — heart rect `:2607-2608` (36 px at `text_end + 24`), gesture/heart
  `:2634-2658`, `activate` pushes `app.heard_like_action(!liked)` `:2656-2657`. Dislike thumb `:2659-2661` →
  `ratings::player_button` (`src/ui/ratings.rs:464-479`). Folds away at `fold ≥ 5` (`:2633`), else-branch `:2672-2674`.
- Bar song menu: `bar_song_menu` `shell.rs:2908-2910` → `widgets::song_menu` (has Radio already).
- **Right-hand icon row: `shell.rs:2782-2870`** — closure `right_btn` `:2788-2798`; order right-to-left:
  now-playing chevron `:2800`, **Copy link `:2803-2810` (the template)**, mini `:2811`, queue `:2814`, lyrics `:2819`,
  output device `:2825-2852`, tempo `:2853`, volume `:2860-2869`.
- Fold/width accounting a new right-side button must join: `bar_right_buttons` `:2978-2979` (40 px per button,
  counts `copy_link && fold < 2`), `song_left_fold` `:3045-3056`, `song_tail` `:2350-2352` & `:2429-2434`
  (116 px with dislike shown, else 80), `least_tail` `:3014`, `left_transport` `:3027`. The heart is on the LEFT of
  the transport, so a radio button "next to like" would extend `song_tail`/`least_tail` geometry —
  learning-log notes a review bug here before (a26b2e4, phantom clearance / off-screen Previous).
- Copy-link commit pattern: button gated by `app.copy_link_on` setting; Settings row `src/ui/pages.rs:4123-4125`
  (`toggle`), storage key `src/ui/mod.rs:960, :1699, :3493`, export/import `src/ui/settings_file.rs:40` ("copy_link"
  in KEYS), **source-check test** `src/ui/mod.rs:4008-4016`, locale keys `locales/en-US/settings.ftl:324-325`.

### (c) Playlist / collection pages
- Page dispatch: `src/ui/pages.rs:63` `Page::Album(id) | Page::Playlist(id) => collection(...)`.
- Track list: `pages.rs:387` `fn list(...)` → `track_row_with_artist_links` `:420` (same shared row + menu above).
- **Collection header pills incl. Radio: `pages.rs:1722-1728`** (Play/Shuffle/Radio; `:1988-1989` artist variant) →
  `radio()` helper `pages.rs:1551-1556`: `Some(mix) → Action::Mix(first, mix)`, `None → Action::Radio(first)`.
- RowOpts assembly: `pages.rs:147-168` `Rows::opts(...)` (sets `liked`, `current`, …).
- Home/Explore song-grid click starts radio: `pages.rs:130-134` (`open_song` → `Action::Open(Target::Song)` → radio).

### Also nearby
- Mini player like: `src/ui/mini.rs:1610-1660` and `:2501-2540` (same gesture helpers).
- Command palette song acts: `src/ui/palette.rs:113-152` — `Act::Radio` `:125`, mapping `:152`; test `:997, :1068`.
- Icons: font glyphs in `src/theme.rs` (Lucide subset) — `RADIO '\u{e142}'` `:1022`, `HEART` `:1008`,
  `THUMBS_DOWN` `:1009`, `LINK` `:1036`, `LIST_MUSIC` `:1010`.

## 2. Like end-to-end (pattern a new action follows)

1. UI click → push into `app.actions: Vec<Action>` (e.g. `shell.rs:2656-2658`; rows `widgets.rs:2573-2579`).
   Player-bar heart uses `Action::LikeHeard` via `App::heard_like_action` (`src/ui/actions.rs:17-19`).
2. Frame drain: `src/ui/mod.rs:2629-2632` `for a in std::mem::take(&mut self.actions) { self.apply(a); }`.
3. Dispatch: `src/ui/actions.rs` `apply()` — `Action::Like(t,true)` `:297-309` (optimistic `set_liked` +
   `backend.request(Req::Like { video_id, like: true })`), `LikeHeard` `:312-327`, `Dislike` `:330-338`.
4. Backend worker: `Req` enum `src/backend.rs` (`Like` `:164`, `SongRating` `:79`, `Radio` `:126`); handled in the
   request loop — like at `backend.rs:2179` → `ytm::set_like(api, &video_id, like)`.
5. API: `src/ytm.rs:2303-2307` `set_like` → InnerTube `POST like/like` / `like/removelike` via `write()`.
   Dislike: `ytm.rs:2341-2344` `like/dislike`. No external YTM crate — the InnerTube client is **in-tree**
   (`src/ytm.rs` ~376 KB parsers, `src/ytmapi.rs` Api/HTTP, `src/innertube.rs` client context).
6. Answer: `Resp::SongRating` → `ratings.finish` (`src/ui/responses.rs:761`); `Resp::Liked` (backend.rs:704).

## 3. Existing radio/mix/autoplay (all in-tree, no external lib)

- API: `src/ytm.rs:1700-1729` `pub async fn radio(api, video_id, mix: Option<&str>, auth, limit)` — InnerTube
  `next` endpoint, `playlistId: RDAMVM{video_id}` (or the list's mix id), continuation paging, `radio_tracks`
  filters videos `:1731-1735`. Backend wrapper `backend.rs:1714-1727` (signed-in first, retains seed, falls back).
- Request/response: `Req::Radio { seed, song_of, smart, mix, ask }` `backend.rs:126` (doc `:122-125`) → handler
  `backend.rs:2034-2053` (mix first, song-radio fallback) → `Resp::Radio` `backend.rs:688`, `Resp::RadioFailed`.
- UI apply: `Action::Radio`/`Mix` → `App::start_radio` `src/ui/actions.rs:148-174` → `playback.rs:398-425`
  (`start_radio`: seed playing → keep current & replace the rest; else `play_for_radio` `:392-396` replaces queue
  with the seed; `radio_pending`) → `ask_radio` `:427-432` (`Req::Radio`).
- Answer → queue: `src/ui/responses.rs:620-644` → `Queue::add_radio` `src/ui/queue.rs:883-890` (dedupes, hides
  explicit). Smart shuffle variant: `playback.rs:453-459` + `responses.rs:612-619` (`Queue::mix_in` :845).
- Autoplay off / jam-host guards: `actions.rs:148-172`; top-up logic `playback.rs:1028`, `responses.rs:627`.
- Palette + menus: `palette.rs:125/:152`, `widgets.rs:1915-1917`, `pages.rs:1726/:1988`.
- Locale keys already exist: `player-start-radio = Start radio` `locales/en-US/player.ftl:84`,
  `ui-radio = Radio` `locales/en-US/interface.ftl:15`, `ui-auto-similar` `interface.ftl:65`.

## 4. UI framework / input model

egui 0.37 immediate-mode GUI (eframe, glow+wgpu renderers; Cargo.toml:16-19, renderer.rs). Mouse-first:
`Sense::click()`, `on_hover_text`, right-click popups (`widgets::context_popup` :2614 / `right_click_menu` :1582),
hover names via `named()` (widgets.rs:18, AccessKit). Keyboard support: focus rings (`widgets::focus_ring` :588),
Enter/Space activation incl. the hold-to-unlike gesture (`ratings::like_gesture` :145-240 reads
`Key::Enter`/`Key::Space`). No "keybinding hint under icon" concept: hints are hover tooltips composed with
`tr!("player-with-shortcut", action, key)` (`locales/en-US/player.ftl:14`), e.g. `shell.rs:2814`.

## 5. Queue manipulation a radio action reuses

- `Action::Radio(t)` already does the full "load radio into queue": replaces queue with the seed
  (`Queue::replace` queue.rs:348 / `keep_current` :381) then appends the answer (`add_radio` :883).
- Other primitives: `play_next` :647, `enqueue` :686, `insert_at` :829, `mix_in` :845, `replace_shuffled` :396,
  `fill_from` :896. Message enums: `Action::{Play, PlayAll, Shuffle, QueueCollection, PlayNext, Enqueue,
  Radio, Mix, QueueMove/Insert}` (ui/mod.rs:254-297).

## 6. Keybinding registry

- System-wide (global) shortcuts: `src/hotkeys.rs` — `Cmd` enum `:19-29` (play/next/prev/vol±/recognize/window/
  device/settings), defaults all `shift+alt+{P,N,B,Equal,Minus}` `:75-95`; configurable in Settings
  (`src/ui/hotkeys.rs`, capture UI `:150-320`). Adding a global radio shortcut would mean a new `Cmd` variant +
  Bindings field + default + settings row.
- In-app single keys: **one hardcoded spot** `src/ui/actions.rs:748-783` (tuple) → handled `:806-880`. Taken bare
  keys: Space (play), **L = lyrics** :764, **Q = queue** :765, **`+` (Plus) = like** :766, F/F11 fullscreen :767,
  Esc :768, digits 0-9 (seek-tenths, `bare_keys` :806-809), arrows (seek :791-804). Modifier combos: Shift+N/P
  next/prev, Ctrl+M mini :772, Ctrl+R / F5 refresh :774-777, Cmd+Q quit :779, Cmd+Z undo :781.
  → **Bare `R`, `M`, `X` are free** (Ctrl+R and Ctrl+M are taken with modifiers; bare M/R unused).
- Hint rendering: `player-with-shortcut` FTL pattern (see §4).

## 7. CONTRIBUTING.md hard requirements

- Gates before any PR: `cargo clippy --locked --all-targets -- -D warnings` and `cargo test --locked`
  (CONTRIBUTING.md:23-26), then run the app and say what you tried (:28).
- One PR = one change (:34); two open PRs max per person (:17) — copy-link PR #1218 is currently the only open one.
- American English (:36); **all user-visible text via `tr!` + `locales/en-US/`** (:37); tests encouraged (:38);
  comments say why (:39); no naming other clients in commits (:40). Title style "Area: what changes" (:44);
  PR template Kind/Changes/Checked/Screenshots/Not covered (:45, .github/pull_request_template.md).
- Local (fork) conventions from Map-Of-Project.md: FEAT:/FIX: prefixes for local commits, Discord thread link in
  body for personal work; upstream PRs use the repo template; prefer worktrees for builds; verify branch +
  `git status` before touching the shared tree.

## 8. Repo knowledge files

- `BLUEPRINT.md` — exists (gitignored on most branches; doc commits go on `fork-blueprint-docs`). Records: copy-link
  went upstream as **PR #1218 "Player bar: a Copy link button you can turn off in Settings"** (3 commits, clippy
  green, 1809 tests + 53 ignored, click-tested on macOS 26); PR #1154 closed (fixed by 0.5.0); self-updater rules.
- `learning-log.md` — copy-link build notes (`:11-19`): v0.4.2.6 build, `YTM_UPDATE_AS` version-guard correction
  (`option_env!("YTM_VERSION")` does not bake under release profile), transport geometry review bug (a26b2e4),
  keychain/clone notes.
- `research/copy-link-notes.md` — the sister-feature recon: song-menu construction, palette Act cost (~2 lines),
  clipboard path, locale conventions, test placement (same-file `#[cfg(test)]` modules), build/bundle commands.
- `Map-Of-Project.md` — session checkpoint; PR #1218 open, repo clean.
- No `Memory/` dir in-repo (memory lives at `~/.personal_opencode/Memory/`).

## Key patterns to follow (exact paths a "Start radio" button must touch)

If it's a player-bar button (copy-link template):
1. `src/ui/shell.rs:2803-2810` — clone the copy-link block: `if <gate> && fold < N && let Some(t) = app.playing_track()`
   → `right_btn(ui, icon::RADIO, tr!("player-start-radio"), false).clicked()` → `app.actions.push(Action::Radio(t))`
   (or `heard_*`-style for the left-side heart row: `Action::Radio` directly is fine — it's seed-based, not heard-based).
   Left-side placement instead: extend `song_tail`/`least_tail`/`left_transport` (`shell.rs:2350-2352, 2429-2434, 3014, 3027`)
   after the heart, mirroring how `show_dislike` adds 36 px.
2. Width accounting: `bar_right_buttons` `shell.rs:2978-2979` + `song_left_fold` `shell.rs:3045-3056`.
3. Optional Settings toggle: `src/ui/mod.rs` field+load+save (:960/:1699/:3493) + `settings_file.rs:40` KEYS +
   settings row `pages.rs:4123` + locale keys `settings.ftl` + source-check test `mod.rs:4008`.
4. No backend/API work: `Action::Radio` already exists (`ui/mod.rs:273`).

If it's queue/playlist row buttons:
- Rows are shared: any per-row button goes in `track_row_with_artist_links` (`widgets.rs:2354-2616`, like at :2540)
  or the shared menu (`song_actions_rest` :1896, radio already at :1915) — one edit covers queue (shell.rs:3270),
  Now playing Up next (nowplaying.rs:902/:1750), playlist/album pages (pages.rs:387/:420), library, related.

Tests to mirror: palette `song_acts` assertions (palette.rs:997/:1068), collection `radio()` choice
(pages.rs:6703), source-check test pattern (mod.rs:4008-4016), ytm.rs radio parser tests (:4570, :6039).
