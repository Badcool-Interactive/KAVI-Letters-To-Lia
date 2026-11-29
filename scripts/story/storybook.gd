extends CanvasLayer
## The storybook (0.8.45): plays KAVI's story panels from data
## (story_data.gd), drawn entirely in code: a procedural night/dawn sky and
## hills, the real Kavi (KiteView) and Lia (Chars.lia), hearts, letters,
## holo-screen messages, speech bubbles and narration. No images or video.
##
## The stage is a 1920 x 1080 design space, scaled to fit and centred; the
## sky and hills extend to fill wider or taller screens. Tap, click, Space or
## Enter goes on (or finishes the line being written); Esc or Skip ends it.

const Art = preload("res://scripts/art.gd")
const Chars = preload("res://scripts/chars.gd")
const KiteView = preload("res://scripts/kite_view.gd")
const Painter = preload("res://scripts/painter.gd")
const Data = preload("res://scripts/story/story_data.gd")
const Looks = preload("res://scripts/looks.gd")

signal finished(seq_id: String, skipped: bool)

const DESIGN := Vector2(1920, 1080)
const TYPE_CPS := 55.0           # letters per second while a line is written
const INK := Color(0.13, 0.07, 0.12)
const CREAM := Color(1.0, 0.97, 0.92)
const TEAL := Color(0.45, 1.0, 0.92)
const PINK := Color(1.0, 0.55, 0.78)
const AMBER := Color(1.0, 0.70, 0.35)

var main
var active := false
var seq_id := ""
var panels: Array = []
var pidx := -1
var sidx := -1
var single := false              # Story Lab: play one panel only
var preview := false             # Story Lab: don't mark as seen
var auto_step := 0.0             # captures: go on by itself after this many seconds
var shot_each := false           # captures: a screenshot after every line
var _shots := 0
var _typed_at := -1.0
var _shot_done := false
var on_done: Callable
var t := 0.0

# what is on screen (targets are tweened towards)
var bgc := {"scene": "two_homes", "dawn": 0.0, "towers": 1.0, "world": 0.0, "zoom": 1.0, "moon": 0.35}
var bgt := {}
var kv := {}                     # Kavi: x, y, sc, show, a
var li := {}                     # Lia: x, y, sc, mood, facing, show, a
var fxs: Array = []
var step_t := 0.0
var wait_left := 0.0
var typing := 1.0
var text_len := 1
var cam := 1.0
var shake := 0.0
var card := false

var root: Control
var stage: Node2D
var bg_p: Node2D
var kavi: Node2D
var lia_base: Node2D
var lia_add: Node2D
var fx_p: Node2D
var fx_add: Node2D
var narr_box: PanelContainer
var narr: Label
var talk: Label                  # speech bubble / holo text
var talk_kind := ""              # "", "kavi", "lia", "kholo", "lholo", "sys"
var hint: Label
var skip_b: Button
var veil: ColorRect
var card_box: VBoxContainer

