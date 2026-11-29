extends Node
## KAVI adaptive rock score player (2026-11-29).
##
## The music is rendered offline (tools/music/rock_score.py) into short
## sections per country (I intro, A verse, B chorus, C bridge, S scenic), each
## split into four layers that always play in sync:
##   L0 pad + country instrument (menus, Scenic View)   L1 drums + bass (running)
##   L2 rhythm guitars (speed or heat rising)           L3 lead hook (Tailwind x3)
## This node strings the sections into a 2-3 minute song form, gaplessly: a
## new section starts on the bar line at the exact offset it is late by, while
## the previous one rings out its reverb tail. Layers switch on bar lines.
## Game state picks the sections (an intro when a run starts, the chorus when
## you play well or a Zone opens, the bridge in a break) and two stingers mark
## a new Endless Zone and a restored tower.
##
## Plain AudioStreamPlayers on purpose: on the web they play as browser
## samples (no main-thread mixing, so no crackle when a frame is slow).

const Data = preload("res://scripts/score_data.gd")
const GAME_BUS := &"Game"
const JUMP_FADE := 0.12        # s: the old section fades this fast when we jump mid-section
const COUNTRY_OUT := 3.0       # s: a new country: the old song fades out calmly over the whole change...
const COUNTRY_GAP := 0.0       # s: ...and the new song starts as it ends (no crossfade, no silence)
const COUNTRY_BACK := 0.6      # s: back to the fading country before it is gone: it fades back in
const LAYER_IN := 0.05         # s: a layer enters on the bar line
const LAYER_OUT_BARS := 0.5    # bars: a layer leaves over half a bar

var music_vol := 0.8
var country := -1
var section := ""
var program := "menu"          # menu | run | scenic | finale
var drive := 0.0               # 0..1 from synth: running (drums + bass)
var lead := 0.0                # 0..1 from synth: Tailwind (x2 = 0.5, x3 = 1)
var energy := 0.0              # 0..1: speed / Endless heat
var debug_log := false         # prints section changes (tests, --music-debug)

var _c: Dictionary = {}
var _streams := {}             # current country: "A_L0" -> AudioStream
var _cache := {}               # country -> streams
var _requested: Array = []
var _sets: Array = []          # active player sets: {"p": [4 players], "fade": float, "rate": float}
var _sec_len := 0.0
var _bar_s := 1.0
var _last_bar := -1
var _t0_us := 0
var _use_wall := false
var _form_i := -1
var _b_streak := 0
var _pending := ""
var _pending_bar := false      # true: next bar line; false: next 4-bar phrase
var _stinger_q := ""
var _on := [true, false, false, false]
var _gain := [1.0, 0.0, 0.0, 0.0]
var _st_players: Array = []
var _prev_state := ""
var _reg: Array = []           # web: files still to decode into browser samples
var _reg_t := 0.0
var _switch_t := -1.0          # s until the next country's song starts; -1: no switch waiting
var _next_c := -1
var history: Array = []        # recent sections (tests and the debug overlay)
var last_late := 0.0           # s: how late the last section change was noticed (compensated)

static func folder() -> String:
	return "rock_lite" if OS.has_feature("web") else "rock"

static func path(c: int, file: String) -> String:
	return "res://assets/music/%s/b%d_%s.ogg" % [folder(), c, file]

static func files(c: int) -> Array:
	var out := []
	var d: Dictionary = Data.COUNTRIES[c]
	for s in d.sections:
		var layers: Array = d.sections[s].layers
		for k in layers.size():
			if layers[k]:
				out.append("%s_L%d" % [s, k])
	for st in d.stingers:
		out.append("st_" + st)
	return out

func _ready() -> void:
	debug_log = "--music-debug" in OS.get_cmdline_user_args() or "--music-debug" in OS.get_cmdline_args()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = GAME_BUS
		add_child(p)
		_st_players.append(p)

# ------------------------------------------------------------------ loading
## Requests every country's (compressed, small) streams on background threads.
func preload_all() -> void:
	for c in Data.COUNTRIES.size():
		for f in files(c):
			var p := path(c, f)
			if ResourceLoader.exists(p) and not _requested.has(p):
				ResourceLoader.load_threaded_request(p)
				_requested.append(p)

