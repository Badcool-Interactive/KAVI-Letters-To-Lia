# Building KAVI from source

## What you need
- **Godot 4.7.2 (standard build, not .NET)** from [godotengine.org](https://godotengine.org/download/archive/4.7.2-stable/) or the [official builds repository](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable). Other versions are not supported: the project is pinned to 4.7.2.
- For exports: the matching **export templates** (Godot → Editor → Manage Export Templates → Download, or `Godot_v4.7.2-stable_export_templates.tpz`).
- Linux or Windows for the scripts in `tools/` (bash). Optional: `Xvfb` for screenshot captures, Python 3 for the quality tools.
- Android exports also need the Android SDK and a JDK, set in Godot's Editor Settings (Export → Android).

Nothing else: there are no other dependencies, package managers or downloads at build time.

## Tell the scripts where Godot is
The scripts look for Godot in this order:
1. the `GODOT_BIN` environment variable;
2. `godot` or `godot4` on your `PATH`;
3. the studio's own copy (`tools/bin/path/godot` two folders up; only on the studio machines).

```bash
export GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64
```

## Run the game
```bash
"$GODOT_BIN" --path .            # play
"$GODOT_BIN" --path . --editor   # open the project in the editor
```

## Run the checks
```bash
tools/test.sh                                  # everything: import, test suite, live music, smoke boot
tools/test.sh --only=test_save_recovery        # one or more suite tests, comma-separated
```
`tools/test.sh` always uses a throw-away user-data folder, so it never touches your own save. It ends with `ALL CHECKS PASSED` or `CHECKS FAILED` (and a non-zero exit code). The same checks run on GitHub Actions for every push and pull request (`.github/workflows/ci.yml`).

## Export builds
Presets are in `export_presets.cfg`: **Linux**, **Windows**, **Web**, **Web-Portal** (game portals) and **Android**.
```bash
mkdir -p build/linux build/windows build/web
"$GODOT_BIN" --headless --path . --export-release "Linux"   build/linux/Kavi.x86_64
"$GODOT_BIN" --headless --path . --export-release "Windows" build/windows/Kavi.exe
"$GODOT_BIN" --headless --path . --export-release "Web"     build/web/index.html
```
- **Android:** release builds need the release signing key, which is **never** in this repository. Without it, use `--export-debug "Android" build/kavi-debug.apk` (a debug-signed APK that can't update an installed release build). Official Android builds are signed only on the maintainer's machine.
- **Store builds** (Google Play, Steam) must add the custom feature tag `store`, which switches the in-game updater off.
- **Developer build** (maintainer only): `tools/build-dev.sh` exports the **Linux-Dev** preset, which carries the custom feature `kavi_dev`. It adds the dev tools: the Maintenance Lab, a free Garage, and a "DEVELOPER BUILD" line on the title screen. It is never uploaded, and release presets must never carry `kavi_dev` (a test checks this). See `docs/RELEASE_CHECKLIST.md`.

## Useful tools
| Command | What it does |
|---|---|
| `tools/capture.sh /tmp/shots` | Scripted screenshots (needs Xvfb). `VOLT_CAPTURE_ARGS="--life"` etc. pick a scene set. |
| `tools/bench.sh /tmp/bench.json --quality=medium` | Performance benchmark. |
| `tools/play-web.sh` | Serves an exported web build (`build/web`) at http://localhost:8060 on this computer only. |
| `tools/render-music.sh` | Re-renders the soundtrack from code (needs Python with numpy and `oggenc`). |

## Project layout
See [ARCHITECTURE.md](ARCHITECTURE.md) (coming in 0.8.46) for a map of the scripts. In short: `scripts/main.gd` runs the game, `sim.gd` is the physics shared with the fairness bot, `track.gd` builds levels, `*_view.gd` draw them, `ui.gd` is the menus, `save.gd` the save file, and `synth.gd` / `score.gd` the sound and music.
