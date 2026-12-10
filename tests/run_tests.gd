extends SceneTree
## Headless test suite. Run: tools/test.sh
## Refuses to run unless user data is redirected to an isolated directory.

const Track = preload("res://scripts/track.gd")
const Sim = preload("res://scripts/sim.gd")
const Tailwind = preload("res://scripts/tailwind.gd")
const Save = preload("res://scripts/save.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const Maint = preload("res://scripts/maint.gd")
const Missions = preload("res://scripts/missions.gd")
const StoryData = preload("res://scripts/story/story_data.gd")
const Score = preload("res://scripts/score.gd")
const ScoreData = preload("res://scripts/score_data.gd")
const Bindings = preload("res://scripts/bindings.gd")
const Access = preload("res://scripts/access.gd")
const Share = preload("res://scripts/share.gd")
const Letters = preload("res://scripts/letters.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	var data_dir := OS.get_user_data_dir()
	if not OS.has_environment("KAVI_TEST_ISOLATED") or not data_dir.begins_with(OS.get_environment("KAVI_TEST_ISOLATED")):
		push_error("Refusing to run: user data dir is not isolated (%s)" % data_dir)
		quit(2)
		return
	# Quick runs between small changes: --only=test_tutorial,test_verbs (after `--`)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			for t in a.trim_prefix("--only=").split(","):
				call(t)
			print("checks: %d  failures: %d (only %s)" % [checks, failures, a.trim_prefix("--only=")])
			quit(1 if failures > 0 or checks == 0 else 0)
			return
	test_fairness()
	test_unfair_detected()
	test_smooth_start()
	test_tutorial()
	test_verbs()
	test_tailwind()
	test_save_roundtrip()
	test_save_recovery()
	test_ads_hidden()
	test_release_switches()
	test_fair_speed()
	test_no_auto_slide()
	test_maint_tasks()
	test_maint_pointer_paths()
	test_maint_keys()
	test_maint_zone()
	test_endless_ramp_fair()
	test_version_numbers()
	test_maint_no_repeat()
	test_daily_towers()
	test_cloud_save()
	test_languages()
	test_score_data()
	test_missions()
	test_story_data()
	test_letters()
	test_score_logic()
	test_key_bindings()
	test_save_code()
	test_text_size()
	test_share_picture()
	print("checks: %d  failures: %d" % [checks, failures])
	quit(1 if failures > 0 or checks < 100 else 0)

func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", msg)

func all_types() -> Array:
	return [Track.HURDLE, Track.BEAM, Track.GAP, Track.WIDE_GAP, Track.GATE, Track.BELL, Track.BLOOM, Track.CART, Track.FLOCK, Track.TOWER]

## The bot must clear every generated segment end to end on the real sim.
func test_fairness() -> void:
	var total := 0
	var fixes := 0
	var drops := 0
	for seed_i in 160:
		var tr = Track.new()
		var sp := 520.0 + float(seed_i % 8) * 60.0
		var diff := float(seed_i % 5) / 4.0
		var end: float = tr.gen_segment(0.0, 35.0, sp, diff, all_types(), seed_i * 7919 + 13, seed_i % 3 == 0, true)
		var fail_i: int = tr.bot_run(tr.obs, 0.0, end, sp)
		check(fail_i < 0, "seed %d sp %.0f diff %.2f: bot failed at obstacle %d (%s)" % [seed_i, sp, diff, fail_i,
			Track.NAMES[tr.obs[fail_i].t] if fail_i >= 0 else ""])
		total += tr.obs.size()
		fixes += tr.validation_fixes
		drops += tr.validation_drops
	check(total > 160 * 12, "generator produces enough obstacles (%d)" % total)
	print("fairness: %d obstacles, %d spacing fixes, %d drops" % [total, fixes, drops])

## A deliberately impossible layout must be caught by the validator.
## Every stretch starts with ~3 s of free running, and the first quarter is
## sparser than the last (the ramp gets harder).
func test_smooth_start() -> void:
	var early := 0
	var late := 0
	for seed_i in 40:
		var tr = Track.new()
		var sp := 560.0
		tr.gen_segment(0.0, 55.0, sp, 0.8, all_types(), seed_i * 31 + 5, false, true)
		check(tr.obs.size() > 0 and tr.obs[0].x >= sp * 2.9, "seed %d: first obstacle after the lead-in (%.0f px)" % [seed_i, tr.obs[0].x if tr.obs.size() > 0 else -1.0])
		for o in tr.obs:
			if o.x < sp * 55.0 * 0.25: early += 1
			elif o.x > sp * 55.0 * 0.75: late += 1
	check(late > early * 1.3, "difficulty ramps up within a stretch (early %d, late %d)" % [early, late])

## The tutorial course is clearable, every lesson prompts, and a player who
## does each prompted move (autopilot) finishes without failing.
func test_tutorial() -> void:
	var tr = Track.new()
	var end: float = Tutorial.build(tr)
	check(tr.bot_run(tr.obs.duplicate(true), 0.0, end, Tutorial.SPEED) < 0, "tutorial course is clearable")
	var tu = Tutorial.new()
	var s = Sim.new()
	s.track = tr
	s.v = Tutorial.SPEED
	var none := {"jump_pressed": false, "jump_held": false, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	var frozen_ticks := 0
	for i in 120 * 120:
		var f = tu.filter(none, s, 1.0 / 120.0, true)
		if f == null:
			frozen_ticks += 1
			continue
		s.step(1.0 / 120.0, f)
		if s.dead or s.x > end:
			break
	check(not s.dead and s.x > end, "autopilot finishes the tutorial (dead=%s x=%.0f end=%.0f)" % [s.dead, s.x, end])
	check(tu.lessons >= Tutorial.TOTAL_LESSONS, "all lessons prompted (%d of %d)" % [tu.lessons, Tutorial.TOTAL_LESSONS])
	check(frozen_ticks > 0, "game freezes on prompts")
	# A player who ignores a prompt never moves on: the game waits for them.
	var tu2 = Tutorial.new()
	var s2 = Sim.new()
	s2.track = tr
	s2.v = Tutorial.SPEED
	for i in 120 * 10:
		var f2 = tu2.filter(none, s2, 1.0 / 120.0, false)
		if f2 != null:
			s2.step(1.0 / 120.0, f2)
	check(not s2.dead and tu2.waiting == "jump", "first prompt waits for HOP (waiting=%s)" % tu2.waiting)

func test_unfair_detected() -> void:
	var tr = Track.new()
	var rng := RandomNumberGenerator.new()
	var a := Track.make(Track.HURDLE, 600.0, 520.0, rng)
	var b := Track.make(Track.BEAM, 600.0 + a.w + 5.0, 520.0, rng) # beam right on top of the hurdle exit
	var w := Track.make(Track.GAP, 1400.0, 520.0, rng)
	w.w = 520.0 * 1.6 # too wide even with hover
	var placed := [a, b, w]
	check(tr.bot_run(placed, 0.0, 3000.0, 520.0) >= 0, "impossible layout is detected")

func run_scripted(tr, sp: float, script: Callable, secs: float):
	var s = Sim.new()
	s.track = tr
	s.v = sp
	for i in int(secs * 120.0):
		s.step(1.0 / 120.0, script.call(s))
		if s.dead:
			break
	return s

func test_verbs() -> void:
	var rng := RandomNumberGenerator.new()
	var none := func(_s): return {"jump_pressed": false, "jump_held": false, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	# Running into a hurdle without input fails.
	var tr = Track.new()
	tr.obs = [Track.make(Track.HURDLE, 500.0, 520.0, rng)]
	var s = run_scripted(tr, 520.0, none, 2.0)
	check(s.dead and s.fail_reason == "hurdle", "idle run hits hurdle")
	# Tap vs hold: held jump goes higher.
	var tr2 = Track.new()
	var peak_hold := 0.0
	var peak_tap := 0.0
	for mode in 2:
		var ss = Sim.new()
		ss.track = tr2
		var peak := 0.0
		for i in 120:
			var held: bool = mode == 0 or i < 4
			ss.step(1.0 / 120.0, {"jump_pressed": i == 0, "jump_held": held, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false})
			peak = minf(peak, ss.y)
		if mode == 0: peak_hold = -peak
		else: peak_tap = -peak
	check(peak_hold > 170.0 and peak_tap < peak_hold * 0.6, "variable jump height (hold %.0f, tap %.0f)" % [peak_hold, peak_tap])
	# Wide gap needs hover; plain hop falls.
	var tr3 = Track.new()
	var g := Track.make(Track.WIDE_GAP, 400.0, 520.0, rng)
	tr3.obs = [g]
	var tap_at_edge := func(s2):
		var d: float = g.x - (s2.x + Sim.HALF_W)
		return {"jump_pressed": s2.on_ground and d <= 2.0, "jump_held": not s2.on_ground and s2.vy < 0, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	s = run_scripted(tr3, 520.0, tap_at_edge, 3.0)
	check(s.dead and s.fail_reason == "fall", "wide gap without hover falls")
	g.passed = false
	var hover_edge := func(s2):
		var d: float = g.x - (s2.x + Sim.HALF_W)
		return {"jump_pressed": s2.on_ground and d <= 2.0, "jump_held": true, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	s = run_scripted(tr3, 520.0, hover_edge, 3.0)
	check(not s.dead, "wide gap with hover is crossed")
	# Gate blocks until gusted.
	var tr4 = Track.new()
	tr4.obs = [Track.make(Track.GATE, 600.0, 520.0, rng)]
	s = run_scripted(tr4, 520.0, none, 2.0)
	check(s.dead, "closed gate blocks")
	# Bloom wall needs a dive bounce.
	var tr5 = Track.new()
	tr5.obs = [Track.make(Track.BLOOM, 800.0, 520.0, rng)]
	var plain_jump := func(s2):
		var d: float = tr5.obs[0].wall_x - (s2.x + Sim.HALF_W)
		return {"jump_pressed": s2.on_ground and d < 90.0, "jump_held": true, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	s = run_scripted(tr5, 520.0, plain_jump, 3.0)
	check(s.dead, "bloom wall cannot be hopped")
	# Bot dive onto the bloom: exactly one strong bounce, no re-slam loop.
	var tr7 = Track.new()
	tr7.obs = [Track.make(Track.BLOOM, 800.0, 520.0, rng)]
	var s7 = Sim.new()
	s7.track = tr7
	var strong_bounces := 0
	for i in 400:
		s7.step(1.0 / 120.0, Track.bot_input(s7))
		for e in s7.events:
			if e.type == "bloom" and e.strong:
				strong_bounces += 1
	check(not s7.dead and strong_bounces == 1, "bloom bounces once (got %d)" % strong_bounces)
	# Kind mode never fails.
	var tr6 = Track.new()
	tr6.gen_segment(0.0, 20.0, 520.0, 1.0, all_types(), 99, false, true)
	var ks = Sim.new()
	ks.track = tr6
	ks.kind_mode = true
	for i in 20 * 120:
		ks.step(1.0 / 120.0, none.call(ks))
	check(not ks.dead, "kind mode never fails")

func test_tailwind() -> void:
	var tw = Tailwind.new()
	check(tw.tier() == 1, "starts at x1")
	for i in 3: tw.perfect()
	check(tw.tier() == 2, "3 perfects -> x2")
	for i in 5: tw.perfect()
	check(tw.tier() == 3, "8 perfects -> x3")
	for i in 7: tw.perfect()
	check(tw.tier() == 4, "15 perfects -> x4")
	tw.mistake()
	check(tw.tier() == 3, "mistake drops one tier, not a reset")
	tw.mistake(); tw.mistake(); tw.mistake()
	check(tw.tier() == 1, "floor is x1")

func test_save_roundtrip() -> void:
	var sv = Save.new()
	sv.data.best_endless = 1234
	sv.save()
	var sv2 = Save.new()
	sv2.load_data()
	check(sv2.data.best_endless == 1234, "save roundtrip in isolated dir")

## Save protection (0.8.46): damaged, empty, missing and wrongly typed saves
## never crash or lose progress that a backup still has; 0.8.44-era saves load.
func _wipe_saves() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for f in d.get_files():
		if f.begins_with("kavi_save"):
			d.remove(f)

func _corrupt_count() -> int:
	var n := 0
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("kavi_save.corrupt-"):
			n += 1
	return n

func _put(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()

func test_save_recovery() -> void:
	_wipe_saves()
	# two saves: the second becomes the main file, the first the backup
	var a = Save.new()
	a.data.stamps = 10
	check(a.save(), "save: writes")
	a.data.stamps = 11
	a.save()
	check(FileAccess.file_exists(Save.BAK) and not FileAccess.file_exists(Save.TMP), "save: backup kept, no temp file left")
	check(JSON.parse_string(FileAccess.get_file_as_string(Save.BAK)).stamps == 10, "save: backup holds the previous save")
	var main_txt := FileAccess.get_file_as_string(Save.PATH)
	check(JSON.parse_string(main_txt).save_version == Save.SAVE_VERSION, "save: version written")
	# truncated main file (crash mid-write) -> backup, damaged copy kept
	_put(Save.PATH, main_txt.substr(0, main_txt.length() / 2))
	var b = Save.new()
	b.load_data()
	check(b.recovered == "bak" and int(b.data.stamps) == 10, "save: truncated file recovers from the backup (%s, %s)" % [b.recovered, b.data.stamps])
	check(_corrupt_count() == 1, "save: the damaged file is kept aside")
	check(Save._read_valid(Save.PATH) != null, "save: a good main file is written back after recovery")
	# empty main file -> backup
	_put(Save.PATH, "")
	var c = Save.new()
	c.load_data()
	check(c.recovered == "bak", "save: empty file recovers from the backup")
	# not JSON, no backup -> defaults, no crash
	_wipe_saves()
	_put(Save.PATH, "this is not json {")
	var d = Save.new()
	d.load_data()
	check(d.recovered == "defaults" and int(d.data.stamps) == 0 and d.data.settings is Dictionary, "save: unreadable file and no backup -> clean defaults")
	# JSON but not a KAVI save ({} or a list) -> treated as damaged
	_wipe_saves()
	_put(Save.PATH, "{}")
	var e = Save.new()
	e.load_data()
	check(e.recovered == "defaults", "save: an empty object is not taken as a save")
	# interrupted between the two renames: main missing, temp complete
	_wipe_saves()
	var f0 = Save.new()
	f0.data.best_endless = 777
	_put(Save.TMP, JSON.stringify(f0.data))
	var f = Save.new()
	f.load_data()
	check(f.recovered == "tmp" and int(f.data.best_endless) == 777, "save: a complete temp file is used when the main file is missing")
	# no files at all: a new player, nothing flagged
	_wipe_saves()
	var g = Save.new()
	g.load_data()
	check(g.recovered == "" and int(g.data.runs) == 0, "save: first launch is a clean new game")
	# wrong kinds of values keep the defaults, the rest loads
	_put(Save.PATH, JSON.stringify({"settings": 5, "stamps": "lots", "seen_hints": {"x": 1}, "runs": 9, "wear": [], "best_endless": 50}))
	var h = Save.new()
	h.load_data()
	check(h.data.settings is Dictionary and h.data.settings.has("music"), "save: a broken settings value keeps the default settings")
	check(int(h.data.stamps) == 0 and h.data.seen_hints is Array and h.data.wear is Dictionary, "save: wrongly typed values keep their defaults")
	check(int(h.data.runs) == 9 and int(h.data.best_endless) == 50, "save: good values next to bad ones still load")
	# an 0.8.44.2 save (version 1) loads with all progress and is upgraded
	_wipe_saves()
	_put(Save.PATH, FileAccess.get_file_as_string("res://tests/fixtures/saves/v1-0.8.44.2.json"))
	var v = Save.new()
	v.load_data()
	check(v.loaded_version == 1 and v.recovered == "", "save: old save read as version 1")
	check(int(v.data.stamps) == 37 and int(v.data.best_endless) == 4210 and int(v.data.story_chapter) == 2 and v.data.tutorial_done, "save: old progress kept")
	check(v.data.wear.helmet == "explorer" and v.data.owned.has("sunset") and v.data.seen_hints.size() == 2, "save: old outfits and hints kept")
	check(is_equal_approx(float(v.data.settings.world), Save.DEFAULT_WORLD_VOLUME) and is_equal_approx(float(v.data.settings.music), 0.6), "save: old settings kept, old default world volume migrated")
	check(v.data.missions is Dictionary and v.data.story is Dictionary and v.data.settings.has("gx_fps"), "save: new keys get defaults")
	v.save()
	check(JSON.parse_string(FileAccess.get_file_as_string(Save.PATH)).save_version == 2, "save: upgraded to version 2 on the next save")
	_wipe_saves()

## 0.8.46 (owner): ad offers are hidden until a real family-safe provider exists.
func test_ads_hidden() -> void:
	const Ads = preload("res://scripts/ads.gd")
	var sv = Save.new()
	sv.isolated = true
	var ads = Ads.new()
	ads.save = sv
	check(not Ads.ENABLED and not ads.can_show(), "ads: no ad offer is shown in this build")

## 0.8.46 release switches (owner): Garage prices on, dev Labs hidden, and a
## look picked during the free preview is kept, not taken away.
func test_release_switches() -> void:
	const Looks = preload("res://scripts/looks.gd")
	const Maint = preload("res://scripts/maint.gd")
	const Dev = preload("res://scripts/dev.gd")
	check(not Dev.on(), "release: a run from source is not the developer build")
	check(not Looks.free_items(), "release: Garage items have prices again")
	check(not Maint.lab_visible(), "release: Maintenance and Story Labs hidden from Settings")
	# only the developer preset may carry the dev feature; every release preset must not
	var cf := ConfigFile.new()
	check(cf.load("res://export_presets.cfg") == OK, "release: export presets readable")
	var dev_presets: Array = []
	var names: Array = []
	for sec in cf.get_sections():
		if sec.count(".") != 1:
			continue
		var pname := str(cf.get_value(sec, "name", ""))
		names.append(pname)
		if "kavi_dev" in str(cf.get_value(sec, "custom_features", "")).split(","):
			dev_presets.append(pname)
	check(dev_presets == ["Linux-Dev"], "release: only Linux-Dev carries kavi_dev (found %s)" % str(dev_presets))
	for want in ["Linux", "Windows", "Web", "Web-Portal", "Android"]:
		check(want in names and not (want in dev_presets), "release: preset %s exists and has no dev tools" % want)
	var d := {"wear": {"suit": 3, "scarf": 7, "paint": 0}, "owned": {"suit": [0], "scarf": [0, 1], "paint": [0]}}
	Looks.ensure(d)
	check(Looks.owns(d, "suit", 3) and Looks.owns(d, "scarf", 7), "release: worn preview items are kept")
	check(not Looks.owns(d, "suit", 4) and not Looks.owns(d, "scarf", 6), "release: other items still cost their price")
	check(bool(d.get("free_preview_kept", false)), "release: the keep-worn step is marked done")
	d.wear.suit = 5
	Looks.ensure(d)
	check(not Looks.owns(d, "suit", 5), "release: the keep-worn step runs only once")

## 0.8.46 (owner: fast runs felt unfair): a Swoop burst never applies with an
## obstacle close ahead, and gaps grow with speed.
func test_fair_speed() -> void:
	var none := {"jump_pressed": false, "jump_held": false, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	var tr = Track.new()
	tr.end_x = 99999.0
	var s = Sim.new()
	s.track = tr
	s.v = 600.0
	s.swoop_t = Sim.SWOOP_T
	for i in 30:
		s.step(1.0 / 120.0, none)
	check(s.cur_speed() > 600.0 * 1.25, "swoop: open road -> the burst applies (%.0f px/s)" % s.cur_speed())
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var tr2 = Track.new()
	tr2.end_x = 99999.0
	tr2.obs.append(Track.make(0, 400.0, 600.0, rng))   # a hurdle 0.67 s ahead
	var s2 = Sim.new()
	s2.track = tr2
	s2.v = 600.0
	s2.swoop_t = Sim.SWOOP_T
	for i in 30:
		s2.step(1.0 / 120.0, none)
	check(s2.cur_speed() < 600.0 * 1.02, "swoop: obstacle close ahead -> no burst (%.0f px/s)" % s2.cur_speed())
	check(is_equal_approx(Track.gap_scale(560.0), 1.0) and Track.gap_scale(1100.0) > 1.3, "gaps grow with speed (x%.2f at 1100 px/s)" % Track.gap_scale(1100.0))

## 0.8.28 regression: with no input, Kavi must NOT duck under a sign by himself.
func test_no_auto_slide() -> void:
	var tr = Track.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var o: Dictionary = Track.make(1, 900.0, 600.0, rng)   # BEAM
	tr.obs.append(o)
	tr.end_x = 3000.0
	var s = Sim.new()
	s.track = tr
	s.v = 600.0
	var none := {"jump_pressed": false, "jump_held": false, "down_pressed": false, "down_held": false, "gust_pressed": false, "letter_pressed": false}
	for i in 120 * 4:
		s.step(1.0 / 120.0, none)
		if s.dead:
			break
	check(s.dead, "with no input Kavi hits the sign (no automatic slide)")
	var s2 = Sim.new()
	s2.track = tr
	o.passed = false
	o.perf = false
	s2.v = 600.0
	var down := none.duplicate()
	for i in 120 * 4:
		down.down_held = s2.x > 650.0
		down.down_pressed = s2.x > 650.0 and s2.x < 660.0
		s2.step(1.0 / 120.0, down)
		if s2.dead:
			break
	check(not s2.dead, "holding down slides under the sign")

# ------------------------------------------------------------------ maintenance (0.8.44)
func _task(name: String, lvl: int, seed_v: int):
	var tk = Maint.TASKS[name].new()
	tk.setup(Maint.LEVELS[lvl][name].duplicate(), seed_v)
	tk.layout(Rect2(0, 0, 1060, 470))
	return tk

## Every random puzzle starts unsolved, survives random wrong moves, and is
## then always solvable (no state can block progress).
func test_maint_tasks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var bad := 0
	var n := 0
	for name in Maint.TASKS:
		for lvl in 3:
			for seed_i in 60:
				n += 1
				var tk = _task(name, lvl, seed_i * 131 + lvl)
				if tk.done:
					bad += 1
					continue
				for j in 40:          # random fiddling: keys, taps, drags
					match rng.randi() % 4:
						0: tk.nav(Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1)))
						1: tk.activate()
						2: tk.pointer(Vector2(rng.randf() * 1060, rng.randf() * 470), "down")
						3: tk.pointer(Vector2(rng.randf() * 1060, rng.randf() * 470), "up")
					tk.tick(0.05)
				var steps := 0
				while not tk.done and steps < 80:
					tk.solve_step()
					tk.tick(0.05)
					steps += 1
				if not tk.done:
					bad += 1
					print("FAIL: %s level %d seed %d not solvable" % [name, lvl, seed_i])
	check(bad == 0, "maintenance tasks: %d of %d puzzles broken" % [bad, n])
	print("maintenance: %d random puzzles start unsolved and stay solvable" % n)

## Mouse / touch: drag a cable, tap-then-tap a cable, flip a switch, roll the drums.
func test_maint_pointer_paths() -> void:
	for seed_i in 20:
		var c = _task("cables", 2, seed_i)
		var misses_before: int = c.misses
		# a wrong drop first: nothing breaks, the plug goes back
		var i0: int = 0
		var wrong: int = (c.sockets.find(c.kinds[i0]) + 1) % c.sockets.size()
		c.pointer(c.plug_pos[i0], "down")
		c.pointer(c._sock[wrong], "drag")
		c.pointer(c._sock[wrong], "up")
		check(c.conn[i0] == -1 and c.misses == misses_before + 1 and c.held == -1, "cables: a wrong drop bounces back")
		for i in c.kinds.size():
			for f in 30:
				c.tick(0.05)
			var j: int = c.sockets.find(c.kinds[i])
			if i % 2 == 0:   # drag
				c.pointer(c.plug_pos[i], "down")
				c.pointer(c._sock[j], "drag")
				c.pointer(c._sock[j], "up")
			else:            # tap the plug, then tap the socket
				c.pointer(c.plug_pos[i], "down")
				c.pointer(c.plug_pos[i], "up")
				c.pointer(c._sock[j], "down")
		check(c.done, "cables seed %d: solvable by drag and by tap-tap" % seed_i)
		var pw = _task("power", 2, seed_i)
		for i in pw.on.size():
			if not pw.on[i]:
				pw.pointer((pw._rects[i] as Rect2).get_center(), "down")
		check(pw.done, "power seed %d: solvable by tapping switches" % seed_i)
		var ad = _task("address", 2, seed_i)
		ad.pointer(ad._send.get_center(), "down")
		check(not ad.done and ad.wrong_t > 0.0, "address: SEND with wrong drums only blinks them")
		for i in ad.target.size():
			var guard := 0
			while ad.val[i] != ad.target[i] and guard < 12:
				ad.pointer((ad._drums[i] as Rect2).get_center() - Vector2(0, 60), "down")
				guard += 1
		ad.pointer(ad._send.get_center(), "down")
		check(ad.done, "address seed %d: solvable by tapping" % seed_i)

## Keys / D-pad only.
func test_maint_keys() -> void:
	for seed_i in 20:
		var pw = _task("power", 1, seed_i)
		for i in pw.on.size():
			pw.cursor = 0
			for r in i:
				pw.nav(Vector2i(1, 0))
			pw.nav(Vector2i(0, -1))
		check(pw.done, "power: keys only")
		var ad = _task("address", 1, seed_i)
		for i in ad.target.size():
			var guard := 0
			while ad.val[i] != ad.target[i] and guard < 12:
				ad.nav(Vector2i(0, -1))
				guard += 1
			ad.nav(Vector2i(1, 0))
		ad.activate()
		check(ad.done and ad.cursor == ad.target.size(), "address: keys only")
		var c = _task("cables", 1, seed_i)
		var guard2 := 0
		while not c.done and guard2 < 40:
			guard2 += 1
			var free: Array = c._free_cables()
			var i: int = free[0]
			c.cursor = i
			c.activate()                       # pick it up
			var j: int = c.sockets.find(c.kinds[i])
			c.cursor2 = 0
			for r in j:
				c.nav(Vector2i(0, 1))
			c.activate()                       # plug it in
		check(c.done, "cables: keys only")

## Stations keep a clear, solid road around them, so Kavi can always stop.
## 0.8.44.2: the next repair is never the same kind as the one just done.
func test_maint_no_repeat() -> void:
	var m = Maint.new()
	var bad := 0
	var last := ""
	for i in 300:
		var kind := "tower" if i % 4 == 3 else "relay"
		var tasks: Array = m._pick_tasks(kind)
		if tasks[0] == last:
			bad += 1
		last = tasks[-1]
	m.free()
	check(bad == 0, "stations: no repair repeats right after itself (relays and towers, %d repeats)" % bad)

## 0.8.46 (owner): Greek, Bulgarian and Romanian. The pattern engine, the
## real tables (placeholders, coverage) and the fonts that draw them.
func test_languages() -> void:
	const I18n = preload("res://scripts/i18n.gd")
	const Data = preload("res://scripts/i18n_data.gd")
	var t = I18n.new()
	t.table = {"%d m": "%d μ", "Chapter %d · %s": "Κεφάλαιο %d · %s", "Greece": "Ελλάδα", "Settings": "Ρυθμίσεις",
		"Relay R-%02d": "Αναμεταδότης R-%02d", "x%.1f faster": "x%.1f πιο γρήγορα", "%s · %s": "%s · %s"}
	t._build_patterns()
	check(String(t._get_message(&"Settings", &"")) == "Ρυθμίσεις", "languages: an exact line")
	check(String(t._get_message(&"1200 m", &"")) == "1200 μ", "languages: a line with a number")
	check(String(t._get_message(&"Chapter 2 · Greece", &"")) == "Κεφάλαιο 2 · Ελλάδα", "languages: a filled-in name is translated too")
	check(String(t._get_message(&"Relay R-05", &"")) == "Αναμεταδότης R-05", "languages: zero-padded numbers keep their padding")
	check(String(t._get_message(&"x1.5 faster", &"")) == "x1.5 πιο γρήγορα", "languages: decimals")
	check(String(t._get_message(&"35498", &"")) == "", "languages: plain numbers pass through")
	check(String(t._get_message(&"Lia · Kavi", &"")) == "", "languages: a placeholder-only pattern never matches")
	var ph := RegEx.new()
	ph.compile("%%|%[-+0 ]*\\d*(?:\\.\\d+)?[sdfx]")
	var keys: Array = []
	var f := FileAccess.open("res://tools/i18n/en.tsv", FileAccess.READ)
	while f != null and not f.eof_reached():
		var line := f.get_line()
		if line != "":
			keys.append(line.get_slice("\t", 0))
	check(keys.size() > 500, "languages: en.tsv lists the English lines (%d)" % keys.size())
	for code in ["el", "bg", "ro"]:
		check(Data.TABLES.has(code), "languages: %s is built" % code)
		var tab: Dictionary = Data.TABLES.get(code, {})
		var bad := 0
		for k in tab:
			var a1: Array = ph.search_all(k).map(func(m): return m.get_string())
			var a2: Array = ph.search_all(tab[k]).map(func(m): return m.get_string())
			if a1 != a2:
				bad += 1
		check(bad == 0, "languages %s: every line keeps its placeholders (%d differ)" % [code, bad])
		check(tab.size() >= keys.size() * 0.85, "languages %s: at least 85%% of the lines are translated (%d of %d)" % [code, tab.size(), keys.size()])
	var greek: Font = load("res://assets/fonts/NotoSans-SemiBold.ttf")
	var body: Font = load("res://assets/fonts/Nunito.ttf")
	check(greek != null and greek.has_char(0x03B1) and greek.has_char(0x03A9), "languages: the bundled fallback draws Greek")
	check(body != null and body.has_char(0x0431) and body.has_char(0x0219) and body.has_char(0x021B), "languages: Nunito draws Bulgarian and Romanian ș ț")

## 0.8.46 CrazyGames cloud save: a save from the cloud is checked like a file,
## taken in, and the newer copy wins by saved_at.
func test_cloud_save() -> void:
	const Save = preload("res://scripts/save.gd")
	var s = Save.new()
	s.isolated = true
	var other := (s.data as Dictionary).duplicate(true)
	other.stamps = 1234
	other.saved_at = 2000.0
	check(s.adopt_cloud(JSON.stringify(other)), "cloud save: a valid cloud save is taken in")
	check(int(s.data.stamps) == 1234, "cloud save: its progress arrives (stamps %d)" % int(s.data.stamps))
	check(not s.adopt_cloud("not a save"), "cloud save: junk is refused")
	check(Save.saved_time({"saved_at": 5.0}) > Save.saved_time({}), "cloud save: the newer copy is known")
	var pushed := []
	s.isolated = false
	s.cloud_push = func(t): pushed.append(t)
	s.isolated = true
	check(not s.cloud_push.is_valid() or pushed.is_empty(), "cloud save: an isolated (test) save never pushes")

## Just enough of main.gd for the station planner.
class FakeMain:
	var mode := "daily"
	var stage := "route"
	var seg_idx := 0
	var biome := 0
	var track = null
	var save := {"data": {"settings": {}}}
	func _daily_key() -> String:
		return "2026-12-07"

## 0.8.46 (owner: "add towers to daily relay"): the Daily Relay has relays
## and towers on the Endless plan, and the same repairs for every player.
func test_daily_towers() -> void:
	var runs: Array = []
	for r in 2:
		var fm := FakeMain.new()
		fm.track = Track.new()
		var m = Maint.new()
		m.main = fm
		m.reset()
		check(m.enabled(), "daily: stations are on in the Daily Relay")
		var kinds: Array = []
		var picks: Array = []
		for i in 8:
			fm.seg_idx = i
			var got: bool = m.plan_segment(i * 20000.0, i * 20000.0 + 15000.0)
			kinds.append(m.stations[-1].kind if got else "-")
			if got:
				picks.append(m.stations[-1].tasks)
		picks.append(m.rng.randi())
		runs.append({"kinds": kinds, "picks": picks})
		m.free()
	check(runs[0].kinds == ["-", "relay", "-", "tower", "-", "relay", "-", "tower"], "daily: a relay every other stretch, a tower every 4th (%s)" % str(runs[0].kinds))
	check(runs[0].picks == runs[1].picks, "daily: the same repairs and puzzles for everyone on the same day")

func test_version_numbers() -> void:
	var U = load("res://scripts/updates.gd")
	check(U._version_number("v0.8.44.2") == U._version_number("v0.8.44"), "updater: a fourth number never triggers an update")
	check(U._version_number("0.8.44") > U._version_number("0.8.43"), "updater: three-part versions still compare")
	check(U._version_number("v0.8.45") > U._version_number("0.8.44.9"), "updater: 0.8.45 is newer than 0.8.44.9")
	check(U._version_number("0.8.44.2") > U._version_number("0.8.43"), "updater: 0.8.44.2 is newer than 0.8.43")
	check(U._version_number("0.8") == -1 and U._version_number("1.2.x") == -1, "updater: bad tags are rejected")

## 0.8.44.2: the steeper Endless ramp (up to 1100 px/s, diff 0.95) stays fair.
func test_endless_ramp_fair() -> void:
	var bad := 0
	for lvl in 14:
		for seed_i in 6:
			var v := minf(560.0 + 46.0 * lvl, 1100.0)
			var tr = Track.new()
			var end: float = tr.gen_segment(0.0, 42.0, v, minf(0.2 + 0.16 * lvl, 0.95), all_types(), lvl * 1000 + seed_i, false, lvl >= 1)
			if tr.bot_run(tr.obs, 0.0, end, v) >= 0:
				bad += 1
	check(bad == 0, "endless ramp: every level 0-13 is beatable by the bot (%d unfair)" % bad)

func test_maint_zone() -> void:
	for seed_i in 40:
		var tr = Track.new()
		var end: float = tr.gen_segment(0.0, 35.0, 700.0, 1.0, all_types(), seed_i * 31 + 7, false, true)
		var sx := end * 0.55
		Maint.clear_zone(tr, sx)
		var bad := 0
		for o in tr.obs:
			if o.x + Track.obstacle_extent(o) >= sx - Maint.CLEAR_BEFORE and o.x <= sx + Maint.CLEAR_AFTER:
				bad += 1
		var x := sx - Maint.CLEAR_BEFORE + 10.0
		while x < sx + Maint.CLEAR_AFTER:
			if tr.hole_at(x):
				bad += 1
			x += 20.0
		check(bad == 0, "station zone seed %d is clear and solid" % seed_i)
		var fail_i: int = tr.bot_run(tr.obs, 0.0, end, 700.0)
		check(fail_i < 0, "station zone seed %d: the rest of the stretch stays fair" % seed_i)

## The rock score (2026-11-29): every section/layer file exists in both tiers,
## lasts its bars plus a ring-out, and the song forms only use real sections.
func test_score_data() -> void:
	check(ScoreData.COUNTRIES.size() == 4, "score: four countries")
	for c in ScoreData.COUNTRIES.size():
		var d: Dictionary = ScoreData.COUNTRIES[c]
		for s in ["I", "A", "B", "C", "S"]:
			check(d.sections.has(s), "score %s: section %s" % [d.key, s])
		check(d.sections.S.layers == [true, false, false, false], "score %s: Scenic View is L0 only" % d.key)
		for f in d.forms.values():
			for s in f:
				check(d.sections.has(s), "score %s: form uses section %s" % [d.key, s])
		for file in Score.files(c):
			var sec: String = file.get_slice("_", 0)
			var bars: float = d.sections[sec].bars if d.sections.has(sec) else 1.0
			var need: float = bars * float(d.bar_s)
			for tier in ["rock", "rock_lite"]:
				var p := "res://assets/music/%s/b%d_%s.ogg" % [tier, c, file]
				var st = load(p) if ResourceLoader.exists(p) else null
				check(st is AudioStreamOggVorbis, "score: %s exists" % p)
				if st is AudioStreamOggVorbis:
					var len: float = st.get_length()
					var ring := 2.0 if tier == "rock" else 0.4   # full tier keeps 2.5 s tails, the web tier 0.5 s
					check(len >= need + ring and len <= need + 3.0, "score: %s lasts %.2f s (bars need %.2f + %.1f s ring-out)" % [p, len, need, ring])

## Section choice by game state, without audio.
func test_score_logic() -> void:
	var sc = Score.new()
	sc._c = ScoreData.COUNTRIES[0]
	sc.country = 0
	sc._bar_s = float(sc._c.bar_s)
	sc.program = "run"
	sc.drive = 1.0
	sc.lead = 1.0
	sc.energy = 1.0
	check(sc.level() == 3, "score: Tailwind x3 + speed = all layers")
	var seen := []
	for i in 12:
		seen.append(sc._next())
	check(not seen.has("A"), "score: at full energy the verse is replaced by the chorus (%s)" % [seen])
	check(seen.has("C"), "score: a long chorus streak breaks into the bridge (%s)" % [seen])
	var b_run := 0
	var worst := 0
	for s in seen:
		b_run = b_run + 1 if s == "B" else 0
		worst = maxi(worst, b_run)
	check(worst <= 3, "score: at most 3 choruses in a row (%d)" % worst)
	sc.lead = 0.0
	sc.energy = 0.0
	check(sc.level() == 1, "score: plain running = drums and bass")
	check(sc._want() == [true, true, false, false], "score: plain running layers")
	sc.energy = 0.6
	check(sc._want()[2], "score: speed / heat brings in the guitars")
	sc.drive = 0.0
	check(sc._want() == [true, false, false, false], "score: in a break only L0 plays")
	sc._prev_state = "run"
	sc.set_state("recovery")
	check(sc._pending == "C" and not sc._pending_bar, "score: a break queues the bridge at the next phrase")
	sc._pending = ""
	sc.set_state("title")
	check(sc.program == "menu", "score: title = menu program")
	sc.set_state("scenic")
	check(sc.program == "scenic" and sc._pending == "S", "score: Scenic View jumps to its own arrangement")
	sc.set_state("run")
	check(sc.program == "run" and sc._pending == "I" and sc._pending_bar, "score: a run starts with the intro on the next bar")
	sc._streams = {"st_zone": AudioStreamWAV.new(), "st_tower": AudioStreamWAV.new()}
	sc.stinger("tower")
	sc.stinger("zone")
	check(sc._stinger_q == "zone", "score: a Zone stinger outranks the tower")
	sc.stinger("tower")
	check(sc._stinger_q == "zone", "score: the tower does not replace a queued Zone")
	sc.free()

## Missions and the Stamp Book (0.8.45): starters, progress, per-run reset,
## completion pays and sticks a stamp, a full page pays Sparks, no duplicates.
func test_missions() -> void:
	var sv = Save.new()
	sv.isolated = true
	var ms = Missions.new(sv)
	var act: Array = sv.data.missions.active
	check(act.size() == 3 and act[0].k == "perfect_run" and act[1].k == "bell" and act[2].k == "distance", "missions: three starters")
	ms.start_run()
	for i in 5:
		ms.note("perfect")
	check(act[0].p == 5, "missions: perfect moves count toward the per-run mission (%d)" % act[0].p)
	ms.start_run()
	check(act[0].p == 0, "missions: a per-run mission restarts each run")
	var stamps0: int = int(sv.data.stamps)
	ms.note("bell", 3, 2)
	var done: Array = ms.take_completed()
	check(done.size() == 1 and int(sv.data.stamps) == stamps0 + 50, "missions: finishing pays Stamps (%s)" % [done])
	check(int(sv.data.missions.book[2 * Missions.PAGE]) == 1, "missions: the stamp goes on the Danube page")
	var kinds := {}
	for m in sv.data.missions.active:
		kinds[m.k] = true
	check(kinds.size() == 3 and not kinds.has("bell"), "missions: the replacement is a different kind (%s)" % [kinds.keys()])
	ms.note("distance", 300)
	ms.note("distance", 200)
	check(int(sv.data.missions.active[2].p) == 300, "missions: distance keeps the best of the run, not the sum")
	var sparks0: int = int(sv.data.sparks)
	for i in Missions.PAGE * Missions.PAGES:
		ms._complete(sv.data.missions.active[0], 0)
	check(ms.stamps_total() == Missions.PAGE * Missions.PAGES, "missions: the book fills up (%d)" % ms.stamps_total())
	check(int(sv.data.sparks) == sparks0 + Missions.PAGE_SPARKS * Missions.PAGES, "missions: each full page pays Sparks")
	for m in sv.data.missions.active:
		check(Missions.text(m).length() > 5, "missions: text for %s" % m.k)

## The story data (0.8.45): every line has a unique translation key and an
## English text, every speaker and event is one the graphic novel knows.
func test_story_data() -> void:
	const WHO := ["", "narr", "kavi", "lia", "kholo", "lholo", "sys"]
	const EVENTS := ["title_card", "reveal_world", "relays_dark", "night_passes", "static_big", "spot_kavi", "spot_lia",
		"msg_out", "heart_to_kavi", "thanks_to_lia", "schedule_to_lia", "letters_many", "sparkles", "laugh", "hmph",
		"hearts_burst", "hearts_meet", "static", "stand_up", "the_end"]
	var keys := {}
	var ids := {}
	var seqs: Dictionary = StoryData.sequences()
	check(seqs.has("opening") and seqs.opening.size() == 9, "story: the opening has 9 panels")
	# the story's own score: every page names a mood, and every mood has its loop
	var NovelS = load("res://scripts/story/novel.gd")
	for seq in seqs:
		for p in seqs[seq]:
			check(NovelS.CUES.has(p.id), "story music: page %s has a cue" % p.id)
	var cue_names := {"end": true}
	for k in NovelS.CUES:
		cue_names[NovelS.CUES[k]] = true
	for c in cue_names:
		check(ResourceLoader.exists("res://assets/music/story/st_%s.ogg" % c), "story music: st_%s.ogg exists" % c)
	for seq in seqs:
		for p in seqs[seq]:
			check(not ids.has(p.id), "story: panel id %s is unique" % p.id)
			ids[p.id] = true
			check(str(p.get("title", "")) != "", "story: panel %s has a title" % p.id)
			for st in p.steps:
				var who := str(st.get("who", ""))
				check(WHO.has(who), "story: %s speaker '%s' is known" % [p.id, who])
				if who != "":
					var key := str(st.get("key", ""))
					check(key.begins_with("STORY_") and not keys.has(key) and str(st.get("en", "")) != "", "story: %s line %s has a unique key and English text" % [p.id, key])
					keys[key] = true
				if st.has("event"):
					check(EVENTS.has(str(st.event)), "story: %s event '%s' is known" % [p.id, st.event])
	check(seqs.opening[8].steps[-1].get("event", "") == "title_card", "story: the opening ends on the title card")

## 0.8.47 remappable controls: defaults are the old keys, choices survive a
## save and load, a taken key moves over, bad values fall back to the defaults.
func test_key_bindings() -> void:
	var sv = Save.new()
	sv.isolated = true
	var st: Dictionary = sv.data.settings
	check(Bindings.keys_for(st, "hop") == [KEY_W, KEY_UP, KEY_SPACE], "keys: Hop defaults are W, Up, Space")
	check(Bindings.keys_for(st, "scoot") == [KEY_S, KEY_DOWN] and Bindings.keys_for(st, "gust") == [KEY_X, KEY_J], "keys: Scoot and Gust defaults")
	check(Bindings.keys_for(st, "letter") == [KEY_C, KEY_K] and Bindings.keys_for(st, "pause") == [KEY_P], "keys: Letter and Pause defaults")
	check(Bindings.pad_for(st, "hop") == JOY_BUTTON_A and Bindings.pad_for(st, "scoot") == JOY_BUTTON_B and Bindings.pad_for(st, "gust") == JOY_BUTTON_X and Bindings.pad_for(st, "letter") == JOY_BUTTON_Y, "keys: controller defaults A B X Y")
	check(Bindings.hint(st, "hop", false) == "W / Up / Space" and Bindings.hint(st, "pause", false) == "P / Esc" and Bindings.hint(st, "hop", true) == "W / Up", "keys: the key bar reads as before by default")
	check(Bindings.set_key(st, "gust", KEY_G) and Bindings.keys_for(st, "gust") == [KEY_G], "keys: rebinding Gust to G")
	check(Bindings.hint(st, "gust", false) == "G", "keys: the key bar shows the player's key")
	check(not Bindings.set_key(st, "gust", KEY_ESCAPE) and Bindings.keys_for(st, "gust") == [KEY_G], "keys: Esc can't be taken")
	# a key another action uses is taken from it
	check(Bindings.set_key(st, "letter", KEY_G) and Bindings.keys_for(st, "letter") == [KEY_G], "keys: Letter takes G")
	check(Bindings.keys_for(st, "gust") == [KEY_C, KEY_K], "keys: Gust, left without a key, gets Letter's old keys (a swap)")
	check(Bindings.set_pad(st, "hop", JOY_BUTTON_RIGHT_SHOULDER) and Bindings.pad_for(st, "hop") == JOY_BUTTON_RIGHT_SHOULDER, "keys: a controller button")
	# save and load (JSON turns numbers into floats)
	var txt := JSON.stringify(sv.data)
	var back = Save.parse_text(txt)
	check(back != null, "keys: the save with keys parses")
	var sv2 = Save.new()
	sv2.isolated = true
	sv2._adopt(back)
	var st2: Dictionary = sv2.data.settings
	check(Bindings.keys_for(st2, "letter") == [KEY_G] and Bindings.pad_for(st2, "hop") == JOY_BUTTON_RIGHT_SHOULDER, "keys: choices survive save and load")
	check(Bindings.keys_for(st2, "scoot") == [KEY_S, KEY_DOWN], "keys: untouched actions keep their defaults")
	# damaged values fall back
	var bad := {"keys": {"hop": {"keys": ["x", -5, 99999999999], "pad": "A"}, "gust": 7}}
	check(Bindings.keys_for(bad, "hop") == [KEY_W, KEY_UP, KEY_SPACE] and Bindings.pad_for(bad, "hop") == JOY_BUTTON_A, "keys: bad values give the defaults")
	check(Bindings.keys_for(bad, "gust") == [KEY_X, KEY_J], "keys: a wrong kind of entry gives the defaults")
	var ev := InputEventKey.new()
	ev.keycode = KEY_G
	ev.pressed = true
	check(Bindings.pressed(st2, "letter", ev) and not Bindings.pressed(st2, "gust", ev), "keys: a press matches only its action")
	Bindings.reset(st2)
	check(Bindings.keys_for(st2, "letter") == [KEY_C, KEY_K] and Bindings.pad_for(st2, "hop") == JOY_BUTTON_A, "keys: reset to default")

## 0.8.47 save transfer: the code round-trips, bad codes are refused, and the
## same checks as loading apply. (Isolated saves only.)
func test_save_code() -> void:
	var sv = Save.new()
	sv.isolated = true
	sv.data.stamps = 42
	sv.data.sparks = 7
	sv.data.best_endless = 9100
	sv.data.settings.text_size = 1.4
	Bindings.set_key(sv.data.settings, "hop", KEY_H)
	var code: String = sv.export_code()
	check(code.begins_with("KAVI1:") and code.length() < 4000 and not code.contains("\n"), "save code: one compact line (%d chars)" % code.length())
	var sv2 = Save.new()
	sv2.isolated = true
	check(sv2.data.stamps == 0, "save code: a fresh save is empty")
	check(sv2.import_code(code) == "", "save code: a good code imports")
	check(sv2.data.stamps == 42 and sv2.data.sparks == 7 and sv2.data.best_endless == 9100, "save code: progress round trip")
	check(Bindings.keys_for(sv2.data.settings, "hop") == [KEY_H] and Access.text_k(sv2.data.settings) == 1.4, "save code: settings round trip")
	check(int(sv2.data.save_version) == Save.SAVE_VERSION, "save code: current save version")
	# whitespace from a clipboard is fine
	check(Save.read_code("  " + code.insert(20, "\n") + " \n").ok, "save code: line breaks and spaces are ignored")
	# bad codes change nothing
	sv2.data.stamps = 5
	for bad in ["", "hello", "KAVI1:", "KAVI1:12:abc:def", code.substr(0, code.length() - 6), code.replace("KAVI1:", "KAVI2:"), "{\"stamps\": 99}"]:
		check(sv2.import_code(bad) != "", "save code: refused (%s)" % bad.left(14))
	check(sv2.data.stamps == 5, "save code: a refused code leaves the save alone")
	# a code that holds a save-shaped file with no KAVI keys is refused like a file would be
	var raw := JSON.stringify({"hello": 1}).to_utf8_buffer()
	var b64 := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	var alien := "KAVI1:%d:%s:%s" % [raw.size(), b64.sha256_text().substr(0, 8), b64]
	check(not Save.read_code(alien).ok, "save code: not a KAVI save")
	# wrong kinds inside a good code keep the defaults (the same merge as loading)
	var raw2 := JSON.stringify({"stamps": "lots", "runs": 3, "settings": {"music": "loud"}}).to_utf8_buffer()
	var b2 := Marshalls.raw_to_base64(raw2.compress(FileAccess.COMPRESSION_DEFLATE))
	var odd := "KAVI1:%d:%s:%s" % [raw2.size(), b2.sha256_text().substr(0, 8), b2]
	check(sv2.import_code(odd) == "" and sv2.data.stamps == 0 and sv2.data.runs == 3 and is_equal_approx(sv2.data.settings.music, 0.8), "save code: wrong kinds keep the defaults")

func test_text_size() -> void:
	check(Access.TEXT_VALUES == [1.0, 1.2, 1.4], "text size: Normal, Large, Larger are 1.0, 1.2, 1.4")
	check(Access.text_k({}) == 1.0 and Access.text_k({"text_size": 1.2}) == 1.2 and Access.text_k({"text_size": 1.4}) == 1.4, "text size: values")
	check(Access.text_k({"text_size": "big"}) == 1.0 and Access.text_k({"text_size": 3.0}) == 1.0, "text size: a bad value is Normal")
	check(Access.scaled(30, {}) == 30 and Access.scaled(30, {"text_size": 1.2}) == 36 and Access.scaled(30, {"text_size": 1.4}) == 42, "text size: menu text scales by the factor")
	check(Access.scaled(80, {"text_size": 1.4}) == 96, "text size: big titles grow by half as much")
	check(not Access.contrast({}) and Access.contrast({"high_contrast": true}), "high contrast: off by default")
	var sv = Save.new()
	check(Access.text_k(sv.data.settings) == 1.0 and not Access.contrast(sv.data.settings), "text size: the save defaults")

func test_share_picture() -> void:
	check(Share.file_name({"year": 2026, "month": 12, "day": 8, "hour": 9, "minute": 5, "second": 3}) == "kavi-score-20261208-090503.png", "share: file name")
	var l: Dictionary = Share.card_lines({"score": 1234, "dist": 567, "best": 2000, "new_best": false}, "daily", "2026-12-08")
	check(l.score == "1234" and l.mode == "Daily Relay" and l.date == "2026-12-08", "share: Daily card has score, mode and date")
	check(Share.card_lines({"score": 1}, "endless", "2026-12-08").date == "", "share: only Daily shows a date")
	var dir := OS.get_user_data_dir().path_join("share-test")
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var path := Share.save_png(dir, "t.png", img.save_png_to_buffer())
	check(path != "" and FileAccess.file_exists(path), "share: the PNG is written to the folder it is given")
	check(Share.save_png("", "t.png", img.save_png_to_buffer()) == "", "share: no folder, no file")

## Letters & Memories: the data, the save field, the album counts and where an
## envelope may lie (never in an obstacle, never a letter already found).
func test_letters() -> void:
	var L: Array = StoryData.LETTERS
	check(L.size() == 8, "letters: 8 letters")
	var ids := {}
	var per := [0, 0, 0, 0]
	for l in L:
		check(not ids.has(l.id) and str(l.title) != "" and str(l.text) != "", "letters: %s has a unique id, a title and a text" % l.id)
		ids[l.id] = true
		per[int(l.country)] += 1
	check(per == [2, 2, 2, 2], "letters: two per country")
	# old saves (no story.letters) still load
	_wipe_saves()
	for fx in ["v1-0.8.44.2.json", "v2-story-before-letters.json"]:
		_put(Save.PATH, FileAccess.get_file_as_string("res://tests/fixtures/saves/" + fx))
		var sv = Save.new()
		sv.load_data()
		check(sv.data.story is Dictionary and sv.data.story.letters is Array and sv.data.story.letters.is_empty(), "letters: old save %s loads with no letters" % fx)
		check(Letters.count_found(sv.data) == 0, "letters: old save %s has an empty album" % fx)
	var keep = Save.new()
	check(keep.data.story.letters is Array and keep.data.story.letters.is_empty(), "letters: new saves start with none")
	_wipe_saves()
	# album count logic
	var d := {"story": {"seen": {}, "letters": ["l1", "l1", "zz", 7, "l4"]}}
	check(Letters.found_ids(d) == ["l1", "l4"], "letters: found list ignores duplicates and unknown ids")
	check(Letters.count_found(d) == 2, "letters: count of found")
	check(Letters.add_found(d, "l2") and not Letters.add_found(d, "l2") and not Letters.add_found(d, "nope"), "letters: a letter is added once")
	check(Letters.count_found(d) == 3 and Letters.count_found({}) == 0 and Letters.count_found({"story": {"letters": 5}}) == 0, "letters: count after adding, and for damaged saves")
	check(Letters.missing_for(0, d).is_empty() and Letters.missing_for(1, d).size() == 1 and Letters.missing_for(3, d).size() == 2, "letters: missing per country")
	# placement: never inside an obstacle, over several seeds and chapters
	var spots_total := 0
	for ch in 4:
		for seed_v in 24:
			var tr_ := Track.new()
			var sp: float = [550.0, 610.0, 670.0, 730.0][ch]
			var x0 := 1000.0 + seed_v * 37.0
			var end := tr_.gen_segment(x0, 62.0, sp, [0.26, 0.5, 0.64, 0.78][ch], all_types(), seed_v * 7919 + ch, false, ch >= 1)
			var xs: Array = Letters.spots(tr_.obs, x0, end, sp, 2)
			spots_total += xs.size()
			for x in xs:
				check(x > x0 and x < end, "letters: seed %d ch %d spot is inside the stretch" % [seed_v, ch])
				for o in tr_.obs:
					if x > o.x - 120.0 and x < o.x + Track.obstacle_extent(o) + 120.0:
						check(false, "letters: seed %d ch %d spot %.0f is near an obstacle at %.0f" % [seed_v, ch, x, o.x])
	check(spots_total >= 4 * 24, "letters: most stretches have room for both envelopes (%d)" % spots_total)
	# a found letter is never placed again
	var have := {"story": {"letters": ["l1", "l3"]}}
	for c in 4:
		for l in Letters.missing_for(c, have):
			check(l.id != "l1" and l.id != "l3", "letters: found %s is not placed again" % l.id)
	check(Letters.missing_for(0, have).size() == 1 and Letters.missing_for(0, have)[0].id == "l2", "letters: only the unfound letter of a country remains")
	var all := {"story": {"letters": []}}
	for l in L:
		Letters.add_found(all, l.id)
	check(Letters.count_found(all) == 8 and Letters.missing_for(2, all).is_empty() and Letters.spots([], 0.0, 5000.0, 600.0, 0).is_empty(), "letters: nothing to place when all are found")