func _ready() -> void:
	layer = 20
	visible = false
	stage = Node2D.new()
	add_child(stage)
	bg_p = Painter.new()
	bg_p.tag = "story_bg"
	bg_p.fn = _draw_bg
	stage.add_child(bg_p)
	kavi = KiteView.new()
	stage.add_child(kavi)
	lia_base = Painter.new()
	lia_base.tag = "story_lia"
	lia_base.fn = _draw_lia.bind(false)
	stage.add_child(lia_base)
	lia_add = Painter.new()
	lia_add.tag = "story_lia_add"
	lia_add.fn = _draw_lia.bind(true)
	lia_add.material = Art.grade_material(true)
	stage.add_child(lia_add)
	fx_p = Painter.new()
	fx_p.tag = "story_fx"
	fx_p.fn = _draw_fx.bind(false)
	stage.add_child(fx_p)
	fx_add = Painter.new()
	fx_add.tag = "story_fx_add"
	fx_add.fn = _draw_fx.bind(true)
	fx_add.material = Art.grade_material(true)
	stage.add_child(fx_add)
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.gui_input.connect(_on_gui)
	talk = Label.new()
	talk.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talk.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	talk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(talk)
	narr_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.07, 0.62)
	sb.set_corner_radius_all(26)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	narr_box.add_theme_stylebox_override("panel", sb)
	narr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(narr_box)
	narr = Label.new()
	narr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	narr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narr.add_theme_color_override("font_color", Color(1.0, 0.96, 0.90))
	narr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	narr_box.add_child(narr)
	hint = Label.new()
	hint.text = "▸"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.6))
	root.add_child(hint)
	skip_b = Button.new()
	skip_b.text = "Skip  ›"
	skip_b.flat = true
	skip_b.focus_mode = Control.FOCUS_NONE
	skip_b.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	skip_b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	skip_b.pressed.connect(func(): skip())
	root.add_child(skip_b)
	card_box = VBoxContainer.new()
	card_box.alignment = BoxContainer.ALIGNMENT_CENTER
	card_box.visible = false
	root.add_child(card_box)
	veil = ColorRect.new()
	veil.color = Color(0.01, 0.01, 0.03, 0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ------------------------------------------------------------------ control
## Plays a sequence. done is called when it ends (finished or skipped).
func play(seq: String, done: Callable, from_panel := 0, only_one := false, is_preview := false) -> void:
	var all: Dictionary = Data.sequences()
	if not all.has(seq):
		if done.is_valid():
			done.call()
		return
	seq_id = seq
	panels = all[seq]
	on_done = done
	single = only_one
	preview = is_preview
	active = true
	visible = true
	card = false
	card_box.visible = false
	stage.modulate.a = 1.0
	root.modulate.a = 1.0
	var font_body: Font = main.font_body if main != null else null
	for l in [narr, talk]:
		if font_body != null:
			l.add_theme_font_override("font", font_body)
	if main != null:
		kavi.set_look(Looks.compose(main.save.data.wear, "", -1))
		main.story_on = true
		main.kite.visible = false
		main.ui.show_none()
	kavi.trail_on = false
	kavi.speed = 0.0
	veil.color.a = 1.0
	_go_panel(clampi(from_panel, 0, panels.size() - 1), true)

func skip() -> void:
	if active:
		_finish(true)

func _finish(skipped: bool) -> void:
	if not active:
		return
	active = false
	card_box.visible = false
	var tw := create_tween()
	tw.tween_property(stage, "modulate:a", 0.0, 0.5)
	tw.parallel().tween_property(root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		visible = false
		if main != null:
			main.story_on = false
			main.kite.visible = true
			if not preview:
				main.save.data.story.seen[seq_id] = true
				main.save.save()
		finished.emit(seq_id, skipped)
		if main != null:
			main.note_capture_event("story_done")
		if on_done.is_valid():
			on_done.call())

func _go_panel(i: int, first := false) -> void:
	if i >= panels.size() or (single and not first):
		_finish(false)
		return
	if first:
		_apply_panel(i)
		create_tween().tween_property(veil, "color:a", 0.0, 0.6)
		return
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0, 0.28)
	tw.tween_callback(_apply_panel.bind(i))
	tw.tween_property(veil, "color:a", 0.0, 0.38)

func _apply_panel(i: int) -> void:
	pidx = i
	sidx = -1
	var p: Dictionary = panels[i]
	var b: Dictionary = p.get("bg", {})
	for k in b:
		bgc[k] = b[k]
	bgt = bgc.duplicate()
	kv = {"x": 0.3, "y": 0.75, "sc": 1.0, "show": true, "a": 1.0}
	kv.merge(p.get("kavi", {}), true)
	li = {"x": 0.8, "y": 0.75, "sc": 1.0, "mood": "normal", "facing": -1.0, "show": true, "a": 1.0}
	li.merge(p.get("lia", {}), true)
	kavi.pose = str(kv.get("pose", "idle"))
	kavi.expr = str(kv.get("face", "calm"))
	kavi.facing = float(kv.get("facing", 1.0))
	fxs.clear()
	cam = 1.0
	_next_step()

func _next_step() -> void:
	if pidx < 0:
		return
	var steps: Array = panels[pidx].steps
	sidx += 1
	if sidx >= steps.size():
		_go_panel(pidx + 1)
		return
	var s: Dictionary = steps[sidx]
	step_t = 0.0
	_typed_at = -1.0
	_shot_done = false
	wait_left = float(s.get("wait", 0.0))
	if s.has("kavi"):
		var k: Dictionary = s.kavi
		kv.merge(k, true)
		if k.has("face"):
			kavi.expr = str(k.face)
		if k.has("pose"):
			kavi.pose = str(k.pose)
		if k.has("facing"):
			kavi.facing = float(k.facing)
	if s.has("lia"):
		li.merge(s.lia, true)
	if s.has("bg"):
		bgt.merge(s.bg, true)
	var who := str(s.get("who", ""))
	_set_text(who, _txt(s))
	if s.has("event"):
		_event(str(s.event))
	if main != null and who != "":
		var pitch: float = {"kavi": 1.3, "kholo": 1.4, "lia": 1.65, "lholo": 1.7, "sys": 0.7, "narr": 1.0}.get(who, 1.0)
		if who != "narr":
			main.synth.play("ui", pitch, -9.0 if who != "sys" else -6.0)

func _txt(s: Dictionary) -> String:
	var key := str(s.get("key", ""))
	if key != "":
		var tt := tr(key)
		if tt != key:
			return tt
	return str(s.get("en", ""))

