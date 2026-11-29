extends Node
## Maintenance encounters (Phase I, 0.8.44): small relays and major towers.
##
## Flow:  run -> approach (Kavi slows and stops by the cabinet) -> panel opens
## -> one or more repair tasks -> restoration (lights, hum, a signal pulse to
## the horizon) -> a quiet rest -> Continue -> run.
##
## The controller owns the flow; the tasks live in their own files (TASKS) and
## the device UI in maint_panel.gd. main.gd only forwards input and asks
## check_run() each tick. During an encounter main is in state "maint": the
## sim is frozen, no obstacle can reach Kavi, the runner controls are hidden,
## and the music eases to its calm layer.
##
## Off by default: stations only appear in the Maintenance Lab (dev) or when
## "Stations in runs" is switched on there. The daily run never gets them.
## Story hooks: the signals below carry plain dictionaries; nothing listens
## yet except the capture director.

const Art = preload("res://scripts/art.gd")
const MTask = preload("res://scripts/mtask.gd")
const MaintPanel = preload("res://scripts/maint_panel.gd")

## The task registry. A new task = a new mtask_*.gd file + one line here.
const TASKS := {
	"power": preload("res://scripts/mtask_power.gd"),
	"cables": preload("res://scripts/mtask_cables.gd"),
	"address": preload("res://scripts/mtask_address.gd"),
}

## DEV FLAG (like Looks.DEV_FREE): shows the Maintenance Lab in Settings.
## Turn off before a store release (ship checklist).
const LAB := true

## The Lab never shows in the CrazyGames portal build.
static func lab_visible() -> bool:
	return LAB and not OS.has_feature("portal")

## Pacing and difficulty. Lab rows edit the saved copies of these keys.
const DEFAULTS := {
	"maint_stations": true,   # stations inside Story and Endless runs (0.8.44.2: on)
	"maint_rest": "button",   # "button": wait for Continue; "auto": go on by itself
	"maint_rest_s": 6.0,      # auto-continue delay
	"maint_level": 1,         # 0 easy, 1 normal, 2 big panels
	"maint_heal": true,       # a repaired relay gives back one heart (checkpoint role)
	"maint_at": 0.55,         # where in a stretch the relay stands (0..1)
	"maint_tower_every": 4,   # Endless: every Nth stretch gets a tower instead
}
const LEVELS := [
	{"power": {"switches": 3}, "cables": {"cables": 3}, "address": {"digits": 2, "top": 5}},
	{"power": {"switches": 4}, "cables": {"cables": 3}, "address": {"digits": 3, "top": 9}},
	{"power": {"switches": 6}, "cables": {"cables": 5}, "address": {"digits": 4, "top": 9}},
]
const CLEAR_BEFORE := 1100.0   # no obstacles this far before a station...
const CLEAR_AFTER := 1500.0    # ...and this far after it
const STOP_BACK := {"relay": 112.0, "tower": 150.0}   # Kavi stops this far left of the station
const RESTORE_LEN := {"relay": 2.8, "tower": 5.2}
const COUNTRY_TOWERS := ["Lighthouse Mast", "Forest Mast", "River Mast", "Summit Mast"]

signal encounter_started(info: Dictionary)
signal task_started(info: Dictionary)
signal task_completed(info: Dictionary)
signal relay_repaired(info: Dictionary)
signal tower_restored(info: Dictionary)
signal signal_established(info: Dictionary)
signal region_completed(info: Dictionary)
signal encounter_finished(info: Dictionary)

var main
var panel
var stations: Array = []       # {id, x, kind, tasks, state, variant, door, lights, restore_t, pulse_t}
var active: Dictionary = {}
var phase := ""                # arrive, open, task, task_done, restore, rest, leave
var phase_t := 0.0
var task_i := 0
var task = null
var lab_repeat := ""           # lab: spawn another station of this kind after each one
var lab_task := ""             # lab: a single task kind for the next station
var bot := false               # captures/tests: solve tasks automatically
var _bot_t := 0.0
var _sid := 0
var _last_task := ""
var _v0 := 0.0
var _x0 := 0.0
var _y0 := 0.0
var _stop_x := 0.0
var _warned := {}
var _cleared_hint := false
var t := 0.0

