extends RefCounted
## Developer build switch (0.8.46, owner: "dev tools stay open for me, but for
## releases they go away").
##
## Dev tools (Settings › Maintenance Lab and Story Lab, a free Garage) exist
## only in builds exported with the "kavi_dev" feature: the "Linux-Dev" preset,
## built by tools/build-dev.sh. Release presets (Linux, Windows, Web,
## Web-Portal, Android) never carry it; tests/run_tests.gd (test_release_switches)
## fails if one does, and docs/RELEASE_CHECKLIST.md lists it.
## Running the project from source (tests, captures) is NOT a dev build either,
## so tests always see release behaviour.

static func on() -> bool:
	return OS.has_feature("kavi_dev")
