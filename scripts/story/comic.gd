extends CanvasLayer
## PROTOTYPE (0.8.45, owner: "a living, animated romantic graphic novel, not a
## slideshow"): a living top-down storybook map that shows the distance
## between Kavi's and Lia's homes and the state of the relay network, with
## animated comic panels that grow out of the homes for the close moments.
## Everything is drawn in code: the map, the rooms behind the windows, the
## real Kavi (KiteView) and Lia (Chars.lia), clipped into slanted panels with
## soft cream borders. Lines are PROVISIONAL.
##
## Reusable parts: MapView-style painter (_draw_map), ComicPanel (a clip-mask node
## whose children are only visible inside its polygon), bubbles and captions.
## The beats (BEATS) drive everything; tap / Space goes on, Esc skips.

const Art = preload("res://scripts/art.gd")
const Chars = preload("res://scripts/chars.gd")
const KiteView = preload("res://scripts/kite_view.gd")
const Painter = preload("res://scripts/painter.gd")
const Looks = preload("res://scripts/looks.gd")

const DESIGN := Vector2(1920, 1080)
const MAP := Vector2(2400, 1350)
const KAVI_HOME := Vector2(380, 1040)
const LIA_HOME := Vector2(2040, 300)
const CREAM := Color(1.0, 0.96, 0.89)
const INK := Color(0.13, 0.07, 0.12)
const TEAL := Color(0.45, 1.0, 0.92)
const PINK := Color(1.0, 0.55, 0.78)
const AMBER := Color(1.0, 0.70, 0.35)
const TYPE_CPS := 50.0

## A comic panel: a polygon that grows out of a point. Its children (room,
## character) are clipped to the polygon (clip_children).
class ComicPanel extends Node2D:
	var pts := PackedVector2Array()
	var origin := Vector2.ZERO
	var k := 0.0
	var target_k := 0.0
	func cur() -> PackedVector2Array:
		var e := 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)
		var out := PackedVector2Array()
		for p in pts:
			out.append(origin.lerp(p, e))
		return out
	func bounds() -> Rect2:
		var r := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			r = r.expand(p)
		return r
	func _draw() -> void:
		if k > 0.001:
			draw_colored_polygon(cur(), Color.WHITE)

var main
var active := false
var on_done: Callable
var t := 0.0
var bi := -1
var beat_t := 0.0
var wait_left := 0.0
var auto_step := 0.0
var shot_each := false
var _shots := 0
var _shot_done := false
var _typed_at := -1.0

# the map's state
var cam_c := MAP * 0.5
var cam_z := 0.8
var cam_from := {"c": MAP * 0.5, "z": 0.8}
var cam_to := {"c": MAP * 0.5, "z": 0.8}
var cam_u := 1.0
var cam_dur := 1.6
var night := 1.0
var night_to := 1.0
var dawn := 0.0
var dawn_to := 0.0
var outage_t := -1.0
var heart_t := -1.0
var walker_t := -1.0
var map_a := 1.0

var panels := {}                 # id -> ComicPanel
var actors := {}                 # id -> {"who", "node"/"mood", "pos", "sc", "flip"}
var bubbles: Array = []          # {panel, text, box(Rect2 design), tail(Vector2), style, label}
var typing := 1.0
var caption_text := ""

var stage: Node2D
var map_p: Node2D
var panel_root: Node2D
var frames: Node2D
var frames_add: Node2D
var root: Control
var caption: PanelContainer
var caption_l: Label
var skip_b: Button
var hint: Label
var veil: ColorRect