func setup(m) -> void:
	main = m
	panel = MaintPanel.new()
	panel.ctrl = self
	panel.font = main.font
	panel.font_body = main.font_body

func cfg(key: String):
	return main.save.data.settings.get(key, DEFAULTS[key])

func active_now() -> bool:
	return phase != ""

## Whether this mode gets stations at all.
func enabled() -> bool:
	if main.mode == "lab":
		return true
	return bool(cfg("maint_stations")) and main.mode in ["story", "endless"]

func reset() -> void:
	stations.clear()
	active = {}
	phase = ""
	task = null
	_warned = {}
	if panel:
		panel.close(true)

# ------------------------------------------------------------------ placement
## Place a station and keep the road around it clear of obstacles.
func add_station(x: float, kind: String, tasks: Array = []) -> Dictionary:
	_sid += 1
	if tasks.is_empty():
		tasks = _pick_tasks(kind)
	var st := {"id": _sid, "x": x, "kind": kind, "tasks": tasks, "state": "offline",
		"variant": _sid % 3, "door": 0.0, "lights": 0, "restore_t": -1.0, "pulse_t": -1.0,
		"name": _station_name(kind)}
	stations.append(st)
	clear_zone(main.track, x)
	return st

## Remove every obstacle (holes too) near a station; a passed rescue stays.
static func clear_zone(tr, x: float) -> void:
	var keep: Array = []
	for o in tr.obs:
		var outside: bool = o.x + tr.obstacle_extent(o) < x - CLEAR_BEFORE or o.x > x + CLEAR_AFTER
		if outside or (o.t == tr.RESCUE and o.get("passed", false)):
			keep.append(o)
	tr.obs = keep

func _station_name(kind: String) -> String:
	if kind == "tower":
		return COUNTRY_TOWERS[clampi(main.biome, 0, 3)]
	return "Relay R-%02d" % (_sid % 100)

## A relay gets one task, never the same kind twice in a row; a tower gets all
## three in a shuffled order.
func _pick_tasks(kind: String) -> Array:
	var names: Array = TASKS.keys()
	if kind == "tower":
		# 0.8.44.2 (owner): never the same repair twice in a row, towers too
		names.shuffle()
		if names[0] == _last_task:
			names.push_back(names.pop_front())
		_last_task = names[-1]
		return names
	if lab_task != "":
		return [lab_task]
	var pool := names.filter(func(n): return n != _last_task)
	var pick: String = pool[randi() % pool.size()]
	_last_task = pick
	return [pick]

## Called after a stretch is generated (story / endless): maybe add a station.
## Story: a relay mid-way through each stretch, the country's tower on its
## last stretch. Endless (0.8.44.2): a relay every other stretch and a tower
## every Nth, which opens the next zone (main.tower_zone_up).
func plan_segment(x0: float, x1: float) -> void:
	if not enabled() or main.mode == "lab" or x1 - x0 < 6000.0:
		return
	var kind := "relay"
	var every := int(cfg("maint_tower_every"))
	if main.mode == "story" and main.stage == "route":
		kind = "tower"
	elif main.mode == "endless":
		if every > 0 and main.seg_idx % every == every - 1:
			kind = "tower"
		elif main.seg_idx % 2 == 0:
			return
	# 0.8.45 (owner: one rest stop per stretch): the station stands at the end
	# of its stretch, so the repair, the greeting and the rest are one stop
	add_station(maxf(x1 - 320.0, x0 + 3000.0), kind)

