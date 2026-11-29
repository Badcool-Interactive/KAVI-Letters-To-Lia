extends SceneTree
## Live check of the rock score player (tools/test.sh): plays Greece's intro
## in real time and checks the next section starts on time, the audio clock
## is used, and layers follow the run state. Needs an isolated user dir.
const Score = preload("res://scripts/score.gd")

var sc
var t := 0.0
var fails := 0
var lates: Array = []
var _orig_start: Callable

func _initialize() -> void:
	if not OS.has_environment("KAVI_TEST_ISOLATED"):
		push_error("Refusing to run: user data dir is not isolated")
		quit(2)
		return
	sc = Score.new()
	root.add_child(sc)
	sc.debug_log = true
	sc.program = "run"
	sc.drive = 1.0
	sc.set_country(0)

func _process(delta: float) -> bool:
	t += delta
	sc.update(delta)
	if t > 9.5:
		var h: Array = sc.history
		_check(h.size() >= 2 and h[0] == "I" and h[1] == "A", "intro then verse (%s)" % [h])
		_check(sc.last_late >= 0.0 and sc.last_late < 0.05, "section change noticed %.3f s late (compensated by the start offset)" % sc.last_late)
		_check(not sc._use_wall, "audio clock available (not the wall-clock fallback)")
		_check(sc._gain[1] > 0.99 and sc._gain[3] < 0.01, "running: drums on, lead off (%s)" % [sc._gain])
		_check(sc._sets.size() <= 2, "old section freed after its tail (%d sets)" % sc._sets.size())
		print("score live: %s" % ("OK" if fails == 0 else "%d failures" % fails))
		sc.shutdown()
		quit(1 if fails > 0 else 0)
	return false

func _check(c: bool, m: String) -> void:
	if not c:
		fails += 1
		print("FAIL: score live: ", m)