func _ready() -> void:
	layer = 21
	visible = false
	stage = Node2D.new()
	add_child(stage)
	map_p = Painter.new()
	map_p.tag = "comic_map"
	map_p.fn = _draw_map
	stage.add_child(map_p)
	panel_root = Node2D.new()
	stage.add_child(panel_root)
	frames = Painter.new()
	frames.tag = "comic_frames"
	frames.fn = _draw_frames.bind(false)
	stage.add_child(frames)
	frames_add = Painter.new()
	frames_add.tag = "comic_frames_add"
	frames_add.fn = _draw_frames.bind(true)
	frames_add.material = Art.grade_material(true)
	stage.add_child(frames_add)
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.gui_input.connect(_on_gui)
	caption = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	caption.add_theme_stylebox_override("panel", sb)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(caption)
	caption_l = Label.new()
	caption_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_l.add_theme_color_override("font_color", INK)
	caption.add_child(caption_l)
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
	skip_b.pressed.connect(func(): _finish())
	root.add_child(skip_b)
	veil = ColorRect.new()
	veil.color = Color(0.01, 0.01, 0.03, 0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ------------------------------------------------------------------ the prototype beats (PROVISIONAL lines)
## Each beat: cam (map view), map changes, panels to open/close, faces,
## bubbles (several at once), a caption; "wait" = goes on by itself.
static func beats() -> Array:
	var A := [Vector2(960, 60), Vector2(1880, 30), Vector2(1900, 540), Vector2(1010, 590)]       # Lia, upper right
	var B := [Vector2(30, 500), Vector2(920, 470), Vector2(960, 1050), Vector2(50, 1060)]        # Kavi, lower left
	var E := [Vector2(24, 24), Vector2(1860, 24), Vector2(24, 1030)]                             # outage: Kavi, upper-left half
	var F := [Vector2(1896, 56), Vector2(1896, 1056), Vector2(64, 1056)]                         # outage: Lia, lower-right half
	var G := [Vector2(140, 40), Vector2(1080, 70), Vector2(1000, 1040), Vector2(60, 1010)]       # sunrise: Kavi, tall
	return [
		# 1. a romantic conversation in comic panels
		{"cam": "both", "caption": "Every night, the little lights between their homes carried their words.", "map": {"night": 1.0}},
		{"open": [{"id": "A", "pts": A, "from": "lia", "room": "lia_night", "who": "lia", "mood": "happy", "at": Vector2(1470, 780), "sc": 4.6, "flip": -1.0}],
			"say": [{"p": "A", "text": "Kavi! Did you eat today? Tell me the truth.", "box": Rect2(1040, 100, 560, 130), "tail": Vector2(1420, 320)}]},
		{"open": [{"id": "B", "pts": B, "from": "kavi", "room": "kavi_night", "who": "kavi", "face": "sweat", "at": Vector2(470, 1270), "sc": 4.4, "flip": 1.0}],
			"say": [{"p": "B", "text": "...Does a battery count as food?", "box": Rect2(400, 520, 500, 100), "tail": Vector2(500, 690)}]},
		{"face": {"A": "pout", "B": "laugh"},
			"say": [{"p": "A", "text": "KAVI.", "box": Rect2(1100, 120, 220, 96), "tail": Vector2(1420, 320), "style": "shout"},
				{"p": "B", "text": "Hehe!", "box": Rect2(600, 540, 220, 86), "tail": Vector2(520, 690)}]},
		{"face": {"A": "heart"}, "say": [{"p": "A", "text": "Go charge properly. Then call me. I miss your voice.", "box": Rect2(1030, 90, 600, 130), "tail": Vector2(1420, 320)}]},
		{"face": {"B": "heart"}, "say": [{"p": "B", "text": "Charging! Calling! Missing you!", "box": Rect2(380, 520, 520, 96), "tail": Vector2(500, 690)}]},
		{"face": {"A": "happy"}, "say": [{"p": "A", "text": "Goodnight, my silly robot. ♡", "box": Rect2(1060, 100, 520, 100), "tail": Vector2(1420, 320)}]},
		# 2. back to the map: her heart travels the tower line to him
		{"close": ["A", "B"], "cam": "route", "heart": true, "caption": "Her little hearts always found their way to him.", "wait": 4.2},
		{"open": [{"id": "D", "pts": [Vector2(560, 250), Vector2(1060, 230), Vector2(1080, 640), Vector2(580, 660)], "from": "kavi", "room": "kavi_night", "who": "kavi", "face": "heart", "at": Vector2(820, 750), "sc": 2.6, "flip": 1.0}],
			"say": [{"p": "D", "text": "♡ received!", "box": Rect2(600, 262, 300, 80), "tail": Vector2(800, 400), "style": "holo"}]},
		# 3. the outage, in a gentle split panel
		{"close": ["D"], "cam": "both", "caption": "Then, one night...", "outage": true, "wait": 3.6},
		{"open": [{"id": "E", "pts": E, "from": "kavi", "room": "kavi_night", "who": "kavi", "face": "happy", "at": Vector2(520, 810), "sc": 3.4, "flip": 1.0},
				{"id": "F", "pts": F, "from": "lia", "room": "lia_night", "who": "lia", "mood": "normal", "at": Vector2(1520, 1010), "sc": 4.0, "flip": -1.0}],
			"say": [{"p": "E", "text": "Goodnight, my princess ♡", "box": Rect2(560, 130, 480, 90), "tail": Vector2(520, 360), "style": "holo"}]},
		{"face": {"E": "wow"}, "say": [{"p": "E", "text": "Message not delivered", "box": Rect2(560, 130, 420, 84), "tail": Vector2(520, 360), "style": "sys"},
			{"p": "F", "text": "Kavi? Why is it so quiet tonight?", "box": Rect2(900, 720, 500, 110), "tail": Vector2(1450, 660)}]},
		{"face": {"E": "think", "F": "pout"}, "say": [{"p": "E", "text": "Lia?", "box": Rect2(620, 150, 180, 84), "tail": Vector2(540, 370)},
			{"p": "F", "text": "Kavi...?", "box": Rect2(1080, 740, 240, 86), "tail": Vector2(1450, 660)}]},
		{"caption": "Under the same dark sky, they both waited.", "face": {"E": "sleepy"}},
		# 4. sunrise: Kavi decides
		{"close": ["E", "F"], "cam": "kavi", "map": {"dawn": 1.0}, "caption": "By morning, the network was still silent.", "wait": 3.4},
		{"open": [{"id": "G", "pts": G, "from": "kavi", "room": "kavi_dawn", "who": "kavi", "face": "grumpy", "at": Vector2(560, 1080), "sc": 4.2, "flip": 1.0}],
			"say": [{"p": "G", "text": "If the signal can't reach her...", "box": Rect2(300, 110, 540, 100), "tail": Vector2(560, 520)}]},
		{"face": {"G": "focus"}, "say": [{"p": "G", "text": "...then I'll carry it to her myself.", "box": Rect2(260, 110, 620, 100), "tail": Vector2(560, 520)}]},
		{"close": ["G"], "cam": "route", "walker": true, "caption": "One little robot. One very long road.", "wait": 3.8},
		{"end": true},
	]

# ------------------------------------------------------------------ control
func play(done: Callable) -> void:
	on_done = done
	active = true
	visible = true
	t = 0.0
	bi = -1
	night = 1.0
	night_to = 1.0
	dawn = 0.0
	dawn_to = 0.0
	outage_t = -1.0
	heart_t = -1.0
	walker_t = -1.0
	map_a = 1.0
	stage.modulate.a = 1.0
	root.modulate.a = 1.0
	_set_cam("both", true)
	for id in panels.keys():
		panels[id].queue_free()
	panels.clear()
	actors.clear()
	_clear_bubbles()
	caption_text = ""
	if main != null:
		main.story_on = true
		main.kite.visible = false
		main.ui.show_none()
		caption_l.add_theme_font_override("font", main.font_body)
	veil.color.a = 1.0
	create_tween().tween_property(veil, "color:a", 0.0, 0.7)
	_next()

func _finish() -> void:
	if not active:
		return
	active = false
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0, 0.5)
	tw.tween_callback(func():
		visible = false
		veil.color.a = 0.0
		for id in panels.keys():
			panels[id].queue_free()
		panels.clear()
		actors.clear()
		_clear_bubbles()
		if main != null:
			main.story_on = false
			main.kite.visible = true
			main.note_capture_event("comic_done")
		if on_done.is_valid():
			on_done.call())

