extends Node2D
## KAVI: Letters to Lia game orchestrator: modes, segments, recovery breaks, junctions,
## rescues, finale, camera, HUD, menus and the capture director.

const Art = preload("res://scripts/art.gd")
const Sim = preload("res://scripts/sim.gd")
const Track = preload("res://scripts/track.gd")
const Tailwind = preload("res://scripts/tailwind.gd")
const Save = preload("res://scripts/save.gd")
const Ads = preload("res://scripts/ads.gd")
const Chars = preload("res://scripts/chars.gd")
const Painter = preload("res://scripts/painter.gd")
const WorldView = preload("res://scripts/world_view.gd")
const TrackView = preload("res://scripts/track_view.gd")
const KiteView = preload("res://scripts/kite_view.gd")
const Fx = preload("res://scripts/fx.gd")
const Synth = preload("res://scripts/synth.gd")
const Touch = preload("res://scripts/touch.gd")
const UI = preload("res://scripts/ui.gd")
const Looks = preload("res://scripts/looks.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const Missions = preload("res://scripts/missions.gd")
const Letters = preload("res://scripts/letters.gd")
const Dev = preload("res://scripts/dev.gd")
const Novel = preload("res://scripts/story/novel.gd")
const Maint = preload("res://scripts/maint.gd")
const Bindings = preload("res://scripts/bindings.gd")
const Access = preload("res://scripts/access.gd")
const Share = preload("res://scripts/share.gd")

enum { HURDLE, BEAM, GAP, WIDE_GAP, GATE, BELL, BLOOM, RESCUE, CART, FLOCK, TOWER }
const PX_PER_M := 40.0

# ------------------------------------------------------------------ nodes
var save = Save.new()
var missions                # missions.gd: three active missions + the Stamp Book (0.8.45)
var novel                   # story/novel.gd: THE OPENING as a graphic novel (0.8.46)
var story_on := false       # a story sequence is on screen (title overlay and chatter hidden)
var _mission_t := 0.0
var ads = Ads.new()
var tw = Tailwind.new()
var tut = null
var maint      # maintenance encounters (0.8.44): relays and towers
var station_view: Node2D
var sim
var track
var world_view
var track_view
var kite
var fx
var synth
var touch
var ui
var cam: Camera2D
var cast_base: Node2D
var cast_add: Node2D
var fg: Node2D
var hud: Node2D
var vignette: TextureRect
var font: Font       # Fredoka SemiBold: titles, HUD numbers, buttons
var font_body: Font  # Nunito ExtraBold: captions, tips, descriptions

## Player-facing names live here so a rename is one edit.
const GAME_TITLE := "KAVI"
const GAME_SUB := "Letters to Lia"
## Kavi's name means "poet" (owner idea, 0.8.15): short original poems he
## writes along the way. Shown under the title logo and in his notebook.
const POEMS := [
	"Every mile I walk is a line I write, and every line ends with you.",
	"Stars are only stamps on the envelope of the night.",
	"The road is long and my boots are small, but a letter is light, and I carry it all.",
	"Wind, if you reach her first, tell her I am coming.",
	"Mountains are only hills that dreamed a little bigger.",
	"The sea writes waves. I write footsteps.",
	"I have no wings, only somewhere to be.",
	"A poem is a road you can fold into your pocket.",
	"Rain on my screen, sun on my scarf: every weather walks me closer.",
]
const HERO := "Kavi"
const FRIEND := "Lia"
const SCENIC_SPEED := 430.0
const SCENIC_STAY := 38.0  # seconds per country in Scenic View
var scenic_next := 0.0
var garage_open := false
var debug_pose := ""     # capture director: show Kavi in a given pose on the title
var debug_speed := 0.0
var debug_expr := ""
var debug_tier := 0   # capture only: force the Tailwind tier shown on Kavi
var menu_dim := false  # stronger shade behind the menu column (Garage, Settings)
## Title mini-game (0.8.11): click near the paper plane to push it away from
## the click; steer it to Kavi and it circles him. Too many clicks too fast and
## it stalls and falls; a new plane glides in.
var plane := {}
var plane_fx: Array = []
var plane_trail: Array = []
var plane_delivered := 0
var plane_hint := true
var plane_happy_t := 0.0
var logo_lift: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]  # per-letter mouse hop (title logo)
var _look_key := ""

## Garage purchase: sparkle around Kavi, a chime, a happy face.
func fx_unlock() -> void:
	synth.play("tier")
	var p := Vector2(sim.x, sim.y - 60.0)
	fx.burst(p, Color(1.0, 0.85, 0.4), 26, 420.0, 0.8, 5.0, 300.0)
	fx.ring(p, Color(1.0, 0.9, 0.6), 160.0, 0.5, 5.0)
	kite.expr = "heart"

## Dress Kavi in what he wears, or try on one Garage item (preview).
func apply_look(preview_cat := "", preview_i := -1) -> void:
	var key := "%s|%s|%d" % [str(save.data.wear), preview_cat, preview_i]
	if key == _look_key:
		return
	_look_key = key
	var look := Looks.compose(save.data.wear, preview_cat, preview_i)
	kite.set_look(look)
	track_view.letter_col = look.letter
	if garage_open:
		kite_pop(0.6)
		if preview_cat != "":
			_garage_tried()

## A springy squash when Kavi changes look in the Garage (0.8.15).
var _pop_t := 9.0
var _pop_k := 1.0

func kite_pop(k := 1.0) -> void:
	_pop_t = 0.0
	_pop_k = k

func _update_pop(dt: float) -> void:
	if _pop_t > 0.7:
		kite.scale = Vector2.ONE
		return
	_pop_t += dt
	var w := sin(_pop_t * 22.0) * exp(-_pop_t * 7.0) * 0.09 * _pop_k
	kite.scale = Vector2(1.0 - w, 1.0 + w)

# ------------------------------------------------------------------ state
var state = "title"     # title, run, recovery, junction, rescue, fail, results, finale, paused
var mode = "story"      # story, endless, daily
var t = 0.0
var state_t = 0.0
var chapter = 0
var seg_idx = 0          # endless segment index / story stage within chapter
var stage = "intro"      # story: intro, route
var route = "scenic"
var seg_end = 0.0
var biome = 0
var pal: Dictionary = Art.biome(0)
var pal_from: Dictionary = Art.biome(0)
var pal_k = 1.0
var score = 0.0
var stamps_run = 0
var perfects_run = 0
var dist_start = 0.0
var story_total = 1.0
var story_done_px = 0.0
var lb = 0.0              # letterbox 0..1
var lb_target = 0.0
var zoom = 1.0
var zoom_target = 1.0
var shake = 0.0
var slowmo_t = 0.0
var fade = 0.0
var fade_target = 0.0
var card = {}             # chapter card {title, sub, t}
var toasts: Array = []
## Eye candy (0.8.46, owner: "make the game prettier"): every stamp Kavi
## collects zips up into the stamp counter, which gives a little pulse.
var _stamp_fly: Array = []   # {p: screen position at pickup, t}
var _stamp_pulse := 0.0
const STAMP_FLY_T := 0.5
var caption = ""
var caption_t = 0.0
var hint = ""
var hint_t = 0.0
var activity = {}
var npc_x = 0.0
## 0.8.45 (owner: "way too many breaks, combine them"): one rest stop per
## stretch. A stretch with a relay or tower ends at it: a local greets Kavi,
## he repairs it, then sits and writes. No separate rest and no route prompt
## after it; the route follows how the stretch went (flawless = wild).
var stop_act := {}          # the greeting and the notebook line of this stop
var _rested := false        # this stretch already had its stop at a station
var _seg_clean := true      # no hits in the stretch just finished
var _stop_planned := false  # this stretch ends at a station (its rest stop)
const GREETINGS := [
	{"npc": "yiayia", "text": "Yiayia Froso waves from her doorstep: \"The mast went dark again! Eat something after, little courier.\""},
	{"npc": "shop", "text": "The shopkeeper calls out: \"Kavi! The signal's down since morning. Can you take a look?\""},
	{"npc": "kid", "text": "A kid runs over: \"The tower's broken! Can you fix it? Can you? Can you?\""},
	{"npc": "farmer", "text": "A farmer tips her hat: \"Welcome, courier. That old mast needs your hands.\""},
]
var rescue = {}
var finale = {}
var kite_override = false
var kite_pos = Vector2.ZERO
var input_latch = {"jump": false, "down": false, "gust": false, "letter": false}
const I18n = preload("res://scripts/i18n.gd")
var lang := "en"              # 0.8.46: the language in use (en, el, bg, ro)
var autopilot = false
var paused_from = ""
var rescue_planned = {}   # {"chapter": c} or {"seg": n}
var junction_choice = ""
const JUNCTION_TIME := 7.0
var junction_t := 0.0     # own timer, so pausing doesn't eat the countdown
var junction_easy := false
var _junction_tick := -1
var cam_pos = Vector2.ZERO
var title_x = 0.0
var fail_t = 0.0
var last_result = {}

# capture director
var capture_dir = ""
var bench = {}
var input_mode := "touch"   # "touch" or "keys": decides touch buttons vs key hints
var hearts := 3
const MAX_HEARTS := 3
var env: Environment
var forced_quality := -1
var q_frames: Array = []
var q_cool := 0.0
var cap_steps: Array = []
var cap_i = 0
var cap_wait = 0.0
var cap_events = {}
var cap_shots: Array = []

# ------------------------------------------------------------------ setup
## Device benchmark (0.8.22). Android launchers drop command-line arguments, so
## test (debug) builds also read them from user://bench_request.txt, one per
## line, pushed over USB. The file is deleted at once. Release builds ignore it.
var _dev_args: PackedStringArray = []

func _args() -> PackedStringArray:
	return OS.get_cmdline_user_args() + _dev_args

func _read_device_request() -> void:
	var path := "user://bench_request.txt"
	if not (OS.is_debug_build() and FileAccess.file_exists(path)):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		for line in f.get_as_text().split("\n"):
			if line.strip_edges() != "":
				_dev_args.append(line.strip_edges())
		f.close()
	DirAccess.remove_absolute(path)

const Updates = preload("res://scripts/updates.gd")
const PortalSdk = preload("res://scripts/portal_sdk.gd")
var portal_sdk = PortalSdk.new()
var updates := Updates.new()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0] == Updates.INSTALL_ARG:
		updates.free()
		get_tree().quit(Updates.run_desktop_helper(args))
		return
	add_child(updates)
	updates.restart_requested.connect(quit_game)
	randomize()
	_read_device_request()
	for a0 in _args():
		if a0.begins_with("--bench=") or a0 == "--device-test":
			save.isolated = true
	save.load_data()
	Looks.ensure(save.data)
	missions = Missions.new(save)
	ads.save = save
	font = _load_font("res://assets/fonts/Fredoka.ttf", 600)
	font_body = _load_font("res://assets/fonts/Nunito.ttf", 800)
	_game_audio_bus = AudioServer.get_bus_index(Synth.GAME_BUS)
	_build_scene()
	# Window / browser tab title
	get_window().title = "%s: %s" % [HERO, GAME_SUB]
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_tree().auto_accept_quit = false   # window close goes through _quit_cleanly
	_setup_cursor()
	portal_sdk.init()
	input_mode = "touch" if DisplayServer.is_touchscreen_available() else "keys"
	if OS.has_feature("web") or OS.has_feature("mobile"):
		Engine.max_fps = 60
	for a in _args():
		if a.begins_with("--capture="):
			capture_dir = a.substr(10)
		if a.begins_with("--hide="):
			set_meta("hide", a.substr(7).split(","))
		if a.begins_with("--tod="):
			save.data.settings.time_of_day = a.substr(6)
		if a.begins_with("--graphics="):
			save.data.settings.graphics = a.substr(11)
		if a.begins_with("--quality="):
			forced_quality = ["low", "medium", "high"].find(a.substr(10))
		if a.begins_with("--lang="):
			save.data.settings.lang = a.substr(7)
		if a.begins_with("--bench-cap="):
			set_meta("bench_cap", int(a.substr(12)))
		if a.begins_with("--bench="):
			bench = {"out": a.substr(8), "frames": [], "script": [], "draws": [], "prims": [], "t": 0.0, "pace": "--bench-pace" in _args()}
			Painter.profiling = true
	_apply_settings()
	# 0.8.46: the saved fullscreen choice (PC only: a browser needs a click first;
	# captures and benchmarks keep the window they were given)
	if bool(save.data.settings.get("fullscreen", false)) and not OS.has_feature("web") \
			and not OS.has_feature("mobile") and capture_dir == "" and bench.size() == 0:
		set_fullscreen(true)
	if capture_dir != "":
		_setup_capture()
	# Returning players (any earlier progress) are never forced into it.
	if not save.data.tutorial_done and (int(save.data.runs) > 0 or save.data.story_done or (save.data.seen_hints as Array).size() > 0):
		save.data.tutorial_done = true
		save.save()
	go_title()
	if has_meta("hide"):
		var nodes = {"world": world_view, "track": track_view, "kite": kite, "hud": hud, "fg": fg, "fx": fx, "cast": cast_base, "touch": touch, "ui": ui, "vignette": vignette}
		for k in get_meta("hide"):
			if nodes.has(k):
				nodes[k].visible = false
	if bench.size() > 0:
		autopilot = true
		save.data.tutorial_done = true
		# --bench-transition: start in Greece and switch to Bulgaria at 5 s,
		# to measure the country-change hitch (owner report, 0.8.17)
		bench.transition = "--bench-transition" in _args()
		start_story(0 if bench.transition else 1)
		card = {}
	elif capture_dir == "" and not save.data.tutorial_done:
		_after_load = "tutorial"
	if (capture_dir == "" or "--loading" in OS.get_cmdline_user_args()) and bench.size() == 0:
		_start_loading()
	elif _after_load == "tutorial":
		play_opening_then(start_tutorial)

func _build_scene() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 4
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_strength = 0.85
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.90   # LDR now: near-white lights bloom
	env.glow_hdr_scale = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	for i in 7:
		env.set_glow_level(i, [0.0, 0.5, 0.8, 0.5, 0.3, 0.0, 0.0][i])
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var bg = CanvasLayer.new()
	bg.layer = -10
	add_child(bg)
	world_view = WorldView.new()
	Art.tri_arrays = not (OS.has_feature("mobile") or OS.has_feature("web")) and not ("--no-tri" in _args())
	if "--shootstar" in _args():
		world_view.shoot_debug = 0.45
	bg.add_child(world_view)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()

	track_view = TrackView.new()
	add_child(track_view)
	maint = Maint.new()
	add_child(maint)
	maint.setup(self)
	maint.task_started.connect(func(_i): note_capture_event("maint_task"))
	maint.task_completed.connect(func(_i): note_capture_event("maint_task_done"))
	maint.signal_established.connect(func(_i): note_capture_event("maint_signal"))
	maint.tower_restored.connect(func(_i): note_capture_event("maint_tower"))
	maint.encounter_finished.connect(func(_i): note_capture_event("maint_end"))
	station_view = Painter.new()
	station_view.tag = "stations"
	station_view.fn = func(ci): maint.draw_world(ci)
	add_child(station_view)
	cast_base = Painter.new()
	cast_base.tag = "cast"
	cast_base.fn = _draw_cast.bind(false)
	add_child(cast_base)
	cast_add = Painter.new()
	cast_add.tag = "cast_add"
	cast_add.fn = _draw_cast.bind(true)
	cast_add.material = Art.grade_material(true)
	add_child(cast_add)
	kite = KiteView.new()
	add_child(kite)
	novel = Novel.new()
	add_child(novel)
	fx = Fx.new()
	add_child(fx)

	var fgl = CanvasLayer.new()
	fgl.layer = 3
	add_child(fgl)
	fg = Painter.new()
	fg.tag = "fg"
	fg.material = Art.grade_material(false)
	fg.fn = func(ci):
		world_view.draw_foreground(ci, 0.0)
		world_view.draw_bokeh(ci)
	fgl.add_child(fg)

	var ul = CanvasLayer.new()
	ul.layer = 10
	add_child(ul)
	vignette = TextureRect.new()
	var gt = GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.46)
	gt.fill_to = Vector2(1.08, 1.08)
	var g = Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, 0.45))
	g.add_point(0.55, Color(0, 0, 0, 0.0))
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	vignette.texture = gt
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ul.add_child(vignette)
	hud = Painter.new()
	hud.tag = "hud"
	hud.fn = _draw_hud
	ul.add_child(hud)
	ul.add_child(maint.panel)
	touch = Touch.new()
	ul.add_child(touch)
	ui = UI.new()
	ui.main = self
	ui.font = font
	ui.font_body = font_body
	ul.add_child(ui)
	# speech bubbles above the menus and the results board (0.8.34)
	_bubble_painter = Painter.new()
	_bubble_painter.tag = "bubble"
	_bubble_painter.fn = _draw_bubble
	ul.add_child(_bubble_painter)

	synth = Synth.new()
	add_child(synth)

## Quality: 0 low (no HDR/glow, sparse detail), 1 medium, 2 high.
## "Auto" starts at medium on phones and browsers, high on desktop, and steps
## down by itself if frames stay slow during play.
func _initial_quality() -> int:
	if forced_quality >= 0:
		return forced_quality
	if not _qb.is_empty():
		return 2
	var settings: Dictionary = save.data.settings
	if settings.get("custom", false):
		return clampi(int(settings.get("gx_detail", 2)), 0, 2)
	var g = settings.get("graphics", "auto")
	var i = ["low", "medium", "high", "extreme"].find(g)
	if i >= 0:
		return mini(i, 2)
	# 0.8.19: start on High everywhere (phones used to start on Medium) unless
	# this device already learned its level; auto-quality steps down only on
	# sustained slowness and can step back up when there is headroom
	return clampi(int(save.data.settings.get("auto_q", 2)), 0, 2)

func apply_quality(q: int) -> void:
	Art.Q = clampi(q, 0, 2)
	# 0.8.35 prettier Medium: smooth (anti-aliased) edges from Medium up
	Art.AA = Art.Q >= 1
	set_meta("quality_name", ["low", "medium", "high"][Art.Q])
	# 0.8.19: HDR 2D is off on every platform and level (it looked different on
	# PC and Android, and switching it mid-run flashed the screen); the moody
	# look comes from Art.grade_material instead. Low only drops the glow.
	if env:
		env.glow_enabled = Art.Q >= 1
	get_viewport().use_hdr_2d = false
	fx.density = [0.35, 0.7, 1.0][Art.Q] * (0.5 if save.data.settings.reduced_motion else 1.0)
	fx.max_parts = [120, 300, 600][Art.Q]
	kite.trail_on = true
	# Phones with screens above 1080p: High draws at the screen's full
	# resolution; Medium and Low draw at 1080p and scale up (about 30% fewer
	# pixels on a 1280p screen, looks the same at phone pixel density).
	if OS.has_feature("mobile") or "--phone-scale" in _args():
		var scr := DisplayServer.screen_get_size() if OS.has_feature("mobile") else Vector2i(2800, 1280)
		if mini(scr.x, scr.y) > 1180:
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if Art.Q == 2 else Window.CONTENT_SCALE_MODE_VIEWPORT
	q_frames.clear()
	q_gpu.clear()

## Auto graphics (0.8.19). The old check averaged frame times during runs, so
## a few one-off hitches (first effects, the country change) dropped strong
## phones to Low; and it switched HDR/glow mid-run, which flashed the screen.
## Now: 2 s windows measured on the title, runs and Scenic View; the MEDIAN
## frame time (hitches don't count) must be slow in two windows in a row to
## step down; GPU timing with clear headroom steps back up (once per
## session). Changes wait for a calm moment (title, breather, run start)
## unless the game is badly slow; the level is remembered for next launch.
var q_gpu: Array = []
var q_bad := 0
var q_good := 0
var q_pending := -1
var q_upgraded := false

static func _median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2]) if b.size() > 0 else 0.0

func _adapt_quality(real_dt: float) -> void:
	if forced_quality >= 0 or capture_dir != "" or bench.size() > 0 or not _qb.is_empty() or loading or save.data.settings.get("graphics", "auto") != "auto" or save.data.settings.get("custom", false):
		return
	q_cool = maxf(q_cool - real_dt, 0.0)
	if q_cool > 0.0 or not (state in ["title", "run", "scenic"]):
		q_frames.clear()
		q_gpu.clear()
		return
	q_frames.append(real_dt)
	q_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	if q_frames.size() < 120:
		return
	var med := _median(q_frames)
	var gpu := _median(q_gpu)
	q_frames.clear()
	q_gpu.clear()
	if med > 0.0205:
		q_bad += 1
		q_good = 0
	else:
		q_bad = 0
		q_good = q_good + 1 if (gpu > 0.0 and gpu < 6.0 and med < 0.0185) else 0
	if q_bad >= 2 and Art.Q > 0:
		q_pending = Art.Q - 1
		q_bad = 0
		q_upgraded = true   # no stepping back up after a step down this session
		if med > 0.030:
			_apply_pending_quality()   # badly slow: don't wait for a calm moment
	elif q_good >= 3 and Art.Q < 2 and not q_upgraded:
		q_pending = Art.Q + 1
		q_upgraded = true
		q_good = 0
	if state == "title":
		_apply_pending_quality()

## Calm moments call this: title, breather start, run start.
func _apply_pending_quality() -> void:
	if q_pending < 0 or q_pending == Art.Q:
		q_pending = -1
		return
	var down := q_pending < Art.Q
	apply_quality(q_pending)
	q_pending = -1
	q_cool = 3.0
	save.data.settings.auto_q = Art.Q
	save.save()
	if down and state != "title":
		_toast("Graphics: %s (smoother)" % str(get_meta("quality_name")), Vector2(get_viewport_rect().size.x * 0.5, get_viewport_rect().size.y * 0.2), Color(1, 1, 1, 0.7), 28)

## The Master slider controls the ident and the game. The Game bus fades
## independently, so the logo can play while music, effects and ambience wait.
func _apply_audio_settings() -> void:
	var st: Dictionary = save.data.settings
	synth.music_vol = st.music
	synth.sfx_vol = st.sfx
	synth.world_vol = float(st.get("world", Save.DEFAULT_WORLD_VOLUME))
	synth.set_style("modern" if OS.has_feature("portal") else str(st.get("sound_style", "modern")))
	if state == "scenic":
		match str(st.get("scenic_sound", "all")):
			"world": synth.music_vol = 0.0
			"quiet":
				synth.music_vol = 0.0
				synth.world_vol = 0.0
	_apply_master_volume()

func _apply_master_volume() -> void:
	var gain := clampf(float(save.data.settings.get("master", 1.0)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(gain, 0.0001)))
	AudioServer.set_bus_mute(0, gain == 0.0)

func _apply_intro_audio_gain() -> void:
	if _game_audio_bus < 0:
		return
	var fade := clampf(_audio_in_t / 2.5, 0.0, 1.0)
	var gain := fade * fade * (3.0 - 2.0 * fade)
	AudioServer.set_bus_volume_db(_game_audio_bus, linear_to_db(maxf(gain, 0.0001)))
	AudioServer.set_bus_mute(_game_audio_bus, gain == 0.0)

func _apply_settings() -> void:
	var st: Dictionary = save.data.settings
	var was_lang := lang
	lang = I18n.install(str(st.get("lang", "auto")))
	if lang != was_lang:
		_glyph_i = 0   # warm the new letters again
	_apply_audio_settings()
	touch.left_handed = st.left_handed
	touch.scale_k = st.controls_scale
	kite.reduced_motion = st.reduced_motion
	apply_quality(_initial_quality())
	_apply_graphics_options()
	_apply_time_of_day()
	if _cursor_kind != "":
		_setup_cursor()
	Painter.profiling = bench.size() > 0 or int(st.get("show_fps", 0)) == 2
	if not Painter.profiling:
		Painter.cost_usec = 0
		Painter.costs.clear()
		_pf_draw = 0.0
	if sim != null:
		sim.kind_mode = st.kind_mode
		sim.assist_hover = st.assist_hover
	track_view.kind_mode = st.kind_mode

# ------------------------------------------------------------------ flow
## Bundled OFL fonts (see docs/LEDGER.csv); a system font is the fallback.
func _load_font(path: String, weight: int) -> Font:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Nunito", "Noto Sans", "DejaVu Sans", "sans-serif"])
	sys.font_weight = weight
	var base = load(path) if ResourceLoader.exists(path) else null
	if base == null:
		return sys
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	# a touch of extra space between letters reads better on PC screens
	v.spacing_glyph = 1
	# 0.8.46 languages: Fredoka has no Cyrillic, Greek or Romanian s/t-comma;
	# Nunito covers Cyrillic and Romanian, Noto Sans covers Greek. Bundled, so
	# the web build (no system fonts) shows them too.
	var fb: Array = []
	if path != BODY_FONT and ResourceLoader.exists(BODY_FONT):
		var nv := FontVariation.new()
		nv.base_font = load(BODY_FONT)
		nv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		fb.append(nv)
	if ResourceLoader.exists(GREEK_FONT):
		fb.append(load(GREEK_FONT))
	fb.append(sys)
	v.fallbacks = fb
	return v

const BODY_FONT := "res://assets/fonts/Nunito.ttf"
const GREEK_FONT := "res://assets/fonts/NotoSans-SemiBold.ttf"

func go_title() -> void:
	_qb.clear()
	_apply_pending_quality()
	q_cool = 2.0
	reset_title_quotes()
	Engine.time_scale = 1.0
	state = "title"
	state_t = 0.0
	maint.abort()
	_new_world(0)
	set_biome(0, true)
	sim.frozen = true
	title_x = 0.0
	lb_target = 0.0
	zoom_target = 1.3
	garage_open = false
	menu_dim = false
	touch.visible_controls = false
	touch.highlight = ""
	mode = "story"
	ui.show_title()
	synth.set_drive(0.0)
	# back from Scenic View: your own look and volumes again
	_apply_audio_settings()
	_apply_time_of_day()
	# dev: --maint=relay|tower|power|cables|address opens the Maintenance Lab
	if (Maint.lab_visible() or OS.is_debug_build()) and not has_meta("maint_arg_done"):
		set_meta("maint_arg_done", true)
		for a in _args():
			if a.begins_with("--maint="):
				var k: String = a.trim_prefix("--maint=")
				if k in ["relay", "tower"]:
					start_lab.call_deferred(k)
				elif Maint.TASKS.has(k):
					start_lab.call_deferred("relay", k)

func _new_world(b: int) -> void:
	_rested = false
	_biome_pre = -1
	stop_act = {}
	if maint:
		maint.abort()
	track = Track.new()
	sim = Sim.new()
	sim.track = track
	track_view.track = track
	track_view.sim = sim
	kite.reset_scarf()
	tw.reset()
	score = 0.0
	heat = 0
	seg_hits = 0
	zone = 1
	signal_mult = 1.0
	stamps_run = 0
	perfects_run = 0
	toasts.clear()
	fx.parts.clear()
	_apply_settings()
	if missions != null:
		missions.start_run()

func set_biome(b: int, instant := false) -> void:
	if instant:
		world_view.end_transition()
		track_view.end_transition()
	elif b != biome or pal_k < 1.0:
		# the new country sweeps in from the right (see world_view/track_view)
		world_view.begin_transition(Art.biome(biome), Art.biome(b))
		track_view.begin_transition(Art.biome(biome).get("surface", ""), Art.biome(b).get("surface", ""), track_view.view_r + 200.0)
	pal_from = pal if not instant else Art.biome(b)
	biome = b
	pal_k = 1.0 if instant else 0.0
	if instant:
		pal = Art.biome(b)
	synth.set_biome(b % 4)
	synth.set_world(b % 4)

func run_zoom() -> float:
	return clampf(1.24 - (sim.v - 500.0) / 460.0 * 0.14, 1.06, 1.24) if sim != null else 1.2

func speed_mult() -> float:
	return 0.82 if save.data.settings.slow_speed else 1.0

func start_story(from_chapter := 0) -> void:
	mode = "story"
	hearts = MAX_HEARTS
	_new_world(from_chapter)
	chapter = from_chapter
	stage = "intro"
	set_biome(chapter, true)
	var c = 0
	var r = randi() % 2
	rescue_planned = {"chapter": 1 + r, "stage": "route"}
	_compute_story_total()
	dist_start = sim.x
	story_done_px = 0.0
	_begin_story_segment()
	_enter_run()
	_reset_run_moments()
	_show_card(Art.biome(chapter).name, "Chapter %d · %s" % [chapter + 1, Art.biome(chapter).country])

func start_tutorial() -> void:
	mode = "tutorial"
	_new_world(0)
	set_biome(0, true)
	tut = Tutorial.new()
	sim.v = Tutorial.SPEED
	sim.kind_mode = false
	dist_start = sim.x
	seg_end = Tutorial.build(track)
	# 0.8.44.2: the last lesson is a relay repair (a small power panel)
	maint.lab_task = ""
	maint.add_station(seg_end + 700.0, "relay", ["power"])
	seg_end += 2200.0
	track.end_x = seg_end
	_enter_run()
	ui.show_tutorial_skip()
	_show_card("Welcome, courier", "%s runs on his own. You make the moves." % HERO, 0.2)

func finish_tutorial() -> void:
	state = "tut_done"
	state_t = 0.0
	sim.frozen = true
	touch.visible_controls = false
	touch.highlight = ""
	save.data.tutorial_done = true
	# The story's first-time hints would repeat what was just learned.
	save.data.seen_hints = ["hurdle", "beam", "gap", "wide_gap", "gate", "bell", "bloom", "cart", "flock", "tower"]
	save.save()
	synth.play("tier")
	_toast("YOU'RE READY!", Vector2(get_viewport_rect().size.x * 0.5, get_viewport_rect().size.y * 0.3), Color(0.6, 1.0, 0.9), 72)
	ui.show_tutorial_done()

func skip_tutorial() -> void:
	save.data.tutorial_done = true
	save.save()
	touch.highlight = ""
	synth.play("ui")
	go_title()

func menu_tutorial() -> void:
	synth.play("ui")
	start_tutorial()

func _story_params(ch: int, stg: String, rt: String) -> Dictionary:
	# 0.8.45 (owner: "too easy, finished the story without losing a heart"):
	# about 6 % faster and one step denser per chapter, combos from chapter 2
	var base_v: float = [550.0, 610.0, 670.0, 730.0][ch] * speed_mult()
	# 0.8.40: runaway carts from chapter 1, pigeons + parcel towers from 2
	var types: Array = [[HURDLE, BEAM, GAP, CART], [HURDLE, BEAM, GAP, WIDE_GAP, GATE, BLOOM, CART, FLOCK, TOWER],
		[HURDLE, BEAM, GAP, WIDE_GAP, GATE, BLOOM, BELL, CART, FLOCK, TOWER], [HURDLE, BEAM, GAP, WIDE_GAP, GATE, BLOOM, BELL, CART, FLOCK, TOWER]][ch]
	if ch == 0 and stg == "route":
		types = [HURDLE, BEAM, GAP, WIDE_GAP, CART]
	var p = {"v": base_v, "secs": 50.0, "diff": [0.18, 0.42, 0.56, 0.70][ch], "types": types, "combos": ch >= 1}
	if stg == "route":
		if rt == "wild":
			p.v = base_v * 1.1
			p.secs = 40.0
			p.diff = minf(p.diff + 0.45, 1.0)
			p.combos = ch >= 1
		else:
			p.secs = 62.0
			p.diff = p.diff + 0.08
	return p

func _compute_story_total() -> void:
	var tot = 0.0
	for ch in 4:
		var a = _story_params(ch, "intro", "")
		var b = _story_params(ch, "route", "scenic")
		tot += a.v * a.secs + b.v * b.secs + 160.0 * 24.0
	story_total = tot

func _begin_story_segment() -> void:
	var p = _story_params(chapter, stage, route)
	sim.v = p.v
	var with_rescue: bool = rescue_planned.get("chapter", -1) == chapter and rescue_planned.get("stage", "") == stage
	var x0: float = sim.x + 40.0
	seg_end = track.gen_segment(x0, p.secs, p.v, p.diff, p.types, randi(), with_rescue, p.combos)
	_stop_planned = maint.plan_segment(x0, seg_end)
	if with_rescue:
		rescue_planned = {}
	if stage == "route":
		_place_letters(x0)

## Letters & Memories: the chapter's unfound letters lie on the route stretch,
## each at a calm spot clear of every obstacle (letters.gd). Story switch or
## developer build only.
func letters_on() -> bool:
	return STORY_ON or Dev.on()

func _place_letters(x0: float) -> void:
	if not letters_on():
		return
	var miss: Array = Letters.missing_for(chapter, save.data)
	var xs: Array = Letters.spots(track.obs, x0, seg_end, sim.v, miss.size())
	for i in xs.size():
		track.letters.append({"x": xs[i], "y": Letters.ENV_Y, "id": miss[i].id, "taken": false})

func _take_letter(l: Dictionary) -> void:
	l.taken = true
	var idx := Letters.index_of(l.id)
	if idx < 0 or not Letters.add_found(save.data, l.id):
		return
	save.save()
	synth.play("letter", 1.0, -3.0)
	fx.burst(Vector2(l.x, l.y), Color(1.0, 0.93, 0.78), 14, 260, 0.6, 4)
	fx.burst(Vector2(l.x, l.y), Color(1.0, 0.45, 0.5), 6, 160, 0.5, 4)
	_toast("Letter found: %s" % Letters.LETTER_LIST[idx].title, get_viewport_rect().size * Vector2(0.5, 0.3), Color(1.0, 0.93, 0.8), 36)

func start_endless(daily := false) -> void:
	mode = "daily" if daily else "endless"
	hearts = MAX_HEARTS
	_new_world(0)
	seg_idx = 0
	route = "scenic"
	set_biome(0, true)
	var runs: int = save.data.runs_since_rescue
	rescue_planned = {}
	if not daily and (runs >= 3 or (runs >= 1 and randf() < 0.45)):
		rescue_planned = {"seg": 1 + randi() % 2}
	dist_start = sim.x
	_begin_endless_segment()
	_enter_run()
	_reset_run_moments()
	_show_card("The Endless Road" if not daily else "Daily Relay", "How far will %s's tailwind carry?" % HERO if not daily else _daily_key())

func _daily_key() -> String:
	var d = Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

