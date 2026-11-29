extends CanvasLayer
## ART EXPERIMENT, Concept A (0.8.45): "Cinematic storybook". One directed
## shot over a painterly night valley (night_valley.gd + shaders/story/*):
## the first goodnight and Lia's first heart, with a slow camera, soft bloom,
## film grain, a vignette and thin cinematic bars. Minimal text, no boxes.

const Valley = preload("res://scripts/story/night_valley.gd")

var main
var on_done: Callable
var valley: Control
var post: ColorRect
var caption: Label
var t := 0.0
var active := false
var shots: Array = []            # capture times
var _shot_i := 0
var _fired := {}

# camera keys: [time, x, y, zoom]
const KEYS := [[0.0, 900.0, 600.0, 1.0], [3.5, 980.0, 600.0, 1.04], [6.5, 520.0, 720.0, 1.75], [10.0, 560.0, 620.0, 1.5],
	[12.5, 1420.0, 690.0, 1.65], [17.0, 1420.0, 690.0, 1.72], [21.0, 1000.0, 600.0, 1.12], [23.5, 560.0, 720.0, 1.6],
	[27.0, 600.0, 700.0, 1.62], [31.0, 960.0, 600.0, 1.0], [34.0, 960.0, 600.0, 1.0]]
# lines (provisional): [time in, time out, text, is_speech]
const LINES := [[6.9, 10.6, "“Goodnight, everyone. Sweet dreams!”", true], [11.0, 14.2, "It began with a simple goodnight.", false],
	[15.2, 19.5, "Lia sent him a little heart.", false], [24.2, 27.4, "Kavi sent one little thank you.", false],
	[28.0, 32.5, "And neither thought much of it.", false]]

func _ready() -> void:
	layer = 23
	visible = false

func play(m, done: Callable) -> void:
	main = m
	on_done = done
	for c in get_children():
		c.queue_free()
	valley = Valley.new()
	add_child(valley)
	valley.setup(main)
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/story/post.gdshader")
	pm.set_shader_parameter("letterbox", 0.075)
	pm.set_shader_parameter("bloom_k", 0.7)
	post.material = pm
	add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88))
	caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	caption.add_theme_constant_override("shadow_offset_x", 0)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	caption.add_theme_constant_override("shadow_outline_size", 10)
	if main != null:
		caption.add_theme_font_override("font", main.font_body)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	t = 0.0
	_shot_i = 0
	_fired = {}
	active = true
	visible = true
	if main != null:
		main.story_on = true
		main.kite.visible = false
		main.ui.show_none()

func _finish() -> void:
	if not active:
		return
	active = false
	visible = false
	for c in get_children():
		c.queue_free()
	if main != null:
		main.story_on = false
		main.kite.visible = true
		main.note_capture_event("art_done")
	if on_done.is_valid():
		on_done.call()

func _input(e: InputEvent) -> void:
	if active and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()

func _once(key: String, at: float) -> bool:
	if t >= at and not _fired.has(key):
		_fired[key] = true
		return true
	return false

func _process(dt: float) -> void:
	if not active:
		return
	t += dt
	# camera: smooth between keys
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if t >= a[0] and t <= b[0]:
			var u := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.01)
			u = u * u * (3.0 - 2.0 * u)
			valley.cam = Vector3(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u))
	# the moment
	if _once("wave", 6.8):
		valley.kavi.pose = "wave"
		valley.kavi.expr = "happy"
	if _once("light", 8.0):
		valley.goodnight_u = 0.0
		valley.kavi.pose = "idle"
	if _once("read", 13.4):
		valley.lia_mood = "happy"
	if _once("form", 15.0):
		valley.lia_mood = "heart"
		create_tween().tween_property(valley, "heart_form", 1.0, 2.0)
	if _once("send", 17.2):
		valley.heart_u = 0.0
		valley.heart_form = 0.0
		if main != null:
			main.synth.play("bell", 1.5, -10.0)
	if _once("got", 22.6):
		valley.kavi.expr = "heart"
		if main != null:
			main.synth.play("bell", 1.8, -8.0)
	if _once("thanks", 24.4):
		valley.thanks_u = 0.0
	if _once("calm", 28.0):
		valley.kavi.expr = "calm"
		valley.lia_mood = "normal"
	# captions fade in and out
	var s: float = valley._scale()
	caption.add_theme_font_size_override("font_size", maxi(int(36 * s), 15))
	caption.offset_top = -170.0 * s
	caption.offset_bottom = -110.0 * s
	var txt := ""
	var a2 := 0.0
	for l in LINES:
		if t >= float(l[0]) and t <= float(l[1]):
			txt = l[2]
			a2 = minf(minf((t - float(l[0])) / 0.6, (float(l[1]) - t) / 0.6), 1.0)
	caption.text = txt
	caption.modulate.a = a2
	if t > 33.5:
		_finish()
	if _shot_i < shots.size() and t >= float(shots[_shot_i]) and main != null:
		_shot_i += 1
		main._take_shot("a%02d" % _shot_i)