func _next() -> void:
	var all := beats()
	bi += 1
	if bi >= all.size():
		_finish()
		return
	var b: Dictionary = all[bi]
	beat_t = 0.0
	_typed_at = -1.0
	_shot_done = false
	wait_left = float(b.get("wait", 0.0))
	if b.has("end"):
		_end()
		return
	if b.has("cam"):
		_set_cam(str(b.cam))
	if b.has("map"):
		var m: Dictionary = b.map
		night_to = float(m.get("night", night_to))
		dawn_to = float(m.get("dawn", dawn_to))
	if b.get("heart", false):
		heart_t = 0.0
	if b.get("outage", false):
		outage_t = 0.0
	if b.get("walker", false):
		walker_t = 0.0
	if b.has("close"):
		for id in b.close:
			if panels.has(id):
				panels[id].target_k = 0.0
	if b.has("open"):
		for o in b.open:
			_open(o)
	if b.has("face"):
		var f: Dictionary = b.face
		for id in f:
			if actors.has(id):
				_set_face(id, str(f[id]))
	_clear_bubbles()
	if b.has("say"):
		for s in b.say:
			_bubble(s)
	caption_text = str(b.get("caption", ""))
	caption_l.text = caption_text
	caption.visible = caption_text != ""
	typing = 0.0 if (caption_text != "" or not bubbles.is_empty()) else 1.0
	_apply_typing()
	if main != null and not bubbles.is_empty():
		main.synth.play("ui", 1.6 if str(bubbles[0].panel) in ["A", "F"] else 1.3, -10.0)

func _end() -> void:
	# hand over to the storybook's last panel: Kavi steps outside into the
	# live game world and the title card appears
	active = false
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0, 0.6)
	tw.tween_callback(_hand_over)

func _hand_over() -> void:
	visible = false
	veil.color.a = 0.0
	for id in panels.keys():
		panels[id].queue_free()
	panels.clear()
	actors.clear()
	_clear_bubbles()
	if main == null:
		return
	main.storybook.auto_step = auto_step
	main.storybook.shot_each = shot_each
	main.storybook.play("opening", _after_story, 8, true, true)

func _after_story() -> void:
	main.note_capture_event("comic_done")
	if on_done.is_valid():
		on_done.call()

func advance() -> void:
	if not active:
		return
	if typing < 1.0:
		typing = 1.0
		_apply_typing()
		return
	if wait_left > 0.0:
		return
	_next()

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
				advance()
			KEY_ESCAPE:
				_finish()
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ the map camera
func _view(name: String) -> Dictionary:
	match name:
		"lia":
			return {"c": LIA_HOME + Vector2(0, 40), "z": 2.1}
		"kavi":
			return {"c": KAVI_HOME + Vector2(60, -60), "z": 2.0}
		"route":
			return {"c": MAP * 0.5 + Vector2(0, 20), "z": 0.92}
	return {"c": MAP * 0.5, "z": minf(DESIGN.x / MAP.x, DESIGN.y / MAP.y) * 1.02}

func _set_cam(name: String, snap := false) -> void:
	cam_from = {"c": cam_c, "z": cam_z}
	cam_to = _view(name)
	cam_u = 1.0 if snap else 0.0
	if snap:
		cam_c = cam_to.c
		cam_z = cam_to.z

## Map point -> design point (through the camera).
func _m2d(p: Vector2) -> Vector2:
	return DESIGN * 0.5 + (p - cam_c) * cam_z

# ------------------------------------------------------------------ panels and actors
func _open(o: Dictionary) -> void:
	var id := str(o.id)
	if panels.has(id):
		panels[id].queue_free()
	var pn := ComicPanel.new()
	pn.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	for p in o.pts:
		pn.pts.append(p)
	pn.origin = _m2d(LIA_HOME if str(o.get("from", "")) == "lia" else KAVI_HOME)
	pn.target_k = 1.0
	panel_root.add_child(pn)
	panels[id] = pn
	var room := Painter.new()
	room.tag = "comic_room"
	room.fn = _draw_room.bind(pn, str(o.get("room", "kavi_night")))
	pn.add_child(room)
	var who := str(o.get("who", ""))
	var at: Vector2 = o.get("at", pn.bounds().get_center())
	var sc: float = float(o.get("sc", 3.0))
	var flip: float = float(o.get("flip", 1.0))
	if who == "kavi":
		var kv := KiteView.new()
		pn.add_child(kv)
		if main != null:
			kv.set_look(Looks.compose(main.save.data.wear, "", -1))
		kv.trail_on = false
		kv.speed = 0.0
		kv.pose = "idle"
		kv.expr = str(o.get("face", "calm"))
		kv.facing = flip
		kv.position = at
		kv.scale = Vector2(sc, sc)
		actors[id] = {"who": "kavi", "node": kv}
	elif who == "lia":
		var st := {"who": "lia", "mood": str(o.get("mood", "normal")), "pos": at, "sc": sc, "flip": flip}
		actors[id] = st
		for add in [false, true]:
			var lp := Painter.new()
			lp.tag = "comic_lia"
			lp.fn = _draw_lia_in.bind(id, add)
			if add:
				lp.material = Art.grade_material(true)
			pn.add_child(lp)

