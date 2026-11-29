extends CanvasLayer
## ART EXPERIMENT, Concept C (0.8.45): "Premium animated graphic novel".
## Pages on a deep ink-blue paper; each panel is a live camera on the same
## painterly valley (night_valley.gd), cut to any shape (Polygon2D with the
## viewport's texture), with thin cream borders, sequential reveals,
## full-bleed close-ups, an asymmetrical tilted inset and a diagonal split in
## which the heart flies across the gutter. Restrained cross-fades only.

const Valley = preload("res://scripts/story/night_valley.gd")
const KiteView = preload("res://scripts/kite_view.gd")
const Painter = preload("res://scripts/painter.gd")
const Art = preload("res://scripts/art.gd")

var main
var on_done: Callable
var active := false
var t := 0.0
var shots: Array = []
var _shot_i := 0
var _fired := {}

var paper: ColorRect
var views: Array = []          # [SubViewport, valley]
var panels: Array = []         # {poly: Polygon2D, view: int, pts, a, born, cam, tilt}
var page_root: Node2D
var overlay: Node2D            # borders, the heart across gutters, balloons
var post: ColorRect
var labels: Array = []
var page := -1
var heart_screen_u := -1.0

func _ready() -> void:
	layer = 23
	visible = false

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

func play(m, done: Callable) -> void:
	main = m
	on_done = done
	for c in get_children():
		c.queue_free()
	views.clear()
	panels.clear()
	labels.clear()
	paper = ColorRect.new()
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/story/paper.gdshader")
	paper.material = pm
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		var sv := SubViewport.new()
		sv.size = Vector2i(_vs())
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(sv)
		var v = Valley.new()
		sv.add_child(v)
		v.setup(main)
		views.append([sv, v])
	page_root = Node2D.new()
	add_child(page_root)
	overlay = Painter.new()
	overlay.fn = _draw_overlay
	add_child(overlay)
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pp := ShaderMaterial.new()
	pp.shader = load("res://shaders/story/post.gdshader")
	pp.set_shader_parameter("bloom_k", 0.45)
	pp.set_shader_parameter("vignette_k", 0.35)
	post.material = pp
	add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t = 0.0
	_shot_i = 0
	_fired = {}
	page = -1
	heart_screen_u = -1.0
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
	views.clear()
	panels.clear()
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

# ------------------------------------------------------------------ panels
## A panel: a shape on the page showing view `vi`, framed so the world point
## `subject` (at `depth`, with `zoom`) sits at the panel's centre.
func _panel(vi: int, pts: PackedVector2Array, subject: Vector2, depth: float, zoom: float, born: float, tilt := 0.0) -> void:
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.uv = pts
	poly.texture = views[vi][0].get_texture()
	poly.modulate.a = 0.0
	page_root.add_child(poly)
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	panels.append({"poly": poly, "view": vi, "pts": pts, "born": born, "subject": subject, "depth": depth, "zoom": zoom, "centre": c, "tilt": tilt})

func _frame(vi: int, subject: Vector2, depth: float, zoom: float, target: Vector2) -> void:
	var v = views[vi][1]
	var s: float = v._scale()
	var z := 1.0 + (zoom - 1.0) * depth
	var half: Vector2 = v.size * 0.5
	var shifted := (target - half) / (z * s)
	var cxy := Vector2(960, 540) + (subject - Vector2(960, 540) - shifted) / Vector2(depth, depth * 0.6)
	v.cam = Vector3(cxy.x, cxy.y, zoom)

func _clear_page() -> void:
	for p in panels:
		var tw := create_tween()
		tw.tween_property(p.poly, "modulate:a", 0.0, 0.5)
		tw.tween_callback(p.poly.queue_free)
	panels.clear()
	for l in labels:
		l.queue_free()
	labels.clear()

func _caption(text: String, at: Vector2, w: float, born: float, speech := false) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sc: float = minf(_vs().x / 1920.0, _vs().y / 1080.0)
	l.add_theme_font_size_override("font_size", maxi(int((30 if speech else 26) * sc), 13))
	l.add_theme_color_override("font_color", Color(0.15, 0.09, 0.13))
	if main != null:
		l.add_theme_font_override("font", main.font_body)
	l.position = at
	l.size = Vector2(w, 70.0 * sc)
	l.modulate.a = 0.0
	l.set_meta("born", born)
	l.set_meta("speech", speech)
	add_child(l)
	move_child(l, post.get_index())
	labels.append(l)

