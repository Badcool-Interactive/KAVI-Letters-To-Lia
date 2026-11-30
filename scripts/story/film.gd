extends CanvasLayer
## THE OPENING, DIRECTOR'S CUT (0.8.45, PROVISIONAL): the original story as
## a short film (about 2 minutes) instead of a tap-through slideshow. It plays
## by itself in sync with its own score (assets/music/story/opening_theme.ogg,
## tools/music/story_score.py); Esc skips. The painterly valley
## (night_valley.gd) is the world; comic-panel close-ups (live cameras on the
## same valley, cut to shape) float over it only for the intimate beats. A
## colour script carries the mood: night, rose (falling in love), cold (the
## outage), dawn (the decision).

const Valley = preload("res://scripts/story/night_valley.gd")
const KiteView = preload("res://scripts/kite_view.gd")
const Painter = preload("res://scripts/painter.gd")

const END := 132.0
# camera keys for the world: [time, x, y, zoom, cut]
const CAM := [
	[0.0, 960, 230, 1.3, false], [7.5, 960, 600, 1.0, false], [9.5, 960, 600, 1.02, false],
	[12.0, 520, 720, 1.8, false], [13.5, 540, 715, 1.82, false], [16.0, 1420, 690, 1.8, false], [19.0, 1420, 690, 1.85, false],
	[21.0, 560, 700, 1.6, false], [23.0, 560, 650, 1.5, false], [24.5, 560, 560, 1.4, false],
	[26.5, 1420, 690, 1.75, false], [29.0, 1420, 690, 1.8, false], [32.0, 1000, 620, 1.15, false],
	[34.5, 560, 720, 1.85, false], [39.5, 600, 700, 1.7, false],
	[40.0, 960, 620, 1.05, true], [53.0, 960, 600, 1.0, false],
	[53.3, 960, 560, 1.0, true], [60.0, 960, 520, 1.05, false], [80.0, 960, 600, 1.0, true],
	[92.0, 980, 520, 1.15, false], [93.3, 560, 700, 2.1, true], [98.8, 560, 690, 2.2, false],
	[99.0, 960, 600, 1.0, true], [106.6, 960, 600, 1.0, false], [106.7, 560, 720, 1.6, true],
	[112.0, 560, 700, 1.5, false], [116.0, 960, 620, 1.05, false], [125.0, 960, 600, 1.0, false], [END, 960, 600, 1.0, false],
]
# lines: [t0, t1, who, text]   who: narr, kavi, lia, sys
const LINES := [
	[2.0, 8.5, "narr", "Far away from each other, beneath the very same sky, lived two little robots."],
	[10.0, 13.0, "narr", "One was called Kavi."],
	[15.6, 19.0, "narr", "The other was called Lia."],
	[21.5, 24.4, "kavi", "“Goodnight, everyone. Sweet dreams!”"],
	[24.6, 27.2, "narr", "It began with a simple goodnight."],
	[27.4, 30.6, "narr", "Lia sent him a little heart."],
	[34.9, 37.4, "kavi", "“…a heart? For me?”"],
	[37.6, 39.8, "narr", "Kavi sent one little thank you."],
	[40.6, 44.2, "kavi", "“Here's my work schedule. In case you want to talk later.”"],
	[44.5, 46.3, "lia", "“Hehe, okay!”"],
	[46.5, 49.0, "lia", "“…I'm keeping this forever.”"],
	[49.2, 52.9, "narr", "It wasn't the most romantic first letter. But it was the first of many."],
	[53.5, 56.6, "narr", "One letter became a hundred."],
	[56.8, 58.6, "narr", "They talked until the stars disappeared."],
	[58.8, 60.6, "lia", "“Five more minutes?”"],
	[60.7, 62.5, "kavi", "“Five more minutes.”"],
	[62.7, 66.4, "narr", "And saying goodnight became the hardest part of their day."],
	[67.0, 70.3, "lia", "“Maybe everyone has a prince charming somewhere…”"],
	[70.4, 72.6, "kavi", "“But princes only exist in fairy tales!”"],
	[72.7, 74.6, "narr", "Lia did not appreciate that answer."],
	[74.8, 77.0, "kavi", "“…Robots, though. Robots exist.”"],
	[77.2, 79.6, "lia", "“Silly robot.”"],
	[80.4, 83.8, "narr", "Neither remembered exactly when it happened."],
	[84.0, 88.3, "narr", "But somewhere between the laughter, the letters and the endless goodnights, Kavi had fallen in love."],
	[88.5, 92.4, "narr", "And so had Lia."],
	[93.6, 96.0, "kavi", "“Goodnight, my baby princess. Sweet dreams! ♡”"],
	[96.1, 98.0, "sys", "Message not delivered"],
	[98.1, 100.2, "sys", "CONNECTION UNAVAILABLE"],
	[100.6, 102.2, "kavi", "“Lia?”"],
	[102.3, 104.0, "lia", "“Kavi…?”"],
	[104.1, 106.6, "narr", "But this time, no little heart came back."],
	[107.0, 109.6, "narr", "Kavi waited. And waited."],
	[109.8, 112.8, "narr", "Until he decided he had waited quite enough."],
	[113.6, 116.0, "kavi", "“Okay, little feet.”"],
	[117.6, 121.0, "narr", "If the signals couldn't reach Lia…"],
	[121.6, 124.6, "narr", "…perhaps he could."],
]
# comic close-ups over the world: [t0, t1, layout]
const LAYOUTS := [[40.0, 49.0, "schedule"], [58.6, 62.6, "five"], [66.7, 80.0, "prince"], [100.4, 104.1, "apart"]]