func _set_face(id: String, f: String) -> void:
	var a: Dictionary = actors[id]
	if a.who == "kavi":
		a.node.expr = f
	else:
		a.mood = f

func _draw_lia_in(ci: Node2D, id: String, add: bool) -> void:
	if not actors.has(id):
		return
	var a: Dictionary = actors[id]
	Chars.lia(ci, a.pos, add, t, str(a.mood), float(a.flip), float(a.sc) * 1.1)

# ------------------------------------------------------------------ bubbles and captions
func _bubble(s: Dictionary) -> void:
	var l := Label.new()
	l.text = str(s.text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := str(s.get("style", "speech"))
	l.add_theme_color_override("font_color", INK if style in ["speech", "shout"] else (Color(0.85, 1.0, 0.97) if style == "holo" else AMBER))
	if main != null:
		l.add_theme_font_override("font", main.font if style == "shout" else main.font_body)
	root.add_child(l)
	root.move_child(l, caption.get_index())
	bubbles.append({"panel": str(s.p), "text": str(s.text), "box": s.box, "tail": s.tail, "style": style, "label": l})

func _clear_bubbles() -> void:
	for b in bubbles:
		b.label.queue_free()
	bubbles.clear()

func _apply_typing() -> void:
	for b in bubbles:
		b.label.visible_ratio = typing
	caption_l.visible_ratio = typing

# ------------------------------------------------------------------ frame
func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	beat_t += dt
	if wait_left > 0.0:
		wait_left -= dt
		if wait_left <= 0.0 and active:
			_next()
	if typing < 1.0:
		var n := maxi(caption_text.length(), 1)
		for b in bubbles:
			n = maxi(n, str(b.text).length())
		typing = minf(typing + dt * TYPE_CPS / float(n), 1.0)
		_apply_typing()
	if typing >= 1.0 and _typed_at < 0.0:
		_typed_at = beat_t
	if shot_each and main != null and active and _typed_at >= 0.0 and not _shot_done and beat_t > _typed_at + 1.0 \
			and (wait_left <= 0.0 or beat_t > 2.6):
		_shot_done = true
		_shots += 1
		main._take_shot("c%02d" % _shots)
	if auto_step > 0.0 and active and _typed_at >= 0.0 and wait_left <= 0.0 and beat_t > _typed_at + auto_step:
		advance()
	# camera
	if cam_u < 1.0:
		cam_u = minf(cam_u + dt / cam_dur, 1.0)
		var e := 0.5 - 0.5 * cos(cam_u * PI)
		cam_c = (cam_from.c as Vector2).lerp(cam_to.c, e)
		cam_z = lerpf(float(cam_from.z), float(cam_to.z), e)
	night = move_toward(night, night_to, dt * 0.5)
	dawn = move_toward(dawn, dawn_to, dt * 0.35)
	if outage_t >= 0.0:
		outage_t += dt
	if heart_t >= 0.0:
		heart_t += dt
	if walker_t >= 0.0:
		walker_t += dt
	for id in panels.keys():
		var pn: ComicPanel = panels[id]
		pn.k = move_toward(pn.k, pn.target_k, dt * (2.2 if pn.target_k > pn.k else 3.0))
		pn.origin = _m2d(LIA_HOME if _panel_from_lia(id) else KAVI_HOME)
		pn.queue_redraw()
		for c in pn.get_children():
			if c is KiteView:
				c.tick(dt)
			c.queue_redraw()
		if pn.k <= 0.0 and pn.target_k <= 0.0:
			pn.queue_free()
			panels.erase(id)
			actors.erase(id)
	_layout()
	for p in [map_p, frames, frames_add]:
		p.queue_redraw()
	hint.visible = active and typing >= 1.0 and wait_left <= 0.0
	hint.modulate.a = 0.5 + 0.5 * sin(t * 4.0)

func _panel_from_lia(id: String) -> bool:
	return id in ["A", "F"]

func _scale() -> float:
	var vs := get_viewport().get_visible_rect().size
	return minf(vs.x / DESIGN.x, vs.y / DESIGN.y)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	var s := _scale()
	stage.scale = Vector2(s, s)
	stage.position = (vs - DESIGN * s) * 0.5
	for b in bubbles:
		var r: Rect2 = b.box
		var a: Vector2 = stage.transform * r.position
		var e: Vector2 = stage.transform * r.end
		b.label.position = a + Vector2(14, 8) * s
		b.label.size = e - a - Vector2(28, 16) * s
		b.label.add_theme_font_size_override("font_size", maxi(int((40 if b.style == "shout" else 30) * s), 13))
		var pn: ComicPanel = panels.get(b.panel)
		b.label.modulate.a = pn.k if pn != null else 1.0
	caption_l.add_theme_font_size_override("font_size", maxi(int(30 * s), 14))
	caption.custom_minimum_size = Vector2(minf(720.0 * s, vs.x * 0.8), 0)
	caption.size = Vector2(caption.custom_minimum_size.x, 0)
	caption.position = Vector2(40.0 * s + stage.position.x * 0.0, 36.0 * s)
	hint.add_theme_font_size_override("font_size", maxi(int(40 * s), 16))
	hint.position = Vector2(vs.x - 90.0 * s, vs.y - 96.0 * s)
	skip_b.add_theme_font_size_override("font_size", maxi(int(30 * s), 15))
	skip_b.position = Vector2(vs.x - skip_b.size.x - 36.0 * s, 26.0 * s)

# ------------------------------------------------------------------ drawing: the map
func _route(u: float) -> Vector2:
	# Kavi's home (south-west, by the sea) to Lia's (north-east, by the mountains)
	var p0 := KAVI_HOME
	var p1 := Vector2(1000, 1060)
	var p2 := Vector2(1320, 360)
	var p3 := LIA_HOME
	var v := 1.0 - u
	return p0 * v * v * v + p1 * 3.0 * v * v * u + p2 * 3.0 * v * u * u + p3 * u * u * u

const TOWER_U := [0.13, 0.25, 0.37, 0.5, 0.63, 0.75, 0.87]

## 1 = lit, 0 = dark. During the outage the middle goes first, flickering.
func _tower_lit(i: int) -> float:
	if outage_t < 0.0:
		return 1.0
	var off := 0.3 + absf(i - 3) * 0.42
	if outage_t < off - 0.6:
		return 1.0
	if outage_t < off:
		return 1.0 if fmod(outage_t * 13.0 + i, 1.0) < 0.55 else 0.15
	return 0.0

func _draw_map(ci: Node2D) -> void:
	var xf := Transform2D(0.0, Vector2(cam_z, cam_z), 0.0, DESIGN * 0.5 - cam_c * cam_z)
	ci.draw_set_transform_matrix(xf)
	var land_n := Color(0.17, 0.27, 0.29)
	var land_d := Color(0.46, 0.58, 0.44)
	var light := clampf(dawn, 0.0, 1.0)
	var land := land_n.lerp(land_d, light)
	ci.draw_rect(Rect2(Vector2(-1200, -800), MAP + Vector2(2400, 1600)), land.darkened(0.15))
	ci.draw_rect(Rect2(Vector2.ZERO, MAP), land)
	# soft fields
	for i in 14:
		var c := Vector2(Art.hash01(i, 301) * MAP.x, Art.hash01(i, 302) * MAP.y)
		ci.draw_colored_polygon(Art.ellipse(c, Vector2(120 + Art.hash01(i, 303) * 160, 60 + Art.hash01(i, 304) * 70), 20, Art.hash01(i, 305) * PI), land.lightened((0.05 + 0.04 * Art.hash01(i, 306)) * (0.4 + 0.6 * light)))
	# the sea (south-west) with a soft shore
	var sea_n := Color(0.07, 0.11, 0.24)
	var sea := sea_n.lerp(Color(0.38, 0.62, 0.80), light)
	var shore := PackedVector2Array([Vector2(-1200, 1350), Vector2(-1200, 760), Vector2(0, 760), Vector2(160, 830), Vector2(250, 960), Vector2(230, 1120), Vector2(320, 1250), Vector2(560, 1350), Vector2(560, 2200), Vector2(-1200, 2200)])
	ci.draw_colored_polygon(shore, sea)
	for w in 6:
		var y := 900.0 + w * 70.0
		ci.draw_line(Vector2(-200, y + sin(t + w) * 6.0), Vector2(150 - w * 10.0, y + 10.0 + sin(t + w) * 6.0), Color(1, 1, 1, 0.08), 3.0)
	# the great river, winding north to south through the middle
	var river := PackedVector2Array()
	for k in 40:
		var y2 := -100.0 + k * 40.0
		river.append(Vector2(1240 + sin(y2 * 0.006) * 140.0 + sin(y2 * 0.017) * 30.0, y2))
	ci.draw_polyline(river, sea.lightened(0.1), 34.0, true)
	ci.draw_polyline(river, Color(1, 1, 1, 0.06 + 0.06 * light), 8.0, true)
	# mountains in the north-east (Lia's side) and a ridge in the middle
	for i in 16:
		var mp := Vector2(1500 + Art.hash01(i, 311) * 900.0, 60 + Art.hash01(i, 312) * 420.0)
		if mp.distance_to(LIA_HOME) < 170.0:
			continue
		_mountain(ci, mp, 50.0 + Art.hash01(i, 313) * 50.0, light)
	for i in 7:
		_mountain(ci, Vector2(780 + i * 70.0 + Art.hash01(i, 314) * 30.0, 380 + Art.hash01(i, 315) * 120.0), 40.0 + Art.hash01(i, 316) * 25.0, light)
	# forests
	for f in 70:
		var fp := Vector2(Art.hash01(f, 321) * MAP.x, Art.hash01(f, 322) * MAP.y)
		if fp.distance_to(KAVI_HOME) < 140.0 or fp.distance_to(LIA_HOME) < 140.0 or fp.x < 420.0 and fp.y > 760.0:
			continue
		var tc := Color(0.07, 0.13, 0.13).lerp(Color(0.24, 0.40, 0.28), light)
		for j in 4:
			var tp := fp + Vector2(Art.hash01(f * 4 + j, 323) * 50.0 - 25.0, Art.hash01(f * 4 + j, 324) * 40.0 - 20.0)
			ci.draw_circle(tp + Vector2(3, 4), 14.0, Color(0, 0, 0, 0.18))
			ci.draw_circle(tp, 14.0, tc)
			ci.draw_circle(tp + Vector2(-4, -4), 6.0, tc.lightened(0.12))
	# the road between the homes (dotted), with a bridge over the river
	var prev := _route(0.0)
	for k in range(1, 121):
		var p := _route(k / 120.0)
		if k % 2 == 0:
			ci.draw_line(prev, p, Color(CREAM, 0.35 + 0.2 * light), 5.0, true)
		prev = p
	# the homes
	_home(ci, KAVI_HOME, false, light)
	_home(ci, LIA_HOME, true, light)
	# the relay chain: lines and towers
	var tp2: Array = []
	for u in TOWER_U:
		tp2.append(_route(u) + Vector2(0, -60))
	for i in tp2.size() - 1:
		var lit := minf(_tower_lit(i), _tower_lit(i + 1))
		var a: Vector2 = tp2[i]
		var b: Vector2 = tp2[i + 1]
		if lit > 0.5:
			ci.draw_line(a, b, Color(TEAL, 0.35), 3.0, true)
		else:
			for d in 8:
				if d % 2 == 0:
					ci.draw_line(a.lerp(b, d / 8.0), a.lerp(b, (d + 1) / 8.0), Color(AMBER, 0.18), 2.0)
	# the night: a soft dark wash, then the lights on top
	var nc := Color(0.02, 0.03, 0.12, 0.28 * night * (1.0 - light))
	ci.draw_rect(Rect2(Vector2(-1200, -800), MAP + Vector2(2400, 1600)), nc)
	if light > 0.01:
		# sunrise from the east (Lia's side)
		ci.draw_polygon(PackedVector2Array([Vector2(-1200, -800), Vector2(MAP.x + 1200, -800), Vector2(MAP.x + 1200, MAP.y + 800), Vector2(-1200, MAP.y + 800)]),
			PackedColorArray([Color(1.0, 0.7, 0.4, 0.0), Color(1.0, 0.72, 0.45, 0.28 * light), Color(1.0, 0.72, 0.45, 0.22 * light), Color(1.0, 0.7, 0.4, 0.0)]))
	for i in tp2.size():
		var lit2 := _tower_lit(i)
		var tpp: Vector2 = tp2[i]
		ci.draw_line(tpp + Vector2(0, 60), tpp, Color(0.04, 0.05, 0.08, 0.8), 4.0)
		ci.draw_circle(tpp + Vector2(0, 60), 9.0, Color(0.04, 0.05, 0.08, 0.6))
		if lit2 > 0.1:
			Art.glow(ci, tpp, 40.0, Color(TEAL, 0.5 * lit2))
			ci.draw_circle(tpp, 7.0, Color(TEAL.lightened(0.3), lit2))
		else:
			ci.draw_circle(tpp, 6.0, Color(0.35, 0.22, 0.18))
	# fireflies drifting over the forests at night
	if light < 0.6:
		for j in 40:
			var fp2 := Vector2(Art.hash01(j, 331) * MAP.x, Art.hash01(j, 332) * MAP.y) + Vector2(sin(t * 0.6 + j) * 20.0, cos(t * 0.5 + j * 1.3) * 14.0)
			var fa := (0.5 + 0.5 * sin(t * 2.3 + j * 2.1)) * (1.0 - light / 0.6)
			Art.glow(ci, fp2, 10.0, Color(1.0, 0.9, 0.5, 0.5 * fa))
	# little pulses of words travelling the lit line
	if outage_t < 0.0:
		for j in 6:
			var u2 := fmod(t * 0.07 + j / 6.0, 1.0)
			var to_lia := j % 2 == 0
			var uu := lerpf(TOWER_U[0], TOWER_U[TOWER_U.size() - 1], u2 if to_lia else 1.0 - u2)
			Art.glow(ci, _route(uu) + Vector2(0, -60), 16.0, Color(TEAL, 0.7))
	# her heart, travelling the tower line to him
	if heart_t >= 0.0 and heart_t < 4.2:
		var hu := clampf(heart_t / 3.6, 0.0, 1.0)
		var hp := _route(1.0 - hu) + Vector2(0, -60 - sin(hu * PI) * 40.0)
		if hu >= 0.999:
			hp = KAVI_HOME + Vector2(0, -40)
		Art.glow(ci, hp, 46.0, Color(PINK, 0.6))
		KiteView._heart(ci, hp, 16.0 + 3.0 * sin(t * 9.0), PINK)
	# Kavi setting off along the road (a little map token)
	if walker_t >= 0.0:
		var wu := clampf(walker_t / 6.0, 0.0, 0.16)
		var wp := _route(wu)
		ci.draw_circle(wp + Vector2(0, 4), 18.0, Color(0, 0, 0, 0.3))
		ci.draw_circle(wp, 18.0, Color(0.96, 0.97, 0.99))
		ci.draw_circle(wp, 12.0, Color(0.05, 0.07, 0.12))
		ci.draw_circle(wp + Vector2(-4, -1), 2.5, Color(0.4, 1.0, 1.0))
		ci.draw_circle(wp + Vector2(4, -1), 2.5, Color(0.4, 1.0, 1.0))
		ci.draw_line(wp + Vector2(10, -14), wp + Vector2(16, -26), Color(1.0, 0.5, 0.2), 3.0)
	# names
	if main != null:
		ci.draw_string(main.font_body, KAVI_HOME + Vector2(-60, 70), "Kavi", HORIZONTAL_ALIGNMENT_CENTER, 120, 30, Color(CREAM, 0.8))
		ci.draw_string(main.font_body, LIA_HOME + Vector2(-60, 70), "Lia", HORIZONTAL_ALIGNMENT_CENTER, 120, 30, Color(CREAM, 0.8))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	# a soft vignette around the storybook map
	var vs := DESIGN
	var vc := Color(0.01, 0.01, 0.04, 0.55)
	for e in 2:
		var w := 160.0 - e * 70.0
		ci.draw_rect(Rect2(-400, -400, vs.x + 800, 400 + w * 0.6), Color(vc, 0.3))
		ci.draw_rect(Rect2(-400, vs.y - w * 0.6, vs.x + 800, 400 + w * 0.6), Color(vc, 0.3))

func _mountain(ci: Node2D, p: Vector2, s: float, light: float) -> void:
	var base := Color(0.16, 0.19, 0.26).lerp(Color(0.52, 0.55, 0.62), light)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s, s * 0.55), p + Vector2(0, -s * 0.6), p + Vector2(s, s * 0.55)]), base)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s * 0.6), p + Vector2(s, s * 0.55), p + Vector2(s * 0.15, s * 0.55)]), base.darkened(0.3))
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.3, -s * 0.15), p + Vector2(0, -s * 0.6), p + Vector2(s * 0.3, -s * 0.15)]), Color(0.92, 0.94, 1.0, 0.85).lerp(base, 0.2))

