# Rebase recon — ytm-rs (grapedjuice/ytm-rs, aka Aeri)
**Date:** 2026-12-31 (recon session ses_d354daa92ffeEhoHqhOb5HeIvz)  
**Method:** read-only git commands in the main worktree plus the single permitted `git fetch upstream`; no checkouts, no worktree creation, no builds.  
**Remotes:** `origin` = https://github.com/Caffa/ytm-rs.git ; `upstream` = https://github.com/grapedjuice/ytm-rs (upstream branding is "Aeri"; its release feed is grapedjuice/aeri per `Finicky-Aeri-URLs/WORKING.md`).

Note: `research/` already holds per-topic recon (copy-link-notes.md, gurl-api-pattern.md, gurl-build-plan.md, start-radio-recon.md, upstream-main-recon.md). This memo is a fresh git-rebase recon and does not modify those files.

---

## 1. Worktrees and checked-out branches

`git worktree list` (run in main worktree):

```
/Users/caffae/Local-Projects-2026/Forks/ytm-rs                7e8bc51 [player-bar-copy-link]
/Users/caffae/Local-Projects-2026/Forks/ytm-rs-copy-link      a26b2e4 [personal-copy-link-0.4.2]
/Users/caffae/Local-Projects-2026/Forks/ytm-rs-gurl           ba5a817 [gurl-open-handler]
/Users/caffae/Local-Projects-2026/Forks/ytm-rs-player-buttons ce62042 [player-buttons]
/Users/caffae/Local-Projects-2026/Forks/ytm-rs-start-radio    4b57536 [radio-beside-like]
```

Confirmed: `git symbolic-ref --short HEAD` → `player-bar-copy-link`. The main worktree is on `player-bar-copy-link` at 7e8bc51 (its 3rd commit).

Implication: `player-bar-copy-link` is checked out in the main worktree, so git forbids checking out the same branch in any other worktree — it can only be rebased in-place in the main worktree (which is also where its 3 commits live). The other three branches each occupy their own worktree, so they can be rebased in parallel without checkout conflicts. `personal-copy-link-0.4.2` (a26b2e4) is a 4th personal branch in `ytm-rs-copy-link`.

---

## 2. Main worktree staged-file state (personal-files hazard)

`git status --porcelain | wc -l` → **65**

First 10 lines of `git status --porcelain`:

```
 A Map-Of-Project.md
 A learning-log.md
 A personal-build/antiflicker-2026-12-19/ytm-rs.app/Contents/Info.plist
 A personal-build/antiflicker-2026-12-19/ytm-rs.app/Contents/MacOS/ytm-rs
 A personal-build/antiflicker-2026-12-19/ytm-rs.app/Contents/Resources/portable.txt
 A personal-build/antiflicker-2026-12-19/ytm-rs.app/Contents/Resources/ytm-rs.icns
 A personal-build/antiflicker-2026-12-19/ytm-rs.app/Contents/_CodeSignature/CodeResources
 A personal-build/build-and-install.sh
 A personal-build/copy-link-2026-12-19/ytm-rs.app/Contents/Info.plist
 A personal-build/copy-link-2026-12-19/ytm-rs.app/Contents/MacOS/ytm-rs
```

Hazard confirmed: 65 staged files, mostly pre-built `.app` bundles under `personal-build/` (antiflicker, copy-link, flash-fix backups, flashfix1–5, upstream-backup, ytm-rs.app) plus `build-and-install.sh`, `Map-Of-Project.md`, `learning-log.md`. None are under `src/`, so a rebase touching `src/` files would not collide with them path-wise — but rebasing on a dirty/staged tree is still risky. Per the safety rules I ran no state-changing git in main except the single fetch, so nothing was committed or stashed. Before any rebase in main, the personal files should be committed to a personal branch or the rebase should be done from a clone.

---

## 3. Per-branch unique commits, messages, and `diff --stat` vs merge-base

Merge-bases and tips are against `upstream/main` = e7f6da1 (post-fetch; see §8).

**player-bar-copy-link** — base `d3fdab8c9c…`; ahead 3 / behind 0:

```
b8296b5 FEAT: add a Copy link button to the player bar
0a0a101 FEAT: settings toggle for the player bar copy-link button
7e8bc51 FIX: settings export/import keep the copy-link toggle
```

`git diff --stat d3fdab8c9c…player-bar-copy-link`:

```
 locales/en-US/settings.ftl |  2 ++
 src/ui/mod.rs              | 17 +++++++++++++++++
 src/ui/pages.rs            |  4 ++++
 src/ui/settings_file.rs    |  2 +-
 src/ui/shell.rs            | 39 ++++++++++++++++++++++++---------------
 5 files changed, 48 insertions(+), 16 deletions(-)
```