func _set_text(who: String, text: String) -> void:
	narr_box.visible = who == "narr" and text != ""
	talk.visible = who in ["kavi", "lia", "kholo", "lholo", "sys"] and text != ""
	talk_kind = who if talk.visible else ""
	narr.text = text if who == "narr" else ""
	talk.text = text if talk.visible else ""
	text_len = maxi(text.length(), 1)
	typing = 0.0 if text != "" else 1.0
	narr.visible_ratio = typing
	talk.visible_ratio = typing
	var ink: Color = INK
	if who in ["kholo", "lholo"]:
		ink = Color(0.85, 1.0, 0.97) if who == "kholo" else Color(1.0, 0.9, 0.96)
	elif who == "sys":
		ink = AMBER
	talk.add_theme_color_override("font_color", ink)

## Tap / Space: finish the line being written, else go on.
func advance() -> void:
	if not active or card:
		return
	if typing < 1.0:
		typing = 1.0
		return
	if wait_left > 0.0:
		return
	_next_step()

func _on_gui(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		advance()
		root.accept_event()

func _input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT, KEY_D:
				if card:
					_finish(false)
				else:
					advance()
			KEY_ESCAPE:
				skip()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_A:
			if card:
				_finish(false)
			else:
				advance()
		elif e.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
			skip()
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ events
func _event(name: String) -> void:
	match name:
		"title_card":
			_show_card()
		"reveal_world":
			bgt.world = 1.0
			fxs.append({"k": "fade_kavi", "t": 0.0, "dur": 1.6})
			if main != null:
				main.kite.visible = true
		"relays_dark":
			bgt.towers = 0.0
			fxs.append({"k": "relays_dark", "t": 0.0, "dur": 3.2})
		"night_passes":
			bgt.moon = 0.8
		"static_big":
			shake = 10.0
			fxs.append({"k": "static", "t": 0.0, "dur": 1.2})
		_:
			fxs.append({"k": name, "t": 0.0, "dur": {"spot_kavi": 2.6, "spot_lia": 2.6, "msg_out": 1.8, "heart_to_kavi": 2.2,
				"thanks_to_lia": 1.8, "schedule_to_lia": 2.2, "letters_many": 3.6, "sparkles": 2.6, "laugh": 2.4,
				"hmph": 2.4, "hearts_burst": 2.0, "hearts_meet": 99.0, "static": 0.7, "stand_up": 0.8}.get(name, 2.0)})

func _show_card() -> void:
	card = true
	narr_box.visible = false
	talk.visible = false
	for c in card_box.get_children():
		c.queue_free()
	var s := _scale()
	var f: Font = main.font if main != null else null
	var big := Label.new()
	big.text = "KAVI"
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_font_size_override("font_size", int(170 * s))
	big.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	big.add_theme_constant_override("outline_size", int(14 * s))
	big.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06, 0.6))
	if f != null:
		big.add_theme_font_override("font", f)
	card_box.add_child(big)
	var sub := Label.new()
	sub.text = "LETTERS TO LIA"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", int(44 * s))
	sub.add_theme_color_override("font_color", Color(1.0, 0.86, 0.62))
	if f != null:
		sub.add_theme_font_override("font", f)
	card_box.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30 * s)
	card_box.add_child(gap)
	var go := Button.new()
	go.text = "Begin your journey"
	go.flat = true
	go.add_theme_font_size_override("font_size", int(50 * s))
	go.add_theme_color_override("font_color", Color(1, 1, 1))
	go.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.6))
	if f != null:
		go.add_theme_font_override("font", f)
	go.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	go.pressed.connect(func(): _finish(false))
	card_box.add_child(go)
	card_box.visible = true
	card_box.modulate.a = 0.0
	create_tween().tween_property(card_box, "modulate:a", 1.0, 0.9)
	go.grab_focus.call_deferred()