var main
var on_done: Callable
var active := false
var t := 0.0
var shots: Array = []
var _shot_i := 0
var _fired := {}
var world
var views: Array = []           # [SubViewport, valley] for the close-ups
var panels: Array = []
var layout := ""
var dim: ColorRect
var panel_root: Node2D
var overlay: Node2D
var post: ColorRect
var narr: Label
var speech: Label
var title_box: VBoxContainer
var music: AudioStreamPlayer
var font_light: Font
var _music_vol_before := 0.8
var _env_t := -1.0              # the schedule letter crossing between the panels

func _ready() -> void:
	layer = 24
	visible = false

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

func _sc() -> float:
	var vs := _vs()
	return minf(vs.x / 1920.0, vs.y / 1080.0)

func play(m, done: Callable) -> void:
	main = m
	on_done = done
	for c in get_children():
		c.queue_free()
	views.clear()
	panels.clear()
	world = Valley.new()
	add_child(world)
	world.setup(main)
	for i in 2:
		var sv := SubViewport.new()
		sv.size = Vector2i(_vs())
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(sv)
		var v = Valley.new()
		sv.add_child(v)
		v.setup(main)
		views.append([sv, v])
	dim = ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.04, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_root = Node2D.new()
	add_child(panel_root)
	overlay = Painter.new()
	overlay.fn = _draw_overlay
	add_child(overlay)
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/story/post.gdshader")
	pm.set_shader_parameter("letterbox", 0.09)
	pm.set_shader_parameter("bloom_k", 0.55)
	pm.set_shader_parameter("bloom_thr", 0.74)
	pm.set_shader_parameter("vignette_k", 0.5)
	post.material = pm
	add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font_light = main._load_font("res://assets/fonts/Nunito.ttf", 300) if main != null else null
	if font_light is FontVariation:
		(font_light as FontVariation).spacing_glyph = 1
	narr = _label(font_light, Color(1.0, 0.96, 0.90))
	speech = _label(main.font_body if main != null else null, Color(1, 1, 1))
	title_box = VBoxContainer.new()
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.modulate.a = 0.0
	add_child(title_box)
	title_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var big := Label.new()
	big.text = "KAVI"
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	big.add_theme_color_override("font_shadow_color", Color(1.0, 0.75, 0.5, 0.35))
	big.add_theme_constant_override("shadow_outline_size", 30)
	if main != null:
		big.add_theme_font_override("font", main.font)
	title_box.add_child(big)
	var sub := Label.new()
	sub.text = "L E T T E R S   T O   L I A"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(1.0, 0.86, 0.62))
	if font_light != null:
		sub.add_theme_font_override("font", font_light)
	title_box.add_child(sub)
	music = AudioStreamPlayer.new()
	music.stream = load("res://assets/music/story/opening_theme.ogg")
	music.volume_db = linear_to_db(maxf(float(main.save.data.settings.get("music", 0.8)) if main != null else 0.8, 0.0001))
	add_child(music)
	t = 0.0
	_shot_i = 0
	_fired = {}
	layout = ""
	_env_t = -1.0
	active = true
	visible = true
	world.set_palette("night", 0.01)
	if main != null:
		main.story_on = true
		main.kite.visible = false
		main.ui.show_none()
		_music_vol_before = main.synth.music_vol
		main.synth.music_vol = 0.0
	music.play()

