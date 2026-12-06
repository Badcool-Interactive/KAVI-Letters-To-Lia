# Contributing to KAVI

Thank you for wanting to help KAVI reach Lia! KAVI is a small studio project. Its source is visible but it is **not open source** (see [LICENSE](LICENSE)), so here is how you can help.

## The most helpful things you can do
1. **Play and report bugs.** Use the [bug report form](https://github.com/Badcool-Interactive/KAVI-Letters-To-Lia/issues/new/choose). Your platform, the game version (Settings → About KAVI) and steps to make it happen again are gold.
2. **Share ideas and feelings** in [Discussions](https://github.com/Badcool-Interactive/KAVI-Letters-To-Lia/discussions): what made you smile, what felt unfair, what you wish Kavi could do.
3. **Test pre-releases** (beta and release-candidate builds on the Releases page) and say how they run on your device.
4. **Accessibility reports** are especially welcome: see [ACCESSIBILITY.md](ACCESSIBILITY.md).

## Code, art and music
- Pull requests are welcome for **bug fixes, performance, accessibility and documentation**. For anything bigger (gameplay, art, music, story), please open a discussion first, so nobody spends days on something that doesn't fit the game's direction.
- By submitting a contribution you agree it may be used in KAVI under the terms in [LICENSE](LICENSE), and you confirm it is your own work.
- **No AI-generated, stock or copied art, music or text** without a source and licence; every asset must be recordable in `docs/LEDGER.csv`. Never submit anything from another game.
- Keep KAVI family-friendly: no violence beyond playful bumps, no unkind language, nothing that tracks players.

## Making a change
1. Read [BUILDING.md](BUILDING.md) to run the game and the tests.
2. Keep the change small and focused; follow the style of the file you are editing (typed GDScript, comments that explain *why*).
3. Run `tools/test.sh`; it must end with `ALL CHECKS PASSED`.
4. For anything visible, add before/after screenshots to the pull request (`tools/capture.sh` can make them).
5. Fill in the pull request template.

## Ground rules
Be kind. See the [Code of Conduct](CODE_OF_CONDUCT.md). Security problems go through [SECURITY.md](SECURITY.md), not public issues.