# ------------------------------------------------------------------ pages
func _page(n: int) -> void:
	page = n
	_clear_page()
	var vs := _vs()
	var g := 22.0 * minf(vs.x / 1920.0, vs.y / 1080.0)   # gutter
	var V := func(x: float, y: float) -> Vector2: return Vector2(x * vs.x, y * vs.y)
	match n:
		0:
			# three panels: a wide establishing strip, Kavi close, the light rising
			_panel(0, PackedVector2Array([V.call(0.03, 0.04), V.call(0.97, 0.04), V.call(0.97, 0.40), V.call(0.03, 0.40)]), Vector2(975, 760), 0.92, 0.92, t)
			_panel(1, PackedVector2Array([V.call(0.03, 0.40) + Vector2(0, g), V.call(0.64, 0.40) + Vector2(0, g), V.call(0.64, 0.96), V.call(0.03, 0.96)]), Valley.KAVI_AT + Vector2(0, -95), 1.0, 3.2, t + 1.6)
			_panel(2, PackedVector2Array([V.call(0.64, 0.40) + Vector2(g, g), V.call(0.97, 0.40) + Vector2(0, g), V.call(0.97, 0.96), V.call(0.64, 0.96) + Vector2(g, 0)]), Vector2(700, 380), 1.0, 1.5, t + 3.6)
			_caption("“Goodnight, everyone. Sweet dreams!”", V.call(0.10, 0.475), vs.x * 0.30, t + 2.4, true)
		1:
			# a full-bleed close-up of Lia, with a small tilted inset of her hands
			_panel(0, PackedVector2Array([V.call(0.0, 0.0), V.call(1.0, 0.0), V.call(1.0, 1.0), V.call(0.0, 1.0)]), Valley.LIA_AT + Vector2(-60, -90), Valley.LIA_DEPTH, 3.4, t)
			var c: Vector2 = V.call(0.24, 0.66)
			var hw := vs.x * 0.13
			var hh := vs.y * 0.17
			var rot := -0.06
			var ins := PackedVector2Array()
			for q in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)]:
				ins.append(c + q.rotated(rot))
			_panel(1, ins, Valley.LIA_AT + Vector2(-16, -76), Valley.LIA_DEPTH, 6.0, t + 2.6, rot)
			_caption("Lia sent him a little heart.", V.call(0.62, 0.86), vs.x * 0.32, t + 3.4)
		2:
			# a diagonal split: she lets it go; he receives it
			_panel(0, PackedVector2Array([V.call(0.0, 0.0), V.call(1.0, 0.0), V.call(0.0, 1.0)]), Valley.LIA_AT + Vector2(-40, -60), Valley.LIA_DEPTH, 2.6, t)
			_panel(1, PackedVector2Array([V.call(1.0, 0.0) + Vector2(0, g * 2.0), V.call(1.0, 1.0), V.call(0.0, 1.0) + Vector2(g * 2.0, 0)]), Valley.KAVI_AT + Vector2(30, -90), 1.0, 2.8, t + 0.8)
			_caption("Kavi sent one little thank you.", V.call(0.58, 0.88), vs.x * 0.34, t + 4.8)
		3:
			_panel(0, PackedVector2Array([V.call(0.0, 0.0), V.call(1.0, 0.0), V.call(1.0, 1.0), V.call(0.0, 1.0)]), Vector2(960, 640), 0.6, 1.0, t)
			_caption("And neither thought much of it.", V.call(0.34, 0.86), vs.x * 0.32, t + 1.2)