## 0.8.44.2 (owner: "takes way too long before it gets any hard"): shorter
## stretches, a steeper ramp, every obstacle by stretch 2, and `heat`: a
## flawless stretch pushes the next one a level harder, a rough one eases off.
## The Daily run ignores heat so its scores stay comparable.
func _endless_params(n: int, rt: String) -> Dictionary:
	var lvl := n + (0 if mode == "daily" else heat)
	var v = minf(560.0 + 46.0 * lvl, 1100.0) * speed_mult()
	var types: Array = [HURDLE, BEAM, GAP, CART]
	if "--newobs" in OS.get_cmdline_user_args():
		return {"v": v, "secs": 55.0, "diff": 0.5, "types": [CART, FLOCK, TOWER, HURDLE], "combos": false}
	if lvl >= 1: types += [WIDE_GAP, GATE, FLOCK, BLOOM, TOWER]
	if lvl >= 2: types += [BELL]
	var p = {"v": v, "secs": 42.0, "diff": minf(0.2 + 0.16 * lvl, 0.95), "types": types, "combos": lvl >= 1}
	if rt == "wild":
		p.v += 50.0
		p.secs = 34.0
		p.diff = minf(p.diff + 0.25, 1.0)
		p.combos = true
	return p

## Adaptive heat (endless): judged at the end of each stretch.
var heat := 0
var seg_hits := 0
var zone := 1                 # endless: +1 per restored tower
var signal_mult := 1.0        # endless: score bonus from restored towers

func _judge_heat() -> void:
	if mode != "endless":
		return
	if seg_hits == 0 and heat < 5:
		heat += 1
		synth.play("whoosh", 1.2, -4.0)
		_toast("Flawless! The wind picks up", get_viewport_rect().size * Vector2(0.5, 0.3), Color(0.6, 1.0, 0.9), 40)
	elif seg_hits >= 2 and heat > 0:
		heat -= 1
	seg_hits = 0

## A tower restored in Endless opens a new zone: a score bonus for the rest
## of the run (repairs are worth doing) and a clear "it gets harder" beat.
## The Daily Relay gets the same bonus (0.8.46) but no heat: its road stays
## the same for everyone.
func tower_zone_up() -> void:
	if not (mode in ["endless", "daily"]):
		return
	zone += 1
	signal_mult = 1.0 + 0.25 * (zone - 1)
	if mode == "endless":
		heat = mini(heat + 1, 5)
	synth.play("tier", 0.9, -2.0)
	synth.stinger("zone")
	_toast("ZONE %d  ·  Signal x%s" % [zone, str(snappedf(signal_mult, 0.01))], get_viewport_rect().size * Vector2(0.5, 0.2), Color(0.55, 1.0, 0.85), 52)

func _begin_endless_segment() -> void:
	var p = _endless_params(seg_idx, route)
	sim.v = p.v
	var with_rescue: bool = rescue_planned.get("seg", -1) == seg_idx
	var seed_v = randi()
	if mode == "daily":
		seed_v = hash(_daily_key()) + seg_idx * 7919 + (1 if route == "wild" else 0)
	var ex0: float = sim.x + 40.0
	seg_end = track.gen_segment(ex0, p.secs, p.v, p.diff, p.types, seed_v, with_rescue, p.combos)
	_stop_planned = maint.plan_segment(ex0, seg_end)
	if with_rescue:
		rescue_planned = {}

func _enter_run() -> void:
	_apply_pending_quality()
	q_cool = 3.0
	Engine.time_scale = 1.0
	state = "run"
	state_t = 0.0
	sim.frozen = false
	lb_target = 0.0
	zoom_target = run_zoom()
	touch.visible_controls = _want_touch()
	touch.release_all()
	ui.show_none()
	synth.set_drive(1.0)

func _segment_finished() -> void:
	# called when Kavi passes seg_end
	_seg_clean = seg_hits == 0
	if _seg_clean:
		_mission("flawless")
	if mode == "tutorial":
		finish_tutorial()
		return
	if mode == "story":
		story_done_px += _story_params(chapter, stage, route).v * _story_params(chapter, stage, route).secs
		if stage == "intro":
			_enter_recovery(true)
		else:
			if chapter >= 3:
				_rested = false
				_enter_finale()
			else:
				_enter_recovery(false)
	else:
		_judge_heat()
		seg_idx += 1
		_enter_recovery(true)

# ------------------------------------------------------------------ recovery
const ACTIVITIES := [
	{"pose": "eat", "npc": "yiayia", "text": "Yiayia Froso insists: \"Eat! You're all circuits and no koulouri!\""},
	{"pose": "drink", "npc": "shop", "text": "A shopkeeper hands Kavi cold water. \"For the road, little courier.\""},
	{"pose": "read", "npc": "", "text": "Message from Lia: \"I painted the sunrise for you today.\""},
	{"pose": "map", "npc": "", "text": "Kavi checks the map. Lia is getting closer."},
	{"pose": "photo", "npc": "", "text": "Snap! A new memory for the scrapbook."},
	{"pose": "stretch", "npc": "kid", "text": "Kids cheer from the roadside: \"Go, Kavi, go!\""},
	{"pose": "eat", "npc": "farmer", "text": "A farmer shares a ripe peach from the orchard."},
	{"pose": "read", "npc": "", "text": "Message from Lia: \"The storks came back today. I saved you a sketch.\""},
	{"pose": "read", "npc": "", "text": "Message from Lia: \"Grandma calls me Cornelia when I'm late for dinner. You can keep calling me Lia.\""},
	{"pose": "read", "npc": "", "text": "Message from Lia: \"You promised you'd come. Every letter is a step closer.\""},
	{"pose": "read", "npc": "", "text": "Kavi writes in his notebook: \"Every mile I walk is a line I write, and every line ends with you.\""},
	{"pose": "read", "npc": "", "text": "Kavi writes in his notebook: \"Stars are only stamps on the envelope of the night.\""},
	{"pose": "read", "npc": "", "text": "Kavi writes in his notebook: \"Wind, if you reach her first, tell her I am coming.\""},
	{"pose": "read", "npc": "", "text": "Kavi writes in his notebook: \"The sea writes waves. I write footsteps.\""},
]

func _enter_recovery(then_junction: bool) -> void:
	if _rested or (mode in ["story", "endless", "daily"] and not _stop_planned and maint.enabled()):
		# the stop already happened at this stretch's station, or this stretch
		# has none: no break, straight on (owner: "still too many breaks")
		_rested = false
		_pass_stop(then_junction)
		return
	_apply_pending_quality()
	_ground_kite()
	_clear_ahead()
	state = "recovery"
	state_t = 0.0
	sim.frozen = true
	activity = ACTIVITIES[randi() % ACTIVITIES.size()].duplicate()
	activity.dur = 10.0 if mode == "story" else 5.0
	activity.junction = then_junction
	activity.next_chapter = (mode == "story" and stage == "route")
	npc_x = sim.x + 300.0
	lb_target = 1.0
	zoom_target = 1.38
	touch.visible_controls = false
	synth.set_drive(0.0)
	caption = activity.text
	caption_t = activity.dur
	if activity.pose == "photo":
		save.data.photos = int(save.data.photos) + 1
	_stretch_turnover(activity.next_chapter)
	ui.show_skip()

## 0.8.46 (owner: "the background changing after the tower looks weird"):
## a repair that ends a stretch sets the next country while the repair panel
## still covers the screen, so Kavi steps out of the tower into the new place
## (a new time of day too) instead of watching it sweep in mid-run.
## _stretch_turnover then leaves the country as it is.
var _biome_pre := -1

func pre_turnover() -> void:
	if not (mode in ["story", "endless", "daily"]) or not maint.panel.full():
		return
	var nb := -1
	if mode != "story":
		nb = (biome + 1) % 4
	elif stage == "route" and chapter < 3:
		nb = chapter + 1
	if nb < 0:
		return
	set_biome(nb, true)
	_biome_pre = nb

## The bookkeeping between stretches: next country (Endless) or next chapter (Story).
func _stretch_turnover(next_chapter: bool) -> void:
	var pre := _biome_pre
	_biome_pre = -1
	if mode != "story":
		if pre < 0:
			set_biome((biome + 1) % 4)
	elif next_chapter:
		_mission("chapter")
		var got := _bank_run(2)
		_toast("Chapter done!  +%d Stamps   +%d Sparks" % [got.stamps, got.sparks], get_viewport_rect().size * Vector2(0.5, 0.22), Color(1.0, 0.85, 0.45), 44)
		chapter += 1
		stage = "intro"
		save.data.story_chapter = maxi(int(save.data.story_chapter), chapter)
		save.save()
		if pre != chapter:
			set_biome(chapter)
		_show_card(Art.biome(chapter).name, "Chapter %d · %s" % [chapter + 1, Art.biome(chapter).country], 2.0)

## End of a stretch whose rest stop was at its station: straight on.
func _pass_stop(then_junction: bool) -> void:
	_clear_ahead()
	_stretch_turnover(mode == "story" and stage == "route")
	if then_junction:
		_auto_route()
	else:
		_begin_next_segment()

func _update_recovery(dt: float) -> void:
	var d: float = activity.dur
	var k = state_t
	var walk = 0.0
	if k < 1.6:
		walk = lerpf(sim.v * 0.6, 140.0, k / 1.6)
	elif k > d - 1.8:
		walk = lerpf(140.0, sim.v * 0.7, (k - (d - 1.8)) / 1.8)
	elif k < 2.6:
		walk = 140.0 * (1.0 - (k - 1.6))
	sim.x += maxf(walk, 0.0) * dt
	if k >= d:
		_after_recovery()

func skip_recovery() -> void:
	if state == "recovery" and state_t > 0.4:
		_after_recovery()

func _after_recovery() -> void:
	caption_t = 0.0
	ui.show_none()
	if activity.get("junction", false):
		_auto_route()
	else:
		_begin_next_segment()

func _begin_next_segment() -> void:
	if mode == "story":
		_begin_story_segment()
	else:
		_begin_endless_segment()
	_enter_run()

# ------------------------------------------------------------------ junction
## 0.8.45 (owner: the game adapts anyway, so no harder/easier prompt): the
## route follows the stretch just run. Flawless: the wild route (faster, x1.5);
## otherwise the scenic one.
func _auto_route() -> void:
	state = "junction"
	choose_route("wild" if _seg_clean else "scenic")

func _enter_junction() -> void:
	_ground_kite()
	state = "junction"
	state_t = 0.0
	junction_choice = ""
	junction_t = 0.0
	junction_easy = false
	_junction_tick = -1
	sim.frozen = true
	lb_target = 0.6
	zoom_target = 1.15
	ui.show_junction(mode == "story")

func choose_route(r: String) -> void:
	if state != "junction":
		return
	junction_choice = r
	route = r
	synth.play("ui")
	if mode == "story":
		stage = "route"
		if r == "wild":
			story_total -= (_story_params(chapter, "route", "scenic").v * _story_params(chapter, "route", "scenic").secs
				- _story_params(chapter, "route", "wild").v * _story_params(chapter, "route", "wild").secs)
	ui.show_none()
	_toast(("WILD ROUTE" if r == "wild" else "SCENIC ROUTE"), _kite_screen() + Vector2(0, -180), Color(1.0, 0.6, 0.4) if r == "wild" else Color(0.5, 1.0, 0.8), 64)
	_begin_next_segment()

func _update_junction(dt: float) -> void:
	sim.x += 160.0 * dt
	junction_t += dt
	var rem := JUNCTION_TIME - junction_t
	# ticks in the last seconds, rising in pitch
	var sec := int(ceil(rem))
	if sec != _junction_tick and sec <= 4 and sec > 0:
		synth.play("ui", 1.0 + (4 - sec) * 0.18, -2.0 + (4 - sec) * 1.5)
	_junction_tick = sec
	if rem < 2.3 and not junction_easy:
		junction_easy = true
		synth.play("mote", 0.8)
		ui.junction_go_easy()
	if rem <= 0.0 and junction_choice == "":
		choose_route("scenic")

# ------------------------------------------------------------------ rescue
func _start_rescue(o: Dictionary) -> void:
	state = "rescue"
	state_t = 0.0
	o.fall_t = 0.0
	sim.frozen = true
	var v: int = randi() % Chars.BIKERS.size()
	rescue = {"o": o, "v": v, "kx": sim.x, "land": o.x + o.w + 260.0, "bx": sim.x - 1100.0, "by": 0.0, "lean": 0.0}
	lb_target = 1.0
	zoom_target = 1.0
	kite.expr = "scared"
	touch.visible_controls = false
	ui.show_none()
	synth.play("engine", 1.0, -2.0)
	save.data.runs_since_rescue = 0
	save.save()

func _update_rescue(real_dt: float) -> void:
	var r = rescue
	var o: Dictionary = r.o
	var k = state_t
	o.fall_t = o.get("fall_t", 0.0) + real_dt * (0.35 if k < 1.0 else 1.0)
	var reduced: bool = save.data.settings.reduced_motion
	Engine.time_scale = 1.0 if reduced else (0.35 if k < 1.0 else 1.0)
	kite_override = true
	if k < 1.0:
		# biker races in from behind
		var f = ease(k / 1.0, 0.6)
		r.bx = lerpf(r.kx - 1100.0, r.kx - 30.0, f)
		r.by = 0.0
		r.lean = -0.05
		kite_pos = Vector2(r.kx + k * 30.0, 0)
		kite.pose = "fail" if k > 0.7 else "run"
		kite.expr = "scared"
		if k > 0.9 and not r.has("grab"):
			r.grab = true
			fx.burst(Vector2(r.kx, -60), Color(1, 0.8, 0.5), 30, 400, 0.5, 5)
			synth.play("land", 0.8)
	elif k < 2.7:
		# the big jump over the collapse
		var f2 = (k - 1.0) / 1.7
		var x0: float = r.kx
		var x1: float = r.land
		r.bx = lerpf(x0, x1, f2)
		r.by = -sin(f2 * PI) * 330.0
		r.lean = lerpf(-0.25, 0.2, f2)
		kite_pos = Vector2(r.bx - 18.0, r.by - 62.0)
		kite.pose = "ride"
		kite.expr = "wow"
		if not r.has("land_fx") and f2 > 0.97:
			r.land_fx = true
			fx.burst(Vector2(x1, 0), pal.rim, 40, 500, 0.6, 5, 600, PI, -PI * 0.5)
			shake = 8.0
	elif k < 5.0:
		# thank-you moment
		r.bx = r.land + (k - 2.7) * 20.0
		r.by = 0.0
		r.lean = 0.0
		kite_pos = Vector2(r.land + 120.0, 0)
		kite.pose = "wave"
		kite.expr = "heart"
		if not r.has("thanks"):
			r.thanks = true
			var b: Dictionary = Chars.BIKERS[r.v]
			caption = "%s swoops in out of nowhere!  Kavi: \"THANK YOU!!\"  %s: \"Anytime, little courier. Ride safe!\"" % [b.name, b.name]
			caption_t = 3.6
			_toast("THANK YOU!", _world_to_screen(kite_pos + Vector2(0, -170)), Color(1.0, 0.6, 0.8), 58)
			_add_memory("Rescued by " + b.name)
	elif k < 6.2:
		r.bx += real_dt * (300.0 + (k - 5.0) * 1600.0)
		r.lean = -0.1
		kite_pos = Vector2(r.land + 120.0, 0)
		kite.pose = "wave"
	else:
		kite_override = false
		sim.x = r.land + 120.0
		sim.y = 0.0
		sim.vy = 0.0
		sim.on_ground = true
		sim.dead = false
		o.passed = true
		Engine.time_scale = 1.0
		rescue = {}
		kite.expr = "happy"
		_enter_recovery(mode != "story" or stage == "intro")

# ------------------------------------------------------------------ maintenance (0.8.44)
## Called by maint.gd when Kavi reaches an offline relay or tower. The sim is
## frozen (nothing can hit him), the runner controls go away, music calms.
var _maint_wide := false

func enter_maint() -> void:
	_ground_kite()
	state = "maint"
	state_t = 0.0
	sim.frozen = true
	Engine.time_scale = 1.0
	lb_target = 0.35
	zoom_target = 1.12
	touch.visible_controls = false
	touch.release_all()
	ui.show_none()
	synth.set_drive(0.0)
	kite.expr = "focus"
	stop_act = {}
	if mode in ["story", "endless", "daily"]:
		# the rest stop: a local greets Kavi before the repair
		stop_act = GREETINGS[randi() % GREETINGS.size()].duplicate()
		var notes := ACTIVITIES.filter(func(a): return a.pose == "read")
		stop_act.note = notes[randi() % notes.size()].text
		stop_act.noted = false
		caption = stop_act.text
		caption_t = 4.5

## Back to running after the rest. Held keys don't count as a fresh jump.
func leave_maint() -> void:
	_maint_wide = false
	if not stop_act.is_empty():
		_rested = true
		stop_act = {}
		caption_t = 0.0
	input_latch = {"jump": true, "down": true, "gust": true, "letter": true}
	_prev_x = sim.x
	_prev_y = sim.y
	_enter_run()

## Towers: ease the camera out to show the whole mast lighting up (not with
## Reduced motion, where the view stays put).
## 0.8.44.2 (owner): while the full-screen repair panel is up, the world is
## hidden and the frame rate is capped: the device rests and cools a little.
var _world_rest := false
var _fps_before := 0
var _glow_before := true

func set_world_rest(on: bool) -> void:
	if on == _world_rest:
		return
	_world_rest = on
	for n in [world_view, track_view, station_view, cast_base, cast_add, kite, fx, fg]:
		if is_instance_valid(n):
			n.visible = not on
	if on:
		_fps_before = Engine.max_fps
		Engine.max_fps = 30
		if env:
			_glow_before = env.glow_enabled
			env.glow_enabled = false
	else:
		Engine.max_fps = _fps_before
		if env:
			env.glow_enabled = _glow_before

func maint_camera(wide: bool) -> void:
	_maint_wide = wide and not save.data.settings.reduced_motion
	if state == "maint" or wide:
		zoom_target = 0.62 if _maint_wide else (1.12 if wide or maint.panel.want <= 0.0 or save.data.settings.reduced_motion else 1.7)

func _update_maint_pose() -> void:
	match maint.phase:
		"arrive", "leave":
			kite.pose = "walk"
			kite.expr = "focus" if maint.phase == "arrive" else "happy"
		"open", "task":
			kite.pose = "map"
			kite.expr = "focus"
		"task_done":
			kite.pose = "map"
			kite.expr = "happy"
		"restore":
			kite.pose = "front"
			kite.expr = "wow"
		"rest":
			if not stop_act.is_empty():
				# the quiet part of the stop: Kavi sits with the view and writes
				if not stop_act.noted:
					stop_act.noted = true
					caption = stop_act.note
					caption_t = 9.0
				kite.pose = "front_wave" if maint.phase_t < 1.4 else "read"
				kite.expr = "heart" if maint.phase_t < 1.4 else "happy"
			else:
				kite.pose = "front_wave" if fmod(maint.phase_t, 7.0) < 1.6 else "front"
				kite.expr = "heart" if maint.phase_t < 2.5 else "happy"

## Maintenance Lab (dev): a quiet road with one station ahead; after each
## repair another one of the same kind appears, so a mechanic can be tried
## again and again. kind: "relay" or "tower"; task: "" (pick) or a task name.
func start_lab(kind: String, task_name := "") -> void:
	synth.play("ui")
	mode = "lab"
	menu_dim = false
	garage_open = false
	hearts = MAX_HEARTS
	var b := clampi(int(save.data.settings.get("maint_lab_country", 0)), 0, 3)
	_new_world(b)
	set_biome(b, true)
	sim.v = 560.0
	dist_start = sim.x
	seg_end = 1.0e9
	maint.lab_repeat = kind
	maint.lab_task = task_name
	maint.add_station(sim.x + 1900.0, kind, [task_name] if task_name != "" else [])
	_enter_run()
	_reset_run_moments()
	_show_card("Maintenance Lab", "Small relay" if kind == "relay" else "Major tower", 0.2)

func _add_memory(text: String) -> void:
	_toast("+ memory: " + text, Vector2(get_viewport_rect().size.x * 0.5, 230), Color(1.0, 0.9, 0.6), 30)

# ------------------------------------------------------------------ finale
func _enter_finale() -> void:
	_mission("chapter")
	_ground_kite()
	track.obs = track.obs.filter(func(o): return o.x + Track.obstacle_extent(o) < sim.x)
	state = "finale"
	state_t = 0.0
	sim.frozen = true
	finale = {"lx": sim.x + 900.0}
	lb_target = 1.0
	zoom_target = 1.45
	touch.visible_controls = false
	synth.set_drive(0.0)

func _update_finale(dt: float) -> void:
	var lx: float = finale.lx
	var k = state_t
	if sim.x < lx - 110.0:
		sim.x += lerpf(sim.v * 0.6, 140.0, clampf(k / 3.0, 0.0, 1.0)) * dt
	if k > 3.2 and not finale.has("met"):
		finale.met = true
		caption = "Lia: \"You came all this way...\"   Kavi: \"I promised I'd come.\""
		caption_t = 5.0
	if k > 9.0 and not finale.has("end"):
		finale.end = true
		save.data.story_done = true
		save.data.best_story = maxi(int(save.data.get("best_story", 0)), int(score))
		save.save()
		_bank_run(2)
		save.save()
		# story milestone 3: once the story is on, the ending plays first
		if STORY_ON and novel != null and capture_dir == "":
			novel.play(self, func(): ui.show_finale_end(), "ending")
		else:
			ui.show_finale_end()

const SAFE_SECONDS := 4.0
var fail_puffed := false

func _respawn_clear() -> void:
	var px: float = sim.x
	var until: float = px + sim.cur_speed() * SAFE_SECONDS
	# puff over Kavi, and a small puff wherever a visible obstacle disappears
	fx.smoke(Vector2(px, sim.y - 50.0), 14, 90.0, 1.2)
	fx.smoke(Vector2(px, -40.0), 8, 70.0, 1.0)
	var keep: Array = []
	for o in track.obs:
		var ox: float = o.x
		var ext: float = Track.obstacle_extent(o)
		if ox + ext > px - 300.0 and ox < until and not (o.t == RESCUE and o.passed):
			if ox < track_view.view_r + 200.0:
				fx.smoke(Vector2(ox + ext * 0.5, -60.0), 7, 70.0, 0.9)
		else:
			keep.append(o)
	track.obs = keep
	sim.respawn(px)
	sim.x = px
	synth.play("ui")

## A break can start mid-stretch (after a rescue): drop what is left of
## that stretch so it never overlaps the next one.
func _clear_ahead() -> void:
	if mode == "story" and seg_end > sim.x:
		story_done_px += maxf(seg_end - sim.x, 0.0)
	track.obs = track.obs.filter(func(o): return o.x + Track.obstacle_extent(o) < sim.x - 10.0 or (o.t == RESCUE and o.passed))
	track.motes = track.motes.filter(func(m): return m.x < sim.x)
	track.letters = track.letters.filter(func(l): return l.x < sim.x)
	if mode in ["story", "endless", "daily"]:
		maint.stations = maint.stations.filter(func(st): return st.x < sim.x or st.state != "offline")
	seg_end = minf(seg_end, sim.x)

func _ground_kite() -> void:
	sim.y = 0.0
	sim.vy = 0.0
	sim.on_ground = true
	sim.sliding = false
	sim.diving = false
	sim.hovering = false
	sim.planes.clear()

# ------------------------------------------------------------------ fail
func _on_fail() -> void:
	if mode == "tutorial":
		tut.reprompt = true
	else:
		tw.mistake()
		hearts -= 1
		seg_hits += 1
		_toast(("1 heart left" if hearts == 1 else "%d hearts left" % hearts) if hearts > 0 else "Out of hearts", _kite_screen() + Vector2(0, -170), Color(1.0, 0.55, 0.65), 44)
	shake = 14.0 if save.data.settings.shake else 0.0
	synth.play("fail")
	kite.expr = "dizzy"
	fx.burst(Vector2(sim.x, sim.y - 50), Color(1.0, 0.5, 0.4), 26, 420, 0.6, 5, 500)
	state = "fail"
	state_t = 0.0
	fail_t = 0.0

func _update_fail(dt: float) -> void:
	if mode == "tutorial":
		if state_t > 0.7:
			var back2: float = sim.x - Tutorial.SPEED * 1.6
			var g2 = 0
			while track.hole_at(back2) and g2 < 50:
				back2 -= 30.0
				g2 += 1
			sim.respawn(back2)
			kite.reset_scarf()
			kite.expr = "focus"
			state = "run"
			state_t = 0.0
			_toast("Try again!", _kite_screen() + Vector2(0, -150), Color(1, 0.9, 0.7), 40)
		return
	if hearts <= 0:
		if state_t > 1.3:
			_game_over()
		return
	# Owner design (0.8.2): a cartoon smoke puff hides Kavi and any obstacles
	# in the next few seconds; he pops out running where he fell (the meters
	# keep counting), with ~4 s of clear road before the next obstacle.
	if state_t > 0.55 and not fail_puffed:
		fail_puffed = true
		_respawn_clear()
	if state_t > 0.95:
		kite.reset_scarf()
		kite.expr = "focus"
		state = "run"
		state_t = 0.0
		fail_puffed = false

## Three hearts per run. When they are gone the run is over: story players go
## back to the home screen (their reached chapter is kept); endless shows results.
## Two currencies (owner design, 0.8.1): Stamps are collected while running;
## Sparks are rare: +1 for reaching Tailwind x4, +1 per 10 perfect moves and
## +2 for every story chapter finished. The Garage can exchange them.
func _bank_run(chapter_bonus := 0) -> Dictionary:
	var sparks: int = (1 if tw.best_tier >= 4 else 0) + perfects_run / 10 + chapter_bonus
	var got := {"stamps": stamps_run, "sparks": sparks}
	save.data.stamps = int(save.data.stamps) + stamps_run
	save.data.sparks = int(save.data.sparks) + sparks
	stamps_run = 0
	perfects_run = 0
	tw.best_tier = tw.tier()
	return got

## Highest score in any mode (shown on the title screen).
func best_any() -> int:
	return maxi(int(save.data.best_endless), maxi(int(save.data.best_daily), int(save.data.get("best_story", 0))))

func _game_over() -> void:
	_start_fail_scene()
	if mode == "story":
		save.data.best_story = maxi(int(save.data.get("best_story", 0)), int(score))
		var got := _bank_run()
		_toast("+%d Stamps   +%d Sparks" % [got.stamps, got.sparks], get_viewport_rect().size * Vector2(0.5, 0.3), Color(1.0, 0.85, 0.45), 44)
		state = "results"
		state_t = 0.0
		sim.frozen = true
		touch.visible_controls = false
		toasts.clear()
		save.data.story_chapter = maxi(int(save.data.story_chapter), chapter)
		save.data.runs = int(save.data.runs) + 1
		save.save()
		synth.set_drive(0.0)
		ui.show_story_over(chapter)
	else:
		_end_run()

func _end_run() -> void:
	toasts.clear()
	state = "results"
	state_t = 0.0
	sim.frozen = true
	touch.visible_controls = false
	var dist_m = (sim.x - dist_start) / PX_PER_M
	var key = "best_daily" if mode == "daily" else "best_endless"
	var best = int(save.data[key])
	var sc = int(score)
	var new_best: bool = sc > best
	if new_best:
		save.data[key] = sc
	var run_perfects: int = perfects_run
	var run_tier: int = tw.best_tier
	var got := _bank_run()
	var sparks: int = got.sparks
	save.data.runs = int(save.data.runs) + 1
	save.data.runs_since_rescue = int(save.data.runs_since_rescue) + 1
	save.save()
	last_result = {"score": sc, "dist": int(dist_m), "stamps": got.stamps, "perfects": run_perfects, "tier": run_tier,
		"best": maxi(best, sc), "new_best": new_best, "sparks": sparks, "banked": got.stamps}
	ui.show_results(last_result)
	synth.set_drive(0.0)

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if touch.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]):
		_back_pressed()
		get_viewport().set_input_as_handled()
		return
	# 0.8.40: P pauses too. In a browser, Esc first leaves fullscreen, so
	# web players need a pause key that always reaches the game.
	# 0.8.47: the Pause key (and button) can be changed in Settings > Controls > Keys
	if Bindings.pressed(save.data.settings, "pause", event) and state in ["run", "recovery", "rescue", "maint", "paused"]:
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if state == "recovery" and _is_press(event, ["jump"]):
		skip_recovery()
	if state == "maint" and maint.key(event):
		get_viewport().set_input_as_handled()

func _is_press(event: InputEvent, names: Array) -> bool:
	return Bindings.pressed(save.data.settings, "hop", event)

func _key_dir(event: InputEvent) -> int:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_UP, KEY_W]: return -1
		if event.keycode in [KEY_DOWN, KEY_S]: return 1
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_DPAD_UP: return -1
		if event.button_index == JOY_BUTTON_DPAD_DOWN: return 1
	return 0

func _read_input() -> Dictionary:
	# 0.8.47: the player's own keys (Settings > Controls > Keys); the defaults
	# are the same keys and buttons as ever (bindings.gd)
	var st: Dictionary = save.data.settings
	var held_jump = Bindings.held(st, "hop")
	var held_down = Bindings.held(st, "scoot")
	var gust = Bindings.held(st, "gust")
	var letter = Bindings.held(st, "letter")
	var tp: Dictionary = touch.consume()
	held_jump = held_jump or touch.state.jump
	held_down = held_down or touch.state.down
	var inp = {
		"jump_pressed": (held_jump and not input_latch.jump) or tp.jump,
		"jump_held": held_jump,
		"down_pressed": (held_down and not input_latch.down) or tp.down,
		"down_held": held_down,
		"gust_pressed": (gust and not input_latch.gust) or tp.gust,
		"letter_pressed": (letter and not input_latch.letter) or tp.letter,
	}
	input_latch = {"jump": held_jump, "down": held_down, "gust": gust, "letter": letter}
	return inp

## After a save code is restored (Settings > Your save): everything that read
## the old save is told, so nothing keeps stale values.
func after_save_restored() -> void:
	Looks.ensure(save.data)
	missions._ensure()
	_apply_settings()

## Results > Save picture (0.8.47): a picture card of the run goes to the
## Pictures folder, or downloads in a browser. Nothing is sent anywhere.
## Returns where it went ("" if it could not be saved).
func save_picture() -> String:
	if DisplayServer.get_name() == "headless":
		return ""   # nothing is drawn, so there is nothing to save
	var lines := Share.card_lines(last_result, mode, _daily_key())
	var card := Share.build_card(font, lines)
	add_child(card)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := card.get_texture().get_image()
	card.queue_free()
	if img == null or img.is_empty():
		return ""
	var png := img.save_png_to_buffer()
	var fname := Share.file_name(Time.get_datetime_dict_from_system())
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(png, fname, "image/png")
		return fname
	var path := Share.save_png(Share.pictures_dir(), fname, png)
	if path == "":
		path = Share.save_png(ProjectSettings.globalize_path("user://pictures"), fname, png)
	return path

## Esc on desktop and the Back button on Android (0.8.11): leave Scenic View,
## pause a run, step back out of a menu, or ask before quitting from the title.
func _back_pressed() -> void:
	if state == "scenic":
		go_title()
	elif state == "title":
		if garage_open or menu_dim:
			ui.show_title()
		elif can_quit():
			ui.confirm_quit()
	else:
		toggle_pause()

## Android Back (0.8.22, owner): does nothing during the intro or on the main
## title, so it never closes the game (only Home or the swipe does). In menus
## it still steps back, and in a run it still pauses.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_cleanly()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if loading or (state == "title" and not (garage_open or menu_dim)):
			return
		_back_pressed()
	# 0.8.46: switching away (Alt-Tab, a phone call, the notification shade,
	# another browser tab) pauses a run, so Kavi never runs into obstacles unseen
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		auto_pause()

## 0.8.46: fullscreen on PC and in the browser (Settings > Graphics, F11,
## Alt+Enter). The choice is remembered on PC; a browser asks again each visit.
func is_fullscreen() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func set_fullscreen(on: bool) -> void:
	if OS.has_feature("mobile"):
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	if not OS.has_feature("web") and bool(save.data.settings.get("fullscreen", false)) != on:
		save.data.settings.fullscreen = on
		save.save()

## Pause on focus loss: only a live run, never a capture or a benchmark.
func auto_pause() -> void:
	if capture_dir != "" or bench.size() > 0 or autopilot:
		return
	if state in ["run", "recovery", "junction", "maint"]:
		toggle_pause()

## The web build has no Quit (closing the tab is how you leave a web page).
func can_quit() -> bool:
	return not OS.has_feature("web")

func quit_game() -> void:
	save.save()
	_quit_cleanly()

## Close the game without leftovers: stop everything, give the audio thread a
## few frames to release its buffers, then quit (0.8.22: zero exit warnings).
## CrazyGames portal build (0.8.46): when their SDK is ready, keep the newer
## of the cloud save and the browser's save, then send every save to both.
func _portal_cloud_tick() -> void:
	var c = portal_sdk.poll_cloud()
	if c == null:
		return
	var parsed = save.parse_text(c) if str(c) != "" else null
	if parsed is Dictionary and save.saved_time(parsed) > save.saved_time(save.data):
		if save.adopt_cloud(c):
			_apply_settings()
			if state == "title" and not loading:
				ui.show_title()
	else:
		portal_sdk.push_save(JSON.stringify(save.data, "\t"))
	save.cloud_push = portal_sdk.push_save

func _quit_cleanly() -> void:
	_shutdown()
	for i in 4:
		await get_tree().process_frame
	# 0.8.35: also give the audio thread real time to release the stopped
	# streams (frames can pass in microseconds when nothing is drawn)
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit()

## Everything that would otherwise still be alive when the engine exits:
## playing music, background loads, the custom cursor images, shared statics.
var _shut_down := false

func _shutdown() -> void:
	if _shut_down:
		return
	_shut_down = true
	I18n.uninstall()   # 0.8.46: before the scripts are freed
	if is_instance_valid(_intro_video):
		_intro_video.stop()
		_intro_video.stream = null
	if is_instance_valid(_ident_audio):
		_ident_audio.stop()
		_ident_audio.stream = null
	if is_instance_valid(synth):
		synth.shutdown()
	# 0.8.47: whatever else still plays (music, ambience, the intro) is stopped
	# and let go, so the engine exits with no streams in use
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		p.stop()
		p.stream = null
	_restore_intro_cursor()
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
	Art.release_statics()

