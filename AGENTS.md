# volt-run: agent instructions
Extends the studio `AGENTS.md` (`../../AGENTS.md`). Authoritative plan: `../../studio/docs/VOLT-RUN-PLAN.md`; art direction: ADR-0003.
- All visuals and audio are procedural code. Adding any external asset requires a `docs/LEDGER.csv` row (source, licence, tool, prompt).
- `sim.gd` is shared by the game and the fairness bot. Any physics change must keep `tools/test.sh` green.
- Tests and captures must use an isolated user-data dir (the scripts already do this).
- Ads: `ads.gd` stays a stub with `ENABLED = false` (0.8.46: no ad buttons shown) until the owner approves an SDK after the legal review (G4).
- `tools/test.sh` must end with `ALL CHECKS PASSED` before any commit that changes game code; `--only=test_a,test_b` for quick runs between small changes.
- Saves: never write `user://kavi_save.json` directly; use `save.gd` (`save()` is atomic with a backup). Old saves must keep loading: add a fixture in `tests/fixtures/saves/` when the format changes.
- Public docs (README, CHANGELOG, PRIVACY, ACCESSIBILITY) must only claim what the shipped build does.
