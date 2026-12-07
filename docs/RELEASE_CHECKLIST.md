# KAVI release checklist

Tick every line in the release pull request. A stable release needs the owner's approval of the release candidate first.

## 1. Developer build vs release build
- **Developer build** (`tools/build-dev.sh` → `build/linux-dev/Kavi-dev.x86_64`):
  - it is for the owner only, and is never uploaded;
  - it carries the `kavi_dev` export feature;
  - it adds the Maintenance Lab (and the Story Lab, once the story is on), a free Garage, and a "DEVELOPER BUILD" line on the title screen.
- **Release builds** (presets Linux, Windows, Web, Web-Portal, Android) never carry `kavi_dev`. `test_release_switches` fails if one does.

## 2. Before the release candidate
- [ ] `tools/test.sh`: ALL CHECKS PASSED (import, suite, live music, smoke boot).
- [ ] GitHub CI is green on the release branch.
- [ ] No dev tools in the release builds:
  - [ ] the title screen has no "DEVELOPER BUILD" line;
  - [ ] Settings has no Maintenance Lab or Story Lab;
  - [ ] the Garage shows prices.
  - [ ] the Story Lab exists only in the developer build, and the story music only in the developer export.
- [ ] Ad offers are hidden (`Ads.ENABLED = false`) until a family-safe system exists.
- [ ] Saves:
  - [ ] a 0.8.45 save and a 0.8.44 save load with stamps, sparks, looks and missions intact;
  - [ ] a damaged save recovers from `kavi_save.bak`.
- [ ] Performance: run the benchmark on the owner's PC and compare it with the last release (`tools/bench.sh`, studio evidence `BENCH.md`). Any drop must be explained.
- [ ] Screens: captures of the title, Garage, Settings, a run in each country, results, and console mode (`tools/capture.sh`). The owner judges the look.
- [ ] The version number matches the tag in `project.godot` (`config/version`) and `export_presets.cfg` (Android `version/name`, plus `version/code` increased; Windows `file_version` / `product_version`).
- [ ] `docs/CHANGELOG.md` entry: every line matches the shipped build, and nothing that is switched off is listed.
- [ ] README claims and screenshots match the build.
- [ ] Nothing private:
  - [ ] no keys, passwords, tokens or personal paths in the diff;
  - [ ] `*.keystore` and `export_credentials.cfg` are not in git.

## 3. Release candidate
- [ ] Tag `vX.Y.Z-rc.N` and publish a GitHub **pre-release**. The in-game updater ignores pre-releases.
- [ ] Assets: the Linux, Windows and Android builds, plus `SHA256SUMS`.
- [ ] The owner plays the RC on the devices in [DEVICE_TEST.md](DEVICE_TEST.md) (a Windows PC, a handheld, a cheap Android phone, an iPhone browser), and approves it or sends it back with a list of fixes.

## 4. Stable release (only after the owner's yes)
- [ ] Merge the release branch into `main` and tag `vX.Y.Z`.
- [ ] GitHub release: the notes come from the CHANGELOG, plus the assets and `SHA256SUMS`.
- [ ] Web: deploy the tagged build (`tools/deploy-web.sh`, later the Pages workflow). Open the live page and start one run.
- [ ] Android: signed with the existing release key. It installs over the previous version without losing the save.
- [ ] Update `STATE.md` and the handoff in the studio repo.

## 5. Rollback
- If a stable release is bad:
  1. mark it as a pre-release (the updater falls back to the previous stable);
  2. redeploy the previous web build from its tag;
  3. say so in the release notes;
  4. fix forward as `vX.Y.Z.1`.
- Never delete a release or a tag that players may have downloaded.