func _label(f: Font, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_outline_size", 12)
	if f != null:
		l.add_theme_font_override("font", f)
	add_child(l)
	return l

func _finish() -> void:
	if not active:
		return
	active = false
	var tw := create_tween()
	tw.tween_property(music, "volume_db", -40.0, 0.8)
	tw.tween_callback(func():
		visible = false
		music.stop()
		for c in get_children():
			c.queue_free()
		views.clear()
		panels.clear()
		if main != null:
			main.synth.music_vol = _music_vol_before
			main.story_on = false
			main.kite.visible = true
			main.note_capture_event("film_done")
		if on_done.is_valid():
			on_done.call())

func _input(e: InputEvent) -> void:
	if active and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()

func _once(key: String, at: float) -> bool:
	if t >= at and not _fired.has(key):
		_fired[key] = true
		return true
	return false

## Apply a change to the world and to both close-up valleys.
func _all(fn: Callable) -> void:
	fn.call(world)
	for v in views:
		fn.call(v[1])

# ------------------------------------------------------------------ the film
func _process(dt: float) -> void:
	if not active:
		return
	# follow the music's own clock so picture and score never drift apart;
	# if the audio doesn't report a position (no device, the web), the wall clock
	t += dt
	if music.playing:
		var mp := music.get_playback_position() + AudioServer.get_time_since_last_mix()
		if mp > 0.05 and absf(mp - t) < 0.6:
			t = mp
	_camera()
	_events()
	_layouts()
	_text()
	var pm: ShaderMaterial = post.material
	pm.set_shader_parameter("grain_k", 0.12 if (t > 96.0 and t < 100.4) else 0.03)
	pm.set_shader_parameter("letterbox", 0.09 if t < 124.0 else lerpf(0.09, 0.0, clampf((t - 124.0) / 3.0, 0.0, 1.0)))
	title_box.modulate.a = clampf((t - 125.0) / 1.8, 0.0, 1.0)
	var sc := _sc()
	(title_box.get_child(0) as Label).add_theme_font_size_override("font_size", maxi(int(190 * sc), 40))
	(title_box.get_child(1) as Label).add_theme_font_size_override("font_size", maxi(int(40 * sc), 14))
	if _env_t >= 0.0:
		_env_t += dt
	overlay.queue_redraw()
	if t > END:
		_finish()
	if _shot_i < shots.size() and t >= float(shots[_shot_i]) and main != null:
		_shot_i += 1
		main._take_shot("f%02d" % _shot_i)

func _camera() -> void:
	for i in CAM.size() - 1:
		var a: Array = CAM[i]
		var b: Array = CAM[i + 1]
		if t >= a[0] and t < b[0]:
			var u := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			if bool(b[4]):
				u = 0.0      # the next key is a cut: hold this shot until then
			u = u * u * (3.0 - 2.0 * u)
			world.cam = Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u))
			return