func preload_done() -> bool:
	for p in _requested:
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true

func _load(c: int) -> Dictionary:
	if _cache.has(c):
		return _cache[c]
	var d := {}
	for f in files(c):
		var p := path(c, f)
		if not ResourceLoader.exists(p):
			continue
		var st: AudioStream
		if _requested.has(p):
			st = ResourceLoader.load_threaded_get(p)
			_requested.erase(p)
		else:
			st = load(p)
		if st is AudioStreamOggVorbis:
			st.loop = false
		d[f] = st
	_cache[c] = d
	return d

## On the web every played stream is decoded into a browser buffer; keep only
## the countries that are playing so memory stays at about one country.
func _drop_unused() -> void:
	if not OS.has_feature("web"):
		return
	for c in _cache.keys():
		if c != country and c != _next_c and not _country_playing(c):
			_cache.erase(c)

func _country_playing(c: int) -> bool:
	for s in _sets:
		if s.c == c:
			return true
	return false

## Web: the browser plays every stream from a decoded buffer, and decoding
## happens the first time a stream plays (25-90 ms each, measured in Chromium).
## Instead of a hitch at each new section, decode one file at a time ahead of
## need: every frame while calm, every 0.3 s during a run.
func _queue_decode() -> void:
	_reg.clear()
	if not OS.has_feature("web"):
		return
	var order := ["I", "A", "B", "C", "S"]
	if program == "scenic":
		order = ["S", "A", "C", "B", "I"]
	for sec in order:
		for k in 4:
			_reg.append("%s_L%d" % [sec, k])
	_reg.append("st_zone")
	_reg.append("st_tower")
	_reg = _reg.filter(func(f): return _streams.has(f) and not AudioServer.is_stream_registered_as_sample(_streams[f]))

func _decode_tick(dt: float) -> void:
	if _reg.is_empty():
		return
	_reg_t -= dt
	var calm := program != "run" or drive < 0.5
	if not calm and _reg_t > 0.0:
		return
	_reg_t = 0.3
	var f: String = _reg.pop_front()
	if _streams.has(f) and not AudioServer.is_stream_registered_as_sample(_streams[f]):
		AudioServer.register_stream_as_sample(_streams[f])

func available() -> bool:
	return not Data.COUNTRIES.is_empty() and ResourceLoader.exists(path(0, "A_L0"))

# ------------------------------------------------------------------ control
func set_country(c: int) -> void:
	if c < 0 or c >= Data.COUNTRIES.size():
		return
	if _switch_t >= 0.0:
		if c == country:
			# back to the song that is fading out: bring it back instead
			_switch_t = -1.0
			_next_c = -1
			_sets[-1].rate = -1.0 / COUNTRY_BACK
		else:
			_next_c = c
			_load(c)
		return
	if c == country and not _sets.is_empty():
		return
	if _audible():
		# one song goes out calmly, then the next one starts (they never overlap)
		for s in _sets:
			s.rate = maxf(s.rate, 1.0 / COUNTRY_OUT)
		_switch_t = COUNTRY_OUT + COUNTRY_GAP
		_next_c = c
		_load(c)
		return
	_switch(c)

func waiting() -> bool:
	return _switch_t >= 0.0

func _audible() -> bool:
	if country < 0 or _sets.is_empty() or music_vol <= 0.001:
		return false
	for p in _sets[-1].p:
		if p != null and p.playing:
			return true
	return false

func _switch(c: int) -> void:
	for s in _sets:
		s.rate = maxf(s.rate, 1.0 / COUNTRY_OUT)
	country = c
	_c = Data.COUNTRIES[c]
	_streams = _load(c)
	_bar_s = float(_c.bar_s)
	_form_i = -1
	_b_streak = 0
	_pending = ""
	_stinger_q = ""
	_on = _want()
	for k in 4:
		_gain[k] = 1.0 if _on[k] else 0.0
	_queue_decode()
	var first: String = {"run": "I", "scenic": "S", "finale": "B"}.get(program, "")
	if first == "":
		first = _form()[0]
		_form_i = 0
	_start(first, 0.0, false)