func _exit_tree() -> void:
	_shutdown()

func toggle_pause() -> void:
	if state in ["run", "recovery", "junction", "maint"]:
		paused_from = state
		state = "paused"
		Engine.time_scale = 1.0
		ui.show_pause()
	elif state == "paused":
		resume()

func resume() -> void:
	if state == "paused":
		state = paused_from
		ui.show_none()
		if state == "recovery":
			ui.show_skip()
		elif mode == "tutorial" and state == "run":
			ui.show_tutorial_skip()
		elif state == "junction":
			ui.show_junction(mode == "story")
		elif state == "maint" and maint.phase == "rest":
			ui.show_maint_continue()
		touch.release_all()

# ------------------------------------------------------------------ simulation tick
var _pending_inputs = {"jump_pressed": false, "down_pressed": false, "gust_pressed": false, "letter_pressed": false}
var _prev_x = 0.0
var _prev_y = 0.0

func _physics_process(dt: float) -> void:
	if state != "run" and state != "fail":
		return
	if state == "fail":
		return
	var inp: Dictionary
	if mode == "tutorial":
		tut.touch_mode = input_mode == "touch"
		var f = tut.filter(_read_input(), sim, dt, autopilot)
		touch.highlight = tut.highlight_zone()
		if f == null:
			if tut.wait_t == 0.0:
				note_capture_event("tut_prompt")
				synth.play("ui", 1.2, -6.0)
			_prev_x = sim.x
			_prev_y = sim.y
			return
		inp = f
	elif autopilot:
		inp = Track.bot_input(sim)
	else:
		inp = _read_input()
	_prev_x = sim.x
	_prev_y = sim.y
	# ease into speed at the start of every stretch
	sim.speed_scale = 1.0 if mode == "tutorial" else clampf(0.72 + 0.28 * state_t / 2.5, 0.72, 1.0)
	sim.step(dt, inp)
	for e in sim.events:
		_on_event(e)
	if state != "run":
		return
	maint.check_run()
	if state != "run":
		return
	# motes
	var kc = Vector2(sim.x, sim.y - 50.0)
	for m in track.motes:
		if m.x > sim.x + 60.0:
			break
		if not m.taken and absf(m.x - kc.x) < 46.0 and absf(m.y - kc.y) < 60.0:
			m.taken = true
			stamps_run += 1
			score += 10.0 * tw.tier()
			synth.pickup_note(t)
			fx.burst(Vector2(m.x, m.y), pal.mote, 8, 220, 0.4, 4)
			if _stamp_fly.size() < 24:
				_stamp_fly.append({"p": _world_to_screen(Vector2(m.x, m.y)), "t": 0.0})
	for l in track.letters:
		if l.x > sim.x + 60.0:
			break
		if not l.taken and absf(l.x - kc.x) < 56.0 and absf(l.y - kc.y) < 64.0:
			_take_letter(l)
	score += sim.cur_speed() * dt / PX_PER_M * (1.5 if route == "wild" and mode != "story" else 1.0) * signal_mult
	_run_moments()
	if sim.x > seg_end:
		_segment_finished()
	track.trim_before(sim.x - 3000.0)

func _on_event(e: Dictionary) -> void:
	note_capture_event(e.type)
	match e.type:
		"jump":
			synth.play("jump", 1.0 + randf() * 0.05, -4.0)
			fx.burst(Vector2(sim.x, 0), pal.rim, 8, 180, 0.35, 3, 300, PI * 0.8, -PI * 0.5)
		"land":
			if e.impact > 900.0:
				synth.play("land", 1.0, -6.0)
				fx.burst(Vector2(sim.x, 0), pal.rim, 10, 220, 0.35, 3, 200, PI * 0.9, -PI * 0.5)
		"slide":
			synth.play("slide", 1.0, -6.0)
		"dive":
			synth.play("dive", 1.0, -5.0)
		"hover":
			synth.play("hover", 1.0, -8.0)
		"swoop":
			_mission("swoop")
			_perfect("SWOOP!", Color(1.0, 0.6, 0.3))
			shake = maxf(shake, 4.0)
			fx.burst(Vector2(sim.x, 0), Color(1.0, 0.7, 0.3), 24, 500, 0.45, 4, 0, PI * 0.5, PI)
		"gust":
			synth.play("gust", 1.0, -4.0)
			fx.gust(Vector2(sim.x + 30.0, sim.y - 56.0))
			kite.pose = "gust"
		"gate_open":
			_mission("gate")
			fx.burst(Vector2(e.o.x + 20.0, -200), Color(0.5, 1.0, 0.6), 24, 380, 0.6, 5)
			if e.perfect:
				_perfect("PERFECT GUST", Color(0.5, 1.0, 0.6))
		"flock_scatter":
			_mission("shoo")
			synth.play("flap", 1.0, -2.0)
			fx.burst(Vector2(e.o.x + e.o.w * 0.5, -e.o.h - 40.0), Color(0.85, 0.87, 0.95), 18, 420, 0.8, 4, 200, PI * 0.8, -PI * 0.4)
			if e.perfect:
				_perfect("SHOO!", Color(0.5, 1.0, 0.6))
		"cart":
			synth.play("cart", 1.0, -3.0)
		"letter":
			synth.play("letter", 1.0, -4.0)
		"bell":
			_mission("bell")
			synth.play("bell", 1.0, -2.0)
			fx.ring(Vector2(e.o.bell_x - 20.0, e.o.bell_y + 26.0), Color(1.0, 0.85, 0.4), 160, 0.7, 6)
			if e.perfect:
				_perfect("BULLSEYE!", Color(1.0, 0.85, 0.4))
		"bloom":
			if e.strong:
				_mission("bloom")
				synth.play("jump", 0.7, -2.0)
				fx.burst(Vector2(sim.x, 0), Color(1.0, 0.4, 0.8), 30, 520, 0.6, 5, 300, PI * 0.7, -PI * 0.5)
				if e.perfect:
					_perfect("PERFECT BLOOM", Color(1.0, 0.45, 0.8))
		"clear":
			var o: Dictionary = e.o
			o.clear_t = t
			score += 25.0 * tw.tier()
			if o.t == FLOCK and not o.open:
				synth.play("flap", 1.15, -5.0)
			if e.perfect and o.t in [HURDLE, BEAM, CART, TOWER, FLOCK]:
				# confetti from the obstacle itself (0.8.18)
				var top_y: float = -o.h - (60.0 + TrackView.BEAM_AIR if o.t == BEAM else (40.0 if o.t == FLOCK else 0.0))
				var cols := [TrackView.AMBER, TrackView.ROSE, TrackView.CYAN, Color(1, 1, 1)]
				for ci2 in 4:
					fx.burst(Vector2(o.x + o.w * 0.5, top_y), cols[ci2], 6, 380.0, 0.9, 5.0, 520.0, PI * 0.9, -PI * 0.5)
			if e.perfect and o.t in [HURDLE, GAP, WIDE_GAP, BEAM, CART, FLOCK]:
				_perfect("PERFECT", TrackView.AMBER if o.t in [HURDLE, CART] else (TrackView.ROSE if o.t in [BEAM, FLOCK] else TrackView.CYAN))
			if e.perfect and o.t == TOWER:
				_perfect("SKY HOP!", TrackView.AMBER)
			if o.t in [WIDE_GAP] and not e.perfect:
				_toast("nice glide", _kite_screen() + Vector2(0, -150), Color(0.6, 1, 1), 30)
		"bonk":
			_toast("oops! (Kind Mode)", _kite_screen() + Vector2(0, -150), Color(1, 0.8, 0.8), 30)
			kite.expr = "wow"
		"rescue":
			_start_rescue(e.o)
		"fail":
			if bool(save.data.settings.get("vibration", true)):
				Input.vibrate_handheld(90, 0.8)
			_on_fail()

## "One more run" moments (0.8.29): passing your best mid-run gets a fanfare
## and a toast; every 500 m a soft chime. Both are gentle, never interrupting.
var _run_best := 0
var _passed_best := false
var _next_mile := 500

func _reset_run_moments() -> void:
	var key := "best_daily" if mode == "daily" else ("best_story" if mode == "story" else "best_endless")
	_run_best = int(save.data.get(key, 0))
	_passed_best = _run_best <= 0
	_next_mile = 500

func _run_moments() -> void:
	if mode == "tutorial":
		return
	if not _passed_best and int(score) > _run_best:
		_passed_best = true
		synth.fanfare(true)
		_toast("NEW BEST!", _kite_screen() + Vector2(0, -260), Color(1.0, 0.85, 0.45), 64)
		fx.ring(Vector2(sim.x, sim.y - 50.0), Color(1.0, 0.85, 0.45), 260, 0.7, 8)
	var m := int((sim.x - dist_start) / PX_PER_M)
	if m >= _next_mile:
		_next_mile += 500
		synth.fanfare(false)
		_toast("%d m" % m, Vector2(get_viewport_rect().size.x * 0.5, get_viewport_rect().size.y * 0.24), Color(1, 1, 1, 0.8), 34)

## Missions (0.8.45): report what happened; a finished mission pops up at once.
func _mission(kind: String, amount := 1) -> void:
	if missions == null or not (mode in ["story", "endless", "daily"]):
		return
	missions.note(kind, amount, biome % 4)
	for c in missions.take_completed():
		var sz := get_viewport_rect().size
		_toast("MISSION COMPLETE!", sz * Vector2(0.5, 0.24), Color(1.0, 0.85, 0.45), 52)
		_toast("%s   +%d Stamps" % [c.text, c.stamps], sz * Vector2(0.5, 0.31), Color(1, 0.97, 0.9), 30)
		if c.page_full:
			_toast("Stamp Book: %s page complete!  +%d Sparks" % [Art.biome(biome % 4).country, Missions.PAGE_SPARKS], sz * Vector2(0.5, 0.37), Color(0.65, 0.95, 1.0), 34)
		synth.fanfare(true)
		note_capture_event("mission")

func _perfect(text: String, col: Color) -> void:
	note_capture_event("perfect")
	perfects_run += 1
	_mission("perfect")
	var up: bool = tw.perfect()
	_mission("tier", tw.tier())
	score += 50.0 * tw.tier()
	synth.perfect_note(tw.tier())
	var sp = _kite_screen()
	_toast(text, sp + Vector2(0, -170), col, 46)
	fx.burst(Vector2(sim.x, sim.y - 50.0), col, 16, 360, 0.5, 4)
	kite.expr = "happy"
	if up:
		synth.play("tier", 1.0, -2.0)
		fx.ring(Vector2(sim.x, sim.y - 50.0), KiteView.TIER_COL[tw.tier() - 1], 220, 0.6, 8)
		_toast("TAILWIND x%d" % tw.tier(), sp + Vector2(0, -240), KiteView.TIER_COL[tw.tier() - 1], 60)
		if not save.data.settings.reduced_motion:
			slowmo_t = 0.22

# ------------------------------------------------------------------ frame update
var _state_logged := ""

## 0.8.46: main's own per-frame GDScript time (game logic, not drawing), for
## the benchmark's CPU breakdown.
var _main_ms := 0.0

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_main(delta)
	_main_ms = (Time.get_ticks_usec() - t0) / 1000.0

func _process_main(delta: float) -> void:
	var real_dt = delta / maxf(Engine.time_scale, 0.01)
	if state == "run" and missions != null:
		_mission_t += real_dt
		if _mission_t > 1.0:
			_mission_t = 0.0
			_mission("distance", int((sim.x - dist_start) / PX_PER_M))
			_mission("score", int(score))
	if capture_dir != "" and state != _state_logged:
		_state_logged = state
		print("[state] %.1f s %s (%s, stage %s, biome %d)" % [Time.get_ticks_msec() / 1000.0, state, mode, stage, biome])
	_smoke_tick()
	_pace_tick(real_dt)
	_adapt_quality(real_dt)
	if loading:
		_update_loading(real_dt)
	_update_audio_in(real_dt)
	_update_mouse_hide(real_dt)
	# rebuild the title menu when the handheld appears/disappears (phone turned)
	if not loading and state == "title" and not garage_open and not menu_dim and ui.title_key != "" \
			and ui.title_key != ui.layout_key():
		ui.show_title()
	portal_sdk.set_playing(not loading and state in ["run", "recovery", "rescue", "junction", "maint"])
	if not save.cloud_push.is_valid():
		_portal_cloud_tick()
	# 0.8.40: the melody layer joins as Tailwind climbs (x2 half, x3+ full)
	synth.set_lead(clampf((tw.tier() - 1) / 2.0, 0.0, 1.0) if state in ["run", "recovery", "rescue", "junction"] else 0.0)
	# 2026-11-29 rock score: sections follow the state; guitars join with speed / Endless heat
	synth.music_state(state, maxf(clampf((sim.v - 600.0) / 120.0, 0.0, 1.0) if sim != null else 0.0, heat * 0.5))
	# 0.8.45 (owner liked hearing the birds): world sounds a little more present under the rock score
	synth.world_level = {"scenic": 1.0, "title": 0.72, "recovery": 0.95, "maint": (0.3 if maint.panel.full() else 1.0), "finale": 0.75, "paused": 0.25}.get(state, 0.78)
	_fg_debug_tick(real_dt)
	_perf_tick(real_dt)
	_quick_bench_tick(real_dt)
	if _clean_quit_frames > 0:
		_clean_quit_frames -= 1
		if _clean_quit_frames == 0:
			_quit_cleanly()
	t += real_dt
	state_t += real_dt
	if state == "title" and not (garage_open or menu_dim or has_meta("keyart")):
		_plane_update(real_dt)
	_update_cursor_hover()
	_update_pop(real_dt)
	if slowmo_t > 0.0:
		slowmo_t -= real_dt
		Engine.time_scale = 0.45 if slowmo_t > 0.0 else 1.0
	match state:
		"scenic":
			_update_scenic(real_dt)
		"title":
			zoom_target = 2.2 if garage_open else 1.3
			sim.x = title_x
			kite.pose = debug_pose if debug_pose != "" else "idle"
			kite.expr = debug_expr if debug_expr != "" else ("normal" if fmod(t, 6.0) < 5.0 else "happy")
			kite.prop = ""
			if debug_pose == "" and not garage_open and not menu_dim:
				_title_life(real_dt)
			else:
				_life = {}
			if debug_pose == "" and menu_dim and not garage_open:
				_menu_life(real_dt)
			else:
				_menu_t = 0.0
			if garage_open and debug_pose == "":
				if ui._g_cat == "face":
					kite.expr = "normal"
				elif ui._g_cat == "trail":
					kite.pose = "run"
				_garage_life(real_dt)
			elif not garage_open:
				_g_time = 0.0
				_sulk = {}
			# title mini-game: Kavi waves and makes heart eyes when a plane reaches him
			if plane_happy_t > 0.0 and debug_pose == "" and not garage_open:
				kite.expr = "heart"
				if plane_happy_t > 0.8:
					kite.pose = "wave"
		"recovery":
			_update_recovery(real_dt)
		"junction":
			_update_junction(real_dt)
		"rescue":
			_update_rescue(real_dt)
		"maint":
			_update_maint_pose()
		"finale":
			_update_finale(real_dt)
		"fail":
			_update_fail(real_dt)
	if pal_k < 1.0:
		pal_k = minf(pal_k + real_dt / 7.0, 1.0)
		pal = Art.blend_biome(pal_from, Art.biome(biome), pal_k)
	if state != "paused":
		maint.update(real_dt)
	_update_play_reminder(real_dt)
	maint.panel.modulate.a = 0.55 if state == "paused" else 1.0
	_update_hints(real_dt)
	_update_kite_view(real_dt)
	_update_camera(real_dt)
	_update_views(real_dt)
	for ts in toasts:
		ts.t += real_dt
		ts.pos.y -= real_dt * 40.0
	toasts = toasts.filter(func(ts): return ts.t < ts.life)
	for sf in _stamp_fly:
		sf.t += real_dt
		if sf.t >= STAMP_FLY_T:
			_stamp_pulse = 1.0
	_stamp_fly = _stamp_fly.filter(func(sf): return sf.t < STAMP_FLY_T)
	_stamp_pulse = maxf(_stamp_pulse - real_dt * 4.0, 0.0)
	caption_t = maxf(caption_t - real_dt, 0.0)
	hint_t = maxf(hint_t - real_dt, 0.0)
	if card.size() > 0:
		card.t += real_dt
		# 0.8.47: a tutorial prompt takes the stage; the welcome card bows out
		if mode == "tutorial" and tut != null and tut.waiting != "" and card.t > 0.0:
			card.life = minf(card.life, card.t + 0.25)
		if card.t > card.life:
			card = {}
	fade = move_toward(fade, fade_target, real_dt * 4.0)
	lb = move_toward(lb, lb_target, real_dt * 1.8)
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-real_dt * 2.0))
	if capture_dir != "":
		_capture_tick(real_dt)
	if bench.size() > 0:
		_bench_tick(real_dt)

func _update_kite_view(dt: float) -> void:
	var p = Vector2(sim.x, sim.y)
	if kite_override:
		p = kite_pos
	else:
		var f = Engine.get_physics_interpolation_fraction()
		if state == "run":
			p = Vector2(lerpf(_prev_x, sim.x, f), lerpf(_prev_y, sim.y, f))
		if state == "recovery" or state == "junction" or state == "finale":
			_recovery_pose()
		elif state == "run":
			_run_pose()
		elif state == "fail":
			kite.pose = "fail"
		elif state == "maint":
			pass   # set by _update_maint_pose()
		elif state == "results" and _scene != "":
			kite.pose = "scene"
			kite.scene = _scene
			_scene_lines()
		elif state == "tut_done":
			# The course has ended and the world is still: celebrate, don't run in place.
			kite.pose = "wave"
	kite.position = p
	_bubble_tick(dt)
	if state in ["run", "scenic"]:
		_scene = ""
	if state != "title":
		kite.prop = ""
	if state == "run" or state == "paused":
		# Frozen (tutorial prompt) or paused: hold the pose; legs cycling while
		# the world stands still reads as moonwalking backwards.
		kite.speed = 0.0 if (sim.frozen or state == "paused") else sim.cur_speed()
	elif state == "scenic":
		kite.speed = SCENIC_SPEED
	elif garage_open and kite.pose == "run" and debug_pose == "":
		kite.speed = 260.0
	elif debug_pose != "":
		kite.speed = debug_speed
	else:
		kite.speed = 120.0
	kite.limbs = str(save.data.settings.get("kavi_limbs2", "jointed"))
	kite.vy = sim.vy
	kite.grounded = sim.on_ground or state != "run"
	kite.tier = debug_tier if debug_tier > 0 else tw.tier()
	if _look_key == "":
		apply_look()
	kite.rim = pal.rim
	var amb: Color = pal.sky[2].lerp(pal.fog, 0.4).lerp(pal.rim, 0.25)
	kite.ambient = Color.WHITE.lerp(amb.lightened(0.25), 0.10 if Art.day else 0.17)
	kite.light_dir = world_view.sun_light(_kite_screen()) if state != "maint" else Vector2.ZERO
	kite.tick(dt)

func _run_pose() -> void:
	if sim.throw_t > 0.0:
		kite.pose = "throw"
	elif sim.gust_t > 0.0:
		kite.pose = "gust"
	elif sim.sliding:
		kite.pose = "slide"
	elif not sim.on_ground:
		if sim.diving:
			kite.pose = "dive"
		elif sim.hovering:
			kite.pose = "hover"
		elif sim.vy < 0.0:
			kite.pose = "jump"
		else:
			kite.pose = "fall"
	else:
		kite.pose = "run"
	if kite.expr in ["happy", "wow", "focus", "dizzy"] and fmod(t, 1.4) < 0.02:
		kite.expr = "normal"
	if state_t < 0.05 and kite.expr == "dizzy":
		kite.expr = "focus"

func _recovery_pose() -> void:
	if state == "finale":
		var k = state_t
		kite.pose = "walk" if sim.x < finale.lx - 112.0 else ("front" if k < 5.0 else "front_wave")
		kite.expr = "wow" if k < 3.5 else "heart"
		return
	if state == "junction":
		kite.pose = "walk"
		kite.expr = "focus"
		return
	var k2 = state_t
	var d: float = activity.dur
	if k2 < 2.4 or k2 > d - 1.8:
		kite.pose = "walk"
		kite.expr = "calm"
	else:
		kite.pose = activity.pose
		kite.expr = "happy" if activity.npc != "" or activity.pose == "read" else "calm"

func _update_camera(dt: float) -> void:
	var size = get_viewport_rect().size
	# 0.8.46: follow the same in-between position Kavi is drawn at (the sim
	# steps at 120 Hz; following the raw step made the world scroll unevenly)
	var run_x: float = lerpf(_prev_x, sim.x, Engine.get_physics_interpolation_fraction()) if state == "run" else sim.x
	var target = Vector2(run_x + size.x * 0.2 / zoom, -300.0 / zoom + 300.0 - 300.0)
	if kite_override:
		target.x = kite_pos.x + size.x * 0.12
	var ky = kite_pos.y if kite_override else sim.y
	var follow_y = minf(ky + 220.0, 0.0) * 0.55
	target.y = -size.y * (0.80 - 0.5) / zoom + follow_y
	if state == "maint" or (state == "paused" and paused_from == "maint"):
		# Kavi on the left, the device panel on the right; wide on a tower
		target.x = sim.x + size.x * 0.14 / zoom
		if maint.panel.want > 0.0 and not maint.active.is_empty():
			target.x = (sim.x + float(maint.active.x)) * 0.5   # zoom in on the cabinet
		if _maint_wide and not maint.active.is_empty():
			target.x = maint.active.x + 150.0 - size.x * 0.05 / zoom
	if state == "recovery" or state == "finale":
		target.x = sim.x + size.x * 0.1
		if state == "finale":
			target.x = (sim.x + finale.lx) * 0.5
	if state == "title" or state == "scenic":
		target.x = sim.x + size.x * 0.27 / zoom
	if state == "results" and _scene != "":
		# his fail scene plays left of the results board (0.8.34)
		target.x = sim.x + size.x * 0.36 / zoom
	if state == "title" and garage_open:
		# close-up of Kavi on the left while the Garage list is on the right
		target.x = sim.x + size.x * 0.18 / zoom
		target.y += size.y * 0.16 / zoom
	cam_pos.x = target.x if cam_pos == Vector2.ZERO else lerpf(cam_pos.x, target.x, 1.0 - exp(-dt * 9.0))
	cam_pos.y = lerpf(cam_pos.y, target.y, 1.0 - exp(-dt * 4.0))
	shake = move_toward(shake, 0.0, dt * 30.0)
	var sh = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if save.data.settings.shake else Vector2.ZERO
	cam.position = cam_pos + sh
	cam.zoom = Vector2(zoom, zoom)

func _update_views(dt: float) -> void:
	var size = get_viewport_rect().size
	var half = size * 0.5 / zoom
	world_view.pal = pal
	world_view.cam_x = cam.position.x
	world_view.cam_y = cam.position.y + size.y * (0.80 - 0.5) / zoom
	world_view.t = t
	world_view.hero_x = _kite_screen().x
	var oxs: Array = []
	if sim != null and track != null:
		for o in track.obs:
			var sx0: float = _world_to_screen(Vector2(o.x, 0.0)).x
			if sx0 > -300.0 and sx0 < size.x + 300.0:
				oxs.append(sx0 + 40.0)
	world_view.obs_screen_x = oxs
	world_view.interactive = (state == "title" and not (garage_open or menu_dim)) or state in ["scenic", "run", "recovery"]
	world_view.sun_shift = -0.30 * get_viewport_rect().size.x if state == "title" else 0.0
	world_view.calm = move_toward(world_view.calm, 1.0 if state in ["recovery", "finale", "title", "scenic"] else 0.0, dt)
	world_view.stagger = _stagger_on()
	world_view.sky_stagger = world_view.stagger and state in ["run", "fail", "recovery"]
	world_view.refresh()
	track_view.sun_world_x = cam.position.x + (world_view.sun_position.x - size.x * 0.5) / maxf(cam.zoom.x, 0.01)
	track_view.sun_k = world_view.sun_strength()
	track_view.pal = pal
	track_view.t = t
	track_view.view_l = cam.position.x - half.x
	track_view.view_r = cam.position.x + half.x
	for o in track.obs:
		if o.open:
			o.open_t += dt
		if o.x > track_view.view_r + 900.0:
			break
	track_view.refresh()
	fx.tick(dt)
	# speed streaks at high tailwind
	if state == "run" and tw.tier() >= 3 and randf() < 0.5 * fx.density:
		var sp = cam.position + Vector2(half.x + 40.0, randf_range(-half.y, half.y * 0.6))
		fx.parts.append({"p": sp, "v": Vector2(-2200, 0), "l": 0.3, "m": 0.3, "s": 2.0, "c": Color(KiteView.TIER_COL[tw.tier() - 1], 0.5), "g": 0.0})
	if state == "run" and sim.sliding and randf() < 0.6:
		fx.burst(Vector2(sim.x - 10.0, -2), Color(1.0, 0.75, 0.35), 2, 260, 0.25, 2.5, 600, 0.8, PI + 0.4)
	if state == "run" and sim.hovering and randf() < 0.7:
		fx.burst(Vector2(sim.x - 22.0, sim.y - 36.0), KiteView.TIER_COL[tw.tier() - 1], 1, 200, 0.3, 3, 400, 0.5, PI * 0.5)
	cast_base.queue_redraw()
	if not maint.stations.is_empty() or station_view.get_meta("drawn", false):
		station_view.queue_redraw()
		station_view.set_meta("drawn", not maint.stations.is_empty())
	cast_add.queue_redraw()
	fg.queue_redraw()
	hud.queue_redraw()
	if _bubble_painter != null:
		_bubble_painter.queue_redraw()
	touch.letters = sim.letters

func _update_hints(dt: float) -> void:
	if state != "run" or not (mode in ["story", "endless", "daily"]) or track == null:
		return
	var i: int = track.first_index_after(sim.x)
	if i >= track.obs.size():
		return
	var o: Dictionary = track.obs[i]
	if o.x - sim.x > 1100.0 or o.t == RESCUE:
		return
	var key: String = Track.NAMES[o.t]
	# the 0.8.40 newcomers get a one-time hint in every mode
	if mode != "story" and not (key in ["cart", "flock", "tower"]):
		return
	if (save.data.seen_hints as Array).has(key):
		return
	(save.data.seen_hints as Array).append(key)
	save.save()
	hint = {
		"hurdle": "HOP  ·  press UP (Space)  —  hold for a higher jump. Jump late for PERFECT.",
		"beam": "SCOOT  ·  hold DOWN to slide under. Start late for PERFECT.",
		"gap": "Jump right at the edge of a gap for a PERFECT.",
		"wide_gap": "HOVER  ·  keep holding UP after a jump to glide on your thrusters.",
		"gate": "GUST  ·  press GUST (X) to blow the gate open. Closer = PERFECT.",
		"bell": "LETTER  ·  press LETTER (C): the paper plane rings the bell and drops the bridge.",
		"bloom": "DIVE  ·  jump, then press DOWN in the air to slam the bloom. It bounces you sky-high.",
		"cart": "RUNAWAY CART  ·  it rolls toward you, so HOP a little earlier than usual.",
		"flock": "PIGEONS  ·  SCOOT under them (DOWN), or GUST (X) to shoo them away.",
		"tower": "PARCEL TOWER  ·  HOLD UP for a big hop, and keep holding to hover over the top.",
	}.get(key, "")
	hint_t = 4.5

# ------------------------------------------------------------------ cast (NPCs, Lia, bikers)
func _draw_cast(ci: Node2D, add: bool) -> void:
	if state == "recovery" and activity.get("npc", "") != "":
		Chars.npc(ci, Vector2(npc_x, 0), add, t, activity.npc, state_t > 2.0 and state_t < 4.0)
	if state == "maint" and not stop_act.is_empty() and maint.phase in ["arrive", "open", "task", "task_done"]:
		# the local who greeted Kavi stands behind him while he works
		Chars.npc(ci, Vector2(maint._stop_x - 190.0, 0), add, t, stop_act.npc, maint.phase in ["arrive", "open"])
	if state == "rescue" and rescue.size() > 0:
		var r = rescue
		Chars.biker(ci, Vector2(r.bx, r.by), add, t, r.v, r.lean, 1.0 if state_t > 2.9 and state_t < 5.0 else 0.0)
	if state == "finale":
		var k = state_t
		Chars.lia(ci, Vector2(finale.lx, 0), add, t, "heart" if k > 4.0 else ("happy" if k > 2.5 else "normal"), -1.0)
		if add and k > 4.0:
			for i in 6:
				var hp = Vector2(finale.lx - 60.0 + sin(t + i) * 50.0, -150.0 - fmod(t * 50.0 + i * 40.0, 220.0))
				KiteView._heart(ci, hp, 8.0, Art.hdr(Color(1.0, 0.5, 0.75, 0.8), 1.5))
	if state == "junction":
		var sx = sim.x + 520.0
		if add:
			_signpost(ci, sx)
		else:
			ci.draw_rect(Rect2(sx - 6, -240, 12, 240), pal.ground.lightened(0.08))

func _signpost(ci: Node2D, x: float) -> void:
	var up = Color(1.0, 0.55, 0.35)
	var dn = Color(0.45, 1.0, 0.75)
	var pulse = 0.7 + 0.3 * sin(t * 4.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x, -250), Vector2(x + 130, -250), Vector2(x + 160, -225), Vector2(x + 130, -200), Vector2(x, -200)]), Color(up, 0.35 * pulse))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(x, -180), Vector2(x + 130, -180), Vector2(x + 160, -155), Vector2(x + 130, -130), Vector2(x, -130)]), Color(dn, 0.35 * pulse))

func _world_to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p

func _kite_screen() -> Vector2:
	return _world_to_screen(Vector2(sim.x, sim.y - 60.0))

func _toast(text: String, pos: Vector2, col: Color, size: int) -> void:
	# 0.8.46: a toast that would land on a live one goes just below it (a tower
	# restored in Endless or Daily shows ZONE and MISSION COMPLETE at once)
	var k := ui_scale()
	for _i in 6:
		var moved := false
		for o in toasts:
			var gap: float = (float(o.size) + float(size)) * 0.6 * k
			if absf(o.pos.x - pos.x) < 700.0 * k and absf(o.pos.y - pos.y) < gap:
				pos.y = o.pos.y + gap
				moved = true
		if not moved:
			break
	toasts.append({"text": text, "pos": pos, "col": col, "size": size, "t": 0.0, "life": 1.1})

func _show_card(title: String, sub: String, delay := 0.4) -> void:
	card = {"title": title, "sub": sub, "t": -delay, "life": 3.4}

# ------------------------------------------------------------------ HUD
func _text(ci: Node2D, s: String, p: Vector2, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, outline := 0) -> void:
	s = tr(s)   # 0.8.46 languages (English passes straight through)
	size = Access.scaled(size, save.data.settings)   # 0.8.47: Settings > Accessibility > Text size
	var hc := Access.contrast(save.data.settings)
	if hc:
		outline = maxi(outline, 6) + 4   # 0.8.47 high contrast: a thick, solid outline
	var w = 2000.0
	var x = p.x - w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (p.x if align == HORIZONTAL_ALIGNMENT_LEFT else p.x - w)
	if outline > 0:
		var ok := 1.0 if hc else (0.85 if Art.day else 0.55)
		ci.draw_string_outline(font, Vector2(x, p.y), s, align, w, size, outline + (3 if Art.day else 0), Color(0.0, 0.0, 0.02, col.a * ok) if hc else Color(0.02, 0.04, 0.10, col.a * ok))
	ci.draw_string(font, Vector2(x, p.y), s, align, w, size, col)

## Glyph warm-up (0.8.17): every letter is rasterised once per font size the
## game uses, a few sizes per frame while the title is up, so a chapter card,
## toast or countdown never stalls a frame mid-run building its letters (the
## country-change hitch the owner felt).
const WARM_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,:;!?'\"()+-x%/·\u201c\u201d\u2014\u00eb"
## 0.8.19: only the (size, outline) pairs the in-run HUD really draws (0.8.17
## warmed 18 sizes x 6 outline styles x 2 fonts during the menu slide-in,
## which lagged on phones). Menus warm themselves: the loader shows each
## screen once behind the loading picture. Work is time-budgeted per frame.
const GLYPH_COMBOS := [
	[26, 8], [28, 8], [30, 8], [34, 8], [36, 8], [38, 8], [40, 8], [44, 8], [46, 8], [56, 8], [58, 8], [60, 8], [64, 8], [72, 8],
	[26, 0], [28, 0], [30, 0], [34, 0], [36, 0], [38, 0], [40, 0], [44, 0], [46, 0], [56, 0], [58, 0], [60, 0], [64, 0], [72, 0],
	[96, 14], [96, 0], [84, 14], [84, 0], [76, 8], [76, 0], [72, 12], [20, 0], [24, 0], [25, 6], [25, 0], [19, 4], [19, 0], [26, 6],
]
var _glyph_i := 0
## 0.8.46: the extra letters each language needs, warmed the same way
const LANG_CHARS := {
	"el": "ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩαβγδεζηθικλμνξοπρσςτυφχψωάέήίόύώϊϋΐΰΆΈΉΊΌΎΏ«»",
	"bg": "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЬЮЯабвгдежзийклмнопрстуфхцчшщъьюя„“",
	"ro": "ĂÂÎȘȚăâîșț„”",
}

func _warm_glyphs(ci: Node2D, budget_usec: int) -> void:
	var t0 := Time.get_ticks_usec()
	while _glyph_i < GLYPH_COMBOS.size() and Time.get_ticks_usec() - t0 < budget_usec:
		var c: Array = GLYPH_COMBOS[_glyph_i]
		_glyph_i += 1
		if c[1] > 0:
			ci.draw_string_outline(font, Vector2(-4000, -4000), WARM_CHARS + LANG_CHARS.get(lang, ""), HORIZONTAL_ALIGNMENT_LEFT, -1, c[0], c[1], Color(1, 1, 1, 0.01))
		else:
			ci.draw_string(font, Vector2(-4000, -4000), WARM_CHARS + LANG_CHARS.get(lang, ""), HORIZONTAL_ALIGNMENT_LEFT, -1, c[0], Color(1, 1, 1, 0.01))