# ------------------------------------------------------------------ the flow
## Every run tick: start an encounter when Kavi reaches an offline station.
func check_run() -> void:
	if stations.is_empty():
		return
	var s = main.sim
	for st in stations:
		if st.state != "offline":
			continue
		var stop_x: float = st.x - float(STOP_BACK[st.kind])
		var lead: float = clampf(s.cur_speed() * 0.75, 260.0, 620.0)
		if not _warned.has(st.id) and s.x > stop_x - lead - s.cur_speed() * 2.2:
			_warned[st.id] = true
			main.hint = "Tower offline ahead" if st.kind == "tower" else "Relay offline ahead"
			main.hint_t = 2.0
		if s.dead:
			continue
		# 0.8.44.2 (owner bug): a station can't be skipped any more. Kavi
		# normally stops once he's on the ground in the lead zone; if he's
		# still in the air (jump, hover, swoop) at the cabinet, he's caught
		# there and set down. Passed it somehow (a big frame step): he's
		# walked back.
		if s.x >= stop_x - lead and (s.on_ground or s.x >= stop_x - 30.0):
			_begin(st, stop_x)
			return

func _begin(st: Dictionary, stop_x: float) -> void:
	active = st
	st.state = "repairing"
	_x0 = main.sim.x
	_y0 = main.sim.y          # caught mid-air: he floats down while braking
	_stop_x = stop_x
	_v0 = maxf(main.sim.cur_speed(), 200.0)
	task_i = 0
	task = null
	_set_phase("arrive")
	main.enter_maint()
	encounter_started.emit(_info())

func _info(extra := {}) -> Dictionary:
	var d := {"station": active.get("id", 0), "kind": active.get("kind", ""), "name": active.get("name", ""),
		"region": main.biome, "task_index": task_i, "task_count": active.get("tasks", []).size()}
	d.merge(extra)
	return d

func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0

func update(dt: float) -> void:
	t += dt
	for st in stations:
		var want_door := 1.0 if (st == active and phase in ["open", "task", "task_done"]) else 0.0
		st.door = move_toward(st.door, want_door, dt * 3.0)
		if st.restore_t >= 0.0:
			st.restore_t += dt
		if st.pulse_t >= 0.0:
			st.pulse_t += dt
	# forget stations far behind Kavi
	if phase == "" and not stations.is_empty() and stations[0].x < main.sim.x - 4000.0:
		stations = stations.filter(func(st): return st.x >= main.sim.x - 4000.0)
	if phase == "":
		return
	phase_t += dt
	var s = main.sim
	match phase:
		"arrive":
			# constant braking to a stop at the cabinet
			var dist := _stop_x - _x0
			var dur := maxf(2.0 * dist / _v0, 0.4)
			var u := clampf(phase_t / dur, 0.0, 1.0)
			s.x = _x0 + dist * (1.0 - (1.0 - u) * (1.0 - u))
			s.y = _y0 * (1.0 - clampf(phase_t / 0.35, 0.0, 1.0))
			if u >= 1.0:
				_set_phase("open")
				main.synth.play("switch", 0.7, -6.0)
		"open":
			if phase_t > 0.5:
				_start_task()
		"task":
			task.tick(dt)
			if bot or main.autopilot:
				_bot_t += dt
				if _bot_t > 0.45:
					_bot_t = 0.0
					task.solve_step()
			if task.done:
				active.lights = task_i + 1
				task_completed.emit(_info({"task": active.tasks[task_i]}))
				_set_phase("task_done")
		"task_done":
			task.tick(dt)
			if phase_t > 1.1:
				task_i += 1
				if task_i < active.tasks.size():
					_start_task()
				else:
					_restore()
		"restore":
			var len_r: float = RESTORE_LEN[active.kind]
			if active.pulse_t < 0.0 and phase_t > len_r * 0.45:
				active.pulse_t = 0.0
				main.synth.play("pulse", 1.0, -3.0)
				signal_established.emit(_info())
				main._toast("Signal transmitted", main._kite_screen() + Vector2(0, -190), Color(0.55, 1.0, 0.85), 46)
			if phase_t > len_r:
				_set_phase("rest")
				main.ui.show_maint_continue()
				main.note_capture_event("maint_rest")
		"rest":
			var auto: bool = str(cfg("maint_rest")) == "auto"
			if (auto and phase_t > float(cfg("maint_rest_s"))) or ((bot or main.autopilot) and phase_t > 1.2):
				leave()
		"leave":
			var acc := 1.3
			s.x += main.sim.v * clampf(phase_t / acc, 0.0, 1.0) * 0.72 * dt
			if phase_t > acc:
				_finish()