**player-buttons** — base `e906fcf049…`; ahead 8 / behind 0:

```
ff6b588 FEAT: add a Copy link button to the player bar
a34dd3b FEAT: settings toggle for the player bar copy-link button
6437692 FIX: settings export/import keep the copy-link toggle
4b57536 TEST: word the row radio test to say it plays the seed
25121f6 FEAT: start radio beside like in the player bar
aed34a3 FEAT: start radio beside like in song lists
c17cf31 FIX: show the song radio left of the heart, without hovering
ce62042 FIX: move the player bar's radio to the right-hand row
```

`git diff --stat e906fcf049…player-buttons`:

```
 locales/en-US/settings.ftl |  2 ++
 src/ui/mod.rs              | 17 ++++++++++
 src/ui/pages.rs            |  4 +++
 src/ui/ratings.rs          | 46 +++++++++++++++++++++++++++
 src/ui/settings_file.rs    |  2 +-
 src/ui/shell.rs            | 78 +++++++++++++++++++++++++++++++++++-----------
 src/ui/widgets.rs          | 21 +++++++++++--
 7 files changed, 149 insertions(+), 21 deletions(-)
```

**radio-beside-like** — base `e906fcf049…`; ahead 3 / behind 0:

```
4b57536 TEST: word the row radio test to say it plays the seed
25121f6 FEAT: start radio beside like in the player bar
aed34a3 FEAT: start radio beside like in song lists
```

`git diff --stat e906fcf049…radio-beside-like`:

```
 src/ui/ratings.rs | 50 +++++++++++++++++++++++++++-
 src/ui/shell.rs   | 98 ++++++++++++++++++++++++++++++++++++++++++++++++-------
 src/ui/widgets.rs | 21 +++++++++++-
 3 files changed, 156 insertions(+), 13 deletions(-)
```

Note: `player-buttons` re-implements the same copy-link feature with *different commit hashes* (`ff6b588`/`a34dd3b`/`6437692` vs `b8296b5`/`0a0a101`/`7e8bc51`) and already contains `radio-beside-like`'s 3 commits (see §4).

---

## 4. Branch relationships (stacking)

- `git merge-base player-buttons radio-beside-like` → `4b57536968957e73e5a09599bef0a4026593463a`, which is **radio-beside-like's own tip**, and `git log --oneline player-buttons..radio-beside-like` is empty. So `radio-beside-like` **is an ancestor of player-buttons** — the stacking is the reverse of the question: **player-buttons is stacked on top of radio-beside-like** (radio is the base layer; player-buttons adds the copy-link feature plus 2 radio placement fixes on top).
- `git merge-base player-bar-copy-link player-buttons` → `d3fdab8c…` = player-bar-copy-link's own merge-base with upstream/main; same for `merge-base(player-bar-copy-link, radio-beside-like)`. So **player-bar-copy-link is NOT stacked on either**: it diverges from both at `d3fdab8c`, an older point on the upstream line, while `player-buttons`/`radio-beside-like` branch at `e906fcf0` (a descendant of `d3fdab8c`). It is a parallel, older-based branch.

---

## 5. Merge-base vs upstream/main and ahead/behind counts

| Branch | merge-base with upstream/main | ahead (`base..branch`) | behind (`branch..base`) |
|---|---|---|---|
| player-bar-copy-link | d3fdab8c9c… | 3 | 0 |
| player-buttons | e906fcf049… | 8 | 0 |
| radio-beside-like | e906fcf049… | 3 | 0 |

The "behind" count is trivially 0 because each merge-base is an ancestor of its branch. The meaningful upstream-exposure is in §6: upstream/main is many commits ahead of each base.

---

## 6. Conflict potential

`git log --diff-filter=R --summary` for both ranges (`d3fdab8c..upstream/main` and `e906fcf0..upstream/main`) → **empty**: no upstream file renames/moves involving these files. Conflicts are content-only.

Upstream commits since each merge-base touching the branch's files (`git log --oneline <base>..upstream/main -- <file>`, trimmed to the file lists below):