func _draw_hud(ci: Node2D) -> void:
	if _glyph_i < GLYPH_COMBOS.size():
		_warm_glyphs(ci, (2500 if _video_started else 9000) if loading else 1500)
	var sz = get_viewport_rect().size
	if has_meta("keyart"):
		if has_meta("cover"):
			# store covers (0.8.46, CrazyGames): the logo centred at the top
			_draw_logo(ci, Vector2(sz.x * 0.5, sz.y * float(get_meta("cover_y", 0.2))), 10.0, float(get_meta("cover_k", 1.0)))
		else:
			_draw_logo(ci, Vector2(sz.x * 0.74, sz.y * 0.44), 10.0, 1.1)
		return
	# letterbox
	if lb > 0.001:
		var h = sz.y * 0.09 * ease(lb, 0.6)
		ci.draw_rect(Rect2(0, 0, sz.x, h), Color(0, 0, 0, 0.92))
		ci.draw_rect(Rect2(0, sz.y - h, sz.x, h), Color(0, 0, 0, 0.92))
	if state == "title" and not story_on:
		_draw_title(ci, sz)
	if state == "paused":
		# paused: no HUD, captions, cards or toasts; only the pause menu (UI layer)
		return
	if state in ["run", "fail", "recovery", "junction", "tut_done", "maint"]:
		# 0.8.46 (owner: console mode looked unfinished): on the handheld the
		# game screen is a full-width screen squeezed into a narrow window, so
		# the top bar is drawn bigger (it only uses screen corners and the centre)
		var hk := ui_scale()
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(hk, hk))
		_draw_run_hud(ci, sz / hk)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if state == "junction":
		_draw_junction_pressure(ci, sz)
	# toasts
	for ts in toasts:
		var a = 1.0 - pow(ts.t / ts.life, 3.0)
		var sc = (1.0 + (0.25 * (1.0 - minf(ts.t / 0.12, 1.0)))) * ui_scale()   # bigger on the tall handheld screen
		var col: Color = ts.col
		col.a = a
		# pop by scaling the drawing, not the font size: a new font size means
		# new glyphs to rasterise mid-run (a hitch); 0.8.17
		ci.draw_set_transform(ts.pos, 0.0, Vector2(sc, sc))
		if Access.contrast(save.data.settings):   # 0.8.47 high contrast: a solid dark plate behind the words
			var tfs := Access.scaled(int(ts.size), save.data.settings)
			var tw2 := font.get_string_size(tr(ts.text), HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
			ci.draw_colored_polygon(Art.rrect(Rect2(-tw2 * 0.5 - 26, -tfs * 0.95, tw2 + 52, tfs * 1.3), tfs * 0.4), Color(0.0, 0.01, 0.04, 0.96 * a))
		_text(ci, ts.text, Vector2.ZERO, int(ts.size), col, HORIZONTAL_ALIGNMENT_CENTER, 8)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# captions and tutorial hints: bigger on the tall handheld screen (0.8.46)
	var ck := ui_scale()
	var csz: Vector2 = sz / ck
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(ck, ck))
	# caption (story text)
	if caption_t > 0.0 and caption != "":
		var a2 = minf(caption_t / 0.4, 1.0) * minf(1.0, 1.0)
		var y = csz.y - csz.y * 0.09 * lb - 40.0
		var cfs := Access.scaled(34, save.data.settings)
		var tw_w = font.get_string_size(tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
		var ca := 0.97 if Access.contrast(save.data.settings) else 0.6   # 0.8.47 high contrast: nearly opaque
		ci.draw_colored_polygon(Art.rrect(Rect2(csz.x * 0.5 - tw_w * 0.5 - 30, y - 50 - (cfs - 34) * 0.8, tw_w + 60, 66 + (cfs - 34)), 33), Color(0.02, 0.03, 0.06, ca * a2))
		_text(ci, caption, Vector2(csz.x * 0.5, y - 6), 34, Color(1, 0.97, 0.92, a2))
	if hint_t > 0.0 and hint != "":
		var a3 = minf(hint_t / 0.4, 1.0)
		var hfs := Access.scaled(34, save.data.settings)
		var hw = font.get_string_size(tr(hint), HORIZONTAL_ALIGNMENT_LEFT, -1, hfs).x
		var hy = csz.y * 0.26
		var ha := 0.97 if Access.contrast(save.data.settings) else 0.66
		var hbox := Rect2(csz.x * 0.5 - hw * 0.5 - 34, hy - 44 - (hfs - 34) * 0.8, hw + 68, 64 + (hfs - 34))
		ci.draw_colored_polygon(Art.rrect(hbox, 30), Color(0.02, 0.05, 0.09, ha * a3))
		ci.draw_polyline(Art.rrect(hbox, 30), Color(0.4, 1, 1, (1.0 if ha > 0.9 else 0.5) * a3), 2.0, Art.AA)
		_text(ci, hint, Vector2(csz.x * 0.5, hy), 34, Color(0.85, 1, 1, a3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# chapter card
	if card.size() > 0 and card.t > 0.0:
		var k: float = card.t
		var a4 = minf(k / 0.6, 1.0) * clampf((card.life - k) / 0.8, 0.0, 1.0)
		_text(ci, card.title, Vector2(sz.x * 0.5, sz.y * 0.40), 96, Color(1, 0.98, 0.92, a4), HORIZONTAL_ALIGNMENT_CENTER, 14)
		ci.draw_line(Vector2(sz.x * 0.5 - 220 * a4, sz.y * 0.43), Vector2(sz.x * 0.5 + 220 * a4, sz.y * 0.43), Color(pal.rim, a4 * 0.8), 2.0)
		_text(ci, card.sub, Vector2(sz.x * 0.5, sz.y * 0.48), 40, Color(pal.rim, a4), HORIZONTAL_ALIGNMENT_CENTER, 8)
	# recovery countdown
	if state == "recovery":
		var rem: float = activity.dur - state_t
		var c = Vector2(sz.x - 120, sz.y * 0.09 * lb + 230)
		ci.draw_arc(c, 40, -PI * 0.5, -PI * 0.5 + TAU * clampf(rem / activity.dur, 0, 1), 40, Color(1, 1, 1, 0.8), 5.0, Art.AA)
		_text(ci, str(int(ceil(rem))), c + Vector2(0, 14), 40, Color(1, 1, 1, 0.9))
		_text(ci, "breather", c + Vector2(0, 76), 24, Color(1, 1, 1, 0.6))
	if state == "finale" and state_t > 6.0:
		var a5 = minf((state_t - 6.0) / 1.5, 1.0)
		_text(ci, "Every letter was a step to you.", Vector2(sz.x * 0.5, sz.y * 0.28), 72, Color(1, 0.9, 0.95, a5), HORIZONTAL_ALIGNMENT_CENTER, 12)
	if mode == "tutorial" and tut != null and tut.waiting != "" and state == "run":
		var k = minf(tut.wait_t / 0.25, 1.0)
		ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.0, 0.01, 0.03, 0.38 * k))
		var kp = _kite_screen()
		var pulse = 0.5 + 0.5 * sin(t * 6.0)
		ci.draw_arc(kp, 90.0 + pulse * 10.0, 0.0, TAU, 48, Color(0.6, 1.0, 0.95, 0.6 * k), 3.0, Art.AA)
		var py = sz.y * 0.30
		var sw = font.get_string_size(tut.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var pw = maxf(sw, 420.0) + 90.0
		ci.draw_colored_polygon(Art.rrect(Rect2(sz.x * 0.5 - pw * 0.5, py - 96, pw, 170), 40), Color(0.02, 0.04, 0.08, 0.82 * k))
		ci.draw_polyline(Art.rrect(Rect2(sz.x * 0.5 - pw * 0.5, py - 96, pw, 170), 40), Color(0.6, 1.0, 0.95, 0.55 * k), 2.0, Art.AA)
		_text(ci, tut.title, Vector2(sz.x * 0.5, py - 10), 76, Color(0.75, 1.0, 0.95, k), HORIZONTAL_ALIGNMENT_CENTER, 8)
		_text(ci, tut.sub, Vector2(sz.x * 0.5, py + 46), 34, Color(1, 1, 1, 0.92 * k))
	if fade > 0.001:
		ci.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.01, 0.03, fade))
	_draw_perf_overlay(ci)