# ------------------------------------------------------------------ frame
func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	step_t += dt
	if wait_left > 0.0:
		wait_left -= dt
		if wait_left <= 0.0 and active:
			_next_step()
	if typing < 1.0:
		typing = minf(typing + dt * TYPE_CPS / float(text_len), 1.0)
		narr.visible_ratio = typing
		talk.visible_ratio = typing
	if typing >= 1.0 and _typed_at < 0.0:
		_typed_at = step_t
	if shot_each and main != null and active and _typed_at >= 0.0 and not _shot_done and step_t > _typed_at + 0.9:
		_shot_done = true
		_shots += 1
		main._take_shot("s%02d-%s" % [_shots, str(panels[pidx].id) if pidx >= 0 else "x"])
	if auto_step > 0.0 and active and not card and _typed_at >= 0.0 and wait_left <= 0.0 and step_t > _typed_at + auto_step:
		advance()
	if auto_step > 0.0 and active and card and _typed_at >= 0.0 and step_t > _typed_at + auto_step + 1.0:
		_finish(false)
	# ease the background towards its targets
	var k := 1.0 - exp(-dt * 1.4)
	for key in ["dawn", "world", "moon"]:
		if bgt.has(key):
			bgc[key] = lerpf(float(bgc[key]), float(bgt[key]), k)
	for f in fxs.duplicate():
		f.t += dt
		if f.k == "relays_dark":
			bgc.towers = 1.0 - clampf(f.t / f.dur, 0.0, 1.0)
		if f.t > f.dur:
			fxs.erase(f)
	if not _reduced():
		cam = minf(cam + dt * 0.006, 1.05)
	shake = maxf(shake - dt * 18.0, 0.0)
	_layout()
	kavi.tick(dt)
	kavi.visible = bool(kv.get("show", true))
	var fade_k := 1.0
	for f in fxs:
		if f.k == "fade_kavi":
			fade_k = 1.0 - clampf(f.t / f.dur, 0.0, 1.0)
	if float(bgc.world) > 0.5 and fxs.filter(func(f): return f.k == "fade_kavi").is_empty():
		fade_k = 0.0
	kavi.modulate.a = fade_k
	hint.visible = active and not card and typing >= 1.0 and wait_left <= 0.0 and (narr_box.visible or talk.visible)
	hint.modulate.a = 0.5 + 0.5 * sin(t * 4.0)
	for p in [bg_p, lia_base, lia_add, fx_p, fx_add]:
		p.queue_redraw()

func _reduced() -> bool:
	return main != null and bool(main.save.data.settings.get("reduced_motion", false))

func _scale() -> float:
	var vs := get_viewport().get_visible_rect().size
	return minf(vs.x / DESIGN.x, vs.y / DESIGN.y)

## Design-space point -> screen point.
func _to_screen(p: Vector2) -> Vector2:
	return stage.transform * p

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var s := _scale()
	var z := s * cam
	var off := (vs - DESIGN * z) * 0.5
	if shake > 0.0:
		off += Vector2(sin(t * 61.0), cos(t * 53.0)) * shake * s
	stage.position = off
	stage.scale = Vector2(z, z)
	var ksc: float = float(kv.get("sc", 1.0))
	kavi.position = Vector2(float(kv.x) * DESIGN.x, float(kv.y) * DESIGN.y)
	kavi.scale = Vector2(ksc, ksc)
	# narration: a soft card along the bottom
	narr.add_theme_font_size_override("font_size", maxi(int(38 * s), 16))
	var nw := minf(vs.x * 0.86, 1500.0 * s)
	narr_box.custom_minimum_size = Vector2(nw, 0)
	narr_box.size = Vector2(nw, 0)
	narr_box.position = Vector2((vs.x - nw) * 0.5, vs.y - narr_box.size.y - 44.0 * s)
	# speech bubble / holo text above the speaker
	if talk.visible:
		var fs := maxi(int((30 if talk_kind in ["kavi", "lia"] else 32) * s), 14)
		talk.add_theme_font_size_override("font_size", fs)
		var r := _talk_rect()
		var a := _to_screen(r.position)
		var b := _to_screen(r.end)
		talk.position = a
		talk.size = b - a
	hint.add_theme_font_size_override("font_size", maxi(int(40 * s), 16))
	hint.position = Vector2(vs.x - 90.0 * s, vs.y - 96.0 * s)
	skip_b.add_theme_font_size_override("font_size", maxi(int(30 * s), 15))
	skip_b.position = Vector2(vs.x - skip_b.size.x - 36.0 * s, 26.0 * s)
	skip_b.visible = active and not card
	# where the game's own logo sits on the title screen (top left)
	card_box.position = Vector2(vs.x * 0.02, vs.y * 0.06)
	card_box.size = Vector2(vs.x * 0.54, vs.y * 0.5)

# ------------------------------------------------------------------ geometry helpers
func _kpos() -> Vector2:
	return Vector2(float(kv.x) * DESIGN.x, float(kv.y) * DESIGN.y)

func _lpos() -> Vector2:
	return Vector2(float(li.x) * DESIGN.x, float(li.y) * DESIGN.y)

func _khead() -> Vector2:
	return _kpos() + Vector2(0, -175.0 * float(kv.get("sc", 1.0)))

func _lhead() -> Vector2:
	return _lpos() + Vector2(0, -105.0 * float(li.get("sc", 1.0)) * 1.1)

## Where the current line is shown (design space).
func _talk_rect() -> Rect2:
	var w := 640.0
	var h := 120.0 if talk.text.length() > 34 else 84.0
	var anchor := _khead() if talk_kind in ["kavi", "kholo", "sys"] else _lhead()
	var c := anchor + Vector2(0, -h * 0.5 - 70.0)
	c.x = clampf(c.x, w * 0.5 + 30.0, DESIGN.x - w * 0.5 - 30.0)
	c.y = maxf(c.y, h * 0.5 + 90.0)
	return Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))

