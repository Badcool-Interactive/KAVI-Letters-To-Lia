# volt-run: agent instructions
Extends the studio `AGENTS.md` (`../../AGENTS.md`). Authoritative plan: `../../studio/docs/VOLT-RUN-PLAN.md`; art direction: ADR-0003.
- All visuals and audio are procedural code. Adding any external asset requires a `docs/LEDGER.csv` row (source, licence, tool, prompt).
- `sim.gd` is shared by the game and the fairness bot. Any physics change must keep `tools/test.sh` green.
- Tests and captures must use an isolated user-data dir (the scripts already do this).
- Ads: `ads.gd` stays a stub with `ENABLED = false` (0.8.46: no ad buttons shown) until the owner approves an SDK after the legal review (G4).
- `tools/test.sh` must end with `ALL CHECKS PASSED` before any commit that changes game code; `--only=test_a,test_b` for quick runs between small changes.
- Saves: never write `user://kavi_save.json` directly; use `save.gd` (`save()` is atomic with a backup). Old saves must keep loading: add a fixture in `tests/fixtures/saves/` when the format changes.
- Public docs (README, CHANGELOG, PRIVACY, ACCESSIBILITY) must only claim what the shipped build does.

## README and store pages (owner, 2026-12-08)
- **Newest version first.** The README shows the current release's "New in X" right under the play and download links. Older "what's new" sections are removed; the CHANGELOG keeps the history. Never leave an old version section above a new one.
- **Every picture has words.** Each feature gets a short heading, one or two lines saying what it is, then its picture, then an italic caption saying what the player is looking at. No walls of text followed by a wall of pictures.
- **Studio-grade look:**
  - a centred hero (key art, tagline, badges);
  - one big "Play in your browser" call to action;
  - side-by-side picture pairs in HTML tables, each with a caption;
  - consistent emoji or none, short sentences.
- **Release hygiene:**
  - When a version ships, rename "Coming in X (in testing)" to "New in X", update the CHANGELOG heading with the date, and refresh pictures that show old UI.
  - Pictures live in `docs/media/` as JPG, kept small (under about 300 KB each), each with a row in `docs/LEDGER.csv`.
  - Pictures show only features in the shipped build: no dev tools and no story while it is switched off.