func _draw_title(ci: Node2D, sz: Vector2) -> void:
	_draw_letter_preview(ci)
	# soft darkening behind the menu column for readability (no box)
	var shade := Color(0.01, 0.02, 0.05)
	# back to the lighter 0.8.12 shade (owner: the darker one made the game feel
	# dark); readability now comes from drop shadows on the menu text instead
	var sa := 0.78 if menu_dim else 0.55
	if Art.day:
		shade = Color(0.04, 0.09, 0.20)   # a soft navy veil reads better on bright skies
		sa += 0.08
	ci.draw_polygon(PackedVector2Array([Vector2(sz.x * 0.52, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(sz.x * 0.52, sz.y)]),
		PackedColorArray([Color(shade, 0.0), Color(shade, sa), Color(shade, sa), Color(shade, 0.0)]))
	if Art.day and not (garage_open or menu_dim):
		# and a soft veil behind the logo and the quote
		var c := Vector2(sz.x * 0.29, sz.y * 0.30)
		Art.glow(ci, c, sz.x * 0.26, Color(shade, 0.45))
	if garage_open or menu_dim:
		return
	_draw_motes(ci, sz)
	_draw_plane_game(ci)
	# 0.8.41: on the tall handheld screen the logo sits higher and bigger
	if sz.y > sz.x * 0.8:
		_draw_logo(ci, Vector2(sz.x * 0.30, sz.y * 0.15), state_t, 1.25)
	else:
		_draw_logo(ci, Vector2(sz.x * 0.29, sz.y * 0.25), state_t, 1.0)

## Title ambience (0.8.10): warm motes of light drifting up through the scene,
## twinkling, nudged a little by the mouse (parallax by depth).
func _draw_motes(ci: Node2D, sz: Vector2) -> void:
	var n: int = [14, 26, 40][Art.Q]
	var fade_in := clampf(state_t / 1.5, 0.0, 1.0)
	var m := (get_viewport().get_mouse_position() / sz - Vector2(0.5, 0.5))
	if DisplayServer.get_name().begins_with("headless"):
		m = Vector2.ZERO
	var warm: Color = pal.rim.lerp(Color(1.0, 0.9, 0.7), 0.5)
	for i in n:
		var h1 := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var h2 := fposmod(sin(i * 78.233) * 12543.123, 1.0)
		var h3 := fposmod(sin(i * 39.425) * 24634.634, 1.0)
		var depth := 0.35 + h3 * 0.65
		var spd := 18.0 + 30.0 * depth
		var y := fposmod(h2 * sz.y - t * spd, sz.y + 40.0) - 20.0
		var x := h1 * sz.x + sin(t * (0.4 + h3) + i) * 26.0 - m.x * 40.0 * depth
		y -= m.y * 24.0 * depth
		var tw := 0.55 + 0.45 * sin(t * (1.5 + h2 * 2.0) + i * 2.1)
		var r := (1.4 + 2.6 * depth)
		var a := fade_in * tw * (0.25 + 0.5 * depth) * smoothstep(0.0, 0.25, y / sz.y)
		Art.glow(ci, Vector2(x, y), r * 3.0, Color(warm, a * 0.35))
		ci.draw_rect(Rect2(x - r * 0.5, y - r * 0.5, r, r), Color(1.0, 0.97, 0.9, a))

## The logo lives in the world: cream letters with an ink outline and a thin
## rim of the country's light, letters rising in one by one, a letterspaced
## subtitle and a paper plane (Kavi's letters) gliding around it.
func _draw_logo(ci: Node2D, c: Vector2, time: float, scale_k: float) -> void:
	var fs := int(176 * scale_k)
	var gap := 10.0 * scale_k
	var cream := Color(1.0, 0.96, 0.90)
	var rim: Color = pal.rim
	var ink := Color(0.03, 0.04, 0.09)
	var letters := GAME_TITLE
	var widths: Array = []
	var total := 0.0
	for ch in letters:
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		widths.append(w)
		total += w + gap
	total -= gap
	var x := c.x - total * 0.5
	# a sheen sweeps across the letters every few seconds (0.8.10)
	var sweep_k := fmod(maxf(time - 1.2, 0.0), 5.5) / 1.1
	var sweep_x := lerpf(c.x - total * 0.7, c.x + total * 0.7, sweep_k) if sweep_k < 1.0 else -99999.0
	var mouse := get_viewport().get_mouse_position()
	var live := not (has_meta("keyart") or DisplayServer.get_name().begins_with("headless"))
	for i in letters.length():
		var k := clampf((time - 0.25 - i * 0.12) / 0.55, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var bob := sin(t * 1.4 + i * 0.9) * 3.0 * scale_k
		var mid: float = x + widths[i] * 0.5
		# letters hop up when the mouse passes over them
		var near := 0.0
		if live:
			var d := Vector2((mouse.x - mid) / (widths[i] * 0.9), (mouse.y - (c.y - fs * 0.35)) / (fs * 0.8))
			near = clampf(1.0 - d.length(), 0.0, 1.0)
		var lift_i: float = logo_lift[i] if i < logo_lift.size() else 0.0
		lift_i = lerpf(lift_i, near, 0.18)
		if i < logo_lift.size():
			logo_lift[i] = lift_i
		var p := Vector2(x, c.y + (1.0 - e) * 26.0 + bob - lift_i * 22.0 * scale_k)
		var ch := letters[i]
		ci.draw_string_outline(font, Vector2(x, c.y + (1.0 - e) * 26.0 + bob) + Vector2(0, 6 + lift_i * 8.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Color(0, 0, 0, 0.35 * e * (1.0 - lift_i * 0.4)))
		ci.draw_string_outline(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(ink, e))
		ci.draw_string(font, p + Vector2(2.5, -2.5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(rim.lightened(0.2), e))
		ci.draw_string(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(cream, e))
		var shine := exp(-pow((mid - sweep_x) / (widths[i] * 0.8), 2.0))
		var glow := maxf(shine, lift_i * 0.5) * e
		if glow > 0.02:
			ci.draw_string(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 1.0, 0.97, 0.75 * glow))
			ci.draw_string_outline(font, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(rim.lightened(0.5), 0.6 * glow))
		x += widths[i] + gap
	# subtitle: letterspaced small caps between two hairlines
	var sub := GAME_SUB.to_upper()
	var sfs := int(30 * scale_k)
	var sgap := 7.0 * scale_k
	var sw := 0.0
	for ch in sub:
		sw += font_body.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x + sgap
	var ks := clampf((time - 0.9) / 0.8, 0.0, 1.0)
	var sy := c.y + 62.0 * scale_k
	var sx := c.x - sw * 0.5
	for ch in sub:
		ci.draw_string(font_body, Vector2(sx, sy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color(rim.lerp(cream, 0.35), ks))
		sx += font_body.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x + sgap
	var lw := 90.0 * scale_k * ks
	var ly := sy - 10.0 * scale_k
	ci.draw_line(Vector2(c.x - sw * 0.5 - 24 - lw, ly), Vector2(c.x - sw * 0.5 - 24, ly), Color(rim, 0.7 * ks), 2.0, true)
	ci.draw_line(Vector2(c.x + sw * 0.5 + 18, ly), Vector2(c.x + sw * 0.5 + 18 + lw, ly), Color(rim, 0.7 * ks), 2.0, true)
	# paper plane looping around the logo with a dotted trail
	var kp := clampf((time - 1.4) / 1.0, 0.0, 1.0)
	if kp > 0.0 and has_meta("keyart"):
		# an orbit around the whole logo, passing behind the subtitle
		var R := Vector2(total * 0.72, 150.0 * scale_k)
		var oc := c + Vector2(0, -30.0 * scale_k)
		for d in 9:
			var td: float = t - d * 0.09
			var q := oc + Vector2(cos(td * 0.5) * R.x, sin(td * 0.5) * R.y)
			ci.draw_circle(q, 2.4 * scale_k, Color(cream, kp * 0.5 * (1.0 - d / 9.0)))
		var q0 := oc + Vector2(cos(t * 0.5) * R.x, sin(t * 0.5) * R.y)
		var q1 := oc + Vector2(cos((t + 0.05) * 0.5) * R.x, sin((t + 0.05) * 0.5) * R.y)
		var dir := (q1 - q0).normalized()
		var nrm := dir.orthogonal()
		var L := 20.0 * scale_k
		ci.draw_colored_polygon(PackedVector2Array([q0 + dir * L, q0 - dir * L * 0.6 + nrm * L * 0.55, q0 - dir * L * 0.3]), Color(cream, kp))
		ci.draw_colored_polygon(PackedVector2Array([q0 + dir * L, q0 - dir * L * 0.3, q0 - dir * L * 0.6 - nrm * L * 0.35]), Color(cream.darkened(0.18), kp))

## Keyboard players see a hint bar at the bottom instead of touch buttons.
func _key_hints(ci: Node2D, sz: Vector2, ka := 1.0) -> void:
	if get_meta("deck_active", false):
		return   # 0.8.46: the handheld's own buttons are the controls there
	# 0.8.47: the keys shown are the player's own (Settings > Controls > Keys)
	var st: Dictionary = save.data.settings
	var items := [[Bindings.hint(st, "hop", false), "Hop · hold to hover"], [Bindings.hint(st, "scoot", false), "Scoot · dive in air"],
		[Bindings.hint(st, "gust", false), "Gust"], [Bindings.hint(st, "letter", false), "Letter"], [Bindings.hint(st, "pause", false), "Pause"]]
	var fs := Access.scaled(24, st)
	# 0.8.47: small browser windows (a portal's 907x510 frame) get a bigger bar
	var win_k := float(DisplayServer.window_get_size().y) / maxf(sz.y, 1.0)
	if win_k > 0.0 and win_k < 0.62:
		fs = int(fs * clampf(0.62 / win_k, 1.0, 1.35))
	var fk := fs / 24.0
	var widths := []
	var total := 0.0
	# 0.8.46: a narrow (tall) screen gets the short labels, then a smaller
	# size if needed, instead of a bar cut off at both edges
	for attempt in 3:
		widths.clear()
		total = 0.0
		for it in items:
			var w: float = font.get_string_size(it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 28.0 + font.get_string_size(tr(it[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 46.0
			widths.append(w)
			total += w
		if total <= sz.x - 60.0:
			break
		if attempt == 0:
			items = [[Bindings.hint(st, "hop", true), "Hop"], [Bindings.hint(st, "scoot", true), "Scoot"],
				[Bindings.hint(st, "gust", true), "Gust"], [Bindings.hint(st, "letter", true), "Letter"], [Bindings.hint(st, "pause", true), "Pause"]]
		else:
			fs = maxi(14, int(fs * (sz.x - 60.0) / total))
	var x := sz.x * 0.5 - total * 0.5
	var y: float = sz.y - 46.0 - sz.y * 0.09 * lb
	fk = fs / 24.0
	ci.draw_colored_polygon(Art.rrect(Rect2(x - 20, y - 30 * fk, total + 40, 52 * fk), 26), Color(0.02, 0.03, 0.07, (0.97 if Access.contrast(st) else 0.55) * ka))
	for i in items.size():
		var kw: float = font.get_string_size(items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0
		ci.draw_colored_polygon(Art.rrect(Rect2(x, y - 22 * fk, kw, 36 * fk), 9), Color(1, 1, 1, 0.16 * ka))
		ci.draw_string(font, Vector2(x + 10, y + 5), items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95 * ka))
		ci.draw_string(font, Vector2(x + kw + 10, y + 5), tr(items[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.7 * ka))
		x += widths[i]

## A hollow heart for a lost life (0.8.47 colour-blind check: full and empty
## hearts differ in shape, not only in colour).
func _heart_outline(ci: Node2D, c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var t := TAU * i / 24.0
		pts.append(c + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * (r / 16.5))
	ci.draw_polyline(pts, Color(1, 1, 1, 0.6), 2.5, Art.AA)

func _draw_run_hud(ci: Node2D, sz: Vector2) -> void:
	var top = sz.y * 0.09 * lb + 26.0
	# tailwind badge
	var tier = tw.tier()
	var tc: Color = KiteView.TIER_COL[tier - 1]
	var c = Vector2(90, top + 64)
	ci.draw_circle(c, 52, Color(0.02, 0.04, 0.08, 0.55))
	ci.draw_arc(c, 52, -PI * 0.5, -PI * 0.5 + TAU * tw.progress(), 40, Art.hdr(tc, 1.0), 6.0, Art.AA)
	_text(ci, "x%d" % tier, c + Vector2(0, 16), 46, tc)
	_text(ci, "TAILWIND", c + Vector2(0, 82), 20, Color(tc, 0.8))
	if mode != "tutorial" and not save.data.settings.kind_mode:
		for i in MAX_HEARTS:
			if i < hearts:
				KiteView._heart(ci, Vector2(184 + i * 40, top + 112), 15.0, Color(1.0, 0.45, 0.6, 0.95))
			else:
				_heart_outline(ci, Vector2(184 + i * 40, top + 112), 15.0)   # 0.8.47: a lost heart is hollow, not just paler
	if input_mode == "keys" and state in ["run", "fail"] and not has_meta("clean_trailer"):
		# 0.8.45 (review): the key bar teaches the first runs, then only shows
		# for the first seconds of a run and fades away
		var ka := 1.0 if (mode == "tutorial" or int(save.data.runs) < 3) else clampf((7.0 - float(state_t)) / 1.5, 0.0, 1.0)
		if ka > 0.01:
			_key_hints(ci, sz, ka)
	# letters
	for i in 3:
		var lc = Color(1, 0.9, 0.6, 0.95 if i < sim.letters else 0.18)
		var lp = Vector2(180 + i * 34, top + 64)
		ci.draw_colored_polygon(PackedVector2Array([lp + Vector2(14, 0), lp + Vector2(-10, -9), lp + Vector2(-5, 0), lp + Vector2(-10, 9)]), lc)
	# progress / score
	if mode == "tutorial":
		_text(ci, "PRACTICE RUN", Vector2(sz.x * 0.5, top + 46), 34, Color(1, 1, 1, 0.85))
		# lessons learned, or how far through the course (moves done before their
		# prompt teach nothing new but still count): all lit at the finish
		var n: int = mini(maxi(tut.lessons, int(Tutorial.TOTAL_LESSONS * clampf(sim.x / maxf(seg_end, 1.0), 0.0, 1.0))), Tutorial.TOTAL_LESSONS)
		for i in Tutorial.TOTAL_LESSONS:
			var px = sz.x * 0.5 + (i - (Tutorial.TOTAL_LESSONS - 1) * 0.5) * 30.0
			ci.draw_circle(Vector2(px, top + 76), 7.0, Color(0.5, 1.0, 0.9, 0.95) if i < n else Color(1, 1, 1, 0.22))
	elif mode == "story":
		var w = sz.x * 0.36
		var x0 = sz.x * 0.5 - w * 0.5
		var prog = clampf((story_done_px + maxf(sim.x - _seg_start_estimate(), 0.0)) / maxf(story_total, 1.0), 0.0, 1.0)
		ci.draw_line(Vector2(x0, top + 40), Vector2(x0 + w, top + 40), Color(1, 1, 1, 0.25), 4.0, Art.AA)
		ci.draw_line(Vector2(x0, top + 40), Vector2(x0 + w * prog, top + 40), Art.hdr(Color(pal.rim, 0.95), 1.2), 4.0, Art.AA)
		ci.draw_circle(Vector2(x0 + w * prog, top + 40), 9, Color(0.3, 1, 1))
		KiteView._heart(ci, Vector2(x0 + w + 22, top + 38), 13.0, Color(1.0, 0.55, 0.8))
		var km = (story_total - story_done_px - maxf(sim.x - _seg_start_estimate(), 0.0)) / PX_PER_M / 1000.0
		_text(ci, "%.1f km to Lia  ·  %s" % [maxf(km, 0.0), pal.name], Vector2(sz.x * 0.5, top + 92), 28, Color(1, 1, 1, 0.75))
	elif mode == "lab":
		_text(ci, "MAINTENANCE LAB", Vector2(sz.x * 0.5, top + 52), 34, Color(0.6, 1.0, 0.9, 0.9))
		_text(ci, "dev only  ·  Esc / Back for the menu", Vector2(sz.x * 0.5, top + 88), 24, Color(1, 1, 1, 0.55))
	else:
		_text(ci, str(int(score)), Vector2(sz.x * 0.5, top + 64), 60, Color(1, 0.98, 0.94), HORIZONTAL_ALIGNMENT_CENTER, 8)
		var key = "best_daily" if mode == "daily" else "best_endless"
		# 0.8.46 languages: each piece is translated on its own
		var sub: String = tr("best %d") % int(save.data[key]) + "  ·  " + tr(pal.name)
		if route == "wild":
			sub += "  ·  " + tr("WILD x1.5")
		if zone > 1:
			sub += "  ·  " + tr("ZONE %d  ·  SIGNAL x%s") % [zone, str(snappedf(signal_mult, 0.01))]
		_text(ci, sub, Vector2(sz.x * 0.5, top + 100), 24, Color(1, 1, 1, 0.6))
		# best-chase: how far to the best, once it's within reach
		var best_v := int(save.data[key])
		if best_v > 0 and score > best_v * 0.75 and score < best_v:
			_text(ci, "%d to beat your best" % (best_v - int(score)), Vector2(sz.x * 0.5, top + 132), 26, Color(1.0, 0.85, 0.45, 0.6 + 0.3 * sin(t * 5.0)))
	# stamps
	var sp = Vector2(sz.x - 200, top + 56)
	var pu := _stamp_pulse * _stamp_pulse
	Art.glow(ci, sp, 22 + 18 * pu, Color(pal.mote, 0.6 + 0.4 * pu), 3)
	ci.draw_circle(sp, 8 + 4 * pu, pal.mote)
	# collected stamps flying in (screen positions -> this scaled HUD's space)
	var hk_now := ui_scale()
	for sf in _stamp_fly:
		var u: float = clampf(sf.t / STAMP_FLY_T, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var p0: Vector2 = sf.p / hk_now
		var ctrl := Vector2(lerpf(p0.x, sp.x, 0.35), minf(p0.y, sp.y) - 160.0)
		for j in 3:
			var ej := maxf(e - j * 0.07, 0.0)
			var q := p0.lerp(ctrl, ej).lerp(ctrl.lerp(sp, ej), ej)
			var fa := (1.0 - j * 0.32) * (0.4 + 0.6 * u)
			if j == 0:
				Art.glow(ci, q, 16.0, Color(pal.mote, 0.55 * fa), 3)
			ci.draw_circle(q, 5.5 - j * 1.4, Color(pal.mote.lerp(Color.WHITE, 0.35), fa))
	_text(ci, str(stamps_run), sp + Vector2(24, 12), 36, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_LEFT)
	# pause button (hidden while the portrait controller shows: it has Pause)
	if get_meta("deck_active", false):
		return
	var pb = Vector2(sz.x - 64, top + 50)
	ci.draw_circle(pb, 30, Color(0, 0, 0, 0.35))
	ci.draw_rect(Rect2(pb.x - 10, pb.y - 12, 7, 24), Color(1, 1, 1, 0.8))
	ci.draw_rect(Rect2(pb.x + 3, pb.y - 12, 7, 24), Color(1, 1, 1, 0.8))

var _seg_start = 0.0
func _seg_start_estimate() -> float:
	return seg_end - _story_params(chapter, stage, route).v * _story_params(chapter, stage, route).secs - 40.0

func pause_hit(p: Vector2) -> bool:
	if get_meta("deck_active", false):
		return false
	if maint.panel.visible and maint.panel.k > 0.5:
		return maint.panel.pause_hit(p)
	# the run HUD is drawn scaled on tall screens (ui_scale): so is the button
	var k := ui_scale()
	var sz = get_viewport_rect().size / k
	var top = sz.y * 0.09 * lb + 26.0
	return p.distance_to(Vector2(sz.x - 64, top + 50) * k) < 50.0 * k

func _want_touch() -> bool:
	return input_mode == "touch" and capture_dir == "" and bench.size() == 0

## Switch between touch buttons and keyboard hints by what the player uses.
func _set_input_mode(m: String) -> void:
	if m == input_mode:
		return
	input_mode = m
	if state in ["run", "fail"]:
		touch.visible_controls = _want_touch()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_idle = 0.0
	# 0.8.46: F11 or Alt+Enter switches fullscreen anywhere (PC and browser)
	if event is InputEventKey and event.pressed and not event.echo and not OS.has_feature("mobile") \
			and (event.keycode == KEY_F11 or (event.alt_pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER])):
		set_fullscreen(not is_fullscreen())
		get_viewport().set_input_as_handled()
		if ui != null and ui.has_method("refresh_settings_page"):
			ui.refresh_settings_page("graphics")
		return
	if loading:
		if _web_gate and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.is_pressed():
			_web_gate = false
			if is_instance_valid(_web_gate_label):
				_web_gate_label.queue_free()
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		# the studio intro always plays in full (owner, 0.8.22)
		get_viewport().set_input_as_handled()
		return
	if state == "scenic":
		if event is InputEventMouseMotion or event is InputEventScreenTouch or (event is InputEventKey and event.pressed):
			ui.scenic_wake()
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
			var order := [-1, 0, 1, 2, 3]
			var i := order.find(_scenic_country())
			i = posmod(i + (1 if event.is_action_pressed("ui_right") else -1), order.size())
			scenic_pick(order[i])
			get_viewport().set_input_as_handled()
			return
	if state in ["title", "scenic"] and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hc0 := get_viewport().gui_get_hovered_control()
		if not (hc0 is BaseButton) and _sky_poke(event.position):
			get_viewport().set_input_as_handled()
			return
	if state == "title" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _plane_push(event.position):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenTouch and event.pressed:
		_set_input_mode("touch")
	elif (event is InputEventKey and event.pressed) or (event is InputEventJoypadButton and event.pressed):
		_set_input_mode("keys")
	if state in ["run", "recovery", "junction", "maint"] and event is InputEventScreenTouch and event.pressed and pause_hit(event.position):
		toggle_pause()
		get_viewport().set_input_as_handled()
	if state == "junction" and _junction_input(event):
		get_viewport().set_input_as_handled()
		return
	# 0.8.44.2 (owner): balloons, planes, ships and birds react in runs too.
	# The click/tap is not swallowed, so on a phone the move still happens.
	if state in ["run", "recovery"] and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and not pause_hit(event.position):
		_sky_poke(event.position)
	# Mouse click on the pause button (desktop/web). Touch screens send an
	# emulated mouse click too; that one is skipped so a tap pauses only once.
	if state in ["run", "recovery", "junction", "maint"] and event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION \
			and pause_hit(event.position):
		toggle_pause()
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ menus glue (called by ui.gd)
## Scenic View: no obstacles, no HUD. Kavi just runs while the four countries
## roll past, one full cycle every ~2.5 minutes, then it loops.
## Scenic View picker (0.8.35, owner): choose the country (or the whole
## journey), the look and the sounds before setting off.
func menu_scenic() -> void:
	synth.play("ui")
	menu_dim = true
	ui.show_scenic_picker()

func start_scenic() -> void:
	synth.play("ui")
	state = "scenic"
	state_t = 0.0
	mode = "scenic"
	menu_dim = false
	var sc := _scenic_country()
	_new_world(maxi(sc, 0))
	set_biome(maxi(sc, 0), true)
	sim.frozen = true
	title_x = 0.0
	zoom_target = 1.2
	lb_target = 0.0
	touch.visible_controls = false
	scenic_next = SCENIC_STAY
	hint = ""      # no leftover tutorial tips in Scenic View
	hint_t = 0.0
	ui.show_scenic()
	_apply_audio_settings()
	_apply_time_of_day()
	synth.set_drive(0.25)
	_show_card(Art.biome(maxi(sc, 0)).name, Art.biome(maxi(sc, 0)).country, 0.6)

func _scenic_country() -> int:
	return int(save.data.settings.get("scenic_country", -1))

## Scenic View country strip (0.8.45): jump straight to a country (its look,
## world sounds and music), or -1 = tour through all four.
func scenic_pick(b: int) -> void:
	if state != "scenic":
		return
	synth.play("ui")
	save.data.settings.scenic_country = b
	save.save()
	ui.scenic_wake()
	if b < 0:
		scenic_next = state_t + SCENIC_STAY
	elif b != biome:
		set_biome(b)
		_show_card(Art.biome(b).name, Art.biome(b).country, 1.2)
	ui.refresh_scenic_strip()

func _update_scenic(dt: float) -> void:
	ui.tick_scenic(dt)
	title_x += dt * SCENIC_SPEED
	sim.x = title_x
	kite.pose = "run"
	kite.expr = "normal" if fmod(t, 7.0) < 5.5 else "happy"
	if state_t >= scenic_next and _scenic_country() < 0:
		scenic_next += SCENIC_STAY
		var b: int = (biome + 1) % 4
		set_biome(b)
		_show_card(Art.biome(b).name, Art.biome(b).country, 1.5)

func menu_story() -> void:
	synth.play("ui")
	var ch := int(save.data.story_chapter)
	var c0: int = ch if (ch > 0 and not save.data.story_done) else 0
	if c0 == 0:
		play_opening_then(start_story.bind(0))
	else:
		start_story(c0)

## The opening story (0.8.45) plays once, before the first tutorial or the
## first story run; afterwards it is replayable from the Story Lab / album.
## 0.8.45 release (owner): the story is not in this release; its code stays
## for later. STORY_ON = true brings back the opening and the Story Lab.
const STORY_ON := false

func play_opening_then(next: Callable) -> void:
	if not STORY_ON or novel == null or bool(save.data.story.seen.get("opening", false)) or bench.size() > 0 \
			or (capture_dir != "" and not ("--story" in OS.get_cmdline_user_args())):
		next.call()
		return
	if state != "title":
		go_title()
	# 0.8.46 (owner locked it in): the opening is the graphic novel
	save.data.story.seen["opening"] = true
	save.save()
	novel.play(self, next)

func menu_story_restart() -> void:
	synth.play("ui")
	save.data.story_chapter = 0
	save.save()
	start_story(0)

func menu_endless() -> void:
	synth.play("ui")
	start_endless(false)

func menu_daily() -> void:
	synth.play("ui")
	start_endless(true)

func menu_retry() -> void:
	if mode == "tutorial":
		start_tutorial()
	elif mode == "story":
		start_story(chapter)
	elif mode == "lab":
		start_lab(maint.lab_repeat, maint.lab_task)
	else:
		start_endless(mode == "daily")

func watch_ad_for_spark() -> void:
	if not ads.can_show():
		return
	ui.show_ad_placeholder()
	ads.show_rewarded(self, func():
		save.data.sparks = int(save.data.sparks) + 1
		save.save()
		ui.show_title()
		_toast("+1 Spark", Vector2(get_viewport_rect().size.x * 0.5, 300), Color(1, 0.85, 0.4), 56))

## 0.8.44.2 (owner): opt-in rewarded ad on the results screen, never mid-run.
func watch_ad_double() -> void:
	if not ads.can_show() or last_result.get("doubled", false):
		return
	var extra := int(last_result.get("stamps", 0))
	ui.show_ad_placeholder()
	ads.show_rewarded(self, func():
		save.data.stamps = int(save.data.stamps) + extra
		save.save()
		last_result.doubled = true
		last_result.banked = extra * 2
		ui.show_results(last_result)
		_toast("+%d Stamps" % extra, Vector2(get_viewport_rect().size.x * 0.5, 300), Color(1, 0.85, 0.4), 56))

# ------------------------------------------------------------------ capture director
func _setup_capture() -> void:
	DirAccess.make_dir_recursive_absolute(capture_dir)
	autopilot = true
	save.data.seen_hints = []
	if "--scenic" in OS.get_cmdline_user_args():
		# Background review: two shots per country in Scenic View.
		save.data.tutorial_done = true
		cap_steps = [{"do": "scenic"}]
		for b in 4:
			if b > 0:
				cap_steps.append({"do": "scenic_next"})
			cap_steps.append_array([{"do": "wait", "s": 5.0}, {"shot": "scenic-%d-a" % b}, {"do": "wait", "s": 6.0}, {"shot": "scenic-%d-b" % b}])
		cap_steps.append({"do": "quit"})
		return
	if "--kavi" in OS.get_cmdline_user_args():
		# Character sheet: Kavi in close-up in each pose / expression.
		save.data.tutorial_done = true
		cap_steps = [{"do": "kavi_zoom"}, {"do": "wait", "s": 2.0}]
		var modes: Array = ["floating", "jointed"]
		for md in modes:
			cap_steps.append({"do": "limbs", "v": md})
			cap_steps.append_array([{"do": "kpose", "pose": "run", "speed": 600.0, "expr": ""}, {"do": "wait", "s": 0.8}])
			for fi in 8:
				cap_steps.append_array([{"do": "wait", "s": 0.035}, {"shot": "%s-run-%d" % [md, fi]}])
		cap_steps.append({"do": "limbs", "v": "floating"})
		for ps in [["idle", 0.0, "normal", "k0-idle"], ["idle", 0.0, "happy", "k1-happy"], ["run", 450.0, "", "k2-jog"],
				["run", 450.0, "", "k3-jog-b"], ["run", 900.0, "focus", "k4-sprint"], ["run", 900.0, "", "k5-sprint-b"],
				["jump", 0.0, "wow", "k6-jump"], ["hover", 0.0, "", "k7-hover"], ["slide", 0.0, "", "k8-scoot"],
				["wave", 0.0, "heart", "k9-wave"], ["fall", 0.0, "scared", "k10-fall"], ["gust", 0.0, "focus", "k11-gust"]]:
			cap_steps.append_array([{"do": "kpose", "pose": ps[0], "speed": ps[1], "expr": ps[2]}, {"do": "wait", "s": 0.55 if ps[0] == "run" else 1.0}, {"shot": ps[3]}])
		cap_steps.append({"do": "quit"})
		return
	if "--towers" in OS.get_cmdline_user_args():
		# 0.8.45: the futuristic relay and tower, offline, restoring and online
		save.data.tutorial_done = true
		cap_steps = [{"do": "maint_lab", "kind": "tower", "task": "power"}, {"until_state": "maint", "max": 40.0}, {"do": "wait", "s": 0.3}, {"shot": "tw1-offline"},
			{"do": "wait", "s": 5.5}, {"shot": "tw2-restoring"}, {"do": "wait", "s": 2.5}, {"shot": "tw3-online"},
			{"do": "maint_lab", "kind": "relay", "task": "power"}, {"until_state": "maint", "max": 40.0}, {"do": "wait", "s": 0.3}, {"shot": "tw4-relay"}, {"do": "quit"}]
		return
	if "--missions" in OS.get_cmdline_user_args():
		# 0.8.45: the Missions page, a mission finishing during a run, results
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "missions_page"}, {"do": "wait", "s": 1.2}, {"shot": "mi1-page"},
			{"do": "autopilot", "on": true}, {"do": "endless"}, {"do": "wait", "s": 18.0}, {"shot": "mi2-run"},
			{"do": "end_run"}, {"do": "wait", "s": 2.5}, {"shot": "mi3-results"},
			{"do": "stamp_demo"}, {"do": "missions_page"}, {"do": "wait", "s": 1.2}, {"shot": "mi4-book"}, {"do": "quit"}]
		return
	if "--breaks" in OS.get_cmdline_user_args():
		# 0.8.45: a whole story chapter on autopilot; the log shows every state change
		save.data.tutorial_done = true
		autopilot = true
		cap_steps = [{"do": "story", "ch": 0}, {"do": "wait", "s": 150.0}, {"shot": "br-end"}, {"do": "quit"}]
		return
	if "--reststop" in OS.get_cmdline_user_args():
		# 0.8.45: one rest stop per stretch (greeting, repair, writing), then straight on
		save.data.tutorial_done = true
		cap_steps = [{"do": "story", "ch": 0}, {"until_state": "maint", "max": 120.0}, {"do": "wait", "s": 1.6}, {"shot": "rs1-greeting"},
			{"do": "wait", "s": 2.6}, {"shot": "rs2-repair"}, {"until_state": "run", "max": 40.0}, {"do": "wait", "s": 1.5}, {"shot": "rs3-after"},
			{"do": "wait", "s": 3.0}, {"shot": "rs4-next-stretch"}, {"do": "quit"}]
		return
	if "--quickbench" in OS.get_cmdline_user_args():
		# Settings > Graphics > Run benchmark: must end by itself after about 11.5 s
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "quickbench"}, {"do": "wait", "s": 3.0}, {"shot": "qb1-running"},
			{"do": "wait", "s": 10.0}, {"shot": "qb2-done"}, {"do": "quit"}]
		return
	if "--results" in OS.get_cmdline_user_args():
		# The results screen after a short Endless run (and with a new best).
		save.data.tutorial_done = true
		cap_steps = [{"do": "endless"}, {"do": "wait", "s": 8.0}, {"do": "end_run"}, {"do": "wait", "s": 2.5}, {"shot": "r1-results"},
			{"do": "endless"}, {"do": "wait", "s": 4.0}, {"do": "end_run"}, {"do": "wait", "s": 2.5}, {"shot": "r2-results"}, {"do": "quit"}]
		return
	if "--loading" in OS.get_cmdline_user_args():
		# The loading screen, the reveal and the menu slide-in.
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 1.0}, {"shot": "i1"}, {"do": "wait", "s": 1.5}, {"shot": "i2"}, {"do": "wait", "s": 2.2}, {"shot": "i3"},
			{"do": "wait", "s": 1.6}, {"shot": "i4"}, {"do": "wait", "s": 1.3}, {"shot": "i5"},
			{"until_loaded": true, "max": 30.0}, {"shot": "i6-reveal"}, {"do": "wait", "s": 0.2}, {"shot": "i7a"}, {"do": "wait", "s": 0.2}, {"shot": "i7b"}, {"do": "wait", "s": 0.2}, {"shot": "i7c"}, {"do": "wait", "s": 1.2}, {"shot": "i8-title"}, {"do": "quit"}]
		return
	if "--trail" in OS.get_cmdline_user_args():
		# Kavi's trail at each Tailwind tier, in a real run (autopilot).
		save.data.tutorial_done = true
		for a in _args():
			if a.begins_with("--wear-trail="):
				save.data.wear.trail = int(a.substr(13))
		autopilot = true
		cap_steps = [{"do": "story", "ch": 0}, {"do": "wait", "s": 5.0}]
		for tr in [1, 2, 3, 4]:
			cap_steps.append({"do": "tier", "v": tr})
			for k in 3:
				cap_steps.append_array([{"do": "wait", "s": 0.4}, {"shot": "t%d-%d" % [tr, k]}])
		cap_steps.append({"do": "quit"})
		return
	if "--garage2" in OS.get_cmdline_user_args():
		# New Garage items: animal suits, accessories, bags, faces and a trail.
		save.data.tutorial_done = true
		cap_steps = [{"do": "garage", "cat": "suit"}, {"do": "wait", "s": 1.5}]
		for i in [1, 5] + range(8, Looks.ITEMS.suit.size()):
			cap_steps.append_array([{"do": "try", "cat": "suit", "i": i}, {"do": "wait", "s": 0.7}, {"shot": "a%02d" % i}])
		cap_steps.append_array([{"do": "try", "cat": "suit", "i": 0}, {"do": "wait", "s": 0.3}])
		for i in range(1, 6):
			cap_steps.append_array([{"do": "try", "cat": "extra", "i": i}, {"do": "wait", "s": 0.7}, {"shot": "x%02d" % i}])
		for category in ["bag", "face"]:
			cap_steps.append({"do": "garage", "cat": category})
			for i in range(1, Looks.ITEMS[category].size()):
				cap_steps.append_array([{"do": "try", "cat": category, "i": i}, {"do": "wait", "s": 0.7}, {"shot": "%s-%d" % [category, i]}])
		cap_steps.append({"do": "garage", "cat": "trail"})
		cap_steps.append_array([{"do": "try", "cat": "trail", "i": 2}, {"do": "wait", "s": 0.6}, {"shot": "tr-tab"}, {"do": "quit"}])
		return
	if "--settings2" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		save.data.settings.show_fps = 2
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "ui", "f": "show_settings"}, {"do": "wait", "s": 1.0}, {"shot": "st0-main"},
			{"do": "page", "p": "sound"}, {"do": "wait", "s": 1.0}, {"shot": "st1-sound"},
			{"do": "page", "p": "graphics"}, {"do": "wait", "s": 1.0}, {"shot": "st2-graphics"},
			{"do": "custom_on"}, {"do": "wait", "s": 1.0}, {"shot": "st3-custom"},
			{"do": "page", "p": "perf"}, {"do": "wait", "s": 1.0}, {"shot": "st4-perf"},
			{"do": "page", "p": "access"}, {"do": "wait", "s": 1.0}, {"shot": "st5-access"}, {"do": "quit"}]
		return
	if "--life" in OS.get_cmdline_user_args():
		# Title idle life: force each activity and shoot it.
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 3.0}]
		for kind in ["watch", "write", "write_bad", "map", "music", "doze"]:
			cap_steps.append_array([{"do": "life", "kind": kind}, {"do": "wait", "s": 3.4}, {"shot": "life-" + kind}])
			if kind == "write_bad":
				cap_steps.append_array([{"do": "wait", "s": 3.0}, {"shot": "life-laugh"}])
		cap_steps.append({"do": "quit"})
		return
	if "--lia" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		cap_steps = [{"do": "story", "ch": 3}, {"do": "wait", "s": 2.0}, {"do": "force_finale"}]
		for k in 8:
			cap_steps.append_array([{"do": "wait", "s": 0.9}, {"shot": "lia%d" % k}])
		cap_steps.append({"do": "quit"})
		return
	if "--backgrounds" in OS.get_cmdline_user_args():
		# 0.8.45 background pass: every country by day and in the evening (Scenic View, no HUD)
		save.data.tutorial_done = true
		cap_steps = []
		for look in ["day", "evening"]:
			for ch in [0, 1, 2, 3]:
				cap_steps.append_array([{"do": "scenic_look", "b": ch, "look": look}, {"do": "wait", "s": 6.5}, {"do": "clean"}, {"shot": "bg%d-%s" % [ch, look]}])
		cap_steps.append({"do": "quit"})
		return
	if "--mountains" in OS.get_cmdline_user_args():
		# 0.8.45: the far peaks in Bulgaria and Romania, plus a tower revive
		save.data.tutorial_done = true
		cap_steps = []
		for ch in [1, 3]:
			cap_steps.append_array([{"do": "scenic_country", "b": ch}, {"do": "wait", "s": 6.0}, {"do": "clean"}, {"shot": "m%d-1" % ch},
				{"do": "wait", "s": 7.0}, {"do": "clean"}, {"shot": "m%d-2" % ch}])
		cap_steps.append_array([{"do": "maint_lab", "kind": "tower", "task": "power"}, {"until_state": "maint", "max": 40.0}, {"do": "wait", "s": 5.2}, {"shot": "rv1"},
			{"do": "wait", "s": 0.35}, {"shot": "rv2"}, {"do": "wait", "s": 0.4}, {"shot": "rv3"}, {"do": "quit"}])
		return
	if "--countries" in OS.get_cmdline_user_args():
		# Review set (0.8.45): per country two clean Scenic View shots (no HUD,
		# no obstacles), two obstacle rows on a frozen run, and one live run.
		save.data.tutorial_done = true
		cap_steps = []
		for ch in [0, 1, 2, 3]:
			cap_steps.append_array([{"do": "scenic_country", "b": ch}, {"do": "wait", "s": 6.0}, {"do": "clean"}, {"shot": "c%d-1-view" % ch},
				{"do": "wait", "s": 5.0}, {"do": "clean"}, {"shot": "c%d-2-view" % ch},
				{"do": "story", "ch": ch}, {"do": "wait", "s": 2.5}, {"do": "gallery", "part": 0}, {"do": "wait", "s": 1.2}, {"shot": "c%d-3-obstacles" % ch},
				{"do": "gallery", "part": 1}, {"do": "wait", "s": 1.2}, {"shot": "c%d-4-obstacles" % ch},
				{"do": "autopilot", "on": true}, {"do": "story", "ch": ch}, {"do": "wait", "s": 9.0}, {"shot": "c%d-5-run" % ch}, {"do": "autopilot", "on": false}])
		cap_steps.append_array([{"do": "scenic_country", "b": 1}, {"do": "wait", "s": 1.0}, {"shot": "c9-scenic-strip"}, {"do": "quit"}])
		return
	if "--scenicpick" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.5}, {"do": "ui_scenic"}, {"do": "wait", "s": 1.0}, {"shot": "sp0-picker"},
			{"do": "scenic_set"}, {"do": "wait", "s": 4.0}, {"shot": "sp1-danube-day"}, {"do": "menu"}, {"do": "wait", "s": 2.0}, {"shot": "sp2-back"}, {"do": "quit"}]
		return
	if "--decknav" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 3.0}]
		for k in 3:
			cap_steps.append_array([{"do": "deck_tap", "zn": "down", "down": true}, {"do": "wait", "s": 0.1}, {"do": "deck_tap", "zn": "down", "down": false}, {"do": "wait", "s": 0.4}, {"shot": "n%d" % k}])
		cap_steps.append_array([{"do": "deck_tap", "zn": "a", "down": true}, {"do": "wait", "s": 0.1}, {"do": "deck_tap", "zn": "a", "down": false}, {"do": "wait", "s": 0.8}, {"shot": "n3-enter"}, {"do": "quit"}])
		return
	if "--portrait" in OS.get_cmdline_user_args():
		# 0.8.35 portrait deck: title, a run, the deck hidden and shown again
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 3.0}, {"shot": "pt0-title"}, {"do": "deck_tap", "zn": "power", "down": true}, {"do": "wait", "s": 0.45}, {"shot": "pt0a-power"}, {"do": "deck_tap", "zn": "power", "down": false}, {"do": "deck_tap", "zn": "down", "down": true}, {"do": "wait", "s": 0.1}, {"do": "deck_tap", "zn": "down", "down": false},
			{"do": "wait", "s": 0.3}, {"do": "deck_tap", "zn": "down", "down": true}, {"do": "wait", "s": 0.1}, {"do": "deck_tap", "zn": "down", "down": false}, {"do": "wait", "s": 0.5}, {"shot": "pt0b-menu-nav"}, {"do": "endless"}, {"do": "wait", "s": 3.0}, {"shot": "pt1-run"}, {"do": "deck_tap", "zn": "jump", "down": true}, {"do": "wait", "s": 0.3}, {"shot": "pt1b-hop"}, {"do": "deck_tap", "zn": "jump", "down": false},
			{"do": "deck", "hide": true}, {"do": "wait", "s": 0.5}, {"shot": "pt2-hidden"}, {"do": "deck", "hide": false}, {"do": "wait", "s": 0.5}, {"do": "quit"}]
		return
	if "--presetpic" in OS.get_cmdline_user_args():
		# Graphics page pictures (0.8.34): Scenic View after a few seconds; run
		# with --graphics= and --tod= by tools/make-preset-pics.sh
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "scenic"}, {"do": "wait", "s": 7.5}, {"shot": "pic"}, {"do": "quit"}]
		return
	if "--scenes" in OS.get_cmdline_user_args():
		# 0.8.34: chair, bed, Garage sulk, Settings nap, and the three fail scenes.
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 3.0}, {"do": "life", "kind": "watch"}, {"do": "wait", "s": 1.5}, {"shot": "c0-chair"},
			{"do": "life", "kind": "doze"}, {"do": "wait", "s": 0.25}, {"shot": "c1-bed-pop"}, {"do": "wait", "s": 1.5}, {"shot": "c2-bed"},
			{"do": "garage", "cat": "suit"}, {"do": "wait", "s": 1.0}]
		for i in 12:
			cap_steps.append_array([{"do": "try", "cat": "suit", "i": i % 6}, {"do": "wait", "s": 0.15}])
		cap_steps.append_array([{"do": "wait", "s": 1.2}, {"shot": "c3-sulk"}, {"do": "menu"}, {"do": "wait", "s": 0.5},
			{"do": "settings"}, {"do": "skip_menu", "s": 19.5}, {"do": "wait", "s": 1.0}, {"shot": "c4-settings-nap"}, {"do": "menu"}])
		for sc in ["cry", "kick", "flop"]:
			cap_steps.append_array([{"do": "endless"}, {"do": "wait", "s": 2.0}, {"do": "scene", "kind": sc}, {"do": "wait", "s": 1.0}, {"shot": "f-%s-1" % sc},
				{"do": "wait", "s": 2.2}, {"shot": "f-%s-2" % sc}, {"do": "wait", "s": 1.4}, {"shot": "f-%s-3" % sc}, {"do": "menu"}, {"do": "wait", "s": 0.6}])
		cap_steps.append_array([{"do": "endless"}, {"do": "wait", "s": 2.0}, {"do": "trip"}, {"do": "wait", "s": 0.45}, {"shot": "f-trip"}, {"do": "quit"}])
		return
	if "--about" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "about"}, {"do": "wait", "s": 1.2}, {"shot": "about"}, {"do": "quit"}]
		return
	if "--titlefg" in OS.get_cmdline_user_args():
		# Title foreground over time (phone flicker hunt): a shot every 0.15 s.
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}]
		for k in 40:
			cap_steps.append_array([{"do": "wait", "s": 0.15}, {"shot": "fg%02d" % k}])
		cap_steps.append({"do": "quit"})
		return
	if "--bridge" in OS.get_cmdline_user_args():
		# The Danube landmark bridge, forced into every far-hill slot.
		save.data.tutorial_done = true
		world_view.debug_kind = "bridge"
		cap_steps = [{"do": "scenic"}, {"do": "wait", "s": 3.0}, {"do": "scenic_next"}, {"do": "wait", "s": 4.0}, {"do": "scenic_next"}, {"do": "wait", "s": 9.0}, {"shot": "bridge-a"}, {"do": "wait", "s": 4.0}, {"shot": "bridge-b"}, {"do": "quit"}]
		return
	if "--obsgallery" in OS.get_cmdline_user_args():
		# 0.8.44.2 art review: one of each obstacle per country, run frozen
		save.data.tutorial_done = true
		cap_steps = []
		for ch in [0, 1, 2, 3]:
			cap_steps.append_array([{"do": "story", "ch": ch}, {"do": "wait", "s": 2.5}, {"do": "gallery", "part": 0}, {"do": "wait", "s": 1.2}, {"shot": "g%d-a" % ch},
				{"do": "gallery", "part": 1}, {"do": "wait", "s": 1.2}, {"shot": "g%d-b" % ch}])
		cap_steps.append({"do": "quit"})
		return
	if "--signs" in OS.get_cmdline_user_args():
		# 0.8.46 review: one duck-under sign per country, close up
		save.data.tutorial_done = true
		cap_steps = []
		for ch in [0, 1, 2, 3]:
			cap_steps.append_array([{"do": "story", "ch": ch}, {"do": "wait", "s": 2.5}, {"do": "gallery", "part": 3}, {"do": "wait", "s": 1.0}, {"shot": "s%d" % ch}])
		cap_steps.append({"do": "quit"})
		return
	if "--doors" in OS.get_cmdline_user_args():
		# 0.8.46 review: three doors (closed, swinging, open) and a sign
		save.data.tutorial_done = true
		cap_steps = []
		for ch in [0, 1, 2, 3]:
			cap_steps.append_array([{"do": "story", "ch": ch}, {"do": "wait", "s": 2.5}, {"do": "gallery", "part": 2}, {"do": "wait", "s": 1.0}, {"shot": "d%d" % ch}])
		cap_steps.append({"do": "quit"})
		return
	if "--obs" in OS.get_cmdline_user_args():
		# Obstacle review: autopilot through chapters 1 and 3, a frame every 0.3 s.
		save.data.tutorial_done = true
		autopilot = true
		cap_steps = []
		for ch in [0, 1, 2, 3]:
			cap_steps.append_array([{"do": "story", "ch": ch}, {"do": "wait", "s": 6.0}])
			for k in 16:
				cap_steps.append_array([{"do": "wait", "s": 0.45}, {"shot": "o%d-%02d" % [ch, k]}])
		cap_steps.append({"do": "quit"})
		return
	if "--quotes" in OS.get_cmdline_user_args():
		# Title quotes: four shuffled picks (time skipped forward 12 s each).
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 4.5}, {"shot": "q0"}]
		for k in 3:
			cap_steps.append_array([{"do": "skip_t", "s": 12.0}, {"do": "wait", "s": 1.5}, {"shot": "q%d" % (k + 1)}])
		cap_steps.append({"do": "quit"})
		return
	if "--market" in OS.get_cmdline_user_args():
		# store/README pictures: the Garage trying on suits
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.5}, {"do": "garage", "cat": "suit"}, {"do": "wait", "s": 1.2}, {"shot": "g0"}]
		for i in [2, 3, 5, 8]:
			cap_steps.append_array([{"do": "try", "cat": "suit", "i": i}, {"do": "wait", "s": 0.9}, {"shot": "g-suit%d" % i}])
		cap_steps.append({"do": "quit"})
		return
	if "--maintstory" in OS.get_cmdline_user_args():
		# stations inside a real Story run on autopilot: a relay mid-stretch, then on
		save.data.tutorial_done = true
		save.data.settings.maint_stations = true
		save.data.settings.maint_rest = "auto"
		save.data.settings.maint_rest_s = 1.0
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "maint_bot", "v": true}, {"do": "story", "ch": 0}, {"do": "maint_report"},
			{"until": "maint_task", "max": 90.0}, {"do": "wait", "s": 0.3}, {"shot": "s-0-panel"}, {"do": "maint_report"},
			{"until": "maint_end", "max": 30.0}, {"do": "wait", "s": 3.0}, {"shot": "s-1-after"}, {"do": "maint_report"},
			{"until_state": "recovery", "max": 90.0}, {"do": "maint_report"}, {"do": "quit"}]
		return
	if "--lettercap" in OS.get_cmdline_user_args():
		# Letters & Memories: 5 of 8 letters found (isolated save), the album, one letter
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "letters_give", "ix": [0, 1, 2, 4, 7]}, {"do": "letters_page"}, {"do": "wait", "s": 1.2}, {"shot": "lt1-album"},
			{"do": "letter_open", "i": 2}, {"do": "wait", "s": 1.2}, {"shot": "lt2-letter"}, {"do": "quit"}]
		return
	if "--endingcap" in OS.get_cmdline_user_args():
		# story milestone 3: the ending pages and THE END (5 letters found)
		save.data.tutorial_done = true
		save.data.story["letters"] = ["l1", "l2", "l3", "l5", "l8"]
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "novel_play", "seq": "ending"}, {"until": "novel_done", "max": 300.0}, {"do": "quit"}]
		return
	if "--towercap" in OS.get_cmdline_user_args():
		# 0.8.46 story milestone 2: the four tower conversations, a picture of each page
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "novel_play", "seq": "towers"}, {"until": "novel_done", "max": 300.0}, {"do": "quit"}]
		return
	if "--novelcap" in OS.get_cmdline_user_args():
		# 0.8.46: THE OPENING as a graphic novel, a picture of every finished page
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "novel_play"}, {"until": "novel_done", "max": 400.0}, {"do": "quit"}]
		return
	if "--langcap" in OS.get_cmdline_user_args():
		# 0.8.46 languages: the main screens in the language given by --lang=
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.5}, {"shot": "l-0-title"},
			{"do": "ui", "f": "show_settings"}, {"do": "wait", "s": 1.0}, {"shot": "l-1-settings"},
			{"do": "page", "p": "access"}, {"do": "wait", "s": 1.0}, {"shot": "l-2-access"},
			{"do": "ui", "f": "show_title"}, {"do": "wait", "s": 0.6}, {"do": "garage", "cat": "suit"}, {"do": "wait", "s": 1.2}, {"shot": "l-3-garage"},
			{"do": "ui", "f": "show_title"}, {"do": "wait", "s": 0.6},
			{"do": "maint_bot", "v": false}, {"do": "maint_lab", "kind": "relay", "task": "power"}, {"until": "maint_task", "max": 20.0}, {"do": "wait", "s": 0.9}, {"shot": "l-4-panel"},
			{"do": "maint_bot", "v": true}, {"until": "maint_end", "max": 20.0}, {"do": "wait", "s": 0.5},
			{"do": "endless"}, {"do": "autopilot", "on": true}, {"do": "wait", "s": 3.5}, {"shot": "l-5-run"},
			{"do": "focus_out"}, {"do": "wait", "s": 1.0}, {"shot": "l-6-pause"}, {"do": "resume"},
			{"do": "end_run"}, {"do": "wait", "s": 2.0}, {"shot": "l-7-results"}, {"do": "quit"}]
		return
	if "--firstcap" in OS.get_cmdline_user_args():
		# 0.8.47 portal pass: what a new player (or a portal reviewer) sees first
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "tutorial"}, {"do": "wait", "s": 1.6}, {"shot": "fc-0-welcome"},
			{"until": "tut_prompt", "max": 12.0}, {"do": "wait", "s": 0.4}, {"shot": "fc-1-hop"},
			{"do": "endless"}, {"do": "autopilot", "on": true}, {"do": "wait", "s": 6.0}, {"shot": "fc-2-run"}, {"do": "quit"}]
		return
	if "--focuscap" in OS.get_cmdline_user_args():
		# 0.8.46: switching away mid-run pauses; the Graphics page has Fullscreen
		save.data.tutorial_done = true
		autopilot = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "endless"}, {"do": "wait", "s": 4.0}, {"shot": "f-0-running"},
			{"do": "focus_out"}, {"do": "wait", "s": 1.2}, {"shot": "f-1-paused"}, {"do": "maint_report"},
			{"do": "end_run"}, {"do": "wait", "s": 1.5}, {"do": "ui", "f": "show_settings"}, {"do": "page", "p": "graphics"}, {"do": "wait", "s": 1.0}, {"shot": "f-2-graphics"}, {"do": "quit"}]
		return
	if "--dailycap" in OS.get_cmdline_user_args():
		# 0.8.46 (owner: "add towers to daily relay"): a relay, then the country's tower
		save.data.tutorial_done = true
		save.data.settings.maint_rest = "auto"
		save.data.settings.maint_rest_s = 1.0
		autopilot = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "maint_bot", "v": false}, {"do": "daily"}, {"do": "wait", "s": 2.5}, {"shot": "dr-0-start"},
			{"until": "maint_task", "max": 150.0}, {"do": "wait", "s": 0.9}, {"shot": "dr-1-relay"}, {"do": "maint_bot", "v": true}, {"do": "maint_report"},
			{"until": "maint_end", "max": 30.0}, {"do": "maint_bot", "v": false},
			{"until": "maint_task", "max": 220.0}, {"do": "wait", "s": 0.9}, {"shot": "dr-2-tower"}, {"do": "maint_bot", "v": true}, {"do": "maint_report"},
			{"until": "maint_tower", "max": 60.0}, {"do": "wait", "s": 0.5}, {"shot": "dr-3-zone"}, {"do": "wait", "s": 1.2}, {"shot": "dr-4-lighting"},
			{"until": "maint_end", "max": 20.0}, {"do": "wait", "s": 1.0}, {"shot": "dr-5-running"}, {"do": "maint_report"}, {"do": "quit"}]
		return
	if "--whatsnew" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.0}, {"do": "ui", "f": "show_whats_new"}, {"do": "wait", "s": 1.2}, {"shot": "w-0-whatsnew"},
			{"do": "page", "p": "access"}, {"do": "wait", "s": 1.0}, {"shot": "w-1-access"}, {"do": "quit"}]
		return
	if "--maintpause" in OS.get_cmdline_user_args():
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.5}, {"do": "maint_pause_test"}, {"do": "wait", "s": 1.5},
			{"do": "endless"}, {"do": "wait", "s": 4.0}, {"do": "sky_test"}, {"do": "wait", "s": 1.0}, {"do": "quit"}]
		return
	if "--maintdeck" in OS.get_cmdline_user_args():
		# the handheld deck: D-pad and A drive the panel (keys path through the shell)
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.5}, {"do": "maint_lab", "kind": "relay", "task": "power"}, {"until": "maint_task", "max": 20.0},
			{"do": "wait", "s": 0.8}, {"shot": "d-0-panel"}]
		for i in 6:
			cap_steps.append_array([{"do": "deck_tap", "zn": "a", "down": true}, {"do": "wait", "s": 0.12}, {"do": "deck_tap", "zn": "a", "down": false}, {"do": "wait", "s": 0.2},
				{"do": "deck_tap", "zn": "right", "down": true}, {"do": "wait", "s": 0.12}, {"do": "deck_tap", "zn": "right", "down": false}, {"do": "wait", "s": 0.2}])
			if i == 1:
				cap_steps.append({"shot": "d-1-keys"})
		cap_steps.append_array([{"do": "maint_bot", "v": true}, {"until": "maint_rest", "max": 20.0}, {"do": "wait", "s": 0.5}, {"shot": "d-2-rest"},
			{"do": "deck_tap", "zn": "a", "down": true}, {"do": "wait", "s": 0.12}, {"do": "deck_tap", "zn": "a", "down": false},
			{"until": "maint_end", "max": 10.0}, {"do": "wait", "s": 1.0}, {"do": "maint_report"}, {"shot": "d-3-running"}, {"do": "quit"}])
		return
	if "--maintcap" in OS.get_cmdline_user_args():
		# 0.8.44 maintenance: each task alone, then a full tower; the bot solves
		# each panel after a shot of it unsolved, then checks Kavi runs again
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 2.5}]
		for tk in ["power", "cables", "address"]:
			cap_steps.append_array([{"do": "maint_bot", "v": false}, {"do": "maint_lab", "kind": "relay", "task": tk},
				{"do": "wait", "s": 1.6}, {"shot": "m-%s-0-approach" % tk},
				{"until": "maint_task", "max": 20.0}, {"do": "wait", "s": 0.9}, {"shot": "m-%s-1-panel" % tk},
				{"do": "maint_bot", "v": true}, {"until": "maint_task_done", "max": 20.0}, {"do": "wait", "s": 0.35}, {"shot": "m-%s-2-done" % tk},
				{"until": "maint_signal", "max": 10.0}, {"do": "wait", "s": 0.7}, {"shot": "m-%s-3-signal" % tk},
				{"until": "maint_end", "max": 15.0}, {"do": "wait", "s": 1.0}, {"do": "maint_report"}, {"shot": "m-%s-4-running" % tk}])
		cap_steps.append_array([{"do": "maint_bot", "v": false}, {"do": "maint_lab", "kind": "tower", "task": ""},
			{"do": "wait", "s": 2.2}, {"shot": "t-0-approach"}, {"until": "maint_task", "max": 20.0}, {"do": "wait", "s": 0.9}, {"shot": "t-1-task1"},
			{"do": "maint_bot", "v": true}, {"until": "maint_task_done", "max": 20.0}, {"do": "wait", "s": 1.6}, {"do": "maint_bot", "v": false}, {"do": "wait", "s": 0.8}, {"shot": "t-2-task2"},
			{"do": "maint_bot", "v": true}, {"until": "maint_tower", "max": 40.0}, {"do": "wait", "s": 1.4}, {"shot": "t-3-lighting"},
			{"do": "wait", "s": 1.6}, {"shot": "t-4-signal"}, {"until": "maint_rest", "max": 10.0}, {"do": "wait", "s": 0.4}, {"shot": "t-5-rest"},
			{"until": "maint_end", "max": 15.0}, {"do": "wait", "s": 1.0}, {"do": "maint_report"}, {"shot": "t-6-running"},
			{"do": "maint_bot", "v": false}, {"do": "maint_pause_test"}, {"do": "wait", "s": 1.5}, {"do": "quit"}])
		return
	if "--newobs" in OS.get_cmdline_user_args():
		# 0.8.40 obstacles: cart rolling in, under the pigeons, over the tower
		save.data.tutorial_done = true
		autopilot = true
		cap_steps = [{"do": "endless"}, {"do": "wait", "s": 2.0}]
		for k in 2:
			for w in [["near_cart", 520.0, "cart"], ["near_cart", 120.0, "cart-hop"], ["near_flock", 420.0, "flock"], ["near_flock", 260.0, "flock-gust"], ["near_tower", 150.0, "tower"]]:
				cap_steps.append_array([{"do": "until", "what": w[0], "d": w[1]}, {"shot": "o%d-%s" % [k, w[2]]}, {"do": "wait", "s": 0.4}])
		cap_steps.append({"do": "quit"})
		return
	if "--heights" in OS.get_cmdline_user_args():
		# Kavi against obstacles: mid-slide under signs, hop peaks, in two countries.
		save.data.tutorial_done = true
		autopilot = true
		cap_steps = []
		for ch in [0, 2]:
			cap_steps.append_array([{"do": "story", "ch": ch}, {"do": "wait", "s": 4.0}])
			for k in 3:
				cap_steps.append_array([{"do": "until", "what": "beam"}, {"do": "wait", "s": 0.05}, {"shot": "h%d-beam%d" % [ch, k]}, {"do": "wait", "s": 1.0},
					{"do": "until", "what": "hurdle"}, {"shot": "h%d-hop%d" % [ch, k]}, {"do": "wait", "s": 1.0}])
		cap_steps.append({"do": "quit"})
		return
	if "--allitems" in OS.get_cmdline_user_args():
		# Every Garage item in turn (error hunt): each step prints what it tries.
		save.data.tutorial_done = true
		cap_steps = [{"do": "garage", "cat": "suit"}, {"do": "wait", "s": 1.0}]
		for c in Looks.CATS:
			for i in Looks.ITEMS[c].size():
				cap_steps.append_array([{"do": "try", "cat": c, "i": i}, {"do": "wait", "s": 0.35}])
		cap_steps.append({"do": "quit"})
		return
	if "--suits" in OS.get_cmdline_user_args():
		# New silhouette suits in the Garage close-up, then the tab keys.
		save.data.tutorial_done = true
		cap_steps = [{"do": "garage", "cat": "suit"}, {"do": "wait", "s": 1.5}]
		for i in range(3, 8):
			cap_steps.append_array([{"do": "try", "cat": "suit", "i": i}, {"do": "wait", "s": 1.0}, {"shot": "u%d-suit" % i}])
		cap_steps.append_array([{"do": "garage", "cat": "scarf"}, {"do": "wait", "s": 0.8}, {"do": "key", "k": KEY_D}, {"do": "wait", "s": 0.12}, {"shot": "u8-tab-anim"},
			{"do": "wait", "s": 0.6}, {"shot": "u9-tab-switched"}, {"do": "key", "k": KEY_S}, {"do": "wait", "s": 0.5}, {"shot": "u10-into-list"}, {"do": "quit"}])
		return
	if "--sky" in OS.get_cmdline_user_args():
		# Clickable sky/sea on the title, plus keyboard menu focus.
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 3.0}, {"shot": "s0-title"},
			{"do": "poke_kind", "kind": "balloon"}, {"do": "wait", "s": 0.45}, {"shot": "s1-balloon"},
			{"do": "poke_kind", "kind": "balloon"}, {"do": "poke_kind", "kind": "balloon"}, {"do": "wait", "s": 1.2}, {"shot": "s2-rocket"},
			{"do": "poke_kind", "kind": "ship"}, {"do": "wait", "s": 0.6}, {"shot": "s3-ship"},
			{"do": "poke_kind", "kind": "plane"}, {"do": "wait", "s": 1.6}, {"shot": "s4-plane-heart"}, {"do": "wait", "s": 1.5}, {"shot": "s5-plane-heart-b"},
			{"do": "unfocus"}]
		# focus Play, then down x4 to the Garage row, right to Settings, Enter
		for kk in [KEY_S, KEY_S, KEY_DOWN, KEY_S, KEY_S, KEY_D]:
			cap_steps.append_array([{"do": "key", "k": kk}, {"do": "wait", "s": 0.25}])
		cap_steps.append_array([{"do": "wait", "s": 0.3}, {"shot": "s6-keys"},
			{"do": "key", "k": KEY_ENTER}, {"do": "wait", "s": 1.0}, {"shot": "s7-enter"}, {"do": "quit"}])
		return
	if "--junction" in OS.get_cmdline_user_args():
		# Route choice countdown: calm, urgent, easy option.
		save.data.tutorial_done = true
		cap_steps = [{"do": "endless"}, {"do": "wait", "s": 3.0}, {"do": "force_junction"}, {"do": "wait", "s": 1.0}, {"shot": "j0-start"},
			{"do": "wait", "s": 3.1}, {"shot": "j1-urgent"}, {"do": "wait", "s": 1.4}, {"shot": "j2-easy"}, {"do": "wait", "s": 0.9}, {"shot": "j3-last"},
			{"do": "wait", "s": 1.5}, {"shot": "j4-after"}, {"do": "quit"}]
		return
	if "--plane" in OS.get_cmdline_user_args():
		# Title paper-plane mini-game: hint, steer to Kavi, orbit, over-click stall; quit dialog.
		save.data.tutorial_done = true
		cap_steps = [{"do": "wait", "s": 3.2}, {"shot": "p0-hint"}, {"do": "steer"}, {"do": "wait", "s": 0.25}, {"shot": "p1-delivered"},
			{"do": "wait", "s": 1.4}, {"shot": "p2-orbit"}, {"do": "wait", "s": 7.5}, {"do": "spam"}, {"do": "wait", "s": 0.15}, {"shot": "p3-stall"},
			{"do": "wait", "s": 0.5}, {"shot": "p4-fall"}, {"do": "quitmenu"}, {"do": "wait", "s": 1.0}, {"shot": "p5-quit"}]
		for k in 6:
			cap_steps.append_array([{"do": "wait", "s": 0.12}, {"shot": "p6-fly-%d" % k}])
		cap_steps.append({"do": "quit"})
		return
	if "--menus" in OS.get_cmdline_user_args():
		# Title + Garage review: the logo reveal, then try-ons of several items.
		save.data.tutorial_done = true
		save.data.sparks = 60
		cap_steps = [{"do": "wait", "s": 0.7}, {"shot": "m0-logo-reveal"}, {"do": "wait", "s": 4.5}, {"shot": "m1-title"},
			{"do": "garage", "cat": "scarf"}, {"do": "wait", "s": 1.5}, {"shot": "m2-garage"}]
		for tr in [["suit", 1, "m3-kitty"], ["suit", 2, "m4-explorer"], ["paint", 1, "m5-midnight"], ["scarf", 7, "m6-rainbow"], ["antenna", 1, "m7-star"], ["visor", 2, "m8-pink"]]:
			cap_steps.append_array([{"do": "garage", "cat": tr[0]}, {"do": "try", "cat": tr[0], "i": tr[1]}, {"do": "wait", "s": 1.2}, {"shot": tr[2]}])
		cap_steps.append_array([{"do": "settings"}, {"do": "wait", "s": 1.0}, {"shot": "m9-settings"},
			{"do": "confirm"}, {"do": "wait", "s": 1.0}, {"shot": "m10-confirm-tutorial"},
			{"do": "endless"}, {"do": "wait", "s": 4.0}, {"do": "pause"}, {"do": "wait", "s": 0.8}, {"shot": "m11-pause"},
			{"do": "resume"}, {"do": "end_run"}, {"do": "wait", "s": 1.0}, {"shot": "m12-results"}])
		cap_steps.append({"do": "quit"})
		return
	if "--transition" in OS.get_cmdline_user_args():
		# Filmstrip of a country change in Scenic View: one shot every 2 s.
		save.data.tutorial_done = true
		cap_steps = [{"do": "scenic"}, {"do": "wait", "s": 4.0}, {"do": "scenic_next"}]
		for k in 9:
			cap_steps.append_array([{"do": "wait", "s": 2.0}, {"shot": "tr-%02d" % k}])
		cap_steps.append({"do": "quit"})
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cover="):
			# store cover: the reunion with only the logo (no captions)
			set_meta("cover", true)
			var k := a.substr(8)
			set_meta("cover_k", {"wide": 1.15, "square": 0.95, "tall": 0.8}.get(k, 1.0))
			set_meta("cover_y", {"wide": 0.2, "square": 0.2, "tall": 0.22}.get(k, 0.2))
	if "--keyart" in OS.get_cmdline_user_args():
		# Key art for the loading screen / store banner: the reunion + logo.
		save.data.tutorial_done = true
		set_meta("keyart", true)
		cap_steps = [
			{"do": "story", "ch": 3}, {"do": "wait", "s": 1.0},
			{"do": "force_finale"}, {"do": "wait", "s": 7.5}, {"shot": "keyart"},
			{"do": "quit"},
		]
		return
	if "--trailer" in OS.get_cmdline_user_args():
		# ~19 s gameplay montage for store/portal preview videos (recorded with --write-movie).
		save.data.tutorial_done = true
		if "--trailer-long" in OS.get_cmdline_user_args():
			# ~63 s raw take for the YouTube trailer and Short (cut in ffmpeg).
			# No tutorial tips or key bar: the video adds its own captions.
			set_meta("clean_trailer", true)
			save.data.seen_hints = ["hurdle", "beam", "gap", "wide_gap", "gate", "bell", "bloom", "cart", "flock", "tower"]
			cap_steps = [
				{"do": "wait", "s": 3.5},
				{"do": "story", "ch": 0}, {"do": "wait", "s": 8.0},
				{"do": "story", "ch": 1}, {"do": "wait", "s": 9.0},
				{"do": "force_rescue"}, {"do": "wait", "s": 5.0},
				{"do": "story", "ch": 2}, {"do": "wait", "s": 8.0},
				{"do": "force_junction"}, {"do": "wait", "s": 3.0},
				{"do": "story", "ch": 3}, {"do": "wait", "s": 10.0},
				{"do": "endless"}, {"do": "wait", "s": 8.0},
				{"do": "force_finale"}, {"do": "wait", "s": 8.0},
				{"do": "quit"},
			]
			return
		# 0.8.46 (CrazyGames previews): clean gameplay through all four
		# countries, with no tips, key bar, black bars or captions
		set_meta("clean_trailer", true)
		save.data.seen_hints = ["hurdle", "beam", "gap", "wide_gap", "gate", "bell", "bloom", "cart", "flock", "tower"]
		cap_steps = [
			{"do": "story", "ch": 0}, {"do": "wait", "s": 4.4},
			{"do": "story", "ch": 1}, {"do": "wait", "s": 4.4},
			{"do": "story", "ch": 2}, {"do": "wait", "s": 4.4},
			{"do": "story", "ch": 3}, {"do": "wait", "s": 5.0},
			{"do": "quit"},
		]
		return
	cap_steps = [
		{"do": "wait", "s": 3.0}, {"shot": "01-title"},
		{"do": "scenic_country", "b": -1}, {"do": "wait", "s": 5.0}, {"shot": "01d-scenic-greece"},
		{"do": "scenic_next"}, {"do": "wait", "s": 6.0}, {"shot": "01e-scenic-rhodope"},
		{"do": "scenic_next"}, {"do": "wait", "s": 6.0}, {"shot": "01f-scenic-danube"},
		{"do": "scenic_next"}, {"do": "wait", "s": 6.0}, {"shot": "01g-scenic-carpathian"},
		{"do": "tutorial"}, {"until": "tut_prompt", "max": 12.0}, {"do": "wait", "s": 0.4}, {"shot": "01a-tutorial-hop"},
		{"until_tut": 4, "max": 40.0}, {"until": "tut_prompt", "max": 20.0}, {"do": "wait", "s": 0.4}, {"shot": "01b-tutorial-hover"},
		{"until_state": "tut_done", "max": 90.0}, {"do": "wait", "s": 0.6}, {"shot": "01c-tutorial-done"},
		{"do": "story", "ch": 0}, {"do": "wait", "s": 2.2}, {"shot": "02-chapter-card"},
		{"until": "jump", "max": 8.0}, {"do": "wait", "s": 0.25}, {"shot": "03-hop"},
		{"until": "slide", "max": 12.0}, {"do": "wait", "s": 0.12}, {"shot": "04-scoot"},
		{"until": "perfect", "max": 20.0}, {"do": "wait", "s": 0.05}, {"shot": "05-perfect"},
		{"do": "story", "ch": 1}, {"until": "hover", "max": 30.0}, {"do": "wait", "s": 0.3}, {"shot": "06-hover-rhodope"},
		{"until": "gust", "max": 30.0}, {"do": "wait", "s": 0.08}, {"shot": "07-gust"},
		{"until": "bloom", "max": 30.0}, {"do": "wait", "s": 0.12}, {"shot": "08-bloom-bounce"},
		{"do": "force_rescue"}, {"do": "wait", "s": 0.55}, {"shot": "09-rescue-incoming"},
		{"do": "wait", "s": 0.9}, {"shot": "10-rescue-jump"}, {"do": "wait", "s": 1.6}, {"shot": "11-rescue-thanks"},
		{"until_state": "recovery", "max": 10.0}, {"do": "wait", "s": 4.0}, {"shot": "12-recovery"},
		{"do": "story", "ch": 2}, {"until": "letter", "max": 40.0}, {"do": "wait", "s": 0.35}, {"shot": "13-letter-danube"},
		{"do": "force_junction"}, {"do": "wait", "s": 1.2}, {"shot": "14-junction"},
		{"do": "story", "ch": 3}, {"do": "wait", "s": 9.0}, {"shot": "15-carpathian"},
		{"do": "force_finale"}, {"do": "wait", "s": 7.5}, {"shot": "16-finale"},
		{"do": "endless"}, {"do": "wait", "s": 14.0}, {"shot": "17-endless"},
		{"do": "end_run"}, {"do": "wait", "s": 0.6}, {"shot": "18-results"},
		{"do": "story", "ch": 0}, {"do": "wait", "s": 5.0}, {"do": "die"}, {"do": "wait", "s": 2.2}, {"do": "die"}, {"do": "wait", "s": 2.2}, {"shot": "19-one-heart-left"},
		{"do": "die"}, {"do": "wait", "s": 2.4}, {"shot": "20-out-of-hearts"},
		{"do": "quit"},
	]