func _vis_rect() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	var inv := stage.transform.affine_inverse()
	var a: Vector2 = inv * Vector2.ZERO
	var b: Vector2 = inv * vs
	return Rect2(a, b - a).grow(40.0)

# ------------------------------------------------------------------ drawing: background
func _sky_cols() -> Array:
	var d: float = float(bgc.dawn)
	return [Color(0.035, 0.045, 0.11).lerp(Color(0.26, 0.38, 0.64), d),
		Color(0.09, 0.10, 0.24).lerp(Color(0.56, 0.56, 0.76), d),
		Color(0.32, 0.20, 0.38).lerp(Color(1.0, 0.74, 0.56), d)]

func _draw_bg(ci: Node2D) -> void:
	var a: float = 1.0 - float(bgc.world)
	if a <= 0.01:
		return
	var R := _vis_rect()
	var sky := _sky_cols()
	var y_mid := 420.0
	var y_hor := 760.0
	ci.draw_polygon(PackedVector2Array([R.position, Vector2(R.end.x, R.position.y), Vector2(R.end.x, y_mid), Vector2(R.position.x, y_mid)]),
		PackedColorArray([Color(sky[0], a), Color(sky[0], a), Color(sky[1], a), Color(sky[1], a)]))
	ci.draw_polygon(PackedVector2Array([Vector2(R.position.x, y_mid), Vector2(R.end.x, y_mid), Vector2(R.end.x, y_hor), Vector2(R.position.x, y_hor)]),
		PackedColorArray([Color(sky[1], a), Color(sky[1], a), Color(sky[2], a), Color(sky[2], a)]))
	ci.draw_rect(Rect2(R.position.x, y_hor, R.size.x, R.end.y - y_hor), Color(sky[2], a))
	# stars, fading with the dawn
	var sa: float = (1.0 - float(bgc.dawn)) * a
	if sa > 0.02:
		for i in 140:
			var p := Vector2(R.position.x + Art.hash01(i, 11) * R.size.x, R.position.y + Art.hash01(i, 12) * (650.0 - R.position.y))
			var tw := 0.55 + 0.45 * sin(t * (0.8 + Art.hash01(i, 13) * 2.0) + i)
			var r := 1.2 + Art.hash01(i, 14) * 2.2
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.5, Vector2(r, r)), Color(0.92, 0.95, 1.0, sa * tw * 0.9))
	# the moon (moves across the sky as the night passes)
	var mu: float = float(bgc.moon)
	var mp := Vector2(lerpf(300.0, 1620.0, mu), 250.0 - sin(mu * PI) * 110.0)
	var ma: float = a * (1.0 - float(bgc.dawn) * 0.7)
	Art.glow(ci, mp, 170.0, Color(0.75, 0.82, 1.0, 0.22 * ma))
	ci.draw_circle(mp, 46.0, Color(0.96, 0.95, 0.88, ma))
	ci.draw_circle(mp + Vector2(14, -8), 40.0, Color(sky[0], ma * 0.0))
	match str(bgc.scene):
		"two_homes":
			_scene_two_homes(ci, a)
		"alone":
			_scene_alone(ci, a)

## A wavy ridge across the screen, filled down to the bottom.
func _ridge(ci: Node2D, y0: float, amp: float, freq: float, seed: float, col: Color) -> PackedVector2Array:
	var R := _vis_rect()
	var pts := PackedVector2Array()
	var x := R.position.x
	while x <= R.end.x + 40.0:
		pts.append(Vector2(x, y0 + sin(x * freq + seed) * amp + sin(x * freq * 2.7 + seed * 1.7) * amp * 0.35))
		x += 30.0
	var poly := pts.duplicate()
	poly.append(Vector2(R.end.x + 40.0, R.end.y))
	poly.append(Vector2(R.position.x, R.end.y))
	ci.draw_colored_polygon(poly, col)
	return pts

func _ridge_y(pts: PackedVector2Array, x: float) -> float:
	for i in pts.size() - 1:
		if pts[i].x <= x and pts[i + 1].x >= x:
			return lerpf(pts[i].y, pts[i + 1].y, (x - pts[i].x) / maxf(pts[i + 1].x - pts[i].x, 1.0))
	return pts[pts.size() - 1].y

func _hill_col(depth: float, a: float) -> Color:
	var night := Color(0.07, 0.08, 0.17).lerp(Color(0.15, 0.15, 0.30), depth)
	var day := Color(0.20, 0.24, 0.36).lerp(Color(0.42, 0.44, 0.60), depth)
	var c := night.lerp(day, float(bgc.dawn))
	c.a = a
	return c

