# Map: /Users/caffae/Local-Projects-2026/Forks/ytm-rs

> Dream-maintained, single writer: ai-dreaming. Updated 2026-12-31 (ses_d35a098dfffen6jg15LuzzqUYb; 2026-12-25: ses_d545b93c5ffe1lfaHcqP4UyNiL; 2026-12-21: ses_d6903fb13ffe03EzjgEFgAkGWn; prior: ses_d71f25a27ffeZROLWdMcuuAdOl 2026-12-19)

## Checkpoint

- 2026-12-31 (ses_d35a098dfffen6jg15LuzzqUYb): UPSTREAM SYNC + LINK FEATURE PR — DONE AND MERGED. Synced upstream/main via fast-forward only (+578 commits, no history rewrites), pushed origin/main (main was behind, not diverged). Built the Aeri link feature per `~/Local-Projects-2026/Finicky-Aeri-URLs/WORKING.md`: GURL/kAEGetURL Apple-event handler in `src/macos.rs`, mirroring the existing rapp reopen handler, pushing parsed links into the deeplink pending queue; argv-only path unchanged (`src/main.rs:147-154`, `src/link.rs:64`). No CFBundleURLTypes scheme claim — Finicky already routes music.youtube.com via `open -a /Applications/ytm-rs.app <url>`.
- Feature branch `gurl-open-handler` on a dedicated worktree (`Forks/ytm-rs-gurl`), one commit, `src/macos.rs` only. Opened PR #1612 to grapedjuice/aeri (base main, head Caffa:gurl-open-handler, refs #1611 as "Refs", not "Fixes"). Gates run for real: 2422 tests passed / 55 ignored, `cargo clippy -D warnings` green, `Ran the app on: macOS 26.7.3 (Apple silicon)`. PR MERGED the same day per end-of-session wrap.
- End-of-session state: personal build restored to /Applications and verified, everything documented (BLUEPRINT.md committed on docs branch `fork-blueprint-docs`, pushed, gallery rebuilt).
- NOT DONE (her sequencing): rebase `player-bar-copy-link` (3 local commits b8296b5/0a0a101/7e8bc51) and the radio branches (`player-buttons`, `radio-beside-like`) onto the new upstream base — she ordered these strictly after the PR ("then we can add in my other local features, which is my copy link button and my radio buttons").
- Open thread for Pamela: the self-updater pin decision (she was told to ping when ready).
- Main worktree safety: ~40 staged-but-uncommitted personal files (personal-build/*.app bundles, Map-Of-Project.md, learning-log.md, research/*.md) must NEVER be committed; never `git add -A` in the main worktree.

## Verified facts

- Upstream repo RENAMED: grapedjuice/ytm-rs → grapedjuice/aeri (PR URL https://github.com/grapedjuice/aeri/pull/1612, ses_d35a098dfffen6jg15LuzzqUYb, 2026-12-31). Old "ytm-rs" paths/branches still valid locally.
- Upstream contribution rules (CONTRIBUTING.md): direct upstream pushes 403 — PRs via origin branch + gh CLI; commit style "Area: what changes"; never mention other apps (Finicky) in PR text (ses_d35a098dfffen6jg15LuzzqUYb, 2026-12-31).
- Repo rule: at most 2 open PRs per person (ses_d6903fb13ffe03EzjgEFgAkGWn, 2026-12-21). After #1612 merged, #1218 (copy-link player button) remains her open upstream PR.
- Radio placement rework (2026-12-25, ses_d545b93c5ffe1lfaHcqP4UyNiL): final design shipped on `player-buttons` @ ce62042 — radio LEFT of heart, always painted (dim at rest); fold-test thresholds re-derived by running: 780→820, 835→915. `radio-beside-like` @ 4b575369 still has the OLD design and must be reworked before any upstream PR.
- Copy-link PR #1218 content (ses_d6903fb13ffe03EzjgEFgAkGWn, 2026-12-21): button in right-hand row, width math counts it, Settings › Appearance toggle, export/import list includes it; signing-identity tooling intentionally excluded.
- 0.5.0 (Aeri) fixed macOS 26 titlebar/flash issues; #1154 closed 2026-12-21 at her instruction (ses_d6903fb13ffe03EzjgEFgAkGWn).

## Rules & conventions

- Personal builds: never open PRs from personal branches; local FEAT: commits ending with the owning Discord thread link. Exception: upstream contribution route is explicitly chosen per-feature (copy-link 2026-12-21, GURL link 2026-12-31).
- Upstream PRs follow the repo template (Kind / Changes with file+why / Checked / Not covered), honest "what I tried", listener-first tone (ses_d6903fb13ffe03EzjgEFgAkGWn; ses_d35a098dfffen6jg15LuzzqUYb).
- Multiple worktrees share this repo: main worktree = staged personal files, no state changes; all feature work in sibling worktrees (Forks/ytm-rs-gurl, Forks/ytm-rs-player-buttons, Forks/ytm-rs-start-radio) (ses_d35a098dfffen6jg15LuzzqUYb; ses_d71f25a27ffeZROLWdMcuuAdOl).
- Deploying to /Applications is Pamela's call, never an agent's default move (ses_d35a098dfffen6jg15LuzzqUYb scope note; her installed app was running during the feature work).

## Lessons

- Check upstream repo URL/name (renamed to aeri); old grapedjuice/ytm-rs URLs are stale (ses_d35a098dfffen6jg15LuzzqUYb, 2026-12-31).
- Read a designed-but-unapplied fix doc (WORKING.md) before re-deriving: the GURL fix was already diagnosed, the session only implemented + verified it (ses_d35a098dfffen6jg15LuzzqUYb).
- Check for an upstream release before building personal workarounds: 0.5.0 made the personal flash work moot within days (ses_d6903fb13ffe03EzjgEFgAkGWn, 2026-12-21).
- Verify branch ancestry before asserting lineage (`git merge-base --is-ancestor`) (ses_d71f25a27ffeZROLWdMcuuAdOl, 2026-12-19).
- Non-blocking nit kept from 2026-12-25: shell.rs bar_right_buttons doc lists radio before copy-link (ses_d545b93c5ffe1lfaHcqP4UyNiL).