func _process(dt: float) -> void:
	if not active:
		return
	t += dt
	var vs := _vs()
	paper.size = vs
	for v in views:
		if Vector2(v[0].size) != vs:
			v[0].size = Vector2i(vs)
	if _once("p0", 0.0):
		_page(0)
	if _once("wave", 2.2):
		_all("kavi_pose", "wave")
		_all("kavi_expr", "happy")
	if _once("light", 4.0):
		_all("goodnight_u", 0.0)
		_all("kavi_pose", "idle")
	if _once("p1", 8.5):
		_page(1)
		_all("lia_mood", "happy")
	if _once("form", 11.0):
		_all("lia_mood", "heart")
		for v in views:
			create_tween().tween_property(v[1], "heart_form", 1.0, 2.0)
	if _once("p2", 15.5):
		_page(2)
	if _once("send", 16.4):
		heart_screen_u = 0.0
		for v in views:
			v[1].heart_form = 0.0
		if main != null:
			main.synth.play("bell", 1.5, -10.0)
	if heart_screen_u >= 0.0:
		heart_screen_u = minf(heart_screen_u + dt / 3.2, 1.0)
		if heart_screen_u >= 1.0 and _once("got", 0.0):
			_all("kavi_expr", "heart")
			if main != null:
				main.synth.play("bell", 1.8, -8.0)
	if _once("thanks", 21.0):
		_all("thanks_u", 0.0)
	if _once("p3", 24.0):
		_page(3)
		_all("kavi_expr", "calm")
		_all("lia_mood", "normal")
	if t > 30.0:
		_finish()
	# frame each panel's camera and fade it in
	for p in panels:
		_frame(p.view, p.subject, p.depth, p.zoom, p.centre)
		var a := clampf((t - float(p.born)) / 0.7, 0.0, 1.0)
		if p.poly.modulate.a < a:
			p.poly.modulate.a = a
	for l in labels:
		l.modulate.a = clampf((t - float(l.get_meta("born"))) / 0.6, 0.0, 1.0)
	overlay.queue_redraw()
	if _shot_i < shots.size() and t >= float(shots[_shot_i]) and main != null:
		_shot_i += 1
		main._take_shot("cc%02d" % _shot_i)

func _all(prop: String, val) -> void:
	for v in views:
		match prop:
			"kavi_pose":
				v[1].kavi.pose = val
			"kavi_expr":
				v[1].kavi.expr = val
			_:
				v[1].set(prop, val)

## Thin cream borders with a soft shadow, caption boxes, speech balloons, and
## the heart flying across the gutter on the split page.
func _draw_overlay(ci: Node2D) -> void:
	for p in panels:
		var a: float = p.poly.modulate.a
		if a <= 0.01:
			continue
		var loop: PackedVector2Array = p.pts.duplicate()
		loop.append(p.pts[0])
		var sh := PackedVector2Array()
		for q in loop:
			sh.append(q + Vector2(5, 7))
		ci.draw_polyline(sh, Color(0, 0, 0, 0.35 * a), 8.0, true)
		ci.draw_polyline(loop, Color(1.0, 0.94, 0.84, 0.92 * a), 3.0, true)
	for l in labels:
		var a2: float = l.modulate.a
		if a2 <= 0.01:
			continue
		var r := Rect2(l.position, l.size).grow(10.0)
		if l.get_meta("speech"):
			# a soft rounded balloon with a short tail down towards the speaker
			var rr := r.grow_individual(14.0, 6.0, 14.0, 6.0)
			ci.draw_colored_polygon(Art.rrect(rr.grow(3.0), 30.0), Color(0, 0, 0, 0.22 * a2))
			ci.draw_colored_polygon(Art.rrect(rr, 28.0), Color(1.0, 0.97, 0.92, 0.97 * a2))
			var tb := Vector2(rr.position.x + rr.size.x * 0.68, rr.end.y - 2.0)
			ci.draw_colored_polygon(PackedVector2Array([tb + Vector2(-16, 0), tb + Vector2(16, 0), tb + Vector2(26, 44)]), Color(1.0, 0.97, 0.92, 0.97 * a2))
		else:
			ci.draw_rect(r, Color(1.0, 0.95, 0.86, 0.95 * a2))
			ci.draw_rect(r, Color(0.55, 0.42, 0.36, 0.5 * a2), false, 1.5)
	if page == 2 and heart_screen_u >= 0.0 and heart_screen_u < 1.0:
		var vs := _vs()
		var u := heart_screen_u
		var e := u * u * (3.0 - 2.0 * u)
		var a3 := Vector2(vs.x * 0.30, vs.y * 0.30)
		var b3 := Vector2(vs.x * 0.66, vs.y * 0.62)
		var hp := a3.lerp(b3, e) + Vector2(0, -sin(e * PI) * vs.y * 0.12)
		var hs: float = 22.0 * minf(vs.x / 1920.0, vs.y / 1080.0) * (1.0 + 0.1 * sin(t * 9.0))
		for k in 10:
			var tu := maxf(e - k * 0.03, 0.0)
			var tp := a3.lerp(b3, tu) + Vector2(0, -sin(tu * PI) * vs.y * 0.12)
			ci.draw_circle(tp, hs * 0.25 * (1.0 - k / 10.0), Color(1.0, 0.75, 0.9, 0.6 * (1.0 - k / 10.0)))
		KiteView._heart(ci, hp, hs, Color(1.0, 0.62, 0.84))