## The chain of relay towers along a ridge; lit from the left up to `towers`.
func _towers(ci: Node2D, pts: PackedVector2Array, xs: Array, h: float, a: float) -> void:
	var lit_n: float = float(bgc.towers) * xs.size()
	for i in xs.size():
		var x: float = xs[i]
		var by := _ridge_y(pts, x) + 6.0
		var top := Vector2(x, by - h)
		var col := _hill_col(0.15, a)
		ci.draw_line(Vector2(x - h * 0.16, by), top, col, 3.0, true)
		ci.draw_line(Vector2(x + h * 0.16, by), top, col, 3.0, true)
		ci.draw_line(Vector2(x - h * 0.08, by - h * 0.5), Vector2(x + h * 0.08, by - h * 0.5), col, 2.0)
		var on := float(i) < lit_n
		if on:
			var blink := 0.75 + 0.25 * sin(t * 2.2 + i * 1.3)
			Art.glow(ci, top, 26.0, Color(TEAL, 0.45 * a * blink))
			ci.draw_circle(top, 3.5, Color(TEAL, a))
		else:
			ci.draw_circle(top, 3.0, Color(0.25, 0.18, 0.16, a))

func _house(ci: Node2D, base: Vector2, w: float, a: float, lit := true) -> void:
	var col := _hill_col(0.0, a).darkened(0.25)
	ci.draw_rect(Rect2(base + Vector2(-w * 0.5, -w * 0.62), Vector2(w, w * 0.62 + 4.0)), col)
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.62, -w * 0.6), base + Vector2(0, -w * 1.02), base + Vector2(w * 0.62, -w * 0.6)]), col)
	ci.draw_rect(Rect2(base + Vector2(w * 0.18, -w * 1.0), Vector2(w * 0.12, w * 0.24)), col)
	if lit:
		var win := Rect2(base + Vector2(-w * 0.26, -w * 0.44), Vector2(w * 0.24, w * 0.2))
		var warm := Color(1.0, 0.78, 0.45)
		Art.glow(ci, win.get_center(), w * 0.6, Color(warm, 0.35 * a))
		ci.draw_rect(win, Color(warm, a))

func _scene_two_homes(ci: Node2D, a: float) -> void:
	var far := _ridge(ci, 650.0, 26.0, 0.0042, 1.3, _hill_col(0.85, a))
	_towers(ci, far, [600.0, 740.0, 880.0, 1020.0, 1160.0, 1300.0], 58.0, a)
	_ridge(ci, 720.0, 18.0, 0.0061, 4.1, _hill_col(0.55, a))
	# a river in the valley between the two homes
	ci.draw_colored_polygon(Art.ellipse(Vector2(960, 772), Vector2(330, 16), 32), Color(0.55, 0.62, 0.95, 0.20 * a))
	# the two home hills
	var lh := Art.ellipse(Vector2(326, 1074), Vector2(620, 210), 48)
	var rh := Art.ellipse(Vector2(1594, 1074), Vector2(620, 210), 48)
	ci.draw_colored_polygon(lh, _hill_col(0.0, a))
	ci.draw_colored_polygon(rh, _hill_col(0.0, a))
	_house(ci, Vector2(120, 880), 130.0, a)
	_house(ci, Vector2(1800, 880), 130.0, a)
	ci.draw_rect(Rect2(_vis_rect().position.x, 1070.0, _vis_rect().size.x, 400.0), _hill_col(0.0, a))

func _scene_alone(ci: Node2D, a: float) -> void:
	var far := _ridge(ci, 600.0, 30.0, 0.0038, 2.2, _hill_col(0.85, a))
	_towers(ci, far, [960.0, 1120.0, 1280.0, 1440.0, 1600.0, 1760.0], 72.0, a)
	_ridge(ci, 700.0, 22.0, 0.0052, 0.7, _hill_col(0.5, a))
	# Kavi's own hill and house, close up
	var R := _vis_rect()
	var pts := PackedVector2Array()
	var x := R.position.x
	while x <= R.end.x + 40.0:
		pts.append(Vector2(x, 864.0 + maxf(0.0, (x - 1100.0)) * 0.05 + sin(x * 0.004) * 6.0))
		x += 30.0
	pts.append(Vector2(R.end.x + 40.0, R.end.y))
	pts.append(Vector2(R.position.x, R.end.y))
	ci.draw_colored_polygon(pts, _hill_col(0.0, a))
	_house(ci, Vector2(300, 868), 230.0, a, true)
	# a little lamp post by the door
	var lp := Vector2(560, 866)
	ci.draw_line(lp, lp + Vector2(0, -150), _hill_col(0.0, a).darkened(0.3), 6.0)
	Art.glow(ci, lp + Vector2(0, -156), 60.0, Color(1.0, 0.8, 0.5, 0.35 * a))
	ci.draw_circle(lp + Vector2(0, -156), 9.0, Color(1.0, 0.86, 0.6, a))