func _home(ci: Node2D, p: Vector2, lia: bool, light: float) -> void:
	# a little garden around it (Lia's has flowers)
	ci.draw_circle(p, 74.0, Color(0, 0, 0, 0.12))
	ci.draw_circle(p, 66.0, Color(0.20, 0.32, 0.24).lerp(Color(0.52, 0.70, 0.46), light))
	if lia:
		for i in 14:
			var a := i / 14.0 * TAU
			ci.draw_circle(p + Vector2(cos(a), sin(a)) * 56.0, 6.0, PINK if i % 2 == 0 else Color(1.0, 0.85, 0.5))
	var roof := Color(0.55, 0.30, 0.30) if lia else Color(0.30, 0.38, 0.55)
	var r := Rect2(p - Vector2(34, 26), Vector2(68, 52))
	ci.draw_rect(r.grow(3.0), Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.get_center().y), Vector2(r.position.x, r.get_center().y)]), roof.lightened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), r.end, Vector2(r.position.x, r.end.y)]), roof)
	# a warm lit window (brighter at night)
	var wc := Color(1.0, 0.8, 0.45)
	Art.glow(ci, p + Vector2(0, 40), 60.0, Color(wc, 0.45 * (1.0 - light * 0.7)))
	ci.draw_rect(Rect2(p + Vector2(-8, 26), Vector2(16, 8)), wc)