## Called every frame by synth with the game state; picks the program and
## queues section changes for the next bar or phrase.
func set_state(state: String) -> void:
	var p := program
	match state:
		"scenic":
			p = "scenic"
		"finale":
			p = "finale"
		"run", "rescue", "junction", "recovery", "maint", "paused", "fail":
			p = "run" if program == "run" or state in ["run", "rescue", "junction"] else program
		_:
			p = "menu"
	if state != _prev_state:
		if state == "recovery" and p == "run":
			_queue("C", false)          # a break: the bridge, at the next phrase
		_prev_state = state
	if p == program:
		return
	var was := program
	program = p
	if country < 0:
		return
	match p:
		"run":
			_form_i = -1
			_b_streak = 0
			_queue("I" if was != "finale" else "A", true)
		"scenic":
			_queue("S", true)
		"finale":
			_queue("B", true)
		"menu":
			_form_i = -1
			_pending = ""

## "zone" (a new Endless Zone) or "tower" (a restored tower): plays on the next
## bar line and the song jumps into the chorus with it.
func stinger(kind: String) -> void:
	if country < 0 or not _streams.has("st_" + kind):
		return
	if _stinger_q == "zone":
		return   # a Zone outranks the tower that opened it
	_stinger_q = kind

func _queue(s: String, on_bar: bool) -> void:
	if not _c.is_empty() and _c.sections.has(s):
		_pending = s
		_pending_bar = on_bar

func _form() -> Array:
	var forms: Dictionary = _c.forms
	match program:
		"run":
			return forms.run
		"scenic":
			return forms.scenic
		"finale":
			return ["B", "C", "B", "A"]
		_:
			return forms.menu

func _want() -> Array:
	match program:
		"run":
			var d := drive > 0.5
			# the intro's guitar build always plays (it leads into the verse)
			return [true, d, d and (energy >= 0.5 or lead >= 0.45 or section == "I"), d and lead >= 0.99]
		"finale":
			return [true, false, false, true]
		_:
			return [true, false, false, false]

## Layers wanted right now (0..4); used to choose between verse and chorus.
func level() -> int:
	var w := _want()
	return int(w[1]) + int(w[2]) + int(w[3])

func _next() -> String:
	if _pending != "":
		var s := _pending
		_pending = ""
		return s
	var form := _form()
	_form_i = (_form_i + 1) % form.size()
	var s: String = form[_form_i]
	if program == "run":
		var lv := level()
		if lv >= 3 and s == "A":
			s = "B"            # playing well: stay in the chorus
		elif lv <= 1 and s == "B" and _b_streak == 0:
			s = "A"            # just drums and bass: the verse fits better
		_b_streak = _b_streak + 1 if s == "B" else 0
		if _b_streak > 3:
			s = "C"
			_b_streak = 0
	return s

# ------------------------------------------------------------------ playback
func _start(s: String, late: float, jump: bool) -> void:
	if not _c.sections.has(s):
		s = "A"
	if jump and not _sets.is_empty():
		var old: Dictionary = _sets[-1]
		old.rate = maxf(old.rate, 1.0 / JUMP_FADE)
	# Scenic View: the plain L0 sections between its own arrangement are lifted to its level
	var lift := 1.0
	if program == "scenic" and s != "S":
		lift = db_to_linear(float(_c.get("scenic_boost_db", 0.0)))
	var set := {"p": [], "fade": 1.0, "rate": 0.0, "c": country, "lift": lift}
	# start exactly as late as we noticed the bar line, so the song keeps its
	# grid even after a slow frame; beyond a whole bar, start fresh instead
	var offs := late if late > 0.0 and late < _bar_s else 0.0
	var t_us := Time.get_ticks_usec()
	for k in 4:
		var key := "%s_L%d" % [s, k]
		var p: AudioStreamPlayer = null
		if _streams.has(key):
			p = AudioStreamPlayer.new()
			p.bus = GAME_BUS
			p.stream = _streams[key]
			p.volume_db = _db(k, lift)
			add_child(p)
			p.play(offs)
		set.p.append(p)
	_sets.append(set)
	section = s
	_sec_len = float(_c.sections[s].bars) * _bar_s
	_last_bar = 0
	_t0_us = Time.get_ticks_usec() - int(offs * 1000000.0)
	last_late = late
	history.append(s)
	if history.size() > 24:
		history.pop_front()
	if debug_log:
		print("[music] %s %s (%s) late %.3f s, start took %.1f ms, clock %s, %d to decode" % [_c.key, s, program, late,
			(Time.get_ticks_usec() - t_us) / 1000.0, "wall" if _use_wall else "audio", _reg.size()])
	_bar(0, offs)