# ------------------------------------------------------------------ drawing: Lia
func _draw_lia(ci: Node2D, add: bool) -> void:
	if not bool(li.get("show", true)):
		return
	var sc: float = float(li.get("sc", 1.0)) * 1.1
	Chars.lia(ci, _lpos(), add, t, str(li.get("mood", "normal")), float(li.get("facing", -1.0)), sc)

# ------------------------------------------------------------------ drawing: effects and text frames
func _arc(a: Vector2, b: Vector2, u: float, lift: float) -> Vector2:
	var p := a.lerp(b, u)
	return p + Vector2(0, -sin(u * PI) * lift)

func _envelope(ci: Node2D, c: Vector2, sz: float, col: Color, grid := false) -> void:
	var r := Rect2(c - Vector2(sz, sz * 0.66) * 0.5, Vector2(sz, sz * 0.66))
	ci.draw_rect(r, col)
	ci.draw_polyline(PackedVector2Array([r.position, r.get_center() + Vector2(0, sz * 0.06), Vector2(r.end.x, r.position.y)]), Color(0.75, 0.45, 0.5, col.a), 2.0)
	if grid:
		for gx in 3:
			ci.draw_line(r.position + Vector2(sz * (0.25 + gx * 0.25), sz * 0.3), r.position + Vector2(sz * (0.25 + gx * 0.25), sz * 0.6), Color(0.3, 0.5, 0.7, col.a), 1.0)

func _draw_fx(ci: Node2D, add: bool) -> void:
	var kh := _khead()
	var lh := _lhead()
	for f in fxs:
		var u: float = clampf(f.t / f.dur, 0.0, 1.0)
		match str(f.k):
			"spot_kavi", "spot_lia":
				if add:
					var c := _kpos() if f.k == "spot_kavi" else _lpos()
					var s: float = float(kv.get("sc", 1.0)) if f.k == "spot_kavi" else float(li.get("sc", 1.0))
					Art.glow(ci, c + Vector2(0, -80.0 * s), 220.0 * s, Color(1.0, 0.85, 0.6, 0.35 * sin(u * PI)))
			"msg_out":
				for j in 3:
					var dst := kh + Vector2((j - 1) * 520.0, -420.0)
					var p := _arc(kh, dst, ease(u, 0.6), 120.0)
					if add:
						Art.glow(ci, p, 26.0, Color(TEAL, 0.7 * (1.0 - u)))
					else:
						ci.draw_circle(p, 5.0, Color(TEAL.lightened(0.4), 1.0 - u))
			"heart_to_kavi", "hearts_burst", "hearts_meet":
				if f.k == "heart_to_kavi":
					var p2 := _arc(lh, kh + Vector2(0, -30), ease(u, 0.7), 260.0)
					if add:
						Art.glow(ci, p2, 46.0, Color(PINK, 0.6))
					else:
						KiteView._heart(ci, p2, 14.0 + 4.0 * sin(t * 8.0), PINK)
				elif f.k == "hearts_burst":
					for j in 8:
						var ang := -PI * 0.5 + (j - 3.5) * 0.28
						var p3 := kh + Vector2(cos(ang), sin(ang)) * (40.0 + u * 230.0) + Vector2(0, u * u * 60.0)
						if not add:
							KiteView._heart(ci, p3, 10.0 * (1.0 - u * 0.5), Color(PINK, 1.0 - u))
				else:
					var meet := Vector2(960, 330)
					var k2 := clampf(f.t / 2.2, 0.0, 1.0)
					var pa := _arc(kh, meet, ease(k2, 0.6), 80.0)
					var pb := _arc(lh, meet, ease(k2, 0.6), 80.0)
					if k2 < 1.0:
						if not add:
							KiteView._heart(ci, pa, 12.0, PINK)
							KiteView._heart(ci, pb, 12.0, PINK)
					else:
						var pulse := 1.0 + 0.08 * sin(t * 3.0)
						if add:
							Art.glow(ci, meet, 160.0 * pulse, Color(PINK, 0.35))
						else:
							KiteView._heart(ci, meet, 34.0 * pulse * minf((f.t - 2.2) * 3.0 + 0.4, 1.0), PINK)
			"thanks_to_lia", "schedule_to_lia":
				var p4 := _arc(kh, lh + Vector2(0, -20), ease(u, 0.7), 230.0)
				if not add:
					if f.k == "schedule_to_lia":
						_envelope(ci, p4, 44.0, CREAM, true)
					else:
						ci.draw_circle(p4, 6.0, TEAL.lightened(0.3))
				else:
					Art.glow(ci, p4, 34.0, Color(TEAL if f.k == "thanks_to_lia" else Color(1.0, 0.9, 0.6), 0.5))
			"letters_many":
				for j in 18:
					var d := Art.hash01(j, 31) * 0.5
					var v := clampf((f.t - d * f.dur) / (f.dur * 0.55), 0.0, 1.0)
					if v <= 0.0 or v >= 1.0:
						continue
					var to_lia := j % 2 == 0
					var a0 := kh if to_lia else lh
					var b0 := lh if to_lia else kh
					var p5 := _arc(a0, b0, v, 180.0 + Art.hash01(j, 32) * 160.0)
					if not add:
						_envelope(ci, p5, 30.0, Color(CREAM, sin(v * PI)))
			"sparkles", "laugh":
				for j in 10:
					var base := kh if j % 2 == 0 else lh
					var p6 := base + Vector2((Art.hash01(j, 41) - 0.5) * 160.0, -40.0 - Art.hash01(j, 42) * 120.0 - u * 50.0)
					var al := sin(u * PI)
					if f.k == "laugh" and not add and main != null and j < 4:
						ci.draw_string(main.font_body, p6, "ha!", HORIZONTAL_ALIGNMENT_CENTER, -1, 28, Color(1.0, 0.95, 0.8, al))
					elif add:
						Art.glow(ci, p6, 14.0, Color(1.0, 0.9, 0.6, 0.6 * al))
			"hmph":
				if not add and main != null:
					var p7 := lh + Vector2(70, -30 - u * 20.0)
					ci.draw_circle(p7 + Vector2(-8, 4), 16.0, Color(1, 1, 1, 0.5 * (1.0 - u)))
					ci.draw_circle(p7 + Vector2(10, 0), 20.0, Color(1, 1, 1, 0.5 * (1.0 - u)))
					ci.draw_string(main.font_body, p7 + Vector2(-60, -30), "hmph!", HORIZONTAL_ALIGNMENT_CENTER, 120, 30, Color(1.0, 0.85, 0.9, 1.0 - u))
			"static":
				if not add:
					var r := _talk_rect()
					for j in 7:
						var yy := r.position.y + Art.hash01(j + int(t * 20.0), 51) * r.size.y
						ci.draw_rect(Rect2(r.position.x - 20.0 + Art.hash01(j, 52) * 60.0, yy, r.size.x * (0.4 + Art.hash01(j, 53) * 0.6), 3.0), Color(AMBER, 0.6 * (1.0 - u)))
			"stand_up":
				if not add:
					for j in 5:
						var p8 := _kpos() + Vector2((j - 2) * 22.0 * (1.0 + u), -6.0 - u * 20.0)
						ci.draw_circle(p8, 8.0 * (1.0 - u), Color(1, 1, 1, 0.35 * (1.0 - u)))
	# the frame behind the current line: a speech bubble or a holo screen
	if talk.visible and talk.text != "":
		_draw_talk_frame(ci, add)