func _events() -> void:
	if _once("kavi_wave", 12.6):
		_all(func(v): v.kavi.pose = "wave"; v.kavi.expr = "happy")
	if _once("kavi_idle", 14.6):
		_all(func(v): v.kavi.pose = "idle")
	if _once("lia_happy", 17.0):
		_all(func(v): v.lia_mood = "happy")
	if _once("gn_wave", 21.4):
		_all(func(v): v.kavi.pose = "wave"; v.kavi.expr = "happy")
	if _once("gn_light", 22.2):
		_all(func(v): v.goodnight_u = 0.0)
	if _once("gn_idle", 24.0):
		_all(func(v): v.kavi.pose = "idle")
	if _once("form", 26.8):
		_all(func(v): v.lia_mood = "heart")
		_all(func(v): create_tween().tween_property(v, "heart_form", 1.0, 2.2))
	if _once("send", 29.2):
		_all(func(v): v.heart_u = 0.0; v.heart_form = 0.0)
	if _once("arrive", 34.6):
		_all(func(v): v.kavi.expr = "wow")
	if _once("love1", 35.9):
		_all(func(v): v.kavi.expr = "heart")
	if _once("thanks", 37.6):
		_all(func(v): v.thanks_u = 0.0; v.lia_mood = "happy")
	if _once("sched", 40.6):
		_all(func(v): v.kavi.expr = "happy")
	if _once("env", 41.6):
		_env_t = 0.0
	if _once("okay", 44.5):
		_all(func(v): v.lia_mood = "happy")
	if _once("forever", 46.5):
		_all(func(v): v.lia_mood = "heart"; v.kavi.expr = "calm")
	if _once("letters", 53.3):
		_all(func(v): v.letters_t = 0.0; v.lia_mood = "happy"; v.kavi.expr = "happy")
	if _once("dawn1", 56.6):
		_all(func(v): v.set_palette("dawn", 2.2))
	if _once("night1", 59.5):
		_all(func(v): v.set_palette("night", 2.5))
	if _once("prince", 66.7):
		_all(func(v): v.lia_mood = "heart"; v.lia_facing = -1.0; v.kavi.expr = "calm")
	if _once("fairy", 70.4):
		_all(func(v): v.kavi.expr = "happy")
	if _once("pout", 72.6):
		_all(func(v): v.lia_mood = "pout"; v.lia_facing = 1.0; v.kavi.expr = "sweat")
	if _once("robots", 74.8):
		_all(func(v): v.kavi.expr = "think")
	if _once("silly", 77.2):
		_all(func(v): v.lia_mood = "happy"; v.lia_facing = -1.0; v.kavi.expr = "laugh")
	if _once("rose", 80.0):
		_all(func(v): v.set_palette("rose", 3.5); v.kavi.expr = "calm"; v.lia_mood = "normal")
	if _once("meet", 84.0):
		_all(func(v): v.meet_t = 0.0; v.kavi.expr = "heart")
	if _once("lia_love", 88.5):
		_all(func(v): v.lia_mood = "heart")
	if _once("cold", 93.3):
		_all(func(v): v.set_palette("cold", 0.5); v.meet_t = -1.0; v.kavi.expr = "happy"; v.lia_mood = "normal"; v.kavi.pose = "wave")
	if _once("undelivered", 96.1):
		_all(func(v): v.kavi.expr = "wow"; v.kavi.pose = "idle")
	if _once("unavailable", 98.1):
		_all(func(v): v.kavi.expr = "scared")
	if _once("relays", 99.0):
		_all(func(v): v.relay_out_t = 0.0)
	if _once("lia_q", 100.4):
		_all(func(v): v.kavi.expr = "think")
	if _once("cry", 104.1):
		_all(func(v): v.kavi.expr = "cry"; v.lia_mood = "pout")
	if _once("wait", 106.7):
		_all(func(v): v.kavi.pose = "sit"; v.kavi.expr = "calm")
		_all(func(v): create_tween().tween_property(v, "moon", Vector2(1560, 300), 6.0))
	if _once("sleepy", 109.8):
		_all(func(v): v.kavi.expr = "sleepy")
	if _once("dawn2", 111.5):
		_all(func(v): v.set_palette("dawn", 5.0))
	if _once("stand", 112.9):
		_all(func(v): v.kavi.pose = "idle"; v.kavi.expr = "grumpy")
	if _once("feet", 113.6):
		_all(func(v): v.kavi.expr = "happy")