# ------------------------------------------------------------------ drawing: rooms inside the panels
func _draw_room(ci: Node2D, pn: ComicPanel, kind: String) -> void:
	var r := pn.bounds().grow(40.0)
	var dawn_room := kind.ends_with("dawn")
	var lia := kind.begins_with("lia")
	var wall_top := Color(0.16, 0.12, 0.24) if not dawn_room else Color(0.42, 0.33, 0.40)
	var wall_bot := Color(0.09, 0.07, 0.15) if not dawn_room else Color(0.30, 0.22, 0.30)
	if lia:
		wall_top = wall_top.lerp(Color(0.30, 0.14, 0.26), 0.4)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([wall_top, wall_top, wall_bot, wall_bot]))
	# the window: night sky (or sunrise), stars, the same moon in both homes
	var ww := r.size.x * 0.34
	var wh := r.size.y * 0.42
	var wx := r.position.x + (r.size.x * 0.12 if lia else r.size.x - ww - r.size.x * 0.10)
	var wy := r.position.y + r.size.y * 0.16
	var win := Rect2(wx, wy, ww, wh)
	var sky_a := Color(0.05, 0.07, 0.18) if not dawn_room else Color(0.98, 0.70, 0.48)
	var sky_b := Color(0.20, 0.14, 0.34) if not dawn_room else Color(1.0, 0.86, 0.62)
	ci.draw_rect(win.grow(10.0), Color(0.05, 0.03, 0.06))
	ci.draw_polygon(PackedVector2Array([win.position, Vector2(win.end.x, win.position.y), win.end, Vector2(win.position.x, win.end.y)]),
		PackedColorArray([sky_a, sky_a, sky_b, sky_b]))
	if not dawn_room:
		for i in 24:
			var sp := win.position + Vector2(Art.hash01(i, 401) * win.size.x, Art.hash01(i, 402) * win.size.y * 0.8)
			ci.draw_rect(Rect2(sp, Vector2(2.5, 2.5)), Color(1, 1, 1, 0.5 + 0.5 * sin(t * 2.0 + i)))
		var mp := win.position + win.size * Vector2(0.62, 0.32)
		Art.glow(ci, mp, ww * 0.35, Color(0.75, 0.82, 1.0, 0.25))
		ci.draw_circle(mp, ww * 0.09, Color(0.96, 0.95, 0.88))
	else:
		var sp2 := win.position + win.size * Vector2(0.5, 0.95)
		Art.glow(ci, sp2, ww * 0.6, Color(1.0, 0.85, 0.55, 0.6))
		ci.draw_circle(sp2, ww * 0.13, Color(1.0, 0.95, 0.80))
	# window frame cross
	ci.draw_line(win.position + Vector2(ww * 0.5, 0), win.position + Vector2(ww * 0.5, wh), Color(0.05, 0.03, 0.06), 8.0)
	ci.draw_line(win.position + Vector2(0, wh * 0.5), win.position + Vector2(ww, wh * 0.5), Color(0.05, 0.03, 0.06), 8.0)
	# the sill: Lia's flower pot, Kavi's little toolbox and his stack of letters
	var sill_y := win.end.y + 12.0
	ci.draw_rect(Rect2(win.position.x - 24, sill_y - 8, ww + 48, 16), Color(0.32, 0.22, 0.24))
	if lia:
		var pot := Vector2(win.position.x + ww * 0.78, sill_y - 8)
		ci.draw_colored_polygon(PackedVector2Array([pot + Vector2(-26, -40), pot + Vector2(26, -40), pot + Vector2(18, 0), pot + Vector2(-18, 0)]), Color(0.78, 0.42, 0.34))
		for i in 5:
			var fp := pot + Vector2(-24 + i * 12, -60 - (i % 2) * 18)
			ci.draw_line(pot + Vector2(-10 + i * 5, -40), fp, Color(0.3, 0.6, 0.35), 3.0)
			ci.draw_circle(fp, 9.0, PINK if i % 2 == 0 else Color(1.0, 0.85, 0.5))
	else:
		var tb := Vector2(win.position.x + ww * 0.18, sill_y - 8)
		ci.draw_rect(Rect2(tb + Vector2(-30, -34), Vector2(60, 34)), Color(0.85, 0.35, 0.25))
		ci.draw_rect(Rect2(tb + Vector2(-12, -44), Vector2(24, 10)), Color(0.85, 0.35, 0.25).darkened(0.3))
		for i in 3:
			ci.draw_rect(Rect2(tb + Vector2(50, -12 - i * 9), Vector2(54, 8)), CREAM.darkened(i * 0.06))
	# a warm lamp glow in the room
	var lamp := r.position + Vector2(r.size.x * (0.86 if lia else 0.14), r.size.y * 0.30)
	if not dawn_room:
		Art.glow(ci, lamp, r.size.x * 0.32, Color(1.0, 0.75, 0.45, 0.22))
	else:
		# morning light falling in through the window
		ci.draw_polygon(PackedVector2Array([win.position, Vector2(win.end.x, win.position.y), Vector2(win.end.x + ww * 0.6, r.end.y), Vector2(win.position.x - ww * 0.2, r.end.y)]),
			PackedColorArray([Color(1.0, 0.85, 0.6, 0.18), Color(1.0, 0.85, 0.6, 0.18), Color(1.0, 0.85, 0.6, 0.0), Color(1.0, 0.85, 0.6, 0.0)]))