func _draw_talk_frame(ci: Node2D, add: bool) -> void:
	var r := _talk_rect()
	# shrink the frame to the text (measured in design pixels)
	var w := r.size.x
	if main != null and main.font_body != null:
		var fs := 30 if talk_kind in ["kavi", "lia"] else 32
		w = minf(r.size.x, main.font_body.get_string_size(talk.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 80.0)
	var fr := Rect2(Vector2(r.get_center().x - w * 0.5, r.position.y), Vector2(w, r.size.y))
	var anchor := _khead() if talk_kind in ["kavi", "kholo", "sys"] else _lhead()
	if talk_kind in ["kavi", "lia"]:
		if add:
			return
		ci.draw_colored_polygon(Art.rrect(fr.grow(3.0), 26.0), Color(0.05, 0.03, 0.06, 0.35))
		ci.draw_colored_polygon(Art.rrect(fr, 24.0), CREAM)
		var tip_x := clampf(anchor.x, fr.position.x + 40.0, fr.end.x - 40.0)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(tip_x - 18.0, fr.end.y - 2.0), Vector2(tip_x + 18.0, fr.end.y - 2.0), Vector2(anchor.x, anchor.y - 34.0)]), CREAM)
	else:
		# a little holo screen projected from the antenna
		var col: Color = TEAL if talk_kind == "kholo" else (PINK if talk_kind == "lholo" else AMBER)
		if add:
			Art.glow(ci, fr.get_center(), w * 0.55, Color(col, 0.16))
			ci.draw_line(anchor + Vector2(0, -20), Vector2(fr.get_center().x, fr.end.y), Color(col, 0.5), 2.0)
			return
		ci.draw_colored_polygon(Art.rrect(fr, 18.0), Color(0.03, 0.08, 0.11, 0.88))
		var edge := Art.rrect(fr, 18.0)
		edge.append(edge[0])
		ci.draw_polyline(edge, Color(col, 0.85), 3.0, true)
		# scan lines
		for j in int(fr.size.y / 8.0):
			ci.draw_line(Vector2(fr.position.x + 10.0, fr.position.y + 6.0 + j * 8.0), Vector2(fr.end.x - 10.0, fr.position.y + 6.0 + j * 8.0), Color(col, 0.05), 1.0)