func _start_task() -> void:
	var name: String = active.tasks[task_i]
	var lvl: Dictionary = LEVELS[clampi(int(cfg("maint_level")), 0, 2)]
	var params: Dictionary = lvl[name].duplicate()
	if active.kind == "tower":
		# towers: a bit bigger panels than the relays of the same level
		for k in params:
			if k != "top":
				params[k] = int(params[k]) + 1
	task = TASKS[name].new()
	task.font = main.font
	task.font_body = main.font_body
	task.setup(params, randi())
	task.sound.connect(func(n, pt, v): main.synth.play(n, pt, v))
	panel.show_task(task, active, task_i)
	main.maint_camera(false)
	_bot_t = 0.0
	_set_phase("task")
	task_started.emit(_info({"task": name}))

func _restore() -> void:
	panel.close()
	active.state = "online"
	active.restore_t = 0.0
	main.synth.play("restore", 1.0, -2.0)
	main.synth.play("hum", 1.0, -8.0)
	_set_phase("restore")
	if active.kind == "tower":
		main.synth.stinger("tower")
		main.maint_camera(true)
		tower_restored.emit(_info())
		main.tower_zone_up()
		region_completed.emit(_info())
		main._toast("Power restored", main._world_to_screen(Vector2(active.x, -560.0)), Color(1.0, 0.9, 0.6), 54)
	else:
		main.maint_camera(false)
		relay_repaired.emit(_info())
		main._toast("Power restored", main._world_to_screen(Vector2(active.x, -330.0)), Color(1.0, 0.9, 0.6), 46)
	if bool(cfg("maint_heal")) and main.hearts < main.MAX_HEARTS and main.mode != "lab":
		main.hearts += 1
		main._toast("+1 heart", main._kite_screen() + Vector2(0, -150), Color(1.0, 0.6, 0.75), 40)

## Continue (button, jump key, A) during the rest, or the auto timer.
func leave() -> void:
	if phase != "rest":
		return
	main.ui.show_none()
	main.maint_camera(false)
	_set_phase("leave")

func _finish() -> void:
	var info := _info()
	phase = ""
	task = null
	active = {}
	main.leave_maint()
	encounter_finished.emit(info)
	if main.mode == "lab" and lab_repeat != "":
		add_station(main.sim.x + 2600.0, lab_repeat)

## Pause / quit in the middle: the controller just stops; reset() clears it.
func abort() -> void:
	reset()
	main.maint_camera(false)