**player-bar-copy-link** (files: settings.ftl, src/ui/mod.rs, src/ui/pages.rs, src/ui/settings_file.rs, src/ui/shell.rs):
- `src/ui/shell.rs` is the hot spot — upstream reworked the player bar (#1604 sidebar bars, #1581 long titles wrap in player bar, #1456 progress line to floating-bar corners, #1455 title room before dislike button) — exactly the right-hand row where the Copy link button is inserted.
- `locales/en-US/settings.ftl` is very active (~40 upstream setting commits, incl. #1567, #1546, #1538); the copy-link toggle string would sit in this churn.
- `mod.rs`/`pages.rs`/`settings_file.rs` see steady settings churn.

**radio-beside-like** (files: src/ui/ratings.rs, src/ui/shell.rs, src/ui/widgets.rs):
- `src/ui/ratings.rs`: 5 upstream commits incl. #1403 "every song's heart button shows how many people like it" — directly under the radio-beside-heart placement.
- `src/ui/shell.rs`: player-bar area again (#1581, #1454–#1456).
- `src/ui/widgets.rs`: #1593 Song/Video switch, #1533 mini player card.

**player-buttons** (files: union of both — settings.ftl, mod.rs, pages.rs, ratings.rs, settings_file.rs, shell.rs, widgets.rs): widest surface; both copy-link (right-hand row) and radio (right icon row) collide with upstream's `shell.rs` player-bar rework, and radio collides with `ratings.rs` #1403.

**Ranking by expected conflict difficulty (easiest → hardest):**
1. `radio-beside-like` — 3 commits / 3 files; watch `ratings.rs` (#1403 like-count hearts) and `shell.rs` player bar.
2. `player-bar-copy-link` — based on older `d3fdab8c` (more upstream history to replay); `shell.rs` player-bar changes directly overlap its button insertion point; `settings.ftl` very active.
3. `player-buttons` — widest surface (7 files), combines copy-link + radio, both colliding with upstream `shell.rs` + `ratings.rs` #1403; its copy-link commits differ from `player-bar-copy-link`'s, so the two copy-link implementations can't simply be stacked.

**Risky files/functions:** `src/ui/shell.rs` (`bar_right_buttons` / player bar right icon row — where both Copy link and radio land), `src/ui/ratings.rs` (heart button, like count #1403), `src/ui/widgets.rs`, `locales/en-US/settings.ftl` (copy-link toggle string).

---

## 7. Pre-12-30 personal build: feature combination, install flow, updater

Sources read (read-only): `personal-build/` listing, `personal-build/build-and-install.sh`, `Map-Of-Project.md`, `learning-log.md`, `/Users/caffae/Local-Projects-2026/Finicky-Aeri-URLs/WORKING.md`.

**Established personal-branch names:**
- `personal-0.5.1-buttons` (pushed to origin, tip `ba2e8fb`) = tag `v0.5.1` (`9edd79e`, Dec 26 release, 110 commits past v0.5.0) + the 8 commits of `player-buttons` cherry-picked on top (start radio beside like in song lists + player bar + 2 placement fixes; Copy link button + settings toggle + export/import fix). Cherry-picks byte-faithful, 3 union conflicts all resolved cleanly; `cargo clippy --locked --all-targets -- -D warnings` and `cargo test --locked` pass (2273 passed). Built as signed bundle v0.5.1.1, INSTALLED+RUNNING at `/Applications/ytm-rs.app` (identity `ytm-rs-dev`).
- `personal-copy-link-0.4.2` (`a26b2e4`, worktree `ytm-rs-copy-link`, based on `personal-flash-fix-5` @ `4e5da20`) — v0.4.2.6 build, copy-link button right of repeat, folds with shuffle/repeat. Not pushed.
- `personal-0.4.2-antiflicker` (`725089a` + `736d806`) — v0.4.2 + restored anti-flicker commits.

**Merge/rebase order actually used:** tag `v0.5.1` first, then the 8 `player-buttons` commits cherry-picked in order (radio placement fixes, then copy-link). `Map-Of-Project.md` notes `radio-beside-like` @ `4b57536` still has the pre-rework design (radio right of heart, hover-only) and must be reworked to the final design (radio LEFT of heart, always painted) before any upstream PR.

**Install flow (`personal-build/build-and-install.sh`):** `sh personal-build/build-and-install.sh` (rehearse with `DRY_RUN=1`). It `cd`s to repo root, runs `cargo build --release --locked`, `macos/bundle.sh target/release/ytm-rs $VERSION target/release`, signs with the stable self-signed identity `ytm-rs-dev` (so keychain items/saved state survive rebuilds), stages the verified bundle at `/Applications/.ytm-rs.incoming`, quits the running app only AFTER the new bundle is built/signed/verified/staged, then does a rename-aside swap with rollback-on-interrupt and a one-run lock (`STAGED.lock`). The `VERSION` line is bumped first (last run: 0.5.0 → 0.5.1.1).

**Self-updater:** the script does **NOT** disable the auto-updater. Guard mechanism: the binary self-reports its `VERSION` as current (e.g. 0.5.1 = latest stable), so the updater treats it as current; plus launch-time env `YTM_UPDATE_AS=<ver>` (the compile-time `YTM_VERSION` env did NOT bake into release binaries — byte-grep verified; only debug profile bakes it). From the first stable above the personal version, either rebase onto the new tag or launch with `YTM_UPDATE_AS=99.0.0`. Also `/Applications/data/updates/` (staged updater payload) must be cleared before launching a custom build, or the staged "Ready" zip swaps the binary on next close.

**WORKING.md adds:** the installed `/Applications/ytm-rs.app` as of 2026-12-30 11:17 was an official GitHub Actions nightly build of upstream `grapedjuice/aeri` — the self-updater replaced Pamela's personal build (`aeri.prev.log`: "update: replaced /Applications/ytm-rs.app"). Personal features are currently absent from the running app. The `gurl-open-handler` build was installed 2026-12-31 (WORKING.md §2). No `v0.5.2` tag exists upstream; only `v0.5.2-nightly.20261227` (`0fcb9a8`), stamped `0.5.2` by `macos/bundle.sh`.

---

## 8. The gurl branch

`git log --oneline upstream/main..gurl-open-handler` → exactly 1 commit:

```
ba5a817 Links: a URL opened on macOS loads in the running app
```

`git merge-base upstream/main gurl-open-handler` → `27ef0122abb7df39685c7a0fa6fc4bd754661a3f`, and `gurl-open-handler^` → the same `27ef0122`.

⚠️ **Correction to the brief's premise:** `gurl-open-handler` is based on `27ef0122` (= `origin/main`, Caffa's fork), which is **one commit behind current upstream/main** (`e7f6da1`, "Indonesian: translate the 29 missing strings, community themes included (#1613)"). So `gurl` is NOT stacked on the latest upstream/main; it needs that one commit rebased on top first. (`git merge-base --is-ancestor 27ef0122 upstream/main` → YES; `git rev-parse origin/main` = `27ef0122`.)

Also, `ba5a817` is **NOT `src/macos.rs` only**: `git diff --stat upstream/main..gurl-open-handler` shows 6 files — `src/macos.rs` (69 insertions) **plus** deletions in 5 `id-ID` locale files (`dialogs.ftl`, `interface.ftl`, `navigation.ftl`, `settings-extra.ftl`, `settings.ftl`, 45 lines removed). Since upstream's single commit ahead (`e7f6da1`, #1613) **adds** Indonesian translations to those same files, rebasing `gurl` onto `e7f6da1` may produce conflicts in the `id-ID` locales.

**A combined branch can stack on `gurl` only after rebasing `gurl` onto `e7f6da1`** (resolve `id-ID` conflicts with #1613 first). `gurl` carries no copy-link/radio, so per WORKING.md §4 it is a clean personal-free base on which to stack `radio-beside-like` → `player-buttons`.

**upstream/main after the fetch = `e7f6da1653a578770747696015160f2735e7bc15` — it HAS moved beyond `27ef0122`.** `27ef0122` is `origin/main` (Caffa's fork) and an ancestor of `upstream/main`; the brief's expected tip `27ef0122` is stale.

---

## Rebase-order recommendation

Constraints: (1) the main worktree is on `player-bar-copy-link` with 65 staged personal files — do not rebase in main; the personal files must be committed to a personal branch or the rebase done from a clone; (2) `player-buttons` already contains `radio-beside-like` (radio is its ancestor) plus a re-implemented copy-link, so it subsumes both features; (3) `player-bar-copy-link` is a parallel, older-based (`d3fdab8c`) alternative copy-link implementation — do **not** stack it on `player-buttons` (duplicate feature, different commit hashes, same `shell.rs` right-hand row + `settings.ftl` toggle → near-guaranteed conflicts); choose one copy-link implementation; (4) `gurl-open-handler` = `27ef0122` + `ba5a817` and is one commit behind `upstream/main` (`e7f6da1`), with `id-ID` locale deletions that conflict with upstream #1613.

Recommended order for a combined branch:
1. Rebase `gurl-open-handler` onto `upstream/main` (`e7f6da1`) — resolve the `id-ID` locale conflicts with #1613 first.
2. Rebase `radio-beside-like` onto that result (3 commits, smallest).
3. Rebase `player-buttons` onto the rebased `radio-beside-like` (8 commits; its copy-link is the one to keep).

`player-bar-copy-link` stays a separate branch. If its copy-link implementation is preferred over `player-buttons`' re-implementation, drop `player-buttons`' 3 copy-link commits and replay `player-bar-copy-link`'s 3 instead — but do not stack both. After any rebase, verify with `cargo clippy --locked --all-targets -- -D warnings` and `cargo test --locked` (per `AGENTS.md`), then run the app.