## Benchmark: 3 s warm-up then 15 s of autopilot in chapter 2 (the densest
## forest). Frame time, GDScript draw-generation time, draw calls, primitives.
func _bench_tick(dt: float) -> void:
	bench.t += dt
	var script_ms: float = Painter.cost_usec / 1000.0
	Painter.cost_usec = 0
	if not bench.has("tags"):
		bench.tags = {}
		bench.tags_tr = {}
	if bench.t >= 3.0:
		var tr_on: bool = bench.has("switched") and not world_view.tr_from.is_empty()
		for tg in Painter.costs:
			var dst: Dictionary = bench.tags_tr if tr_on else bench.tags
			if not dst.has(tg):
				dst[tg] = [0, 0, 0]
			dst[tg][0] += Painter.costs[tg]
			dst[tg][1] += 1
			dst[tg][2] = maxi(dst[tg][2], Painter.costs[tg])
	Painter.costs.clear()
	if bench.t < 3.0:
		return
	if bench.get("transition", false) and not bench.has("switched") and bench.t >= 5.0:
		bench.switched = bench.frames.size()
		set_biome(1)
	if not bench.has("main"):
		bench.main = []
		bench.render_cpu = []
	# 0.8.46: the whole frame's CPU split (process incl. draw generation, physics)
	bench.main.append(_main_ms)   # the previous frame's main logic (this one is still running)
	bench.render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
	if not bench.has("gpu"):
		bench.gpu = []
	bench.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	bench.frames.append(dt * 1000.0)
	bench.script.append(script_ms)
	bench.draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	bench.prims.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if bench.t >= 18.0:
		var res := {}
		for k in ["frames", "script", "draws", "prims", "gpu", "main", "render_cpu"]:
			var a: Array = bench[k].duplicate()
			a.sort()
			var sum := 0.0
			for v in a:
				sum += v
			res[k] = {"avg": snappedf(sum / a.size(), 0.01), "p95": snappedf(a[int(a.size() * 0.95)], 0.01)}
		res["n"] = bench.frames.size()
		# fps the way performance tests show it: average, 1% low, 0.1% low
		var fr: Array = bench.frames.duplicate()
		fr.sort()
		fr.reverse()
		var tot := 0.0
		for v in fr:
			tot += v
		var n1 := maxi(1, int(fr.size() * 0.01))
		var n01 := maxi(1, int(fr.size() * 0.001))
		var w1 := 0.0
		for i in n1:
			w1 += fr[i]
		res["fps_avg"] = snappedf(1000.0 / (tot / fr.size()), 0.1)
		# smoothness (0.8.46): how many frames took noticeably longer or
		# shorter than the typical frame (uneven frames are what reads as judder)
		var fmed: float = _median(bench.frames)
		var uneven := 0
		for v in bench.frames:
			if absf(float(v) - fmed) > fmed * 0.25:
				uneven += 1
		res["uneven_pct"] = snappedf(100.0 * uneven / maxf(bench.frames.size(), 1.0), 0.1)
		res["frame_median"] = snappedf(fmed, 0.01)
		res["cap"] = Engine.max_fps
		res["fps_1pct_low"] = snappedf(1000.0 / (w1 / n1), 0.1)
		res["fps_01pct_low"] = snappedf(1000.0 / fr[n01 - 1], 0.1)
		res["device"] = "%s / %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()]
		for nm in ["tags", "tags_tr"]:
			var out := {}
			for tg in bench[nm]:
				var v: Array = bench[nm][tg]
				out[tg] = [snappedf(v[0] / 1000.0 / maxf(v[1], 1.0), 0.01), snappedf(v[2] / 1000.0, 0.01)]
			res[nm] = out
		res["quality"] = str(get_meta("quality_name", "baseline"))
		if bench.get("transition", false):
			# worst frames around the switch: [frame ms, frame index from switch, draw ms, main logic ms]
			var worst: Array = []
			for i in bench.frames.size():
				worst.append([bench.frames[i], i - int(bench.get("switched", 0)), bench.script[i], bench.main[i]])
			worst.sort_custom(func(x, y): return x[0] > y[0])
			res["worst"] = worst.slice(0, 12)
			for k2 in ["script", "main"]:
				var mx := 0.0
				for v in bench[k2]:
					mx = maxf(mx, v)
				res[k2 + "_max"] = snappedf(mx, 0.01)
		var f := FileAccess.open(bench.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(res, "  "))
		f.close()
		print("bench: ", JSON.stringify(res))
		set_process(false)
		set_physics_process(false)
		get_tree().quit()

func _capture_tick(dt: float) -> void:
	if cap_i >= cap_steps.size():
		return
	var st: Dictionary = cap_steps[cap_i]
	cap_wait += dt
	if st.has("shot"):
		cap_i += 1
		cap_wait = 0.0
		_take_shot(st.shot)
		return
	if st.has("until"):
		if cap_events.has(st.until) or cap_wait > st.max:
			cap_events.clear()
			cap_i += 1
			cap_wait = 0.0
		return
	if st.has("until_tut"):
		if (tut != null and tut.lessons >= st.until_tut) or cap_wait > st.max:
			cap_events.clear()
			cap_i += 1
			cap_wait = 0.0
		return
	if st.has("until_loaded"):
		if _load_fade >= 0.0 or not loading or cap_wait > st.max:
			print("loading took %.2f s (capture timing, software renderer)" % _load_t)
			cap_i += 1
			cap_wait = 0.0
		return
	if st.has("until_state"):
		if state == st.until_state or cap_wait > st.max:
			cap_i += 1
			cap_wait = 0.0
		return
	match st.do:
		"poke_kind":
			# wait (up to 30 s) until one of these is on screen, then click its middle
			var found := false
			for list in [world_view._hits_air, world_view._hits_sea]:
				for h in list:
					var hr: Rect2 = h.rect
					if h.kind == st.kind and hr.position.x > 40.0 and hr.end.x < get_viewport_rect().size.x - 40.0:
						var ev := InputEventMouseButton.new()
						ev.button_index = MOUSE_BUTTON_LEFT
						ev.pressed = true
						ev.position = hr.get_center()
						ev.global_position = ev.position
						Input.parse_input_event(ev)
						found = true
						break
				if found:
					break
			if not found and cap_wait < 30.0:
				return
		"skip_t":
			state_t += st.s
		"tier":
			debug_tier = st.v
		"scene":
			hearts = 0
			_on_fail()
			_start_fail_scene()
			_scene = st.kind
			_end_run()
		"trip":
			_on_fail()
		"deck":
			save.data.settings.deck_hidden = st.hide
		"ui_scenic":
			menu_scenic()
		"scenic_country":
			save.data.settings.scenic_country = int(st.b)
			start_scenic()
		"clean":
			ui.show_none()
			card = {}
		"autopilot":
			autopilot = bool(st.on)
		"scenic_look":
			save.data.settings.scenic_country = int(st.b)
			save.data.settings.scenic_look = str(st.look)
			start_scenic()
		"scenic_set":
			save.data.settings.scenic_country = 2
			save.data.settings.scenic_look = "day"
			save.data.settings.scenic_sound = "world"
			start_scenic()
		"deck_tap":
			# press a deck button through the real input path (window coordinates)
			var sh = get_tree().current_scene
			if sh != null and sh.has_method("_zones"):
				var z: Dictionary = sh._zones()
				var pos: Vector2 = z.dpad + Vector2(0, -z.u * 0.9) if st.zn in ["jump", "up"] else (z.dpad + Vector2(0, z.u * 0.9) if st.zn == "down" else (sh._power_pos() if st.zn == "power" else (z.dpad + Vector2(z.u * 0.9 * (1.0 if st.zn == "right" else -1.0), 0) if st.zn in ["left", "right"] else z[st.zn])))
				# window pixels, as a real click arrives
				pos *= Vector2(get_window().size) / get_tree().root.get_visible_rect().size
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.position = pos
				ev.global_position = pos
				ev.pressed = st.down
				Input.parse_input_event(ev)
		"menu":
			go_title()
		"skip_menu":
			_menu_t = st.s
		"life":
			var kd: String = st.kind
			if kd == "music":
				save.data.wear.extra = 4
				apply_look()
			_life = {"kind": "write" if kd == "write_bad" else kd, "t": 0.0, "dur": 30.0, "said": false}
			_bubble = {}
			if kd == "write_bad":
				_life.said = true
				_life.bad = true
				_life.t = 2.6
				_say(BAD_TRIES[0], 3.2)
		"about":
			ui.show_about()
		"quickbench":
			start_quick_benchmark()
		"missions_page":
			ui.show_missions()
		"letters_give":
			# capture only (isolated save)
			for i in st.ix:
				Letters.add_found(save.data, Letters.LETTER_LIST[i].id)
		"letters_page":
			ui.show_letters(ui.show_title)
		"letter_open":
			ui.show_letter(st.i, ui.show_title)
		"stamp_demo":
			# capture only (isolated save): a few stamps so the book shows its pages
			for j in [0, 1, 2, 6, 7, 12, 18, 19, 20, 21, 22, 23]:
				missions.data().book[j] = 1
		"maint_lab":
			start_lab(st.kind, st.task)
		"maint_bot":
			maint.bot = st.v
		"maint_report":
			print("maint: state=%s phase='%s' hearts=%d dead=%s frozen=%s x=%.0f" % [state, maint.phase, hearts, sim.dead, sim.frozen, sim.x])
		"gallery":
			# lay out a row of obstacles ahead of a frozen Kavi
			var rng := RandomNumberGenerator.new()
			rng.seed = 77 + int(st.part)
			var row: Array = [[HURDLE, HURDLE, HURDLE, BEAM], [CART, TOWER, GATE, BLOOM], [GATE, GATE, GATE, GATE], [BEAM]][int(st.part)]
			ui.show_none()
			card = {}
			sim.frozen = true
			track.obs.clear()
			var gx: float = sim.x + 260.0
			for ty in row:
				var o: Dictionary = Track.make(ty, gx, 600.0, rng)
				if int(st.part) == 2 and ty == GATE:
					# door review (0.8.46): closed, swinging, edge-on, open flat
					# (open stays false so each one holds its pose for the shot)
					var gi: int = track.obs.size()
					o.open_t = [0.0, 0.17, 0.275, 0.7][gi]
				track.obs.append(o)
				gx += Track.obstacle_extent(o) + (150.0 if int(st.part) == 2 else 200.0)
		"sky_test":
			# 0.8.44.2: a click on something in the sky reacts mid-run
			var hits: Array = world_view._hits_air + world_view._hits_sea
			var sc0: float = score
			var kind := ""
			if not hits.is_empty():
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = true
				ev.position = (hits[0].rect as Rect2).get_center()
				kind = hits[0].kind
				_input(ev)
			print("sky test: state=%s targets=%d poked=%s score_bonus=%.0f" % [state, hits.size(), kind, score - sc0])
		"maint_pause_test":
			# pause in the middle of a panel, resume, restart: no stuck state
			start_lab("relay", "power")
			for i in 400:
				sim.x += 8.0
				maint.check_run()
				if state == "maint":
					break
			maint.update(3.0)
			maint.update(1.0)
			toggle_pause()
			var paused_ok: bool = state == "paused"
			resume()
			var back_ok: bool = state == "maint" and maint.phase == "task"
			menu_retry()
			print("maint pause test: paused=%s resumed_into_task=%s after_restart state=%s phase='%s' stations=%d" % [paused_ok, back_ok, state, maint.phase, maint.stations.size()])
			# 0.8.44.2 owner bug: fly over a station mid-air; it must still catch Kavi
			go_title()
			start_lab("tower", "")
			var st0: Dictionary = maint.stations[0]
			var caught := false
			while sim.x < float(st0.x) + 400.0:
				sim.x += 24.0
				sim.y = -320.0
				sim.on_ground = false
				sim.hovering = true
				maint.check_run()
				if state == "maint":
					caught = true
					break
			for i in 30:
				maint.update(0.05)
			print("maint skip test: caught_midair=%s at_x=%.0f station_x=%.0f landed_y=%.0f grounded=%s world_rest=%s" % [caught, sim.x, float(st0.x), sim.y, sim.on_ground, _world_rest])
		"ui":
			ui.call(st.f)
		"page":
			ui._open_page(st.p)
		"custom_on":
			save.data.settings.custom = true
			_apply_settings()
			ui._open_page("graphics", false)
		"unfocus":
			get_viewport().gui_release_focus()
		"key":
			for pressed in [true, false]:
				var kev := InputEventKey.new()
				kev.keycode = st.k
				kev.physical_keycode = st.k
				kev.pressed = pressed
				Input.parse_input_event(kev)
		"steer":
			if not ((plane.size() > 0 and plane.state == "orbit") or cap_wait > 30.0):
				if plane.size() > 0 and plane.state == "fly" and fmod(cap_wait, 0.55) < dt:
					var away: Vector2 = (_plane_target() - plane.pos).normalized()
					_plane_push(plane.pos - away * 110.0)
				return
		"spam":
			if (plane.is_empty() or plane.state != "fly") and cap_wait < 15.0:
				return
			for k in 8:
				_plane_push(plane.pos + Vector2(0, -60))
		"quitmenu":
			ui.confirm_quit()
		"until":
			# wait for a moment in the run (height review), max 40 s
			var ok := false
			match str(st.what):
				"beam":
					ok = sim.sliding and sim._under_beam()
				"hurdle":
					ok = not sim.on_ground and sim.vy > -40.0 and sim.vy < 60.0
				_:
					# "near_cart" etc.: that obstacle is the next one, `d` px ahead
					if str(st.what).begins_with("near_"):
						var i: int = track.first_index_after(sim.x - 22.0)
						if i < track.obs.size():
							var o: Dictionary = track.obs[i]
							ok = Track.NAMES[o.t] == str(st.what).substr(5) and o.x - sim.x < float(st.get("d", 360.0))
			if not ok and cap_wait < 40.0:
				return
		"wait":
			if cap_wait >= st.s:
				cap_i += 1
				cap_wait = 0.0
			return
		"garage":
			ui.show_garage(st.cat)
		"kavi_zoom":
			garage_open = true
			ui.show_none()
		"limbs":
			save.data.settings.kavi_limbs2 = st.v
		"kpose":
			debug_pose = st.pose
			debug_speed = st.speed
			debug_expr = st.expr
		"settings":
			ui.show_settings()
		"confirm":
			ui.confirm_tutorial()
		"pause":
			toggle_pause()
		"resume":
			resume()
		"try":
			if "--allitems" in OS.get_cmdline_user_args():
				print("TRY ", st.cat, " ", st.i)
			apply_look(st.cat, st.i)
		"scenic":
			menu_scenic()
		"scenic_next":
			scenic_next = state_t
		"story":
			start_story(st.ch)
			card = {}
		"force_rescue":
			var o = Track.make(RESCUE, sim.x + sim.v * 0.6, sim.v, RandomNumberGenerator.new())
			track.obs.insert(track.first_index_after(sim.x), o)
			_start_rescue(o)
		"die":
			if state == "run":
				sim.dead = true
				_on_fail()
		"tutorial":
			start_tutorial()
			card = {}
		"endless":
			start_endless(false)
			card = {}
		"daily":
			start_endless(true)
			card = {}
		"novel_play":
			novel.auto_step = 0.6
			novel.shots = true
			novel.play(self, func(): pass, str(st.get("seq", "opening")))
		"focus_out":
			# act as a real player: the capture/autopilot guard is lifted for this one call
			var cd = capture_dir
			var ap = autopilot
			capture_dir = ""
			autopilot = false
			_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			capture_dir = cd
			autopilot = ap
			print("focus: after focus-out the state is %s" % state)
		"end_run":
			_end_run()
		"force_junction":
			_enter_junction()
		"force_finale":
			chapter = 3
			_enter_finale()
		"quit":
			print("capture: %d shots -> %s" % [cap_shots.size(), capture_dir])
			set_process(false)
			set_physics_process(false)
			get_tree().quit()
			return
	cap_events.clear()
	cap_i += 1
	cap_wait = 0.0

func _take_shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	# --window-shot: the whole window (portrait deck included), not just the game
	var img = (get_tree().root if "--window-shot" in _args() else get_viewport()).get_texture().get_image()
	var path = capture_dir.path_join(name + ".png")
	img.save_png(path)
	cap_shots.append(path)

func note_capture_event(e: String) -> void:
	if capture_dir != "":
		cap_events[e] = true

# ------------------------------------------------------------------ title plane mini-game
const PLANE_REACH := 240.0     # clicks closer than this push the plane
const PLANE_CRUISE := 150.0
const PLANE_HEAT_MAX := 6.0    # this many quick clicks and it stalls

func _plane_spawn(first := false) -> void:
	var sz := get_viewport_rect().size
	var pos: Vector2
	var vel: Vector2
	if first:
		pos = Vector2(sz.x * 0.47, sz.y * 0.12)
		vel = Vector2(-1, 0.35).normalized() * PLANE_CRUISE
	else:
		match randi() % 3:
			0:
				pos = Vector2(-40, randf_range(0.12, 0.5) * sz.y)
				vel = Vector2(1, randf_range(-0.2, 0.3)).normalized() * PLANE_CRUISE * 1.4
			1:
				pos = Vector2(sz.x * randf_range(0.1, 0.5), -40)
				vel = Vector2(randf_range(-0.4, 0.6), 1).normalized() * PLANE_CRUISE * 1.4
			_:
				pos = Vector2(sz.x * 0.56, randf_range(0.1, 0.3) * sz.y)
				vel = Vector2(-1, randf_range(-0.1, 0.3)).normalized() * PLANE_CRUISE * 1.4
	plane = {"pos": pos, "vel": vel, "ang": vel.angle(), "state": "fly", "t": 0.0, "heat": 0.0,
		"wander": vel.angle(), "orbit_a": 0.0, "spin": 0.0, "wait": 0.0}
	plane_trail.clear()

func _plane_target() -> Vector2:
	return _world_to_screen(Vector2(sim.x, sim.y - 125.0))

func _plane_push(click: Vector2) -> bool:
	if plane.is_empty() or plane.state != "fly" or garage_open or menu_dim:
		return false
	var hc := get_viewport().gui_get_hovered_control()
	if hc is BaseButton:
		return false
	var d: Vector2 = plane.pos - click
	var dist := d.length()
	if dist > PLANE_REACH:
		return false
	var dir := d.normalized() if dist > 1.0 else Vector2.UP
	var strength := lerpf(430.0, 170.0, dist / PLANE_REACH)
	plane.vel += dir * strength
	plane.heat += 1.0
	plane_hint = false
	plane_fx.append({"kind": "ring", "p": click, "t": 0.0, "life": 0.35})
	synth.play("hover", 1.3 + randf() * 0.3, -6.0)
	if plane.heat > PLANE_HEAT_MAX:
		plane.state = "stall"
		plane.spin = (1.0 if plane.vel.x >= 0.0 else -1.0) * 7.0
		var vs := get_viewport_rect().size
		_toast("Whoa, too many pushes!", Vector2(clampf(plane.pos.x, 230.0, vs.x - 230.0), clampf(plane.pos.y - 50.0, 60.0, vs.y - 60.0)), Color(1, 0.8, 0.6), 30)
		synth.play("dive", 0.8)
	return true