# ------------------------------------------------------------------ comic close-ups over the world
func _layouts() -> void:
	var want := ""
	for l in LAYOUTS:
		if t >= float(l[0]) and t < float(l[1]):
			want = l[2]
	if want != layout:
		layout = want
		_build_layout(want)
	dim.color.a = move_toward(dim.color.a, 0.5 if layout != "" else 0.0, get_process_delta_time() * 1.5)
	for p in panels:
		var v = views[p.view][1]
		_frame(v, p.subject, p.depth, p.zoom, p.centre)
		p.poly.modulate.a = move_toward(p.poly.modulate.a, 1.0, get_process_delta_time() * 2.2)
	for i in views.size():
		var used := false
		for p in panels:
			used = used or p.view == i
		views[i][0].render_target_update_mode = SubViewport.UPDATE_ALWAYS if used else SubViewport.UPDATE_DISABLED
		if Vector2(views[i][0].size) != _vs():
			views[i][0].size = Vector2i(_vs())

func _build_layout(name: String) -> void:
	for p in panels:
		var tw := create_tween()
		tw.tween_property(p.poly, "modulate:a", 0.0, 0.4)
		tw.tween_callback(p.poly.queue_free)
	panels.clear()
	var vs := _vs()
	var P := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in pts:
			out.append(Vector2(q.x * vs.x, q.y * vs.y))
		return out
	match name:
		"schedule":
			_panel(0, P.call([Vector2(0.04, 0.13), Vector2(0.50, 0.10), Vector2(0.46, 0.84), Vector2(0.03, 0.86)]), Valley.KAVI_AT + Vector2(0, -105), 1.0, 3.0)
			_panel(1, P.call([Vector2(0.54, 0.15), Vector2(0.97, 0.12), Vector2(0.96, 0.86), Vector2(0.50, 0.84)]), Valley.LIA_AT + Vector2(-10, -80), Valley.LIA_DEPTH, 3.4)
		"five":
			_panel(1, P.call([Vector2(0.58, 0.13), Vector2(0.95, 0.11), Vector2(0.94, 0.46), Vector2(0.60, 0.48)]), Valley.LIA_AT + Vector2(-10, -82), Valley.LIA_DEPTH, 3.8)
			_panel(0, P.call([Vector2(0.05, 0.50), Vector2(0.42, 0.48), Vector2(0.40, 0.85), Vector2(0.06, 0.87)]), Valley.KAVI_AT + Vector2(0, -108), 1.0, 3.6)
		"prince":
			_panel(1, P.call([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0)]), Valley.LIA_AT + Vector2(-40, -80), Valley.LIA_DEPTH, 3.0)
			_panel(0, P.call([Vector2(1.0, 0.035), Vector2(1.0, 1.0), Vector2(0.035, 1.0)]), Valley.KAVI_AT + Vector2(20, -100), 1.0, 3.0)
		"apart":
			_panel(0, P.call([Vector2(0.03, 0.13), Vector2(0.49, 0.13), Vector2(0.49, 0.85), Vector2(0.03, 0.85)]), Valley.KAVI_AT + Vector2(0, -100), 1.0, 2.8)
			_panel(1, P.call([Vector2(0.51, 0.13), Vector2(0.97, 0.13), Vector2(0.97, 0.85), Vector2(0.51, 0.85)]), Valley.LIA_AT + Vector2(-10, -78), Valley.LIA_DEPTH, 3.2)

func _panel(vi: int, pts: PackedVector2Array, subject: Vector2, depth: float, zoom: float) -> void:
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.uv = pts
	poly.texture = views[vi][0].get_texture()
	poly.modulate.a = 0.0
	panel_root.add_child(poly)
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	panels.append({"poly": poly, "view": vi, "pts": pts, "subject": subject, "depth": depth, "zoom": zoom, "centre": c})