# ------------------------------------------------------------------ input (from main)
func key(event: InputEvent) -> bool:
	if not (event.is_pressed() and not event.is_echo()):
		return false
	var d := Vector2i.ZERO
	var act := false
	if event is InputEventKey:
		match event.keycode:
			KEY_LEFT, KEY_A: d = Vector2i(-1, 0)
			KEY_RIGHT, KEY_D: d = Vector2i(1, 0)
			KEY_UP, KEY_W: d = Vector2i(0, -1)
			KEY_DOWN, KEY_S: d = Vector2i(0, 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E: act = true
	elif event is InputEventJoypadButton:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: d = Vector2i(-1, 0)
			JOY_BUTTON_DPAD_RIGHT: d = Vector2i(1, 0)
			JOY_BUTTON_DPAD_UP: d = Vector2i(0, -1)
			JOY_BUTTON_DPAD_DOWN: d = Vector2i(0, 1)
			JOY_BUTTON_A: act = true
	if d == Vector2i.ZERO and not act:
		return false
	if phase == "rest":
		# nothing to steer while resting: any of these keys continues
		# (owner: the prompt says "A" and the keyboard A did nothing)
		leave()
		return true
	if phase == "task" and task != null:
		if act:
			task.activate()
		else:
			task.nav(d)
	return true

# ------------------------------------------------------------------ world drawing
const INK := Color(0.04, 0.05, 0.09)
const STEEL := Color(0.70, 0.73, 0.80)
const STEEL_D := Color(0.42, 0.46, 0.56)
const CAB := Color(0.93, 0.90, 0.83)
const TEAL := Color(0.45, 1.0, 0.85)
const AMBER := Color(1.0, 0.62, 0.28)

func draw_world(ci: Node2D) -> void:
	if stations.is_empty():
		return
	var l: float = main.track_view.view_l - 900.0
	var r: float = main.track_view.view_r + 900.0
	for st in stations:
		if st.x < l or st.x > r:
			continue
		if st.kind == "tower":
			_draw_tower(ci, st)
		else:
			_draw_relay(ci, st)

func _beacon(ci: Node2D, c: Vector2, st: Dictionary, big: bool) -> void:
	var online: bool = st.state == "online"
	var rad := 13.0 if big else 9.0
	var on := online or fmod(t + st.id * 0.37, 1.6) < 0.55
	var col := TEAL if online else AMBER
	ci.draw_circle(c, rad + 4.0, INK)
	if on:
		Art.glow(ci, c, rad * (6.0 if online else 4.0), Color(col, 0.5 if online else 0.35))
		ci.draw_circle(c, rad, col)
		ci.draw_circle(c + Vector2(-rad * 0.3, -rad * 0.3), rad * 0.35, Color(1, 1, 1, 0.6))
	else:
		ci.draw_circle(c, rad, Color(0.2, 0.12, 0.1))

## Rings rising from the antenna while it restores, then a soft pulse now and
## then, and the travelling signal dot heading to the horizon.
func _signal(ci: Node2D, top: Vector2, st: Dictionary, big: bool) -> void:
	if st.restore_t < 0.0:
		return
	var reduced: bool = main.save.data.settings.reduced_motion
	var n := 2 if Art.Q == 0 else 4
	var rt: float = st.restore_t
	for i in n:
		var k := fmod(rt * 0.8 + float(i) / n, 1.0)
		var fade_in := clampf(rt / 0.6, 0.0, 1.0)
		var calm := 1.0 if rt < 6.0 else 0.35   # later on, the rings get quiet
		var rad := (40.0 + k * (420.0 if big else 260.0))
		ci.draw_arc(top, rad, -PI * 0.92, -PI * 0.08, 48, Color(TEAL, (1.0 - k) * 0.55 * fade_in * calm), 4.0 if big else 3.0, Art.AA)
	if st.pulse_t >= 0.0 and st.pulse_t < 3.0:
		var u: float = st.pulse_t / 3.0
		var end := top + Vector2(2600.0, -900.0 if big else -650.0)
		var mid := top + Vector2(1100.0, -1100.0 if big else -800.0)
		var trail := 8 if Art.Q > 0 and not reduced else 3
		for k2 in trail:
			var uu := clampf(u - k2 * 0.018, 0.0, 1.0)
			var pnt := top.lerp(mid, uu).lerp(mid.lerp(end, uu), uu)
			var a := (1.0 - float(k2) / trail) * (1.0 - u * 0.6)
			Art.glow(ci, pnt, (46.0 if big else 30.0) * (1.0 - k2 * 0.08), Color(TEAL, 0.55 * a))
			ci.draw_circle(pnt, (9.0 if big else 6.0) * (1.0 - k2 * 0.09), Color(1, 1, 1, a))

func _cabinet(ci: Node2D, x: float, w: float, h: float, st: Dictionary) -> void:
	var r := Rect2(x - w * 0.5, -h, w, h)
	ci.draw_colored_polygon(Art.rrect(r.grow(4.0), 10.0), INK)
	ci.draw_colored_polygon(Art.rrect(r, 8.0), CAB.lerp(main.pal.rim, 0.15))
	ci.draw_rect(Rect2(r.position.x, r.end.y - 14.0, w, 14.0), CAB.darkened(0.25))
	# the open door reveals a glowing inner panel
	var dk: float = st.door
	var inner := Rect2(r.position + Vector2(10, 12), Vector2(w - 20, h - 40))
	ci.draw_colored_polygon(Art.rrect(inner, 5.0), Color(0.06, 0.08, 0.14))
	if dk > 0.02 or st.state == "online":
		Art.glow(ci, inner.get_center(), w * 0.7, Color(TEAL, 0.25 * maxf(dk, 0.5 if st.state == "online" else 0.0)))
	# status LEDs: one per task, light up as tasks are done
	var n: int = st.tasks.size()
	for i in n:
		var lc := Vector2(inner.position.x + 12.0 + i * 16.0, inner.position.y + 12.0)
		var lit: bool = i < int(st.lights) or st.state == "online"
		ci.draw_circle(lc, 5.0, TEAL if lit else Color(AMBER, 0.6 if fmod(t * 2.0, 1.0) < 0.5 else 0.25))
	# door: swings open toward the viewer (shrinks to a sliver on the hinge side)
	var dw := (w - 16.0) * (1.0 - dk * 0.88)
	var door := Rect2(r.end.x - 8.0 - dw, r.position.y + 8.0, dw, h - 30.0)
	ci.draw_colored_polygon(Art.rrect(door.grow(2.0), 6.0), INK)
	ci.draw_colored_polygon(Art.rrect(door, 5.0), CAB.lerp(Color.WHITE, 0.25 + 0.3 * dk))
	if dw > 30.0:
		# lightning badge on the door
		var bc := door.get_center() + Vector2(0, -8)
		var bolt := PackedVector2Array([bc + Vector2(3, -16), bc + Vector2(-8, 3), bc + Vector2(0, 3), bc + Vector2(-3, 16), bc + Vector2(8, -3), bc + Vector2(0, -3)])
		ci.draw_colored_polygon(bolt, AMBER if st.state != "online" else TEAL.darkened(0.2))

func _draw_relay(ci: Node2D, st: Dictionary) -> void:
	var x: float = st.x
	var hgt: float = 300.0 + float(st.variant) * 26.0
	# base pad
	ci.draw_colored_polygon(Art.rrect(Rect2(x - 70, -16, 140, 20), 6.0), INK)
	ci.draw_rect(Rect2(x - 66, -13, 132, 12), STEEL_D.lerp(main.pal.rim, 0.1))
	# pole behind the cabinet
	ci.draw_rect(Rect2(x + 20, -hgt, 16, hgt), INK)
	ci.draw_rect(Rect2(x + 23, -hgt + 3, 10, hgt - 6), STEEL)
	for k in 3:
		var yy: float = -hgt + 60.0 + k * 70.0
		ci.draw_line(Vector2(x + 12, yy), Vector2(x + 44, yy), INK, 5.0)
	var top := Vector2(x + 28, -hgt)
	match int(st.variant):
		0:   # a dish
			ci.draw_colored_polygon(Art.ellipse(top + Vector2(-26, 22), Vector2(34, 20), 20, -0.5), INK)
			ci.draw_colored_polygon(Art.ellipse(top + Vector2(-26, 22), Vector2(30, 16), 20, -0.5), CAB)
			ci.draw_line(top + Vector2(-26, 22), top + Vector2(-44, 6), INK, 4.0, Art.AA)
		1:   # a little yagi antenna
			ci.draw_line(top + Vector2(-70, 18), top + Vector2(30, 18), INK, 6.0)
			for k in 5:
				var ex := top.x - 62.0 + k * 22.0
				ci.draw_line(Vector2(ex, top.y + 2), Vector2(ex, top.y + 34), INK, 5.0)
				ci.draw_line(Vector2(ex, top.y + 4), Vector2(ex, top.y + 32), STEEL, 2.0)
		2:   # a solar panel and a whip antenna
			var sp := PackedVector2Array([top + Vector2(-80, 40), top + Vector2(-20, 24), top + Vector2(-20, 64), top + Vector2(-80, 80)])
			ci.draw_colored_polygon(sp, INK)
			var sp2 := PackedVector2Array([top + Vector2(-76, 43), top + Vector2(-24, 29), top + Vector2(-24, 61), top + Vector2(-76, 76)])
			ci.draw_colored_polygon(sp2, Color(0.20, 0.34, 0.62).lerp(main.pal.rim, 0.1))
			ci.draw_line(top, top + Vector2(0, -70), INK, 4.0)
	_beacon(ci, top + Vector2(0, -8), st, false)
	_signal(ci, top, st, false)
	_cabinet(ci, x - 20.0, 92.0, 150.0, st)

func _draw_tower(ci: Node2D, st: Dictionary) -> void:
	var x: float = st.x + 150.0
	var h := 720.0
	var legs := [[Vector2(x - 110, 0), Vector2(x - 20, -h)], [Vector2(x + 110, 0), Vector2(x + 20, -h)]]
	var steel: Color = STEEL.lerp(main.pal.rim, 0.12)
	# lattice: two legs and zig-zag braces
	for lg in legs:
		ci.draw_line(lg[0], lg[1], INK, 14.0, Art.AA)
		ci.draw_line(lg[0], lg[1], steel, 7.0, Art.AA)
	var steps := 9
	for i in steps:
		var a := float(i) / steps
		var b := float(i + 1) / steps
		var pa: Vector2 = (legs[0][0] as Vector2).lerp(legs[0][1], a)
		var pb: Vector2 = (legs[1][0] as Vector2).lerp(legs[1][1], b)
		var pc: Vector2 = (legs[1][0] as Vector2).lerp(legs[1][1], a)
		ci.draw_line(pa, pb, INK, 6.0, Art.AA)
		ci.draw_line(pa, pb, steel.darkened(0.15), 3.0, Art.AA)
		ci.draw_line(pa, pc, INK, 5.0, Art.AA)
	# three platforms with lamps that light bottom to top on restore
	var tiers := [0.3, 0.6, 0.88]
	for k in 3:
		var f: float = tiers[k]
		var pl: Vector2 = (legs[0][0] as Vector2).lerp(legs[0][1], f) + Vector2(-26, 0)
		var pr: Vector2 = (legs[1][0] as Vector2).lerp(legs[1][1], f) + Vector2(26, 0)
		ci.draw_rect(Rect2(pl.x, pl.y - 6, pr.x - pl.x, 12), INK)
		ci.draw_rect(Rect2(pl.x + 3, pl.y - 3, pr.x - pl.x - 6, 6), steel)
		var lit: bool = st.restore_t >= 0.25 + k * 0.45 or int(st.lights) > k
		for e in [pl, pr]:
			ci.draw_circle(e + Vector2(0, -12), 8.0, INK)
			if lit:
				Art.glow(ci, e + Vector2(0, -12), 46.0, Color(TEAL, 0.4))
				ci.draw_circle(e + Vector2(0, -12), 6.0, TEAL)
			else:
				ci.draw_circle(e + Vector2(0, -12), 6.0, Color(AMBER, 0.35 + 0.35 * float(fmod(t * 1.4 + k, 1.0) < 0.5)))
	# mast and big beacon on top
	var top := Vector2(x, -h)
	ci.draw_line(top, top + Vector2(0, -120), INK, 10.0)
	ci.draw_line(top, top + Vector2(0, -120), steel, 5.0)
	for k2 in 2:
		var dy := -40.0 - k2 * 40.0
		ci.draw_line(top + Vector2(-50 + k2 * 14, dy), top + Vector2(50 - k2 * 14, dy), INK, 6.0)
	_beacon(ci, top + Vector2(0, -130), st, true)
	_signal(ci, top + Vector2(0, -130), st, true)
	# the maintenance cabin at the foot
	_cabinet(ci, st.x - 20.0, 130.0, 190.0, st)
	# a little name plate
	var plate := Rect2(st.x - 110.0, -232.0, 180.0, 30.0)
	ci.draw_colored_polygon(Art.rrect(plate.grow(3.0), 8.0), INK)
	ci.draw_colored_polygon(Art.rrect(plate, 6.0), Color(0.16, 0.20, 0.32))
	ci.draw_string(main.font_body, Vector2(plate.position.x, plate.position.y + 22.0), str(st.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 17, Color(1, 0.95, 0.85, 0.9))