func _plane_update(dt: float) -> void:
	if plane.is_empty():
		if state_t > 1.4:
			_plane_spawn(true)
		return
	var sz := get_viewport_rect().size
	plane.t += dt
	plane.heat = maxf(plane.heat - dt * 1.3, 0.0)
	plane_happy_t = maxf(plane_happy_t - dt, 0.0)
	match plane.state:
		"fly":
			# gentle wandering cruise; pushes decay back into it
			plane.wander += sin(t * 0.7 + plane.t * 0.3) * dt * 0.9
			var c := Vector2(sz.x * 0.38, sz.y * 0.36)
			var p: Vector2 = plane.pos
			var edge := 0.0
			if p.x < 80 or p.x > sz.x * 0.58 or p.y < 70 or p.y > sz.y * 0.72:
				edge = 1.0
			var wish := Vector2.from_angle(plane.wander)
			if edge > 0.0:
				wish = wish.lerp((c - p).normalized(), 0.08).normalized()
				plane.wander = lerp_angle(plane.wander, (c - p).angle(), dt * 1.5)
			plane.vel = plane.vel.lerp(wish * PLANE_CRUISE, 1.0 - exp(-dt * 0.9))
			plane.vel.y += sin(t * 2.3 + plane.t) * 18.0 * dt
			plane.pos += plane.vel * dt
			# soft walls
			if plane.pos.x < 20.0 or plane.pos.x > sz.x - 20.0:
				plane.vel.x *= -0.6
				plane.pos.x = clampf(plane.pos.x, 20.0, sz.x - 20.0)
			if plane.pos.y < 20.0 or plane.pos.y > sz.y * 0.8:
				plane.vel.y *= -0.6
				plane.pos.y = clampf(plane.pos.y, 20.0, sz.y * 0.8)
			plane.ang = lerp_angle(plane.ang, plane.vel.angle(), 1.0 - exp(-dt * 8.0))
			# the paper plane bumps into balloons and birds on its way
			var bump: String = world_view.poke(plane.pos, true)
			if bump != "":
				_sky_react(bump, plane.pos, true)
			# delivered: it reached Kavi
			var tg := _plane_target()
			if plane.pos.distance_to(tg) < 95.0:
				plane.state = "orbit"
				plane.t = 0.0
				plane.orbit_a = (plane.pos - tg).angle()
				plane_delivered += 1
				plane_hint = false
				plane_happy_t = 3.0
				synth.play("letter")
				synth.play("bell", 1.5, -4.0)
				_toast("Letter delivered!", tg + Vector2(0, -110), Color(1, 0.9, 0.6), 38)
				for i in 18:
					var a := TAU * i / 18.0
					plane_fx.append({"kind": "spark", "p": tg, "v": Vector2.from_angle(a) * randf_range(120, 260), "t": 0.0, "life": 0.8})
		"orbit":
			var tg2 := _plane_target()
			plane.orbit_a += dt * 2.8
			var r := Vector2(105.0, 60.0)
			var np := tg2 + Vector2(cos(plane.orbit_a) * r.x, sin(plane.orbit_a) * r.y)
			plane.vel = (np - plane.pos) / maxf(dt, 0.001)
			plane.pos = np
			plane.ang = lerp_angle(plane.ang, plane.vel.angle(), 1.0 - exp(-dt * 12.0))
			if plane.t > 7.0:
				plane.state = "leave"
				plane.vel = Vector2(260, -380)
		"leave":
			plane.vel = plane.vel * (1.0 + dt * 0.5)
			plane.pos += plane.vel * dt
			plane.ang = lerp_angle(plane.ang, plane.vel.angle(), 1.0 - exp(-dt * 6.0))
			if plane.pos.y < -60 or plane.pos.x > sz.x + 60:
				plane.state = "gone"
				plane.wait = 1.0
		"stall":
			plane.vel.y += 900.0 * dt
			plane.vel.x *= 1.0 - dt * 0.6
			plane.pos += plane.vel * dt
			plane.ang += plane.spin * dt
			if randf() < dt * 14.0:
				plane_fx.append({"kind": "puff", "p": plane.pos, "v": Vector2(randf_range(-20, 20), -30), "t": 0.0, "life": 0.7})
			if plane.pos.y > sz.y + 60:
				plane.state = "gone"
				plane.wait = 1.5
		"gone":
			plane.wait -= dt
			if plane.wait <= 0.0:
				_plane_spawn()
	if plane.state in ["fly", "orbit", "leave"]:
		plane_trail.push_front(plane.pos)
		if plane_trail.size() > 14:
			plane_trail.pop_back()
	elif plane_trail.size() > 0:
		plane_trail.pop_back()
	for f in plane_fx:
		f.t += dt
		if f.has("v"):
			f.p += f.v * dt
			f.v *= 1.0 - dt * 2.5
	plane_fx = plane_fx.filter(func(f): return f.t < f.life)

func _draw_plane_game(ci: Node2D) -> void:
	if plane.is_empty():
		return
	var cream: Color = Color(1.0, 0.96, 0.90) if int(save.data.wear.letter) == 0 else track_view.letter_col
	var appear := clampf(state_t / 1.5, 0.0, 1.0)
	for i in plane_trail.size():
		if i % 2 == 1:
			continue
		ci.draw_circle(plane_trail[i], 2.6, Color(cream, appear * 0.5 * (1.0 - float(i) / plane_trail.size())))
	for f in plane_fx:
		var k: float = f.t / f.life
		match f.kind:
			"ring":
				ci.draw_arc(f.p, 18.0 + 40.0 * k, 0.0, TAU, 32, Color(1, 0.92, 0.75, 0.6 * (1.0 - k)), 3.0, true)
			"spark":
				ci.draw_circle(f.p, 4.0 * (1.0 - k) + 1.0, Color(1.0, 0.85 - 0.3 * k, 0.5, 1.0 - k))
			"puff":
				ci.draw_circle(f.p, 6.0 + 14.0 * k, Color(0.85, 0.85, 0.9, 0.35 * (1.0 - k)))
	if plane.state == "gone":
		return
	var q0: Vector2 = plane.pos
	var dir := Vector2.from_angle(plane.ang)
	var nrm := dir.orthogonal()
	var L := 26.0
	# warning wobble when the plane is getting overheated by clicks
	var heat_k := clampf((plane.heat - 3.0) / (PLANE_HEAT_MAX - 3.0), 0.0, 1.0) if plane.state == "fly" else 0.0
	if heat_k > 0.0:
		q0 += Vector2(sin(t * 40.0), cos(t * 37.0)) * 3.0 * heat_k
	var body := cream.lerp(Color(1.0, 0.62, 0.5), heat_k * 0.6)
	ci.draw_colored_polygon(PackedVector2Array([q0 + dir * L + Vector2(0, 5), q0 - dir * L * 0.6 + nrm * L * 0.55 + Vector2(0, 5), q0 - dir * L * 0.3 + Vector2(0, 5)]), Color(0, 0, 0, 0.18 * appear))
	ci.draw_colored_polygon(PackedVector2Array([q0 + dir * L, q0 - dir * L * 0.6 + nrm * L * 0.55, q0 - dir * L * 0.3]), Color(body, appear))
	ci.draw_colored_polygon(PackedVector2Array([q0 + dir * L, q0 - dir * L * 0.3, q0 - dir * L * 0.6 - nrm * L * 0.35]), Color(body.darkened(0.18), appear))
	ci.draw_polyline(PackedVector2Array([q0 + dir * L, q0 - dir * L * 0.6 + nrm * L * 0.55, q0 - dir * L * 0.3, q0 - dir * L * 0.6 - nrm * L * 0.35, q0 + dir * L]), Color(0.03, 0.04, 0.09, 0.55 * appear), 1.6, true)
	# first-time hint
	if plane_hint and plane.state == "fly" and state_t > 2.5:
		var ha := clampf((state_t - 2.5) / 0.6, 0.0, 1.0) * (0.75 + 0.25 * sin(t * 3.0))
		var hsz := get_viewport_rect().size
		var hu := ui_scale()   # bigger on the handheld's tall screen (0.8.46)
		var tip := "Tip: tap near the paper plane to steer it to %s" if OS.has_feature("mobile") or get_meta("deck_active", false) \
			else "Tip: click near the paper plane to steer it to %s"
		# 0.8.46 languages: a long tip shrinks to fit the left of the screen
		var tip_s: String = tr(tip) % HERO
		var tip_fs := int(26 * hu)
		var tip_w := font.get_string_size(tip_s, HORIZONTAL_ALIGNMENT_LEFT, -1, tip_fs).x
		var tip_room := hsz.x * 0.29 * 2.0 - 140.0
		if tip_w > tip_room:
			tip_fs = maxi(int(tip_fs * tip_room / tip_w), 12)
		_text(ci, tip_s, Vector2(hsz.x * 0.29, hsz.y * 0.25 + 120.0 * hu), tip_fs, Color(1, 0.95, 0.85, ha * appear), HORIZONTAL_ALIGNMENT_CENTER, int(6 * hu))
	_draw_title_poem(ci)
	if plane_delivered > 0:
		var sz := get_viewport_rect().size
		var du := ui_scale()
		_text(ci, "Letters delivered: %d" % plane_delivered, Vector2(sz.x * 0.29, sz.y * 0.25 + 120.0 * du), int(26 * du), Color(1, 0.9, 0.7, 0.85), HORIZONTAL_ALIGNMENT_CENTER, int(6 * du))

## Route choice keys: Up = wild, Down = scenic. Once the easy option shows,
## any key, click or tap (except on the wild route or the pause button) picks it.
func _junction_input(event: InputEvent) -> bool:
	var d := _key_dir(event)
	if d < 0:
		choose_route("wild")
		return true
	if d > 0:
		choose_route("scenic")
		return true
	if not junction_easy:
		return false
	var press := false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode != KEY_ESCAPE:
		press = true
	elif event is InputEventJoypadButton and event.pressed and event.button_index != JOY_BUTTON_START:
		press = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if pause_hit(event.position):
			return false
		var hc := get_viewport().gui_get_hovered_control()
		if hc != null and is_instance_valid(ui.junction_wild) and (hc == ui.junction_wild):
			return false
		press = true
	if press:
		choose_route("scenic")
	return press

## Last seconds of the route choice: the screen edges throb red with each tick.
func _draw_junction_pressure(ci: Node2D, sz: Vector2) -> void:
	var rem := JUNCTION_TIME - junction_t
	var urgent := clampf((3.5 - rem) / 3.5, 0.0, 1.0)
	if urgent <= 0.0 or save.data.settings.reduced_motion:
		return
	var beat := exp(-(1.0 - fmod(maxf(rem, 0.0), 1.0)) * 5.0)
	var a := urgent * (0.18 + 0.32 * beat)
	var red := Color(0.85, 0.08, 0.06)
	var e := 150.0 + 60.0 * beat
	var c0 := Color(red, a)
	var c1 := Color(red, 0.0)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, e), Vector2(0, e)]), PackedColorArray([c0, c0, c1, c1]))
	ci.draw_polygon(PackedVector2Array([Vector2(0, sz.y - e), Vector2(sz.x, sz.y - e), Vector2(sz.x, sz.y), Vector2(0, sz.y)]), PackedColorArray([c1, c1, c0, c0]))
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(e, 0), Vector2(e, sz.y), Vector2(0, sz.y)]), PackedColorArray([c0, c1, c1, c0]))
	ci.draw_polygon(PackedVector2Array([Vector2(sz.x - e, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(sz.x - e, sz.y)]), PackedColorArray([c1, c0, c0, c1]))

# ------------------------------------------------------------------ sky toys + cursor (0.8.13)
func _sky_poke(pos: Vector2) -> bool:
	var kind: String = world_view.poke(pos)
	if kind == "":
		return false
	_sky_react(kind, pos, false)
	return true

var _sky_bonus_t := -99.0

## Sounds and a little speech pop for each thing in the sky or on the sea.
func _sky_react(kind: String, pos: Vector2, quiet: bool) -> void:
	var vol := -8.0 if quiet else 0.0
	if state == "run" and not quiet and t - _sky_bonus_t > 4.0:
		_sky_bonus_t = t     # a little bonus, not a farm: once every 4 s
		score += 50.0
		_toast("+50", pos + Vector2(0, 30), Color(1.0, 0.9, 0.55), 30)
	match kind:
		"balloon":
			synth.play("mote", 0.9 + randf() * 0.2, vol)
			if not quiet:
				_toast(["Hello!", "Hi there!", "Wheee", "Ahoy!"][randi() % 4], pos + Vector2(0, -70), Color(1, 0.9, 0.95), 28)
		"balloon_rocket":
			synth.play("whoosh", 0.9, vol)
			synth.play("jump", 0.7, vol)
			_toast("Wheeeee!", pos + Vector2(0, -80), Color(1, 0.85, 0.6), 36)
		"plane":
			synth.play("letter", 0.8, vol)
			_toast("Sending love!", pos + Vector2(0, 60), Color(1, 0.75, 0.85), 26)
		"ship":
			synth.play("toot", 1.0, vol)
			if not quiet:
				_toast("Toot toot!", pos + Vector2(0, -60), Color(0.85, 0.95, 1.0), 28)
		"birds":
			for k in 3:
				synth.play("tweet", 0.9 + k * 0.15 + randf() * 0.1, vol - 3.0)
			if not quiet:
				_toast("Tweet!", pos + Vector2(0, -50), Color(1, 1, 0.9), 26)

var _cursor_hand := false

## 0.8.34: the owner found the old 48 px pointer annoying and asked for a soft,
## cute one that isn't huge: a 32 px rounded arrow and mitten hand
## (tools/art/make_cursor_soft.py), on by default. Settings > Controls >
## Mouse pointer > Normal gives the computer's own pointer.
var _cursor_kind := ""

func _setup_cursor() -> void:
	if OS.has_feature("mobile"):
		return
	var want := str(save.data.settings.get("pointer", "kavi"))
	if want == _cursor_kind:
		return
	_cursor_kind = want
	if want != "kavi":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
		return
	var arrow: Texture2D = load("res://assets/cursor/arrow.png")
	var point: Texture2D = load("res://assets/cursor/point.png")
	if arrow != null:
		Input.set_custom_mouse_cursor(arrow, Input.CURSOR_ARROW, Vector2(3, 2))
	if point != null:
		Input.set_custom_mouse_cursor(point, Input.CURSOR_POINTING_HAND, Vector2(11, 1))

## Over something clickable in the scene (sky toys, the paper plane) the
## cursor shows the glowing pointer, like it does over menu items.
var _cursor_hand_seen := 0

func _update_cursor_hover() -> void:
	if loading:
		return
	var want := false
	if state in ["title", "scenic"] and not (garage_open or menu_dim):
		var m := get_viewport().get_mouse_position()
		if world_view.hover_hit(m):
			want = true
		# a bigger radius to leave than to enter, so a moving plane can't
		# flip the pointer back and forth
		elif state == "title" and not plane.is_empty() and plane.state == "fly" and m.distance_to(plane.pos) < (95.0 if _cursor_hand else 70.0):
			want = true
	# 0.8.43 (owner's screencast): the pointer flickered between the arrow and
	# the hand near moving sky toys. The hand shows at once, but only goes
	# back to the arrow after the pointer has been away for 0.25 s.
	var now := Time.get_ticks_msec()
	if want:
		_cursor_hand_seen = now
	elif _cursor_hand and now - _cursor_hand_seen < 250:
		want = true
	if want != _cursor_hand:
		_cursor_hand = want
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if want else Input.CURSOR_ARROW)


## A line from Kavi's notebook fades in under the logo, a new one every 12 s.
## Title quotes (0.8.16): Kavi's own lines mixed with public-domain love
## poetry (all authors died long ago; every line was checked against
## Wikisource). A shuffle bag: each line shows once before any repeats, and a
## fresh shuffle on every visit to the title. "/" splits a line in two.
const LOVE_LINES := [
	["Shall I compare thee to a summer's day? / Thou art more lovely and more temperate.", "William Shakespeare"],
	["So long as men can breathe or eyes can see, / So long lives this, and this gives life to thee.", "William Shakespeare"],
	["My bounty is as boundless as the sea, / My love as deep.", "William Shakespeare, Romeo and Juliet"],
	["How do I love thee? Let me count the ways.", "Elizabeth Barrett Browning"],
	["O my Luve's like a red, red rose / That's newly sprung in June.", "Robert Burns"],
	["And I will love thee still, my dear, / Till a' the seas gang dry.", "Robert Burns"],
	["My heart is like a singing bird.", "Christina Rossetti"],
	["She walks in beauty, like the night / Of cloudless climes and starry skies.", "Lord Byron"],
	["Grow old along with me! / The best is yet to be.", "Robert Browning"],
	["Tread softly because you tread on my dreams.", "W. B. Yeats"],
	["And the sunlight clasps the earth, / And the moonbeams kiss the sea.", "Percy Bysshe Shelley"],
	["Life has loveliness to sell.", "Sara Teasdale"],
	["\"Hope\" is the thing with feathers / That perches in the soul.", "Emily Dickinson"],
	["Come live with me and be my love.", "Christopher Marlowe"],
	["Forever is composed of Nows.", "Emily Dickinson"],
	["That Love is all there is / Is all we know of Love.", "Emily Dickinson"],
	["If you shed tears when you miss the sun, / you also miss the stars.", "Rabindranath Tagore"],
	["Let life be beautiful like summer flowers / and death like autumn leaves.", "Rabindranath Tagore"],
	["The butterfly counts not months but moments, / and has time enough.", "Rabindranath Tagore"],
	["Whatever our souls are made of, / his and mine are the same.", "Emily Bront\u00eb, Wuthering Heights"],
	["A thing of beauty is a joy for ever.", "John Keats"],
	["The course of true love never did run smooth.", "William Shakespeare"],
	["Love looks not with the eyes, but with the mind.", "William Shakespeare"],
	["Doubt thou the stars are fire... / But never doubt I love.", "William Shakespeare, Hamlet"],
]

var _quote_bag: Array = []
var _quote_cur := -1
var _quote_slot := -1

func _next_quote() -> int:
	if _quote_bag.is_empty():
		var n := POEMS.size() + LOVE_LINES.size()
		for i in n:
			_quote_bag.append(i)
		_quote_bag.shuffle()
		if _quote_bag[0] == _quote_cur and n > 1:
			_quote_bag.append(_quote_bag.pop_front())
	return _quote_bag.pop_front()

## Called when the title opens: start somewhere random.
func reset_title_quotes() -> void:
	_quote_bag.clear()
	_quote_slot = -1

## A quote fades in under the logo; a new random one every 30 s and on every
## return to the title (owner: 12 s was too fast to read).
func _draw_title_poem(ci: Node2D) -> void:
	if state_t < 3.0:
		return
	var sz := get_viewport_rect().size
	var k: float = (state_t - 3.0) / 30.0
	var slot := int(k)
	if slot != _quote_slot or _quote_cur < 0:
		_quote_slot = slot
		_quote_cur = _next_quote()
	var text: String
	var by: String
	if _quote_cur < POEMS.size():
		text = POEMS[_quote_cur]
		by = "from Kavi's notebook"
	else:
		var q: Array = LOVE_LINES[_quote_cur - POEMS.size()]
		text = q[0]
		by = "\u2014 " + q[1]
	var f := fmod(k, 1.0)
	var a := clampf(f / 0.1, 0.0, 1.0) * clampf((1.0 - f) / 0.12, 0.0, 1.0)
	var u := ui_scale()   # bigger on the handheld's tall screen (0.8.46)
	var y := sz.y * 0.25 + 178.0 * u
	var cx := sz.x * 0.29
	var col := Color(1.0, 0.93, 0.85, 0.85 * a)
	var parts := text.split(" / ")
	for i in parts.size():
		var s0: String = parts[i]
		if i == 0:
			s0 = "\u201c" + s0
		if i == parts.size() - 1:
			s0 += "\u201d"
		_text(ci, s0, Vector2(cx, y + i * 31.0 * u), int(25 * u), col, HORIZONTAL_ALIGNMENT_CENTER, int(6 * u))
	_text(ci, by, Vector2(cx, y + parts.size() * 31.0 * u), int(19 * u), Color(pal.rim.lerp(Color(1, 1, 1), 0.4), 0.7 * a), HORIZONTAL_ALIGNMENT_CENTER, int(4 * u))

# ------------------------------------------------------------------ studio intro + loading (0.8.21)
## The game opens on the BADCOOL INTERACTIVE ident (owner's 5 s video). Behind
## it the game gets ready: music loads on background threads and the text
## sizes finish warming up. The menus and countries draw once before playback.
## If loading continues after the video, the logo breathes above a slim silver
## loading bar. On first launch, Auto samples the scene during the reveal.
const INTRO_VIDEO := "res://assets/intro/badcool_ident.ogv"
const INTRO_LEN := 5.0
var loading := false
var _after_load := ""
var _load_layer: CanvasLayer
var _load_root: Control
var _intro_video: VideoStreamPlayer
var _intro_hold: TextureRect
var _intro_glow: TextureRect
var _load_bar: Control
var _load_steps: Array = []
var _load_i := 0
var _load_t := 0.0
var _load_fade := -1.0
var _load_progress := 0.0
var _intro_done := false     # the video has finished (or was skipped)
var _video_started := false
## 0.8.41: the boot sound is its own track (Modern: the new BADCOOL sound
## logo; OG: the video's original sound), played in sync with the silent video.
var _ident_audio: AudioStreamPlayer
## Browsers only allow sound after the player clicks or taps once, so the web
## build waits on "Click or tap to start" before the boot video.
var _web_gate := false
var _web_gate_label: Control   # 0.8.47: the Play button (GateButton)
var _gate_art: TextureRect
var _portal_intro := OS.has_feature("portal")
var _video_t0 := 0.0
var _intro_skip := false
var _hold_t := 0.0           # time spent breathing after the video
var _est_gpu: Array = []
var _est_dt: Array = []
var _slow_load := 0.0        # capture testing: pretend loading takes this long
var _clean_quit_frames := -1   # test: quit through the real clean path after N frames
var _game_audio_bus := -1
var _audio_in_t := 99.0      # < 0: game muted under the intro; 0..2.5: fading in
var _intro_cursor_hidden := false
var _pre_intro_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _intro_log := {"frames": [], "steps": []}   # debug builds save this to user://intro_timing.json

## After the intro the whole game's sound rises over 2.5 s with a soft curve,
## instead of starting at full volume all at once (owner, 0.8.22).
func _update_audio_in(dt: float) -> void:
	if _audio_in_t < 0.0 or _audio_in_t > 2.5:
		return
	_audio_in_t += dt
	_apply_intro_audio_gain()

## Slim silver-platinum bar with a soft moving sheen.
## 0.8.47: the web start screen's Play button, drawn over the key art. The
## whole screen is clickable; the button just says where. Landscape: under the
## KAVI title (right third of the art); portrait: under the art, which fits the width there.
class GateButton extends Control:
	var t := 0.0
	var text := "PLAY"
	var font: Font
	func _draw() -> void:
		var tall := size.y > size.x
		var h := clampf(minf(size.y * 0.12, size.x * 0.2), 54.0, 150.0)
		var w := h * 3.3
		var c := Vector2(size.x * 0.735, size.y * 0.655)
		if tall:   # the art is fitted to the width there: the button sits under it
			c = Vector2(size.x * 0.5, minf(size.y * 0.5 + size.x * 9.0 / 32.0 + h * 0.95, size.y - h * 0.8))
		var k := 1.0 + 0.035 * sin(t * 3.2)
		var r := Rect2(c - Vector2(w, h) * 0.5 * k, Vector2(w, h) * k)
		var rad := r.size.y * 0.5
		# soft glow and drop shadow
		for i in 4:
			var g := r.grow(6.0 + i * 7.0)
			draw_colored_polygon(Art.rrect(g, rad + 6.0 + i * 7.0), Color(1.0, 0.55, 0.25, 0.07 * (0.75 + 0.25 * sin(t * 3.2))))
		draw_colored_polygon(Art.rrect(Rect2(r.position + Vector2(0, h * 0.08), r.size), rad), Color(0.25, 0.08, 0.05, 0.55))
		# the pill: warm orange, lighter on top
		var pts := Art.rrect(r, rad)
		var cols := PackedColorArray()
		for p in pts:
			var v := clampf((p.y - r.position.y) / r.size.y, 0.0, 1.0)
			cols.append(Color(1.0, 0.70, 0.42).lerp(Color(0.93, 0.42, 0.20), v))
		draw_polygon(pts, cols)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 0.95, 0.85, 0.85), maxf(2.0, h * 0.03), true)
		# a play triangle and the word
		var fs := int(h * 0.46)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if font != null else fs * 2.5
		var tri := h * 0.30
		var x0 := c.x - (tri + h * 0.16 + tw) * 0.5
		var cy := c.y
		draw_colored_polygon(PackedVector2Array([Vector2(x0, cy - tri * 0.55), Vector2(x0 + tri, cy), Vector2(x0, cy + tri * 0.55)]), Color(1, 0.99, 0.95))
		if font != null:
			var asc := font.get_ascent(fs) - font.get_descent(fs)
			draw_string_outline(font, Vector2(x0 + tri + h * 0.16, cy + asc * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, int(h * 0.04)), Color(0.55, 0.18, 0.08, 0.6))
			draw_string(font, Vector2(x0 + tri + h * 0.16, cy + asc * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.99, 0.95))

class SilverBar extends Control:
	var k := 0.0
	var alpha := 0.0
	func _draw() -> void:
		if alpha <= 0.01:
			return
		var w := minf(size.x * 0.28, 520.0)
		var r := Rect2(Vector2((size.x - w) * 0.5, size.y * 0.88), Vector2(w, 4))
		draw_colored_polygon(Art.rrect(r, 2.0), Color(1, 1, 1, 0.10 * alpha))
		var fw := maxf(r.size.x * k, 4.0)
		var f := Rect2(r.position, Vector2(fw, r.size.y))
		var pts := Art.rrect(f, 2.0)
		var cols := PackedColorArray()
		var sheen := fmod(Time.get_ticks_msec() * 0.0004, 1.4) - 0.2
		for p in pts:
			var u := clampf((p.x - r.position.x) / r.size.x, 0.0, 1.0)
			var base := Color(0.62, 0.65, 0.70).lerp(Color(0.86, 0.88, 0.91), u)
			var sh := exp(-pow((u - sheen) / 0.08, 2.0))
			cols.append(Color(base.lerp(Color(1, 1, 1), sh * 0.8), alpha))
		draw_polygon(pts, cols)

func _intro_fit(c: Control) -> void:
	# keep the 16:9 video/picture centred on any screen shape (black around it)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if c is TextureRect:
		(c as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		(c as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

func _restore_intro_cursor() -> void:
	if _intro_cursor_hidden:
		Input.mouse_mode = _pre_intro_mouse_mode
		_intro_cursor_hidden = false

func _start_loading() -> void:
	loading = true
	_pre_intro_mouse_mode = Input.mouse_mode
	_intro_cursor_hidden = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clean-quit-after="):
			_clean_quit_frames = int(a.substr(19))
		if a.begins_with("--slow-load="):
			_slow_load = float(a.substr(12))
	# game sound stays silent under the intro, then rises gently (see _update_audio_in)
	_audio_in_t = -1.0
	_apply_intro_audio_gain()
	_load_layer = CanvasLayer.new()
	_load_layer.layer = 128
	add_child(_load_layer)
	_load_root = Control.new()
	_load_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_load_layer.add_child(_load_root)
	_load_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# the held last frame and its glow (shown only if loading outlasts the video)
	_intro_hold = TextureRect.new()
	_intro_hold.texture = load("res://assets/intro/badcool_last.png")
	_intro_hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_hold.visible = false
	_load_root.add_child(_intro_hold)
	_intro_fit(_intro_hold)
	_intro_glow = TextureRect.new()
	_intro_glow.texture = load("res://assets/intro/badcool_glow.png")
	_intro_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_intro_glow.material = add
	_intro_glow.visible = false
	_load_root.add_child(_intro_glow)
	_intro_fit(_intro_glow)
	# the video itself, letterboxed to 16:9
	# 0.8.47: portals skip the studio ident (they show their own preroll); the
	# key art with a Play button is the first and only screen before the game
	var stream: VideoStream = load(INTRO_VIDEO) if ResourceLoader.exists(INTRO_VIDEO) and not _portal_intro else null
	if stream != null:
		_intro_video = VideoStreamPlayer.new()
		_intro_video.stream = stream
		_intro_video.bus = &"Master"
		_intro_video.expand = true
		_intro_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_load_root.add_child(_intro_video)
		_layout_intro_video()
		get_viewport().size_changed.connect(_layout_intro_video)
		_intro_video.finished.connect(func(): _intro_done = true)
		# 0.8.23: the video starts once the heavy warm-up steps are done (a few
		# black frames first), so it plays smoothly from its very first frame
	else:
		_intro_done = true
	if OS.has_feature("web") and capture_dir == "":
		_web_gate = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# 0.8.47: the key art (the same picture as the browser's loading screen)
		# with a big Play button, instead of black with grey text
		_gate_art = TextureRect.new()
		_gate_art.texture = load("res://assets/splash.png")
		_gate_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gate_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_gate_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_load_root.add_child(_gate_art)
		_gate_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_web_gate_label = GateButton.new()
		_web_gate_label.font = font
		_web_gate_label.text = tr("PLAY")
		_web_gate_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_load_root.add_child(_web_gate_label)
		_web_gate_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_bar = SilverBar.new()
	_load_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_root.add_child(_load_bar)
	_load_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sample := {"new_best": false, "score": 1234, "dist": 560, "perfects": 12, "tier": 3, "best": 4321, "stamps": 120, "sparks": 1, "banked": 120}
	_load_steps = [
		func(): synth.preload_all(),
		func(): ui.show_junction(true),
		func(): ui.show_pause(),
		func(): ui.show_results(sample),
		func(): ui.show_story_over(1),
		func(): ui.show_settings(false),
		func(): ui.show_garage("suit", false),
		func(): ui.show_garage("scarf", false),
		func(): set_biome(1, true),
		func(): set_biome(2, true),
		func(): set_biome(3, true),
		func(): set_biome(0, true),
		func(): ui.show_title(),
	]
	_load_i = 0
	_load_t = 0.0

var _hidden_world: Array = []

func _world_hidden(on: bool) -> void:
	if on and _hidden_world.is_empty():
		for n in [world_view, track_view, kite, fx, cast_base, cast_add, fg]:
			if n.visible:
				n.visible = false
				_hidden_world.append(n)
	elif not on and not _hidden_world.is_empty():
		for n in _hidden_world:
			n.visible = true
		_hidden_world.clear()

func _layout_intro_video() -> void:
	if not is_instance_valid(_intro_video):
		return
	var sz := get_viewport_rect().size
	var w := minf(sz.x, sz.y * 16.0 / 9.0)
	var h := w * 9.0 / 16.0
	_intro_video.position = (sz - Vector2(w, h)) * 0.5
	_intro_video.size = Vector2(w, h)

func _load_ready() -> bool:
	var music_ok: bool = synth.preload_done() or _load_t > 6.0
	return _load_i >= _load_steps.size() and _glyph_i >= GLYPH_COMBOS.size() and music_ok and _load_t >= _slow_load

## One loading step per frame (so each screen/country is really drawn once).
func _update_loading(dt: float) -> void:
	_load_t += dt
	if _load_fade >= 0.0:
		if _load_fade >= 0.12 and _needs_intro_graphics_estimate():
			_est_dt.append(dt)
			_est_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		# shine-out: the still logo grows a touch while a soft glow swells and
		# fades, and the whole intro (logo, glow, black) fades as ONE piece
		_load_fade += dt
		var f := clampf(_load_fade / 0.8, 0.0, 1.0)
		var e := f * f * (3.0 - 2.0 * f)
		_load_root.modulate.a = 1.0 - e
		var sc := 1.0 + 0.05 * e
		for c in [_intro_hold, _intro_glow]:
			c.pivot_offset = c.size * 0.5
			c.scale = Vector2(sc, sc)
		_intro_glow.modulate.a = 0.45 * sin(f * PI)
		var a := 1.0 - e
		if a <= 0.0:
			_estimate_quality()
			_load_layer.queue_free()
			_load_layer = null
			_msaa_after_intro.call_deferred()
			_intro_video = null
			loading = false
			_restore_intro_cursor()
		return
	if _load_i >= _load_steps.size() and is_instance_valid(_intro_video) and not _intro_video.is_playing() and not _intro_done and not _video_started and not _web_gate:
		_video_started = true
		_video_t0 = _load_t
		_intro_video.play()
		var og: bool = str(save.data.settings.get("sound_style", "modern")) == "og"
		var snd_path := "res://assets/intro/ident_og.ogg" if og else "res://assets/intro/ident_modern.ogg"
		if ResourceLoader.exists(snd_path):
			_ident_audio = AudioStreamPlayer.new()
			_ident_audio.bus = &"Master"
			_ident_audio.stream = load(snd_path)
			add_child(_ident_audio)
			_ident_audio.play()
	if _web_gate and is_instance_valid(_web_gate_label):
		(_web_gate_label as GateButton).t = _load_t
		_web_gate_label.queue_redraw()
	if is_instance_valid(_gate_art):
		# wide screens: the art fills them; tall ones: the whole art (with the
		# KAVI title) fits the width instead of being cropped
		var gs := _gate_art.size
		_gate_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if gs.y > gs.x else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# the key art stays up in portals (no ident); elsewhere the ident replaces it
	if is_instance_valid(_gate_art) and not _web_gate and not _portal_intro:
		_gate_art.visible = false
	if _load_i < _load_steps.size():
		var ts := Time.get_ticks_usec()
		_load_steps[_load_i].call()
		_intro_log.steps.append(snappedf((Time.get_ticks_usec() - ts) / 1000.0, 0.01))
		_load_i += 1
	if not _intro_done:
		_intro_log.frames.append(snappedf(dt * 1000.0, 0.1))
	# once the warm-up steps have drawn every screen and country, stop drawing
	# the world behind the video so the phone only has to play the video
	# (0.8.23: drawing it cost ~16 ms per frame on a phone and made the intro stutter)
	_world_hidden(_load_i >= _load_steps.size() and not _intro_done)
	if not _intro_done and (_intro_skip or (_video_started and _load_t - _video_t0 > INTRO_LEN + 3.0)):
		_intro_done = true   # a safety net if the video never reports "finished"
	var glyph_k := float(_glyph_i) / float(GLYPH_COMBOS.size())
	var step_k := float(_load_i) / float(_load_steps.size())
	_load_progress = step_k * 0.45 + glyph_k * 0.35 + (0.2 if synth.preload_done() else 0.0)
	if _slow_load > 0.0:
		_load_progress = minf(_load_progress, _load_t / _slow_load)
	if not _intro_done or _web_gate:
		return
	if _load_ready():
		_finish_intro()
		return
	# still loading after the video: the logo breathes above the silver bar
	# (portals keep the key art up instead)
	_hold_t += dt
	if is_instance_valid(_intro_video):
		_intro_video.visible = false
	_intro_hold.visible = not _portal_intro
	_intro_glow.visible = not _portal_intro
	var breath := 0.5 - 0.5 * cos(_hold_t * TAU / 2.6)
	_intro_hold.modulate = Color(1, 1, 1).lerp(Color(0.78, 0.78, 0.80), 1.0 - breath)
	_intro_glow.modulate.a = 0.15 + 0.45 * breath
	var bar := _load_bar as SilverBar
	bar.alpha = minf(_hold_t / 0.6, 1.0)
	bar.k = lerpf(bar.k, _load_progress, 1.0 - exp(-dt * 6.0))
	bar.queue_redraw()

func _finish_intro() -> void:
	# swap the video for the identical still frame before fading, so every
	# part of the intro fades together (0.8.23: the video square used to fade
	# out later than the black edges on phones)
	if is_instance_valid(_intro_video):
		_intro_video.stop()
		_intro_video.visible = false
	_intro_hold.visible = not _portal_intro
	_intro_hold.modulate = Color(1, 1, 1)
	_intro_glow.visible = not _portal_intro
	_intro_glow.modulate.a = 0.0
	_world_hidden(false)
	(_load_bar as SilverBar).alpha = 0.0
	_load_bar.queue_redraw()
	if not save.data.get("intro_seen", false):
		save.data.intro_seen = true
		save.save()
	_load_fade = 0.0
	_audio_in_t = 0.0
	if OS.is_debug_build() and capture_dir == "":
		_intro_log.ready_at = snappedf(_load_t, 0.01)
		_intro_log.device = "%s / %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()]
		var lf := FileAccess.open("user://intro_timing.json", FileAccess.WRITE)
		if lf != null:
			lf.store_string(JSON.stringify(_intro_log))
			lf.close()
	print("intro: game ready after %.2f s (video %s)" % [_load_t, "skipped" if _intro_skip else "watched"])
	if _after_load == "tutorial":
		save.data.seen_version = _version()
		play_opening_then(start_tutorial)
	else:
		go_title()
		_maybe_whats_new()

## Play-time reminder (0.8.44.2, owner): counts real play time and, once the
## chosen minutes pass, says so at the next calm moment (a break scene, a
## finished repair, the menu), never in the middle of a jump.
var play_s := 0.0
var _remind_due := false

func _update_play_reminder(dt: float) -> void:
	var mins := int(save.data.settings.get("play_reminder", 0))
	if mins <= 0 or capture_dir != "":
		return
	if state in ["run", "maint", "recovery", "junction", "fail"]:
		play_s += dt
	if play_s >= mins * 60.0:
		play_s = 0.0
		_remind_due = true
	var calm: bool = state in ["recovery", "title"] or (state == "maint" and maint.phase == "rest")
	if _remind_due and calm:
		_remind_due = false
		_play_minutes += mins
		synth.play("ui", 0.8, -4.0)
		_show_card("%d minutes of play" % _play_minutes, "A good moment to stretch, blink and sip some water.", 0.0)
		card.life = 5.0

var _play_minutes := 0

func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

## Players see three numbers (0.8.44); the fourth marks a quiet build.
func version_public() -> String:
	var parts := _version().split(".")
	return ".".join(parts.slice(0, 3))

## 0.8.44.2 (owner): after an update, returning players are told what's new
## (once per version) and offered the updated tutorial.
func _maybe_whats_new() -> void:
	if capture_dir != "" or save.data.get("seen_version", "") == _version():
		return
	save.data.seen_version = _version()
	save.save()
	if save.data.tutorial_done:
		ui.show_whats_new()

## First-launch Auto uses the frames where the scene is drawn during the fade.
## Later launches use the level Auto learned in play.
func _needs_intro_graphics_estimate() -> bool:
	var settings: Dictionary = save.data.settings
	return forced_quality < 0 and capture_dir == "" and not settings.has("auto_q") \
		and settings.get("graphics", "auto") == "auto" and not settings.get("custom", false)

func _estimate_quality() -> void:
	if not _needs_intro_graphics_estimate() or _est_dt.size() < 6:
		return  # keep High if too few frames; Auto still adjusts in play
	var gpu := _median(_est_gpu)
	var fdt := _median(_est_dt)
	var q := 2
	if fdt > 0.035 or gpu > 12.0:
		q = 0
	elif fdt > 0.021 or gpu > 7.0:
		q = 1
	print("intro: graphics estimate gpu %.2f ms, frame %.1f ms -> %s" % [gpu, fdt * 1000.0, ["low", "medium", "high"][q]])
	if q != Art.Q:
		apply_quality(q)
	save.data.settings.auto_q = Art.Q
	save.save()


# ------------------------------------------------------------------ phone flicker recorder (debug builds)
## Owner report: on the phone the front-row plants vanish for seconds and come
## back; it doesn't happen on PC. Debug builds log every frame for 25 s after
## the intro (foreground drawn?, plants, camera, quality, scaling) to
## user://fg_debug.json so the cause can be read off the phone.
var _fgd: Array = []
var _fgd_t := 0.0
var _fgd_done := false

func _fg_debug_tick(dt: float) -> void:
	if _fgd_done or loading or not OS.is_debug_build() or capture_dir != "" or bench.size() > 0:
		return
	_fgd_t += dt
	_fgd.append([snappedf(_fgd_t, 0.01), Art.Q, int(fg.visible), int(fg.is_visible_in_tree()), world_view.fg_plants,
		int(world_view.cam_x), int(world_view.size.x), int(get_viewport_rect().size.x), int(get_window().content_scale_mode), state])
	if _fgd_t > 25.0:
		_fgd_done = true
		var f := FileAccess.open("user://fg_debug.json", FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"cols": ["t", "Q", "fg_vis", "fg_in_tree", "plants", "cam_x", "wv_w", "vp_w", "scale_mode", "state"], "rows": _fgd}))
			f.close()