# ------------------------------------------------------------------ drawing: panel frames, bubbles
func _draw_frames(ci: Node2D, add: bool) -> void:
	for id in panels:
		var pn: ComicPanel = panels[id]
		if pn.k <= 0.001:
			continue
		var c := pn.cur()
		var loop := c.duplicate()
		loop.append(c[0])
		if add:
			continue
		# a soft shadow outside, a cream border, a thin inner line
		var sh := PackedVector2Array()
		for p in loop:
			sh.append(p + Vector2(8, 10))
		ci.draw_polyline(sh, Color(0, 0, 0, 0.28 * pn.k), 12.0, true)
		ci.draw_polyline(loop, Color(CREAM, pn.k), 9.0, true)
		ci.draw_polyline(loop, Color(0.85, 0.72, 0.62, 0.6 * pn.k), 2.0, true)
	# bubbles above the panels
	for b in bubbles:
		var pn2: ComicPanel = panels.get(b.panel)
		var a: float = pn2.k if pn2 != null else 1.0
		if a <= 0.05:
			continue
		var r: Rect2 = b.box
		var tail: Vector2 = b.tail
		var style: String = b.style
		var tip_x := clampf(tail.x, r.position.x + 40.0, r.end.x - 40.0)
		var base_y := r.end.y - 2.0 if tail.y > r.end.y else r.position.y + 2.0
		if style in ["speech", "shout"]:
			if add:
				continue
			var tri := PackedVector2Array([Vector2(tip_x - 20.0, base_y), Vector2(tip_x + 20.0, base_y), tail.lerp(Vector2(tip_x, base_y), 0.35)])
			ci.draw_colored_polygon(Art.rrect(r.grow(4.0), 30.0), Color(0, 0, 0, 0.25 * a))
			ci.draw_colored_polygon(tri, Color(CREAM, a))
			if style == "shout":
				# a spiky burst for "KAVI."
				var burst := PackedVector2Array()
				var c2 := r.get_center()
				for q in 20:
					var ang := q / 20.0 * TAU
					var rad := (r.size * 0.62) * (1.0 if q % 2 == 0 else 0.84)
					burst.append(c2 + Vector2(cos(ang) * rad.x, sin(ang) * rad.y))
				ci.draw_colored_polygon(burst, Color(CREAM, a))
			else:
				ci.draw_colored_polygon(Art.rrect(r, 28.0), Color(CREAM, a))
		else:
			var col: Color = TEAL if style == "holo" else AMBER
			if add:
				Art.glow(ci, r.get_center(), r.size.x * 0.55, Color(col, 0.18 * a))
				ci.draw_line(tail, Vector2(r.get_center().x, r.end.y), Color(col, 0.5 * a), 2.0)
				continue
			ci.draw_colored_polygon(Art.rrect(r, 16.0), Color(0.03, 0.08, 0.11, 0.9 * a))
			var edge := Art.rrect(r, 16.0)
			edge.append(edge[0])
			ci.draw_polyline(edge, Color(col, 0.85 * a), 3.0, true)