func _frame(v, subject: Vector2, depth: float, zoom: float, target: Vector2) -> void:
	var s: float = v._scale()
	var z := 1.0 + (zoom - 1.0) * depth
	var half: Vector2 = v.size * 0.5
	var shifted := (target - half) / (z * s)
	var cxy := Vector2(960, 540) + (subject - Vector2(960, 540) - shifted) / Vector2(depth, depth * 0.6)
	v.cam = Vector3(cxy.x, cxy.y, zoom)

# ------------------------------------------------------------------ words
func _text() -> void:
	var sc := _sc()
	var vs := _vs()
	var nt := ""
	var na := 0.0
	var st := ""
	var sa := 0.0
	var who := ""
	for l in LINES:
		if t >= float(l[0]) and t <= float(l[1]):
			var a := minf(minf((t - float(l[0])) / 0.5, (float(l[1]) - t) / 0.5), 1.0)
			if l[2] == "narr":
				nt = l[3]
				na = a
			else:
				st = l[3]
				sa = a
				who = l[2]
	narr.text = nt
	narr.modulate.a = na
	# like film subtitles: in the bottom cinematic bar, never over the picture
	var long := nt.length() > 62
	narr.add_theme_font_size_override("font_size", maxi(int((30 if long else 36) * sc), 14))
	narr.size = Vector2(vs.x * 0.86, vs.y * 0.09)
	narr.position = Vector2(vs.x * 0.07, vs.y * 0.91)
	speech.text = st
	speech.modulate.a = sa
	speech.add_theme_font_size_override("font_size", maxi(int((30 if st.length() > 52 else 34) * sc), 14))
	speech.add_theme_color_override("font_color", {"kavi": Color(0.80, 1.0, 0.98), "lia": Color(1.0, 0.86, 0.94), "sys": Color(1.0, 0.72, 0.38)}.get(who, Color.WHITE))
	speech.size = Vector2(vs.x * 0.86, vs.y * 0.09)
	speech.position = Vector2(vs.x * 0.07, vs.y * 0.91)

func _draw_overlay(ci: Node2D) -> void:
	# soft cream borders around the close-ups
	for p in panels:
		var a: float = p.poly.modulate.a
		if a <= 0.01:
			continue
		var loop: PackedVector2Array = p.pts.duplicate()
		loop.append(p.pts[0])
		var sh := PackedVector2Array()
		for q in loop:
			sh.append(q + Vector2(6, 8))
		ci.draw_polyline(sh, Color(0, 0, 0, 0.4 * a), 9.0, true)
		ci.draw_polyline(loop, Color(1.0, 0.94, 0.84, 0.92 * a), 3.0, true)
	# the schedule letter flies from his panel to hers, across the gutter
	if layout == "schedule" and _env_t >= 0.0 and _env_t < 2.2 and panels.size() == 2:
		var u := clampf(_env_t / 2.0, 0.0, 1.0)
		var e := u * u * (3.0 - 2.0 * u)
		var a2: Vector2 = panels[0].centre + Vector2(0, -_vs().y * 0.1)
		var b2: Vector2 = panels[1].centre + Vector2(0, -_vs().y * 0.1)
		var p2 := a2.lerp(b2, e) + Vector2(0, -sin(e * PI) * _vs().y * 0.14)
		var es := 54.0 * _sc()
		var r := Rect2(p2 - Vector2(es, es * 0.66) * 0.5, Vector2(es, es * 0.66))
		ci.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.25))
		ci.draw_rect(r, Color(1.0, 0.97, 0.9))
		ci.draw_polyline(PackedVector2Array([r.position, r.get_center() + Vector2(0, es * 0.08), Vector2(r.end.x, r.position.y)]), Color(0.75, 0.45, 0.5), 2.0)
		for gx in 3:
			ci.draw_line(r.position + Vector2(es * (0.25 + gx * 0.25), es * 0.34), r.position + Vector2(es * (0.25 + gx * 0.25), es * 0.6), Color(0.35, 0.55, 0.75), 1.5)