# ------------------------------------------------------------------ graphics options, performance, benchmark (0.8.25)
## Extreme = High + 4x smooth edges on every shape, more effects, no frame cap.
## Custom overrides each option (detail, glow, rays, floating lights, effects,
## phone resolution, frame-rate cap).
func _apply_graphics_options() -> void:
	var st: Dictionary = save.data.settings
	var benchmarking := not _qb.is_empty()
	var extreme: bool = not benchmarking and st.get("graphics", "auto") == "extreme" and not st.get("custom", false)
	# MSAA only once the world is on screen: switching it on while the intro
	# hides the 2D world made Godot warn "2D MSAA ... no 2D content" (0.8.32)
	_set_msaa(extreme and not loading)
	world_view.rays_on = true
	# 0.8.27 (owner: the game ran better before the floating light balls):
	# floating lights are off by default; Extreme or Custom can turn them on
	world_view.bokeh_on = extreme
	var default_fps := 60 if (OS.has_feature("web") or OS.has_feature("mobile")) else 0
	Engine.max_fps = 0 if extreme else default_fps
	# 0.8.46: on desktop every preset uses smooth pacing (see _pace_tick)
	_pace_reset(default_fps == 0 and not benchmarking and (bench.is_empty() or bench.get("pace", false)) and (not st.get("custom", false) or int(st.get("gx_fps", 60)) == -1))
	if has_meta("bench_cap"):
		_pace_on = false
		Engine.max_fps = int(get_meta("bench_cap"))
	if extreme:
		fx.density = 1.4 * (0.5 if st.reduced_motion else 1.0)
		fx.max_parts = 900
	if benchmarking or not st.get("custom", false):
		return
	if env:
		env.glow_enabled = st.get("gx_glow", true)
	world_view.rays_on = st.get("gx_rays", true)
	world_view.bokeh_on = st.get("gx_lights", false)
	var e := clampi(int(st.get("gx_effects", 1)), 0, 2)
	fx.density = [0.35, 0.8, 1.4][e] * (0.5 if st.reduced_motion else 1.0)
	fx.max_parts = [120, 400, 900][e]
	if OS.has_feature("mobile"):
		var scr := DisplayServer.screen_get_size()
		if mini(scr.x, scr.y) > 1180:
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT if int(st.get("gx_res", 0)) == 1 else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if int(st.get("gx_fps", 60)) != -1:
		Engine.max_fps = int(st.get("gx_fps", 60))

## Session performance log: a histogram of frame times since launch plus the
## last 10 s, for the overlay and the Performance page (avg, 1% / 0.1% lows).
var _pf_hist := PackedInt32Array()
var _pf_recent: Array = []
var _pf_recent_ms := 0.0
var _pf_overlay_refresh := 0.0
var _pf_overlay_lows := [0.0, 0.0, 0.0]
var _pf_time := 0.0
var _pf_frames := 0
var _pf_gpu := 0.0
var _pf_draw := 0.0

func _perf_tick(dt: float) -> void:
	if loading or dt <= 0.0:
		return
	if _pf_hist.is_empty():
		_pf_hist.resize(400)   # 0.25 ms bins up to 100 ms
	var ms := dt * 1000.0
	_pf_hist[clampi(int(ms / 0.25), 0, 399)] += 1
	_pf_time += dt
	_pf_frames += 1
	_pf_recent.append(ms)
	_pf_recent_ms += ms
	while _pf_recent.size() > 1 and _pf_recent_ms - float(_pf_recent[0]) >= 10000.0:
		_pf_recent_ms -= float(_pf_recent.pop_front())
	if int(save.data.settings.get("show_fps", 0)) > 0:
		_pf_overlay_refresh -= dt
		if _pf_overlay_refresh <= 0.0:
			_pf_overlay_lows = _lows(_pf_recent)
			_pf_overlay_refresh = 0.25
	_pf_gpu = lerpf(_pf_gpu, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 0.05)
	if Painter.profiling and bench.is_empty():
		_pf_draw = lerpf(_pf_draw, Painter.cost_usec / 1000.0, 0.05)
		Painter.cost_usec = 0
		Painter.costs.clear()

static func _lows(frames: Array) -> Array:
	if frames.is_empty():
		return [0.0, 0.0, 0.0]
	var tot := 0.0
	for v in frames:
		tot += v
	var srt := frames.duplicate()
	srt.sort()
	srt.reverse()
	var n1 := maxi(1, int(srt.size() * 0.01))
	var w1 := 0.0
	for i in n1:
		w1 += srt[i]
	return [1000.0 / (tot / frames.size()), 1000.0 / (w1 / n1), 1000.0 / srt[maxi(1, int(srt.size() * 0.001)) - 1]]

func _hist_lows() -> Array:
	if _pf_frames == 0:
		return [0.0, 0.0, 0.0]
	var avg := 1000.0 / (_pf_time * 1000.0 / _pf_frames)
	var res := [avg]
	for frac in [0.01, 0.001]:
		var need := maxi(1, int(_pf_frames * frac))
		var acc := 0
		var wsum := 0.0
		for b in range(399, -1, -1):
			var c := mini(_pf_hist[b], need - acc)
			if c > 0:
				acc += c
				wsum += c * (b + 0.5) * 0.25
			if acc >= need:
				break
		res.append(1000.0 / maxf(wsum / need, 0.001))
	return res

func perf_summary() -> Dictionary:
	var h := _hist_lows()
	var r := _lows(_pf_recent)
	var mins := int(_pf_time / 60.0)
	return {"time": "%d min %d s" % [mins, int(_pf_time) % 60], "avg": "%.0f" % h[0], "low1": "%.0f" % h[1], "low01": "%.0f" % h[2],
		"recent_avg": "%.0f" % r[0], "recent_low1": "%.0f" % r[1],
		"details": [
			"Frame time %.1f ms   ·   Graphics chip %.1f ms" % [1000.0 / maxf(r[0], 0.01), _pf_gpu],
			"Quality: %s%s   ·   Frame cap: %s" % [str(get_meta("quality_name", "?")), " (custom)" if save.data.settings.get("custom", false) else "", "none" if Engine.max_fps == 0 else str(Engine.max_fps)],
			"Drawing size %dx%d   ·   Screen %dx%d" % [int(get_viewport().get_visible_rect().size.x), int(get_viewport().get_visible_rect().size.y), DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
			"Device: %s" % RenderingServer.get_video_adapter_name(),
			"Frames measured: %d" % _pf_frames,
		]}

func _draw_perf_overlay(ci: Node2D) -> void:
	var mode := int(save.data.settings.get("show_fps", 0))
	if mode == 0 or loading:
		return
	var r := _pf_overlay_lows
	var lines: Array = ["%.0f fps" % r[0]]
	if mode == 2:
		lines.append("1%% low %.0f   0.1%% low %.0f" % [r[1], r[2]])
		lines.append("frame %.1f ms   gpu %.1f ms   draw %.1f ms" % [1000.0 / maxf(r[0], 0.01), _pf_gpu, _pf_draw])
		lines.append("%s · cap %s" % [str(get_meta("quality_name", "?")), "none" if Engine.max_fps == 0 else str(Engine.max_fps)])
	var sz := get_viewport_rect().size
	var x := 24.0
	var y := sz.y - 30.0 - (lines.size() - 1) * 26.0
	ci.draw_rect(Rect2(x - 12, y - 30, 420 if mode == 2 else 130, lines.size() * 26 + 16), Color(0, 0, 0, 0.45))
	for i in lines.size():
		ci.draw_string(font_body, Vector2(x, y + i * 26), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22 if i == 0 else 19, Color(0.7, 1.0, 0.8) if i == 0 else Color(1, 1, 1, 0.85))

## Quick benchmark from Settings → Graphics: 10 s at High in Scenic View,
## then suggest an Auto level using the measured performance.
var _qb := {}

func start_quick_benchmark() -> void:
	_qb = {"t": 0.0, "dt": [], "gpu": []}
	q_pending = -1
	q_bad = 0
	q_good = 0
	q_upgraded = false
	# straight into Scenic View: menu_scenic() only opens the picker (0.8.35),
	# so the benchmark cancelled itself and Scenic View never ended (owner report)
	start_scenic()
	_toast("Benchmark: 10 seconds...", Vector2(get_viewport_rect().size.x * 0.5, get_viewport_rect().size.y * 0.2), Color(1, 1, 1, 0.85), 30)

func _quick_bench_tick(dt: float) -> void:
	if _qb.is_empty():
		return
	if state != "scenic":
		_qb = {}
		return
	_qb.t += dt
	if _qb.t > 1.5:
		_qb.dt.append(dt)
		_qb.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	if _qb.t < 11.5:
		return
	var r := _lows(_qb.dt.map(func(x): return x * 1000.0))
	var gpu := _median(_qb.gpu)
	var q := 2
	if r[0] < 40.0 or (gpu > 0.0 and gpu > 12.0):
		q = 0
	elif r[0] < 54.0 or (gpu > 0.0 and gpu > 7.0):
		q = 1
	var names := ["Low", "Medium", "High"]
	_qb = {}
	var st: Dictionary = save.data.settings
	st.custom = false
	st.graphics = "auto"
	st.auto_q = q
	save.save()
	go_title()
	ui._open_page("graphics")
	ui._show_help.call_deferred("Benchmark: %.0f fps average, %.0f fps 1%% low. Picked %s (Auto)." % [r[0], r[1], names[q]])

## Time of day (0.8.27): Auto follows this device's clock (day 07:00-18:59,
## evening otherwise; no data leaves the device), or the player picks.
func _tod_mode() -> String:
	var look := str(save.data.settings.get("scenic_look", "settings"))
	if state == "scenic" and look != "settings":
		return look
	return str(save.data.settings.get("time_of_day", "classic"))

func _want_day() -> bool:
	match _tod_mode():
		"day":
			return true
		"evening", "classic":
			return false
	var h: int = Time.get_datetime_dict_from_system().hour
	return h >= 7 and h < 19

func _apply_time_of_day() -> void:
	var d := _want_day()
	var mode := _tod_mode()
	var g := 0.62 if d else (0.55 if mode == "classic" else 0.9)
	if d == Art.day and pal.get("day", false) == d and is_equal_approx(g, Art.grade_level):
		return
	Art.set_day(d, g)
	set_biome(biome, true)

## Mouse hides during runs, like a video player: it reappears when moved and
## hides again after 1.5 s still. Menus always show it (0.8.31).
var _mouse_idle := 0.0
var _mouse_hidden := false

func _update_mouse_hide(dt: float) -> void:
	if OS.has_feature("mobile") or loading:
		return
	var playing: bool = state in ["run", "recovery", "junction", "rescue", "fail", "scenic", "finale"]
	if playing and not (state == "junction"):
		_mouse_idle += dt
	else:
		_mouse_idle = 0.0
	var want_hidden := playing and _mouse_idle > 1.5
	if want_hidden != _mouse_hidden:
		_mouse_hidden = want_hidden
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if want_hidden else Input.MOUSE_MODE_VISIBLE

func _msaa_after_intro() -> void:
	var st: Dictionary = save.data.settings
	_set_msaa(st.get("graphics", "auto") == "extreme" and not st.get("custom", false) and _qb.is_empty())

## Extreme's smooth edges (0.8.32). The world (canvas layers up to 4) is drawn
## as the environment background so it can glow, so neither msaa_2d nor
## msaa_3d reach it (msaa_2d only produced a "no 2D content" warning). FXAA, a
## screen-space filter, does smooth those edges, and it's cheap.
## Staggered hill redraws (0.8.35): on phones and in browsers, where building
## the drawing is the bottleneck; --stagger forces it for benchmarks on PC.
## 0.8.46: on for PCs too (owner: "optimize the game"). On the owner's PC it
## took 1080p from 70 to 89 fps (script 9.2 -> 6.6 ms); the hills still scroll
## every frame, only their slow animations (windmills, flags) update every 2nd
## or 3rd frame. --no-stagger turns it off for comparisons.
func _stagger_on() -> bool:
	return not ("--no-stagger" in _args())

func _set_msaa(on: bool) -> void:
	var vp := get_viewport()
	vp.msaa_2d = Viewport.MSAA_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if on else Viewport.SCREEN_SPACE_AA_DISABLED

# ------------------------------------------------------------------ title life (0.8.33)
## Owner: on the menu Kavi isn't running, so he shouldn't always stand ready.
## Every 9-14 s he picks something to do: sit and watch the view, write in his
## notebook (a comic speech bubble shows the line; sometimes it's a terrible
## try and he laughs it off), check the map, nod along to music when he wears
## headphones, or doze off. The paper-plane mini-game and the Garage take over
## whenever they're active.
const BAD_TRIES := [
	"Roses are red, robots are... metal?",
	"Lia, you are like a stamp. Wait, no.",
	"Ode to a sock. Hmm. Let's not.",
	"The moon is round. Also cheese? No.",
	"Beep boop, I love... um... soup?",
	"My heart goes ding! Like a bell. A loud one.",
]
var _life := {}
var _bubble := {}

func _title_life(dt: float) -> void:
	if plane_happy_t > 0.0:
		return
	if _life.is_empty() or float(_life.t) >= float(_life.dur):
		var opts := ["watch", "write", "map", "idle", "write"]
		if str(save.data.wear.get("extra", 0)) != "0" and Looks.item("extra", int(save.data.wear.get("extra", 0))).get("extra", "") == "headphones":
			opts.append("music")
			opts.append("music")
		if state_t > 60.0:
			opts.append("doze")
		var pick: String = opts.pick_random()
		if not _life.is_empty() and pick == _life.kind:
			pick = "idle"
		_life = {"kind": pick, "t": 0.0, "dur": randf_range(9.0, 14.0), "said": false}
		_bubble = {}
	_life.t += dt
	var k: float = _life.t
	match str(_life.kind):
		"watch":
			kite.pose = "sit"
			kite.prop = "chair"
			kite.expr = "calm" if fmod(k, 7.0) < 5.5 else "happy"
		"write":
			kite.pose = "read"
			kite.expr = "think" if k < 2.5 else kite.expr
			if k >= 2.5 and not _life.said:
				_life.said = true
				if randf() < 0.35:
					_life.bad = true
					_say(BAD_TRIES.pick_random(), 3.2)
				else:
					_say(POEMS.pick_random(), 4.5)
			if _life.said:
				if _life.get("bad", false):
					kite.expr = "sweat" if k < 5.7 else "laugh"
					if k >= 5.7 and _bubble.get("text", "") != "Haha... I'll try again!":
						_say("Haha... I'll try again!", 2.4)
				else:
					kite.expr = "happy"
		"map":
			kite.pose = "map"
			kite.expr = "think" if fmod(k, 5.0) < 3.5 else "happy"
		"music":
			kite.pose = "idle"
			kite.expr = "music"
			kite.position.y += 0.0
		"doze":
			kite.pose = "sleep"
			kite.prop = "bed"
			kite.expr = "sleepy"
		_:
			pass

func _bubble_tick(dt: float) -> void:
	if not _bubble.is_empty():
		_bubble.t += dt
		if _bubble.t > _bubble.life:
			_bubble = {}

func _bubble_hidden() -> bool:
	return has_meta("keyart") or (state == "title" and ui._g_cat == "trail" and garage_open)

## 0.8.34 (owner: "players take forever in settings"): after 16 s in Settings
## or About he yawns, a bed pops in, and he goes to sleep until you come back.
var _menu_t := 0.0

func _menu_life(dt: float) -> void:
	_menu_t += dt
	if _menu_t > 16.0 and _menu_t - dt <= 16.0:
		_say("*yawn*... wake me up when we run!", 2.6)
	if _menu_t > 16.0:
		kite.expr = "sleepy"
	if _menu_t > 18.5:
		kite.pose = "sleep"
		kite.prop = "bed"

## Garage (owner: "after trying out a lot of things he sits down and says I
## wanna see Liaaaa"): after 9-14 tries, or 50 s, a chair pops in and he sulks
## with his arms crossed. Trying something new gets him back up.
const LIA_LINES := [
	"I wanna see Liaaaa!",
	"When are we going to Liaaa???",
	"I look amazing. Can we GO now?",
	"Lia is waiting... and I'm trying on hats.",
	"Pleeease press Play!",
	"Okay okay, but which one would LIA like?",
]
var _g_tries := 0
var _g_sulk_at := 11
var _g_time := 0.0
var _sulk := {}

func _garage_tried() -> void:
	_g_tries += 1
	if not _sulk.is_empty() and float(_sulk.t) > 0.8:
		_sulk = {}
		_g_time = 0.0

func _garage_life(dt: float) -> void:
	_g_time += dt
	if _sulk.is_empty():
		if _g_tries >= _g_sulk_at or _g_time > 50.0:
			_sulk = {"t": 0.0}
			_g_tries = 0
			_g_time = 0.0
			_g_sulk_at = randi_range(9, 14)
			_say(LIA_LINES.pick_random(), 3.4)
		return
	_sulk.t += dt
	kite.pose = "sulk"
	kite.prop = "chair"
	kite.expr = "grumpy" if fmod(float(_sulk.t), 4.0) < 3.0 else "sleepy"
	if float(_sulk.t) > 7.0:
		_sulk = {}

# ------------------------------------------------------------------ fail scenes (0.8.34)
## Owner: "instead of that rolling animation he falls down and cries
## dramatically, or says dang it, kicks a rock and falls again". One of three
## comic scenes plays on the results screen after the last heart.
var _scene := ""
var _scene_said := 0

func _start_fail_scene() -> void:
	if mode == "tutorial":
		return
	_scene = ["cry", "kick", "flop"].pick_random()
	_scene_said = 0
	# solid, clear ground: back out of any gap, and puff away obstacles he'd
	# overlap while lying down
	var g := 0
	while (track.hole_at(sim.x - 140.0) or track.hole_at(sim.x) or track.hole_at(sim.x + 120.0)) and g < 80:
		sim.x -= 30.0
		g += 1
	sim.y = 0.0
	sim.vy = 0.0
	var keep: Array = []
	for o in track.obs:
		var ox: float = o.x
		if ox + Track.obstacle_extent(o) > sim.x - 180.0 and ox < sim.x + 160.0:
			fx.smoke(Vector2(ox + Track.obstacle_extent(o) * 0.5, -60.0), 7, 70.0, 0.9)
		else:
			keep.append(o)
	track.obs = keep
	fx.smoke(Vector2(sim.x, -40.0), 12, 90.0, 1.0)

func _scene_lines() -> void:
	var T: float = kite.act_t
	var lines: Array = []
	match _scene:
		"cry":
			lines = [[0.4, "WAAAAAAH!", 2.2], [4.2, "I was SO close to Lia...", 2.8], [9.0, "*sniff* ...one more try?", 2.6]]
			kite.expr = "cry" if fmod(T, 7.0) < 5.0 or T < 9.0 else "sweat"
		"kick":
			lines = [[0.3, "Dang it!", 1.3], [3.3, "...ow.", 1.8], [6.0, "I meant to do that.", 2.4]]
			kite.expr = "grumpy" if T < 2.5 else ("dizzy" if T < 6.0 else "sweat")
		"flop":
			lines = [[0.3, "Nooooo! Not fair!!", 2.0], [4.0, "...okay. One more run.", 2.6]]
			kite.expr = "cry"
	if _scene_said < lines.size() and T >= float(lines[_scene_said][0]):
		_say(lines[_scene_said][1], lines[_scene_said][2])
		_scene_said += 1

func _say(text: String, life: float) -> void:
	_bubble = {"text": text, "t": 0.0, "life": life}

## Comic speech bubble above Kavi (screen space), plus music notes.
var _bubble_painter: Node2D

func _draw_bubble(ci: Node2D) -> void:
	# above his head in world space, so it follows the Garage zoom (0.8.34)
	var kp := _world_to_screen(Vector2(sim.x, sim.y - 168.0))
	if not (state in ["title", "results"]) or _bubble_hidden() or loading or story_on:
		return
	if state == "title" and not _life.is_empty() and _life.kind == "music" and not (garage_open or menu_dim):
		for i in 3:
			var ph := fmod(t * 0.5 + i / 3.0, 1.0)
			var np := _kite_screen() + Vector2(40 + ph * 30.0 + sin(t * 3.0 + i) * 8.0, -120 - ph * 70.0)
			var nc := Color(1.0, 0.95, 0.8, 1.0 - ph)
			ci.draw_circle(np, 5.0, nc)
			ci.draw_line(np + Vector2(4.5, 0), np + Vector2(4.5, -16), nc, 2.0)
			ci.draw_line(np + Vector2(4.5, -16), np + Vector2(11, -12), nc, 2.0)
	if _bubble.is_empty():
		return
	var a := clampf(_bubble.t / 0.2, 0.0, 1.0) * clampf((_bubble.life - _bubble.t) / 0.3, 0.0, 1.0)
	var pop := 1.0 + 0.15 * exp(-_bubble.t * 10.0)
	var fs := 22
	var maxw := 420.0
	var tw := minf(font_body.get_string_size(_bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, maxw)
	var lines := ceili(font_body.get_string_size(_bubble.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / maxw)
	var bw := tw + 40.0
	var bh := 26.0 * lines + 26.0
	var side := -1.0 if state == "results" else 1.0
	var bu := ui_scale()   # the handheld's tall screen: a readable bubble (0.8.46)
	var c := kp + Vector2(bw * 0.35 * side, -bh * 0.5) * bu
	c.x = clampf(c.x, bw * 0.5 * bu + 16.0, get_viewport_rect().size.x - bw * 0.5 * bu - 16.0)
	pop *= bu
	ci.draw_set_transform(c, 0.0, Vector2(pop, pop))
	var r := Rect2(-bw * 0.5, -bh * 0.5, bw, bh)
	ci.draw_colored_polygon(Art.rrect(r.grow(3.0), 18.0), Color(0.05, 0.06, 0.12, 0.85 * a))
	ci.draw_colored_polygon(Art.rrect(r, 16.0), Color(1.0, 0.98, 0.94, a))
	var tx := clampf((kp.x - c.x) / pop, -bw * 0.5 + 34.0, bw * 0.5 - 34.0)
	var tail := PackedVector2Array([Vector2(tx + 6.0 * side, bh * 0.5 - 2), Vector2(tx + 26.0 * side, bh * 0.5 - 2), Vector2(tx, bh * 0.5 + 18)])
	ci.draw_colored_polygon(tail, Color(1.0, 0.98, 0.94, a))
	ci.draw_multiline_string(font_body, Vector2(-tw * 0.5, -bh * 0.5 + 30.0), tr(_bubble.text), HORIZONTAL_ALIGNMENT_CENTER, tw, fs, -1, Color(0.12, 0.12, 0.20, a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Garage letter preview (0.8.33): picking a letter colour makes Kavi throw one,
## so you can see what the Letters tab changes.
var _letter_prev := {}

func letter_preview(col: Color) -> void:
	_letter_prev = {"t": 0.0, "col": col}
	synth.play("letter", 1.0, -6.0)

func _draw_letter_preview(ci: Node2D) -> void:
	if _letter_prev.is_empty():
		return
	_letter_prev.t += get_process_delta_time()
	var k: float = _letter_prev.t / 1.4
	if k >= 1.0 or not garage_open:
		_letter_prev = {}
		return
	var start := _kite_screen() + Vector2(40, -30)
	var p := start + Vector2(k * 520.0, -sin(k * PI) * 160.0 - k * 60.0)
	var ang := atan2(-cos(k * PI) * 160.0 * PI / 1.4 - 60.0, 520.0)
	ci.draw_set_transform(p, ang, Vector2(2.2, 2.2))
	var c: Color = _letter_prev.col
	ci.draw_colored_polygon(PackedVector2Array([Vector2(17, 0), Vector2(-13, -10), Vector2(-6, 0), Vector2(-13, 10)]), Color(0.05, 0.06, 0.12, 0.6))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(16, 0), Vector2(-12, -9), Vector2(-6, 0), Vector2(-12, 9)]), c)
	ci.draw_line(Vector2(16, 0), Vector2(-6, 0), c.darkened(0.3), 1.5)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Smoke test (tools/test.sh, 0.8.46): with `-- --smoke` the game boots
## normally, prints a marker once the title screen is live and has run for
## 120 more frames, then quits. test.sh fails if the marker never appears, so
## a crash or a hang at boot can't pass silently.
var _smoke_frames := -1

func _smoke_tick() -> void:
	if _smoke_frames == -1:
		_smoke_frames = 0 if "--smoke" in _args() else -2
	if _smoke_frames < 0 or state != "title":
		return
	_smoke_frames += 1
	if _smoke_frames == 120:
		print("smoke: title screen live (%.1f s)" % (Time.get_ticks_msec() / 1000.0))
		_smoke_frames = -2
		_quit_cleanly()   # 0.8.47: the same clean exit as Quit, so no audio is left playing

## Smooth frame pacing (0.8.46; owner on a 144 Hz monitor: "objects moving
## looked hard on the eyes"). The game is CPU-bound (it draws everything in
## script), so on a fast screen its frame rate wandered (40-85 fps on 144 Hz)
## and frames stayed on screen for different numbers of refreshes: judder.
## Now, on desktop, frames are shown every n-th refresh (144 Hz: 144, 72, 48
## or 36 fps) so every frame lasts the same time, at the highest such rate this
## computer holds. Measured on the owner's PC (RX 6800, 1080p High): uncapped
## 81 fps avg / 1% low 60; paced 72 fps with 0.1% uneven frames.
## How n is chosen, from real frame times only (estimates of the work per
## frame proved unreliable): one uncapped window measures the true frame
## cost; then a window with more than 8% late frames steps down, and every
## 20 s (doubling after a failed try, up to 2 min) one window tries the next
## rate up and keeps it only if it holds.
## Custom graphics can pick a fixed cap instead ("Smooth" is the same as this).
var _pace_on := false
var _pace_n := 1           # 1 = no cap (measuring, or the screen's full rate)
var _pace_dt: PackedFloat32Array = PackedFloat32Array()
var _pace_t := 0.0
var _pace_probe_wait := 20.0
var _pace_probe_t := 0.0
var _pace_probing := false
var _pace_measured := false
var _pace_first := 0.0     # the first uncapped window's median (two are measured)
var _pace_size := Vector2.ZERO

func _pace_reset(on: bool) -> void:
	_pace_on = on
	_pace_n = 1
	_pace_dt.clear()
	_pace_t = 0.0
	_pace_probe_wait = 20.0
	_pace_probe_t = 0.0
	_pace_probing = false
	_pace_measured = false
	_pace_first = 0.0
	if on:
		Engine.max_fps = 0

func _refresh_hz() -> float:
	var hz := DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	return hz if hz >= 30.0 else 60.0

func _pace_set(n: int, hz: float) -> void:
	_pace_n = clampi(n, 1, 4)
	Engine.max_fps = 0 if _pace_n == 1 else int(round(hz / _pace_n))

func _pace_tick(real_dt: float) -> void:
	if not _pace_on or _world_rest or loading or not (state in ["title", "run", "scenic", "recovery", "junction"]):
		return
	# a different window size (fullscreen, a resize) costs differently: measure again
	var sz := get_viewport().get_visible_rect().size * Vector2(get_window().size) / get_viewport().get_visible_rect().size
	if sz != _pace_size:
		_pace_size = sz
		_pace_reset(true)
		return
	_pace_dt.append(real_dt * 1000.0)
	_pace_t += real_dt
	if _pace_t < 2.0:
		return
	var hz := _refresh_hz()
	var budget := 1000.0 / hz
	var med := _median(Array(_pace_dt))
	var late := 0
	for v in _pace_dt:
		if v > budget * _pace_n * 1.15:
			late += 1
	var late_frac := float(late) / maxf(_pace_dt.size(), 1.0)
	# frames that are a little too slow every time (15 ms against a 13.9 ms
	# slot) are never "late" one by one but still miss every other refresh:
	# the median shows it (owner's PC, 2026-12-07: 72 held at 15.3 ms = judder)
	var slow := med > budget * _pace_n * 1.05
	_pace_dt.clear()
	_pace_t = 0.0
	var was := _pace_n
	if not _pace_measured:
		# uncapped: the median frame time is the real cost of a frame. Two
		# windows, the lower one counts (a run's first seconds are heavier).
		if _pace_first == 0.0:
			_pace_first = med
		else:
			_pace_measured = true
			_pace_probe_wait = 10.0
			_pace_set(ceili(minf(_pace_first, med) * 1.08 / budget), hz)
	elif _pace_probing:
		_pace_probing = false
		if late_frac > 0.03 or slow:
			_pace_set(_pace_n + 1, hz)   # the faster rate didn't hold: back
			_pace_probe_wait = minf(_pace_probe_wait * 2.0, 120.0)
		else:
			_pace_probe_wait = 20.0
	elif late_frac > 0.08 or slow:
		_pace_set(_pace_n + 1, hz)
	else:
		_pace_probe_t += 2.0
		if _pace_n > 1 and _pace_probe_t >= _pace_probe_wait:
			_pace_probe_t = 0.0
			_pace_probing = true
			_pace_set(_pace_n - 1, hz)
	if "--pace-debug" in _args():
		print("pace: hz %.0f median %.1f ms late %.0f%% every %d -> %d refresh (cap %d)%s" % [hz, med, late_frac * 100.0, was, _pace_n, Engine.max_fps, " probing" if _pace_probing else ""])

## UI scale on the portrait handheld (0.8.46). The game screen there keeps the
## full landscape width (the same look-ahead as on a monitor) but is shown in a
## narrow window, so text and the HUD would be tiny; they are drawn about as
## big as on a 1150-wide screen instead. 1.0 everywhere else.
func ui_scale() -> float:
	# any tall game screen (controller shown or hidden), never a landscape one
	var vp := get_viewport_rect().size
	if vp.y < vp.x * 0.8:
		return 1.0
	return clampf(vp.x / 1150.0, 1.0, 1.8)