func _bar(bar: int, late: float) -> void:
	_on = _want()
	if _stinger_q != "":
		var kind := _stinger_q
		_stinger_q = ""
		_play_stinger(kind, late)
		if program == "run" and not (section == "B" and bar == 0):
			_start("B", late, true)
			return
	if _pending != "" and bar > 0 and (_pending_bar or bar % 4 == 0):
		_start(_next(), late, true)

func _play_stinger(kind: String, late: float) -> void:
	var p: AudioStreamPlayer = _st_players[0] if not _st_players[0].playing else _st_players[1]
	p.stream = _streams["st_" + kind]
	p.volume_db = linear_to_db(maxf(music_vol, 0.0001))
	p.play(late if late > 0.0 and late < _bar_s else 0.0)

func _master() -> AudioStreamPlayer:
	if _sets.is_empty():
		return null
	for p in _sets[-1].p:
		if p != null:
			return p
	return null

## Position (s) in the current section: the audio clock when it is available,
## the wall clock otherwise (and for the rest of the session if the platform
## never reports a position).
func position() -> float:
	var wall := (Time.get_ticks_usec() - _t0_us) / 1000000.0
	var p := _master()
	if p == null or _use_wall or not p.playing:
		return wall
	var pos := p.get_playback_position() + AudioServer.get_time_since_last_mix()
	if wall > 0.6 and pos < 0.02:
		_use_wall = true
		return wall
	return pos

func _db(k: int, fade: float) -> float:
	return linear_to_db(maxf(music_vol * _gain[k] * fade, 0.00001))

func update(dt: float) -> void:
	if country < 0 or _sets.is_empty():
		return
	_decode_tick(dt)
	if _switch_t >= 0.0:
		_switch_t -= dt
		if _switch_t > 0.0:
			_fade(dt)        # the old song only fades; no new sections or bars
			return
		_switch_t = -1.0
		var c := _next_c
		_next_c = -1
		_switch(c)
	var pos := position()
	if pos >= _sec_len:
		_start(_next(), pos - _sec_len, false)
	else:
		var bar := int(floor(pos / _bar_s))
		if bar > _last_bar:
			_last_bar = bar
			_bar(bar, pos - bar * _bar_s)
	for k in 4:
		var target := 1.0 if _on[k] else 0.0
		var rate := 1.0 / LAYER_IN if target > _gain[k] else 1.0 / (_bar_s * LAYER_OUT_BARS)
		_gain[k] = move_toward(_gain[k], target, dt * rate)
	_fade(dt)

func _fade(dt: float) -> void:
	var cur: Dictionary = _sets[-1]
	for s in _sets.duplicate():
		s.fade = clampf(s.fade - dt * s.rate, 0.0, 1.0)
		var alive := false
		for k in 4:
			var p: AudioStreamPlayer = s.p[k]
			if p == null:
				continue
			if p.playing and s.fade > 0.0:
				p.volume_db = _db(k, s.fade * s.lift)
				alive = true
			elif p.playing:
				p.volume_db = -80.0
		if not alive and s != cur:
			for p in s.p:
				if p != null:
					p.stop()
					p.stream = null
					p.queue_free()
			_sets.erase(s)
			_drop_unused()
	for p in _st_players:
		if p.playing:
			p.volume_db = linear_to_db(maxf(music_vol, 0.0001))

func stop_all() -> void:
	for s in _sets:
		for p in s.p:
			if p != null:
				p.stop()
				p.queue_free()
	_sets.clear()
	for p in _st_players:
		p.stop()
	_switch_t = -1.0
	_next_c = -1
	country = -1
	section = ""

func shutdown() -> void:
	stop_all()
	for p in _requested.duplicate():
		ResourceLoader.load_threaded_get(p)
	_requested.clear()
	_cache.clear()
	_streams.clear()
	for p in _st_players:
		p.stream = null
