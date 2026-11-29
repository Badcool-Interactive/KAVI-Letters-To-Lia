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
var phase := 0
var t_switch := 0.0

func _initialize() -> void:
	if not OS.has_environment("KAVI_TEST_ISOLATED"):
		push_error("Refusing to run: user data dir is not isolated")
		quit(2)
		return
	sc = Score.new()
	root.add_child(sc)
	sc.program = "run"
	sc.drive = 1.0

func _process(delta: float) -> bool:
	if sc.country < 0:
		# first frame: the player is in the tree now (play() needs it)
		sc.debug_log = true
		sc.set_country(0)
		return false
	t += delta
	sc.update(delta)
	if phase == 0 and t > 9.5:
		var h: Array = sc.history
		_check(h.size() >= 2 and h[0] == "I" and h[1] == "A", "intro then verse (%s)" % [h])
		_check(sc.last_late >= 0.0 and sc.last_late < 0.05, "section change noticed %.3f s late (compensated by the start offset)" % sc.last_late)
		_check(not sc._use_wall and sc._master() != null and sc._master().playing, "audio clock available and the section is really playing")
		_check(sc._gain[1] > 0.99 and sc._gain[3] < 0.01, "running: drums on, lead off (%s)" % [sc._gain])
		_check(sc._sets.size() <= 2, "old section freed after its tail (%d sets)" % sc._sets.size())
		# a new country: the old song fades out over 3 s, then the new one starts
		sc.set_country(1)
		_check(sc.waiting() and sc.country == 0, "new country waits for the old song to fade out")
		t_switch = t
		phase = 1
	elif phase == 1 and t > t_switch + sc.COUNTRY_OUT - 0.4:
		_check(sc.waiting() and sc.country == 0, "no overlap: the new song waits while the old one fades")
		_check(sc._sets[-1].fade < 0.2 and sc._sets[-1].fade > 0.0, "old song almost faded out (fade %.2f)" % sc._sets[-1].fade)
		phase = 2
	elif phase == 2 and t > t_switch + sc.COUNTRY_OUT + sc.COUNTRY_GAP + 0.5:
		_check(not sc.waiting() and sc.country == 1 and sc.history[-1] == "I", "new country starts with its intro right after the fade (%s)" % [sc.history])
		print("score live: %s" % ("OK" if fails == 0 else "%d failures" % fails))
		sc.shutdown()
		sc.free()
		quit(1 if fails > 0 else 0)
	return false

func _check(c: bool, m: String) -> void:
	if not c:
		fails += 1
		print("FAIL: score live: ", m)
