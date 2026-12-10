extends CanvasLayer
## THE OPENING as a graphic novel (0.8.46, owner: "make it like a graphical
## novel, premium and cute, easy to watch and understand ... different
## backgrounds behind the characters ... the first story as the story line and
## narration ... I like Art C, it just needs polishing").
##
## The story and every line come from story_data.gd (the opening), unchanged.
## Each of its nine scenes is one comic page of two to four panels, in Art C's
## style: cream-bordered panels on ink-blue paper, caption boxes, speech
## balloons, hearts that fly across the gutters. Every panel has its own small
## set behind the characters (Kavi's room, Lia's room, the shared sky, the
## holo screen, the letters, a meadow, the hills, the dawn road), drawn in code
## and clipped to the panel. Text stays on the page as it fills up, like a
## real comic. Tap / Space / Enter / A goes on; Esc skips.

const Data = preload("res://scripts/story/story_data.gd")
const KiteView = preload("res://scripts/kite_view.gd")
const Chars = preload("res://scripts/chars.gd")
const Painter = preload("res://scripts/painter.gd")
const Art = preload("res://scripts/art.gd")
const Looks = preload("res://scripts/looks.gd")
const WorldView = preload("res://scripts/world_view.gd")

const INK := Color(0.13, 0.07, 0.12)
const CREAM := Color(1.0, 0.96, 0.88)
const TEAL := Color(0.45, 1.0, 0.92)
const PINK := Color(1.0, 0.58, 0.80)
const AMBER := Color(1.0, 0.72, 0.36)
const CPS := 48.0                  # letters per second while a line is written
const KAVI_HEAD := 175.0           # head height above the feet at scale 1
const LIA_HEAD := 105.0

## Page layouts, one per scene of the opening. A frame: r = [x0, y0, x1, y1]
## on the page (0..1), set + p = its little set, kavi / lia = who stands in it
## (x, y = feet as a fraction of the frame, h = head height as a fraction of
## the frame height). steps[i] = the frame that line i of the scene belongs to.
const PAGES := {
	"op01": {"frames": [
		{"r": [0, 0, 1, 0.52], "set": "sky", "world": {"b": 2, "x": 1200.0, "z": 0.8, "tint": [0.62, 0.68, 0.95], "stars": 1.0}, "p": {"moon": 0.5}},
		{"r": [0, 0.52, 0.5, 1], "set": "kavi_room", "p": {}, "kavi": {"x": 0.5, "y": 0.97, "h": 0.66, "face": "calm"}},
		{"r": [0.5, 0.52, 1, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.5, "y": 0.93, "h": 0.6, "mood": "normal"}},
	], "steps": [0, 1, 2]},
	"op02": {"frames": [
		{"r": [0, 0, 0.46, 0.64], "set": "kavi_room", "p": {}, "kavi": {"x": 0.42, "y": 0.97, "h": 0.6, "face": "happy", "pose": "wave"}},
		{"r": [0.46, 0, 1, 0.32], "set": "lia_room", "p": {"wide": true}, "lia": {"x": 0.72, "y": 1.0, "h": 0.72, "mood": "normal"}},
		{"r": [0.46, 0.32, 1, 0.64], "set": "kavi_room", "p": {"wide": true}, "kavi": {"x": 0.26, "y": 1.32, "h": 1.02, "face": "calm"}},
		{"r": [0, 0.64, 1, 1], "set": "sky", "world": {"b": 2, "x": 2600.0, "z": 0.8, "tint": [0.62, 0.68, 0.95], "stars": 1.0}, "p": {"moon": 0.62, "late": true}},
	], "steps": [0, 0, 1, 2, 2, 3]},
	"op03": {"frames": [
		{"r": [0, 0, 0.5, 0.55], "set": "kavi_room", "p": {}, "kavi": {"x": 0.36, "y": 0.97, "h": 0.6, "face": "happy"}},
		{"r": [0.5, 0, 1, 0.55], "set": "lia_room", "p": {}, "lia": {"x": 0.62, "y": 0.95, "h": 0.58, "mood": "normal"}},
		{"r": [0, 0.55, 0.42, 1], "set": "kavi_room", "p": {"desk": true}, "kavi": {"x": 0.5, "y": 1.3, "h": 1.0, "face": "sweat"}},
		{"r": [0.42, 0.55, 1, 1], "set": "letters", "p": {"n": 34}},
	], "steps": [0, 1, 2, 2, 3]},
	"op04": {"frames": [
		{"r": [0, 0, 0.36, 0.5], "set": "meadow", "world": {"b": 0, "x": 300.0, "z": 0.6, "day": true}, "p": {}, "kavi": {"x": 0.32, "y": 0.96, "h": 0.6, "face": "happy", "pose": "wave"},
			"lia": {"x": 0.72, "y": 0.9, "h": 0.52, "mood": "happy", "facing": -1.0}},
		{"r": [0.36, 0, 0.64, 0.5], "set": "meadow", "world": {"b": 0, "x": 300.0, "z": 0.6}, "p": {"sunset": true}, "kavi": {"x": 0.5, "y": 1.3, "h": 1.0, "face": "laugh"}},
		{"r": [0.64, 0, 1, 0.5], "set": "sky", "world": {"b": 2, "x": 800.0, "z": 0.7, "tint": [0.62, 0.68, 0.95], "stars": 1.0}, "p": {"moon": 0.8, "small": true}},
		{"r": [0, 0.5, 0.5, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.62, "y": 0.95, "h": 0.66, "mood": "heart", "facing": -1.0}},
		{"r": [0.5, 0.5, 1, 1], "set": "kavi_room", "p": {}, "kavi": {"x": 0.42, "y": 0.97, "h": 0.66, "face": "happy"}},
	], "steps": [0, 1, 2, 2, 3, 4, 3]},
	"op05": {"frames": [
		{"r": [0, 0, 0.42, 1], "set": "kavi_room", "p": {"tall": true}, "kavi": {"x": 0.5, "y": 0.95, "h": 0.42, "face": "think"}},
		{"r": [0.42, 0, 1, 0.58], "set": "screen", "p": {}},
		{"r": [0.42, 0.58, 1, 1], "set": "lia_room", "p": {"wide": true}, "lia": {"x": 0.28, "y": 1.0, "h": 0.8, "mood": "normal", "facing": 1.0}},
	], "steps": [0, 0, 0, 1, 1, 1, 2]},
	"op06": {"frames": [
		{"r": [0, 0, 1, 0.48], "set": "letters", "p": {"n": 60, "hearts": true}},
		{"r": [0, 0.48, 0.5, 1], "set": "kavi_room", "p": {}, "kavi": {"x": 0.5, "y": 1.28, "h": 1.0, "face": "calm"}},
		{"r": [0.5, 0.48, 1, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.5, "y": 1.12, "h": 0.95, "mood": "normal"}},
	], "steps": [0, 0, 1, 2]},
	"op07": {"frames": [
		{"r": [0, 0, 0.5, 0.5], "set": "kavi_room", "p": {}, "kavi": {"x": 0.4, "y": 0.97, "h": 0.6, "face": "happy", "pose": "wave"}},
		{"r": [0.5, 0, 1, 0.5], "set": "screen", "p": {"cold": true}},
		{"r": [0, 0.5, 0.5, 1], "set": "kavi_room", "p": {"dark": true}, "kavi": {"x": 0.45, "y": 1.3, "h": 1.0, "face": "think"}},
		{"r": [0.5, 0.5, 1, 1], "set": "sky", "world": {"b": 2, "x": 3400.0, "z": 0.8, "tint": [0.5, 0.56, 0.85], "stars": 1.0}, "p": {"moon": 0.3, "lia_dark": true, "cold": true}},
	], "steps": [0, 1, 1, 1, 2, 2, 3]},
	"op08": {"frames": [
		{"r": [0, 0, 1, 0.45], "set": "hills", "world": {"b": 2, "x": 1800.0, "z": 0.8, "tint": [0.62, 0.68, 0.95], "stars": 1.0}, "p": {}},
		{"r": [0, 0.45, 0.34, 1], "set": "kavi_room", "p": {"dark": true, "moon": 0.3}, "kavi": {"x": 0.42, "y": 0.95, "h": 0.5, "face": "calm", "pose": "sit"}},
		{"r": [0.34, 0.45, 0.67, 1], "set": "kavi_room", "p": {"dark": true, "moon": 0.85}, "kavi": {"x": 0.42, "y": 0.95, "h": 0.5, "face": "sleepy", "pose": "sit"}},
		{"r": [0.67, 0.45, 1, 1], "set": "kavi_room", "p": {"dark": true, "dawn": 0.45, "moon": 1.0}, "kavi": {"x": 0.5, "y": 0.97, "h": 0.62, "face": "grumpy"}},
	], "steps": [0, 0, 1, 2, 3]},
	# tower conversations: the restored mast, Lia at home, Kavi close at the mast
	"tw1": {"frames": [
		{"r": [0, 0, 1, 0.5], "set": "mast", "world": {"b": 0, "x": 400.0, "z": 0.8}, "p": {}, "kavi": {"x": 0.3, "y": 0.97, "h": 0.36, "face": "happy"}},
		{"r": [0, 0.5, 0.55, 1], "set": "screen", "p": {}},
		{"r": [0.55, 0.5, 1, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.55, "y": 0.95, "h": 0.62, "mood": "normal"}},
	], "steps": [0, 1, 1, 2, 1, 1, 2]},
	"tw2": {"frames": [
		{"r": [0, 0, 1, 0.46], "set": "mast", "world": {"b": 1, "x": 2200.0, "z": 0.8}, "p": {"forest": true}, "kavi": {"x": 0.32, "y": 0.97, "h": 0.36, "face": "calm"}},
		{"r": [0, 0.46, 0.5, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.45, "y": 0.95, "h": 0.62, "mood": "normal"}},
		{"r": [0.5, 0.46, 1, 1], "set": "mast", "world": {"b": 1, "x": 3100.0, "z": 0.55}, "p": {"close": true, "forest": true}, "kavi": {"x": 0.35, "y": 1.28, "h": 1.0, "face": "happy"}},
	], "steps": [0, 1, 2, 1, 2]},
	"tw3": {"frames": [
		{"r": [0, 0, 1, 0.46], "set": "mast", "world": {"b": 2, "x": 4000.0, "z": 0.8}, "p": {"river": true}, "kavi": {"x": 0.3, "y": 0.97, "h": 0.36, "face": "calm"}},
		{"r": [0, 0.46, 0.5, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.45, "y": 0.95, "h": 0.62, "mood": "happy"}},
		{"r": [0.5, 0.46, 1, 1], "set": "mast", "world": {"b": 2, "x": 4900.0, "z": 0.55}, "p": {"close": true, "river": true}, "kavi": {"x": 0.35, "y": 1.28, "h": 1.0, "face": "calm"}},
	], "steps": [0, 1, 2, 1, 2, 1]},
	"tw4": {"frames": [
		{"r": [0, 0, 1, 0.46], "set": "mast", "world": {"b": 3, "x": 5800.0, "z": 0.8}, "p": {"snow": true}, "kavi": {"x": 0.3, "y": 0.97, "h": 0.36, "face": "happy"}},
		{"r": [0, 0.46, 0.5, 1], "set": "lia_room", "p": {}, "lia": {"x": 0.45, "y": 0.95, "h": 0.62, "mood": "normal"}},
		{"r": [0.5, 0.46, 1, 1], "set": "mast", "world": {"b": 3, "x": 6700.0, "z": 0.55}, "p": {"close": true, "snow": true}, "kavi": {"x": 0.35, "y": 1.28, "h": 1.0, "face": "calm"}},
	], "steps": [0, 1, 2, 1, 2, 2, 1]},
	# the ending (story milestone 3)
	"en1": {"frames": [
		{"r": [0, 0, 1, 0.55], "set": "lia_house", "world": {"b": 3, "x": 7200.0, "z": 0.8, "tint": [0.72, 0.76, 0.98], "stars": 1.0}, "p": {"far": true}, "kavi": {"x": 0.2, "y": 0.93, "h": 0.22, "face": "focus", "pose": "walk"}},
		{"r": [0, 0.55, 0.5, 1], "set": "lia_house", "p": {"window": true}},
		{"r": [0.5, 0.55, 1, 1], "set": "lia_house", "world": {"b": 3, "x": 7200.0, "z": 0.8, "tint": [0.72, 0.76, 0.98], "stars": 1.0}, "p": {"near": true}, "kavi": {"x": 0.42, "y": 1.28, "h": 1.0, "face": "focus"}},
	], "steps": [0, 1, 2]},
	"en2": {"frames": [
		{"r": [0, 0, 0.55, 1], "set": "doorway", "world": {"b": 3, "x": 7600.0, "z": 0.7, "tint": [0.72, 0.76, 0.98], "stars": 1.0}, "p": {}, "kavi": {"x": 0.24, "y": 0.95, "h": 0.42, "face": "calm"},
			"lia": {"x": 0.66, "y": 0.86, "h": 0.36, "mood": "normal", "facing": -1.0}},
		{"r": [0.55, 0, 1, 0.5], "set": "doorway", "world": {"b": 3, "x": 7600.0, "z": 0.55, "tint": [0.72, 0.76, 0.98], "stars": 1.0}, "p": {"close": true}, "kavi": {"x": 0.4, "y": 1.3, "h": 1.0, "face": "happy"}},
		{"r": [0.55, 0.5, 1, 1], "set": "doorway", "p": {"close": true, "inside": true}, "lia": {"x": 0.55, "y": 1.15, "h": 0.95, "mood": "happy", "facing": -1.0}},
	], "steps": [0, 0, 1, 2, 1]},
	"en3": {"frames": [
		{"r": [0, 0, 1, 0.55], "set": "together", "world": {"b": 3, "x": 8000.0, "z": 0.8, "tint": [0.78, 0.82, 1.0], "stars": 1.0, "aurora": 1.0}, "p": {}, "kavi": {"x": 0.45, "y": 0.92, "h": 0.32, "face": "heart"},
			"lia": {"x": 0.55, "y": 0.9, "h": 0.28, "mood": "heart", "facing": -1.0}},
		{"r": [0, 0.55, 0.5, 1], "set": "together", "world": {"b": 3, "x": 8000.0, "z": 0.55, "tint": [0.78, 0.82, 1.0], "stars": 1.0, "aurora": 1.0}, "p": {"close": true}, "lia": {"x": 0.55, "y": 1.12, "h": 0.95, "mood": "heart", "facing": -1.0}},
		{"r": [0.5, 0.55, 1, 1], "set": "together", "world": {"b": 3, "x": 8000.0, "z": 0.55, "tint": [0.78, 0.82, 1.0], "stars": 1.0, "aurora": 1.0}, "p": {"close": true}, "kavi": {"x": 0.45, "y": 1.3, "h": 1.0, "face": "heart"}},
	], "steps": [0, 0, 1, 2, 2]},
	"op09": {"frames": [
		{"r": [0, 0, 0.55, 1], "set": "road", "world": {"b": 0, "x": 900.0, "z": 0.7, "tint": [1.0, 0.94, 0.92]}, "p": {"door": true}, "kavi": {"x": 0.6, "y": 0.92, "h": 0.42, "face": "happy"}},
		{"r": [0.55, 0, 1, 1], "set": "road", "world": {"b": 0, "x": 900.0, "z": 0.7, "tint": [1.0, 0.94, 0.92]}, "p": {"far": true}, "kavi": {"x": 0.5, "y": 0.86, "h": 0.2, "face": "focus", "pose": "walk"}},
	], "steps": [0, 1, 1, 1]},
}

var main
var on_done: Callable
var active := false
var t := 0.0
var scenes: Array = []
var page_i := -1
var step_i := -1
var page_id := ""
var frames: Array = []          # {holder, cam, kavi, painters, rect (screen), def, p, born, actors}
var bubbles: Array = []         # {label, kind, frame, rect, tail, born, len}
var fxs: Array = []             # screen-space effects above the page
var turning := -1.0             # >= 0: fading the page out
var title_t := -1.0
var end_mode := false           # the ending: THE END instead of the title
var auto_step := 0.0            # captures: go on by itself after this many seconds
var shots := false              # captures: one picture per finished page
var _ready_t := -1.0
var _shot_done := false

var paper: ColorRect
var page_root: Node2D
var overlay: Node2D
var text_root: Node2D
var post: ColorRect

func _ready() -> void:
	_aud = Node.new()
	_aud.name = "StoryMusic"
	add_child(_aud)
	layer = 23
	visible = false

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

func _s() -> float:
	var vs := _vs()
	return minf(vs.x / 1920.0, vs.y / 1080.0)

## seq: "opening" or "towers"; only >= 0 plays just that scene (a tower).
func play(m, done: Callable, seq := "opening", only := -1) -> void:
	main = m
	on_done = done
	for c in get_children():
		if c != _aud:
			c.queue_free()
	cue = ""
	frames.clear()
	bubbles.clear()
	fxs.clear()
	scenes = Data.sequences().get(seq, Data.opening())
	if only >= 0 and only < scenes.size():
		scenes = [scenes[only]]
	paper = ColorRect.new()
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/story/paper.gdshader")
	paper.material = pm
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_root = Node2D.new()
	add_child(page_root)
	overlay = Painter.new()
	overlay.fn = _draw_overlay
	add_child(overlay)
	text_root = Node2D.new()
	add_child(text_root)
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pp := ShaderMaterial.new()
	pp.shader = load("res://shaders/story/post.gdshader")
	pp.set_shader_parameter("bloom_k", 0.35)
	pp.set_shader_parameter("vignette_k", 0.30)
	post.material = pp
	add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t = 0.0
	page_i = -1
	turning = -1.0
	title_t = -1.0
	end_mode = false
	active = true
	visible = true
	if main != null:
		main.story_on = true
		main.kite.visible = false
		main.ui.show_none()
	_open_page(0)

func _finish() -> void:
	if not active:
		return
	active = false
	visible = false
	for c in get_children():
		if c != _aud:
			c.queue_free()
	cue = ""
	for mm in _mus:
		mm.to = 0.0
	frames.clear()
	bubbles.clear()
	if main != null:
		main.story_on = false
		main.kite.visible = true
		main.note_capture_event("novel_done")
	if on_done.is_valid():
		on_done.call()

# ------------------------------------------------------------------ input
func _input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			_finish()
		elif e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT, KEY_D]:
			_advance()
		else:
			return
		get_viewport().set_input_as_handled()
	elif (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed) \
			or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_A):
		_advance()
		get_viewport().set_input_as_handled()

func _advance() -> void:
	if turning >= 0.0:
		return
	if title_t >= 0.0:
		if t - title_t > 1.5:
			_finish()
		return
	# a line still being written: show it whole first
	if not bubbles.is_empty():
		var b: Dictionary = bubbles[-1]
		if b.label.visible_ratio < 1.0:
			b.born = t - 99.0
			return
	var steps: Array = scenes[page_i].steps
	if step_i + 1 < steps.size():
		_show_step(step_i + 1)
	elif page_i + 1 < scenes.size():
		turning = t
	else:
		_finish()

# ------------------------------------------------------------------ pages
## The page keeps its shape (like a real comic page) and sits centred in any
## window: ultrawide, tall or resized while reading.
const PAGE_ASPECT := 1.943

func _page_rect() -> Rect2:
	var vs := _vs()
	var avail := Rect2(vs.x * 0.03, vs.y * 0.055, vs.x * 0.94, vs.y * 0.86)
	var w := minf(avail.size.x, avail.size.y * PAGE_ASPECT)
	var h := w / PAGE_ASPECT
	return Rect2(avail.get_center() - Vector2(w, h) * 0.5, Vector2(w, h))

func _frame_rect(fd: Dictionary) -> Rect2:
	var pr := _page_rect()
	var r: Array = fd.r
	var rect := Rect2(pr.position + Vector2(float(r[0]) * pr.size.x, float(r[1]) * pr.size.y), Vector2((float(r[2]) - float(r[0])) * pr.size.x, (float(r[3]) - float(r[1])) * pr.size.y))
	return rect.grow(-16.0 * _s() * 0.5)

## The window changed size: move every panel and re-place the text.
var _vs_last := Vector2.ZERO

func _relayout() -> void:
	for f in frames:
		var rect := _frame_rect(f.def)
		f.rect = rect
		f.holder.position = rect.position
		f.holder.polygon = PackedVector2Array([Vector2.ZERO, Vector2(rect.size.x, 0), rect.size, Vector2(0, rect.size.y)])
		if f.has("vp"):
			_size_world(f)
	var old := bubbles.duplicate()
	bubbles.clear()
	for b in old:
		var txt: String = b.label.text
		b.label.queue_free()
		_add_bubble(str(b.kind), txt, int(b.frame))
		bubbles[-1].born = b.born
	fxs.clear()

func _open_page(i: int) -> void:
	for f in frames:
		f.holder.queue_free()
	frames.clear()
	for b in bubbles:
		b.label.queue_free()
	bubbles.clear()
	fxs.clear()
	page_i = i
	step_i = -1
	page_id = str(scenes[i].id)
	_set_cue(str(CUES.get(page_id, cue)))
	_shot_done = false
	var lay: Dictionary = PAGES.get(page_id, {})
	_vs_last = _vs()
	for fd in lay.get("frames", []):
		_add_frame(fd, _frame_rect(fd))
	_ready_t = -1.0
	_show_step(0)

func _add_frame(fd: Dictionary, rect: Rect2) -> void:
	var holder := Polygon2D.new()
	holder.polygon = PackedVector2Array([Vector2.ZERO, Vector2(rect.size.x, 0), rect.size, Vector2(0, rect.size.y)])
	holder.position = rect.position
	holder.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	holder.modulate.a = 0.0
	page_root.add_child(holder)
	var cam := Node2D.new()
	holder.add_child(cam)
	var fi := frames.size()
	var f := {"holder": holder, "cam": cam, "rect": rect, "def": fd, "p": (fd.get("p", {}) as Dictionary).duplicate(), "born": -1.0,
		"kavi": null, "kv": {}, "li": {}, "tags": {}}
	if fd.has("world"):
		_add_world(f, fd.world as Dictionary)
	elif str(fd.get("set", "")) in ["kavi_room", "lia_room"]:
		# the room's window looks out on the real game world at night:
		# Greece from Kavi's room, the Romanian mountains from Lia's
		var lia_side: bool = str(fd.get("set", "")) == "lia_room"
		var dk: bool = (fd.get("p", {}) as Dictionary).get("dark", false)
		_add_world(f, {"b": 3 if lia_side else 0, "x": 900.0 if lia_side else 300.0, "z": 0.5, "window": true, "stars": 1.0,
			"y0": 0.08 if lia_side else 0.3, "aurora": 1.0,
			"tint": [0.45, 0.5, 0.8] if dk else ([0.95, 0.92, 1.1] if lia_side else [0.62, 0.68, 0.95])})
	var bg := Painter.new()
	bg.tag = "novel_set"
	bg.fn = _draw_set.bind(fi)
	cam.add_child(bg)
	if fd.has("kavi"):
		var kv: Dictionary = (fd.kavi as Dictionary).duplicate()
		var k := KiteView.new()
		cam.add_child(k)
		if main != null:
			k.set_look(Looks.compose(main.save.data.wear, "", -1))
		k.trail_on = false
		k.pose = str(kv.get("pose", "idle"))
		k.expr = str(kv.get("face", "calm"))
		k.facing = float(kv.get("facing", 1.0))
		f.kavi = k
		f.kv = kv
	if fd.has("lia"):
		f.li = (fd.lia as Dictionary).duplicate()
		var lb := Painter.new()
		lb.fn = _draw_lia.bind(fi, false)
		cam.add_child(lb)
		var la := Painter.new()
		la.fn = _draw_lia.bind(fi, true)
		la.material = Art.grade_material(true)
		cam.add_child(la)
	var fx := Painter.new()
	fx.fn = _draw_frame_fx.bind(fi)
	cam.add_child(fx)
	frames.append(f)

## Outdoor panels show the real game world (world_view.gd: the country's sky,
## parallax hills, landmarks, villages, people and light), rendered in its own
## SubViewport at game resolution and drawn into the panel. The story set then
## paints only its near ground and props on top. Stills, so cost is no worry.
## w: {"b": country 0-3, "x": camera x (picks the landmarks), "z": render
## height / 1080 (lower = the world looks bigger), "tint": [r, g, b] multiply}
func _add_world(f: Dictionary, w: Dictionary) -> void:
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var wv := WorldView.new()
	var bi := posmod(int(w.get("b", 0)), Art.BIOMES.size())
	var pal: Dictionary = Art.BIOMES[bi].duplicate()
	if w.get("day", false):
		for key in Art.DAY[bi]:
			pal[key] = Art.DAY[bi][key]
	for key in ["stars", "aurora"]:
		if w.has(key):
			pal[key] = float(w[key])
	if w.has("stars"):
		# night: the world's sun becomes a pale moon, high in a cooler sky,
		# drawn by the world itself, so it sits behind hills and mountains
		pal.sun = Color(0.96, 0.95, 0.86)
		pal.sun_r = 66.0
		var sk: Array = (pal.sky as Array).duplicate()
		sk[2] = (sk[2] as Color).lerp(Color(0.36, 0.34, 0.60), 0.75)
		sk[1] = (sk[1] as Color).lerp(Color(0.20, 0.20, 0.42), 0.5)
		pal.sky = sk
		pal.rim = (pal.rim as Color).lerp(Color(0.78, 0.84, 1.0), 0.7)
		pal["night"] = true
	wv.pal = pal
	wv.cam_x = float(w.get("x", 0.0))
	wv.cam_y = float(w.get("y", 0.0))
	wv.calm = float(w.get("calm", 1.0))
	wv.quality = 2
	vp.add_child(wv)
	f.holder.add_child(vp)
	f["vp"] = vp
	f["wv"] = wv
	f["wdef"] = w
	f.p["world"] = true
	f.p["wpal"] = wv.pal
	f.p["wb"] = posmod(int(w.get("b", 0)), Art.BIOMES.size())
	f.p["wtex"] = vp.get_texture()
	f.p["wtint"] = w.get("tint", [1.0, 1.0, 1.0])
	f.p["wy0"] = float(w.get("y0", 0.3))
	_place_moon(f)
	_size_world(f)

## Where the world's moon sits: it follows the story's "moon" (0..1 across
## the sky, as time passes); windows keep it inside their view.
func _place_moon(f: Dictionary) -> void:
	var pal: Dictionary = f.wv.pal
	if not pal.get("night", false):
		return
	var mu := float(f.p.get("moon", f.wdef.get("moon", 0.62)))
	if f.wdef.get("window", false):
		var y0 := float(f.wdef.get("y0", 0.3))
		pal.sun_pos = Vector2(lerpf(0.40, 0.60, mu), y0 + 0.14)
	else:
		pal.sun_pos = Vector2(lerpf(0.15, 0.85, mu), 0.22 - sin(mu * PI) * 0.06)

func _size_world(f: Dictionary) -> void:
	var w: Dictionary = f.wdef
	var asp: float = f.rect.size.x / maxf(f.rect.size.y, 1.0)
	var vh := 1080.0 * float(w.get("z", 0.8))
	vh = minf(vh, 4096.0 / maxf(asp, 0.01))
	(f.vp as SubViewport).size = Vector2i(roundi(vh * asp), roundi(vh))

## The near ground under a world panel, in the game's style: a dark
## silhouette band with a warm rim of light, dressed for the country's road
## surface (pavers, moss, boards or snow).
func _world_ground(ci: Node2D, r: Rect2, p: Dictionary, gy: float, bump := 0.012) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var pal: Dictionary = p.get("wpal", Art.BIOMES[0])
	var surf := str(pal.get("surface", "pavers"))
	var top := PackedVector2Array()
	for i in 49:
		var x := W * i / 48.0
		top.append(Vector2(x, gy + sin(x / W * 5.0 + 0.7) * H * bump))
	var poly := top.duplicate()
	poly.append(Vector2(W, H))
	poly.append(Vector2(0, H))
	var body: Color = pal.ground
	var band: Color = (pal.layers[2] as Color).lerp(body, 0.35)
	if surf == "snow":
		var tn: Array = p.get("wtint", [1.0, 1.0, 1.0])
		var tc := Color(tn[0], tn[1], tn[2])
		band = Color(0.90, 0.93, 1.0) * tc
		body = Color(0.50, 0.56, 0.80) * tc
	_grad_poly(ci, poly, gy, H, band, body)
	var rim: Color = pal.rim
	ci.draw_polyline(top, Color(rim, 0.55 if surf != "snow" else 0.35), maxf(2.0, u * 0.006), true)
	match surf:
		"pavers":
			for row in 3:
				var yy := gy + H * (0.03 + row * 0.045)
				if yy > H:
					break
				ci.draw_line(Vector2(0, yy), Vector2(W, yy), Color(0, 0, 0, 0.25), 1.5)
				var step := u * (0.09 + row * 0.03)
				var x0 := fmod(row * step * 0.5, step)
				while x0 < W:
					ci.draw_line(Vector2(x0, yy), Vector2(x0, yy + H * 0.045), Color(0, 0, 0, 0.2), 1.5)
					x0 += step
		"boards":
			var step2 := u * 0.05
			var x1 := 0.0
			while x1 < W:
				ci.draw_line(Vector2(x1, gy + H * 0.01), Vector2(x1 - u * 0.02, H), Color(0, 0, 0, 0.22), 1.5)
				x1 += step2
		"moss":
			for i in 70:
				var gx := Art.hash01(i, 211) * W
				var gh := u * (0.012 + Art.hash01(i, 212) * 0.02)
				var by := gy + sin(gx / W * 5.0 + 0.7) * H * bump + u * 0.004
				ci.draw_line(Vector2(gx, by), Vector2(gx + gh * 0.3, by - gh), Color((pal.accent as Color).darkened(0.55), 0.8), 1.5)
		"snow":
			for i in 50:
				var sx := Art.hash01(i, 221) * W
				var sy := gy + H * (0.02 + Art.hash01(i, 222) * 0.2)
				ci.draw_circle(Vector2(sx, sy), maxf(1.0, u * 0.003), Color(1, 1, 1, 0.6))
	# soft falling snow in the mountains
	if surf == "snow":
		for i in 36:
			var fx := fmod(Art.hash01(i, 231) * W + sin(t * 0.6 + i) * u * 0.02, W)
			var fy := fmod(Art.hash01(i, 232) * H + t * (16.0 + Art.hash01(i, 233) * 16.0), H)
			ci.draw_circle(Vector2(fx, fy), maxf(1.0, u * 0.004), Color(1, 1, 1, 0.7))

## Fill a window shape with a view of the game world (its horizon band).
func _world_window(ci: Node2D, pts: PackedVector2Array, rect: Rect2, p: Dictionary) -> bool:
	var tex: Texture2D = p.get("wtex", null)
	if tex == null:
		return false
	var ts := tex.get_size()
	if ts.x < 2.0:
		return false
	var hv := 0.6
	var wv := minf(hv * (rect.size.x / maxf(rect.size.y, 1.0)) * (ts.y / ts.x), 1.0)
	var u0 := Vector2(0.5 - wv * 0.5, float(p.get("wy0", 0.3)))
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append(u0 + (q - rect.position) / rect.size * Vector2(wv, hv))
	var tn: Array = p.get("wtint", [1.0, 1.0, 1.0])
	ci.draw_colored_polygon(pts, Color(tn[0], tn[1], tn[2]), uvs, tex)
	return true

func _grad_poly(ci: Node2D, poly: PackedVector2Array, y0: float, y1: float, c0: Color, c1: Color) -> void:
	var cols := PackedColorArray()
	for q in poly:
		cols.append(c0.lerp(c1, clampf((q.y - y0) / maxf(y1 - y0, 1.0), 0.0, 1.0)))
	ci.draw_polygon(poly, cols)

func _reveal(fi: int) -> void:
	if fi < frames.size() and float(frames[fi].born) < 0.0:
		frames[fi].born = t

## Line i of the scene: its frame appears (if new), the actors change, the
## text is written into the frame, and its event plays.
func _show_step(i: int) -> void:
	step_i = i
	var sc: Dictionary = scenes[page_i]
	var st: Dictionary = sc.steps[i]
	var map: Array = PAGES.get(page_id, {}).get("steps", [])
	var fi: int = int(map[i]) if i < map.size() else 0
	_reveal(0)
	_reveal(fi)
	if st.has("kavi"):
		var kf := _actor_frame(fi, "kavi")
		if kf >= 0:
			var kv: Dictionary = frames[kf].kv
			for k in st.kavi:
				kv[k] = st.kavi[k]
			var kn = frames[kf].kavi
			kn.pose = str(kv.get("pose", "idle"))
			kn.expr = str(kv.get("face", "calm"))
			kn.facing = float(kv.get("facing", 1.0))
	if st.has("lia"):
		var lf := _actor_frame(fi, "lia")
		if lf >= 0:
			for k in st.lia:
				frames[lf].li[k] = st.lia[k]
	if st.has("bg"):
		for k in st.bg:
			frames[fi].p[k + "_to"] = st.bg[k]
	var who: String = str(st.get("who", ""))
	if who != "" and st.has("en"):
		_add_bubble(who, _txt(st), fi)
	if st.has("event"):
		_event(str(st.event), fi)
	if main != null:
		main.note_capture_event("novel_step")

func _txt(st: Dictionary) -> String:
	var k: String = str(st.get("key", ""))
	if k != "" and tr(k) != k:
		return tr(k)
	return tr(str(st.en))

## The frame whose actor a line changes: the line's own frame if that actor is
## in it, else the newest shown frame with that actor.
func _actor_frame(fi: int, who: String) -> int:
	var key := "kv" if who == "kavi" else "li"
	if fi < frames.size() and not (frames[fi][key] as Dictionary).is_empty():
		return fi
	for j in range(frames.size() - 1, -1, -1):
		if float(frames[j].born) >= 0.0 and not (frames[j][key] as Dictionary).is_empty():
			return j
	return -1

# ------------------------------------------------------------------ actors
func _kavi_feet(f: Dictionary) -> Vector2:
	return Vector2(float(f.kv.get("x", 0.5)) * f.rect.size.x, float(f.kv.get("y", 0.95)) * f.rect.size.y)

func _kavi_scale(f: Dictionary) -> float:
	return float(f.kv.get("h", 0.6)) * f.rect.size.y / KAVI_HEAD

func _lia_feet(f: Dictionary) -> Vector2:
	return Vector2(float(f.li.get("x", 0.5)) * f.rect.size.x, float(f.li.get("y", 0.92)) * f.rect.size.y)

func _lia_scale(f: Dictionary) -> float:
	return float(f.li.get("h", 0.6)) * f.rect.size.y / LIA_HEAD

## Head positions on screen (speech balloons point there).
func _head(fi: int, who: String) -> Vector2:
	var f: Dictionary = frames[fi]
	var local: Vector2
	if who == "kavi":
		local = _kavi_feet(f) + Vector2(0, -KAVI_HEAD * _kavi_scale(f))
	else:
		local = _lia_feet(f) + Vector2(0, -LIA_HEAD * _lia_scale(f))
	return f.holder.position + f.cam.transform * local

func _draw_lia(ci: Node2D, fi: int, add: bool) -> void:
	if fi >= frames.size():
		return
	var f: Dictionary = frames[fi]
	if (f.li as Dictionary).is_empty():
		return
	Chars.lia(ci, _lia_feet(f), add, t, str(f.li.get("mood", "normal")), float(f.li.get("facing", -1.0)), _lia_scale(f))

# ------------------------------------------------------------------ text
func _add_bubble(kind: String, text: String, fi: int) -> void:
	var s := _s()
	var f: Dictionary = frames[fi]
	var R: Rect2 = f.rect
	var m := 14.0 * s
	var font: Font = main.font_body if main != null else ThemeDB.fallback_font
	var on_screen: bool = str(f.def.get("set", "")) == "screen" and kind in ["kholo", "lholo", "sys"]
	var fs := int((28.0 if kind in ["kavi", "lia"] else (30.0 if on_screen else 25.0)) * s)
	fs = maxi(fs, 13)
	var w: float = minf(R.size.x - m * 4.0, (560.0 if kind == "narr" else 470.0) * s)
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, fs)
	w = minf(w, size.x + 2.0)
	var pad := Vector2(16, 10) * s
	var box := Rect2(Vector2.ZERO, size + pad * 2.0)
	box.size.x = w + pad.x * 2.0
	var tail = null
	if on_screen:
		# a chat on the holo screen: rows from the top, sent ones on the right
		var y := R.position.y + 64.0 * s
		for b in bubbles:
			if int(b.frame) == fi:
				y = maxf(y, (b.rect as Rect2).end.y + 12.0 * s)
		var right := kind != "sys"
		box.position = Vector2(R.end.x - m * 2.5 - box.size.x if right else R.get_center().x - box.size.x * 0.5, y)
	elif kind == "narr":
		# caption boxes stack from the frame's top-left corner
		var y2 := R.position.y + m
		for b in bubbles:
			if int(b.frame) == fi and str(b.kind) == "narr":
				y2 = maxf(y2, (b.rect as Rect2).end.y + 8.0 * s)
		box.position = Vector2(R.position.x + m, y2)
		if box.end.y > R.end.y - m:
			box.position.y = R.end.y - m - box.size.y
	else:
		var speaker := "lia" if kind in ["lia", "lholo"] else "kavi"
		var key := "kv" if speaker == "kavi" else "li"
		var anchor := R.get_center()
		if not (f[key] as Dictionary).is_empty():
			anchor = _head(fi, speaker)
		elif kind == "kholo" and not (f.li as Dictionary).is_empty():
			anchor = _head(fi, "lia")   # Kavi's message arriving at Lia
		box.position = Vector2(anchor.x - box.size.x * 0.5, anchor.y - box.size.y - 46.0 * s)
		# keep clear of earlier text in this frame
		for b in bubbles:
			if int(b.frame) == fi and (b.rect as Rect2).intersects(box):
				box.position.y = (b.rect as Rect2).end.y + 10.0 * s
		box.position.x = clampf(box.position.x, R.position.x + m, R.end.x - m - box.size.x)
		box.position.y = clampf(box.position.y, R.position.y + m, R.end.y - m - box.size.y)
		if kind != "sys":
			tail = anchor
	if not on_screen:
		# never on top of earlier text in this frame: step below it
		for _k in 6:
			var hit := false
			for b in bubbles:
				if int(b.frame) == fi and (b.rect as Rect2).grow(6.0 * s).intersects(box):
					box.position.y = (b.rect as Rect2).end.y + 10.0 * s
					hit = true
			if not hit:
				break
		if box.end.y > R.end.y - m:
			# no room below: the frame's free top-right corner instead
			box.position = Vector2(R.end.x - m - box.size.x, R.position.y + m)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if kind == "narr" else HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	var col := INK
	if kind in ["kholo", "lholo"]:
		col = Color(0.88, 1.0, 0.98)
	elif kind == "sys":
		col = AMBER
	l.add_theme_color_override("font_color", col)
	l.position = box.position + pad
	l.size = Vector2(w, size.y)
	l.visible_ratio = 0.0
	text_root.add_child(l)
	bubbles.append({"label": l, "kind": kind, "frame": fi, "rect": box, "tail": tail, "born": t + 0.15, "len": maxi(text.length(), 1)})

# ------------------------------------------------------------------ events
func _event(name: String, fi: int) -> void:
	var s := _s()
	match name:
		"heart_to_kavi":
			var a := _find_head("lia", fi)
			var b := _find_head("kavi", -1, fi)
			fxs.append({"kind": "fly", "a": a, "b": b, "t0": t + 0.3, "dur": 1.6, "col": PINK, "heart": true})
		"thanks_to_lia":
			fxs.append({"kind": "fly", "a": _find_head("kavi", fi), "b": _find_head("lia", -1, fi), "t0": t + 0.2, "dur": 1.3, "col": TEAL, "heart": false})
		"schedule_to_lia":
			fxs.append({"kind": "fly", "a": _find_head("kavi", fi), "b": _find_head("lia", -1, fi), "t0": t + 0.4, "dur": 1.5, "col": CREAM, "env": true})
		"hearts_meet":
			var ka := _find_head("kavi", -1)
			var lb := _find_head("lia", -1)
			var mid := (ka + lb) * 0.5 + Vector2(0, -60.0 * s)
			fxs.append({"kind": "fly", "a": ka, "b": mid, "t0": t + 0.2, "dur": 1.2, "col": PINK, "heart": true})
			fxs.append({"kind": "fly", "a": lb, "b": mid, "t0": t + 0.2, "dur": 1.2, "col": PINK, "heart": true})
			fxs.append({"kind": "burst", "at": mid, "t0": t + 1.4, "col": PINK, "n": 14})
		"hearts_burst":
			fxs.append({"kind": "burst", "at": _find_head("lia", fi), "t0": t + 0.1, "col": PINK, "n": 12})
		"sparkles", "spot_kavi", "spot_lia", "laugh":
			var who := "lia" if name == "spot_lia" else "kavi"
			fxs.append({"kind": "burst", "at": _find_head(who, fi), "t0": t + 0.1, "col": Color(1.0, 0.9, 0.6), "n": 9, "spark": true})
		"msg_out":
			fxs.append({"kind": "burst", "at": _find_head("kavi", fi), "t0": t + 0.1, "col": TEAL, "n": 7, "spark": true})
		"hmph":
			fxs.append({"kind": "puff", "at": _find_head("lia", fi) + Vector2(40, -20) * s, "t0": t + 0.1})
		"static", "static_big":
			frames[fi].p["static_t"] = t
			frames[fi].p["static_k"] = 1.0 if name == "static_big" else 0.5
		"relays_dark":
			frames[fi].p["dark_t"] = t
		"night_passes":
			frames[fi].p["moon_to"] = 0.95
		"the_end":
			_set_cue("end")
			end_mode = true
			title_t = t + 0.9
			if shots and main != null:
				main._take_shot("nv%02d-%s" % [page_i + 1, page_id])
		"title_card":
			title_t = t + 0.9
			if shots and main != null:
				main._take_shot("nv%02d-%s" % [page_i + 1, page_id])

## A head on screen: the actor in frame `prefer` if there, else the newest
## shown frame with that actor (other than `not_fi`).
func _find_head(who: String, prefer: int, not_fi := -1) -> Vector2:
	var key := "kv" if who == "kavi" else "li"
	if prefer >= 0 and prefer < frames.size() and not (frames[prefer][key] as Dictionary).is_empty():
		return _head(prefer, who)
	for j in range(frames.size() - 1, -1, -1):
		if j != not_fi and float(frames[j].born) >= 0.0 and not (frames[j][key] as Dictionary).is_empty():
			return _head(j, who)
	for j in range(frames.size() - 1, -1, -1):
		if not (frames[j][key] as Dictionary).is_empty():
			return _head(j, who)
	return _vs() * 0.5

# ------------------------------------------------------------------ tick
func _process(dt: float) -> void:
	_music_tick(dt)
	if not active:
		return
	t += dt
	if _vs() != _vs_last and not frames.is_empty():
		_vs_last = _vs()
		_relayout()
	var reduced: bool = main != null and bool(main.save.data.settings.get("reduced_motion", false))
	for f in frames:
		var age: float = t - float(f.born)
		var a := 0.0 if float(f.born) < 0.0 else clampf(age / 0.55, 0.0, 1.0)
		if turning >= 0.0:
			a = minf(a, 1.0 - clampf((t - turning) / 0.45, 0.0, 1.0))
		if title_t >= 0.0:
			a = minf(a, 1.0 - clampf((t - title_t + 0.9) / 0.8, 0.0, 1.0))
		f.holder.modulate.a = a
		# a slow push-in keeps every panel alive (none with reduced motion)
		var z := 1.0 if reduced or float(f.born) < 0.0 else 1.0 + 0.035 * smoothstep(0.0, 9.0, age)
		var e := 1.0 - pow(1.0 - clampf(age / 0.55, 0.0, 1.0), 3.0)
		var c: Vector2 = f.rect.size * 0.5
		f.cam.scale = Vector2(z, z)
		f.cam.position = c - c * z + Vector2(0, (1.0 - e) * 14.0 * _s())
		if f.kavi != null:
			f.kavi.position = _kavi_feet(f)
			var ks := _kavi_scale(f)
			f.kavi.scale = Vector2(ks, ks)
			f.kavi.tick(dt)
		# set changes from the story (dawn, the moon) ease in
		for k in ["dawn", "moon"]:
			if f.p.has(k + "_to"):
				f.p[k] = lerpf(float(f.p.get(k, 0.0)), float(f.p[k + "_to"]), 1.0 - exp(-dt * 1.4))
		if f.has("wv"):
			_place_moon(f)
			f.wv.t = t + float(f.wdef.get("t", 20.0))
			f.wv.hero_x = -9999.0
			f.wv.refresh()
		for n in f.cam.get_children():
			if n is Painter:
				n.queue_redraw()
	for b in bubbles:
		var k := clampf((t - float(b.born)) * CPS / float(b.len), 0.0, 1.0)
		b.label.visible_ratio = k
		var fa: float = frames[int(b.frame)].holder.modulate.a
		b.label.modulate.a = fa
	overlay.queue_redraw()
	if turning >= 0.0 and t - turning > 0.5:
		turning = -1.0
		_open_page(page_i + 1)
		return
	if title_t >= 0.0:
		# the paper and the page fade away into the live game world behind
		var wa := clampf((t - title_t) / 1.2, 0.0, 1.0)
		paper.modulate.a = 1.0 - wa
		post.visible = wa < 0.5
		if main != null and wa > 0.3:
			main.kite.visible = true
	if title_t >= 0.0 and main != null and shots and t - title_t > 2.6 and not _fired_title:
		_fired_title = true
		main._take_shot("nv10-title")
	if title_t >= 0.0 and auto_step > 0.0 and t - title_t > 3.4:
		_finish()
		return
	# captures: a picture of every finished page, then go on by itself
	var done: bool = not bubbles.is_empty() and bubbles[-1].label.visible_ratio >= 1.0
	if done and _ready_t < 0.0:
		_ready_t = t
	elif not done:
		_ready_t = -1.0
	var last: bool = step_i >= (scenes[page_i].steps as Array).size() - 1
	if shots and last and _ready_t >= 0.0 and t - _ready_t > 0.9 and not _shot_done and main != null and title_t < 0.0:
		_shot_done = true
		main._take_shot("nv%02d-%s" % [page_i + 1, page_id])
	if auto_step > 0.0 and _ready_t >= 0.0 and t - _ready_t > auto_step and (not last or _shot_done or not shots) and title_t < 0.0:
		_ready_t = -1.0
		_advance()

var _fired_title := false

# ------------------------------------------------------------------ the story's own score
## Mood loops from one "goodnight" theme (tools/music/story_suite.py). Pages
## advance at the reader's pace, so each page names a mood and the loops
## crossfade; "The End" gets its own final cadence. The game's music fades
## out under the story and comes back after it.
const CUES := {
	"op01": "tender", "op02": "tender", "op03": "playful", "op04": "tender", "op05": "playful",
	"op06": "tender", "op07": "silent", "op08": "silent", "op09": "courage",
	"tw1": "tower", "tw2": "tower", "tw3": "tower", "tw4": "tower",
	"en1": "courage", "en2": "ending", "en3": "ending",
}
const CUE_GAIN := {"silent": 0.85}
const XFADE := 1.8
var _aud: Node
var _mus: Array = []        # {"p": AudioStreamPlayer, "cue": String, "v": float, "to": float}
var cue := ""                # the mood now playing (tests and captures read it)
var _duck := 1.0

func _music_stream(name: String) -> AudioStream:
	var path := "res://assets/music/story/st_%s.ogg" % name
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = name != "end"
	return s

func _set_cue(name: String) -> void:
	if name == cue:
		return
	cue = name
	for m in _mus:
		m.to = 0.0
	var s := _music_stream(name)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = &"Game"
	p.stream = s
	p.volume_db = -80.0
	_aud.add_child(p)
	p.play()
	_mus.append({"p": p, "cue": name, "v": 0.0, "to": 1.0})

func _music_tick(dt: float) -> void:
	var want := 0.0 if (active and not _mus.is_empty()) else 1.0
	_duck = move_toward(_duck, want, dt / 1.2)
	if main != null and main.synth != null:
		main.synth.story_duck = _duck
	var vol: float = 0.8 if main == null else float(main.synth.music_vol)
	for m in _mus.duplicate():
		m.v = move_toward(m.v, m.to, dt / XFADE)
		var p: AudioStreamPlayer = m.p
		p.volume_db = linear_to_db(maxf(vol * m.v * float(CUE_GAIN.get(m.cue, 1.0)), 0.00001))
		if (m.to <= 0.0 and m.v <= 0.0) or not p.playing:
			p.stop()
			p.queue_free()
			_mus.erase(m)

# ------------------------------------------------------------------ sets
func _draw_set(ci: Node2D, fi: int) -> void:
	if fi >= frames.size():
		return
	var f: Dictionary = frames[fi]
	var r := Rect2(Vector2.ZERO, f.rect.size)
	var p: Dictionary = f.p
	if f.has("vp") and not f.wdef.get("window", false):
		var tn: Array = f.wdef.get("tint", [1.0, 1.0, 1.0])
		ci.draw_texture_rect((f.vp as SubViewport).get_texture(), r, false, Color(tn[0], tn[1], tn[2]))
	match str(f.def.get("set", "")):
		"kavi_room": _set_kavi_room(ci, r, p)
		"lia_room": _set_lia_room(ci, r, p)
		"sky": _set_sky(ci, r, p)
		"screen": _set_screen(ci, r, p)
		"letters": _set_letters(ci, r, p)
		"meadow": _set_meadow(ci, r, p)
		"hills": _set_hills(ci, r, p)
		"road": _set_road(ci, r, p)
		"mast": _set_mast(ci, r, p)
		"lia_house": _set_lia_house(ci, r, p)
		"doorway": _set_doorway(ci, r, p)
		"together": _set_together(ci, r, p)

func _grad(ci: Node2D, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

func _stars(ci: Node2D, r: Rect2, n: int, seed: int, a: float) -> void:
	for i in n:
		var p := r.position + Vector2(Art.hash01(i, seed) * r.size.x, Art.hash01(i, seed + 1) * r.size.y)
		var tw := 0.55 + 0.45 * sin(t * (0.7 + Art.hash01(i, seed + 2) * 1.8) + i)
		var rr := 1.0 + Art.hash01(i, seed + 3) * 2.0 * _s()
		if Art.hash01(i, seed + 4) > 0.9:
			# a few little four-point twinkles
			var k := rr * 2.6 * tw
			ci.draw_line(p - Vector2(k, 0), p + Vector2(k, 0), Color(1, 1, 0.95, a * 0.8), 1.2)
			ci.draw_line(p - Vector2(0, k), p + Vector2(0, k), Color(1, 1, 0.95, a * 0.8), 1.2)
		ci.draw_circle(p, rr * 0.6, Color(0.95, 0.96, 1.0, a * tw))

func _moon(ci: Node2D, c: Vector2, rad: float, a: float) -> void:
	Art.glow(ci, c, rad * 3.6, Color(0.78, 0.84, 1.0, 0.20 * a))
	ci.draw_circle(c, rad, Color(0.98, 0.96, 0.88, a))
	ci.draw_circle(c + Vector2(-rad * 0.3, -rad * 0.15), rad * 0.18, Color(0.88, 0.86, 0.80, a * 0.6))
	ci.draw_circle(c + Vector2(rad * 0.25, rad * 0.3), rad * 0.12, Color(0.88, 0.86, 0.80, a * 0.5))

## Night sky colours, warming towards dawn (0..1).
func _night(p: Dictionary) -> Array:
	var d: float = float(p.get("dawn", 0.0))
	var top := Color(0.07, 0.08, 0.22).lerp(Color(0.32, 0.36, 0.66), d)
	var bot := Color(0.20, 0.17, 0.42).lerp(Color(1.0, 0.66, 0.52), d)
	if p.get("cold", false) or p.get("dark", false):
		top = top.lerp(Color(0.04, 0.06, 0.14), 0.5)
		bot = bot.lerp(Color(0.10, 0.14, 0.28), 0.5 * (1.0 - d))
	return [top, bot]

## Kavi's room: striped wallpaper, a wainscot, an arched window with teal
## curtains and moonlight on the plank floor, a map with a dotted route from
## his heart to hers, a shelf of tools, and a desk with a lamp and a little
## holo radio. Dark: the lamp is off and only the cold screen glows.
func _set_kavi_room(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var dark: bool = p.get("dark", false)
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var dim := 0.45 if dark else 1.0
	var wall_t := Color(0.30, 0.20, 0.36).lerp(Color(0.10, 0.11, 0.21), 1.0 - dim)
	var wall_b := Color(0.42, 0.26, 0.36).lerp(Color(0.13, 0.13, 0.24), 1.0 - dim)
	_grad(ci, r, wall_t, wall_b)
	# wallpaper stripes
	var sw := maxf(u * 0.06, 12.0)
	var x0 := 0.0
	var k := 0
	while x0 < W:
		if k % 2 == 0:
			ci.draw_rect(Rect2(x0, 0, sw, H * 0.62), Color(1, 1, 1, 0.035 * dim))
		x0 += sw
		k += 1
	# wainscot and trim
	ci.draw_rect(Rect2(0, H * 0.62, W, H * 0.2), Color(0.26, 0.16, 0.24).lerp(Color(0.08, 0.08, 0.16), 1.0 - dim))
	ci.draw_rect(Rect2(0, H * 0.615, W, u * 0.014), Color(0.62, 0.42, 0.32).lerp(Color(0.2, 0.18, 0.28), 1.0 - dim))
	# the window with curtains and moonlight
	var wide: bool = p.get("wide", false)
	var wx := W * (0.56 if not wide else 0.64)
	var ww := W * (0.30 if not wide else 0.22)
	var wy := H * 0.10
	var wh := H * 0.46
	var win := Rect2(wx, wy, ww, wh)
	var sky: Array = _night(p)
	var frame_col := Color(0.62, 0.42, 0.32).lerp(Color(0.22, 0.20, 0.30), 1.0 - dim)
	ci.draw_colored_polygon(Art.rrect(win.grow(u * 0.02), ww * 0.5 + u * 0.02, 8), frame_col)
	if not _world_window(ci, Art.rrect(win, ww * 0.5, 8), win, p):
		ci.draw_colored_polygon(Art.rrect(win, ww * 0.5, 8), sky[0])
		ci.draw_polygon(PackedVector2Array([win.position + Vector2(0, wh * 0.45), Vector2(win.end.x, win.position.y + wh * 0.45), win.end, Vector2(win.position.x, win.end.y)]),
			PackedColorArray([Color(sky[0]), Color(sky[0]), Color(sky[1]), Color(sky[1])]))
		_stars(ci, win.grow(-u * 0.02), 14, 31, 1.0 - float(p.get("dawn", 0.0)))
	elif float(p.get("dawn", 0.0)) > 0.0:
		# morning comes up behind the glass
		ci.draw_colored_polygon(Art.rrect(win, ww * 0.5, 8), Color(1.0, 0.62, 0.45, 0.35 * float(p.get("dawn", 0.0))))
	var mu: float = float(p.get("moon", 0.35))
	var mp := win.position + Vector2(ww * lerpf(0.25, 0.78, mu), wh * (0.42 - sin(mu * PI) * 0.18))
	if not p.has("wtex"):
		_moon(ci, mp, u * 0.04, 1.0 - float(p.get("dawn", 0.0)) * 0.6)
	ci.draw_line(Vector2(win.position.x + ww * 0.5, win.position.y + ww * 0.1), Vector2(win.position.x + ww * 0.5, win.end.y), frame_col, u * 0.011)
	ci.draw_line(win.position + Vector2(0, wh * 0.6), win.position + Vector2(ww, wh * 0.6), frame_col, u * 0.011)
	# moonlight falling onto the floor
	ci.draw_colored_polygon(PackedVector2Array([Vector2(win.position.x, win.end.y), Vector2(win.end.x, win.end.y), Vector2(win.end.x - ww * 0.2, H), Vector2(win.position.x - ww * 0.55, H)]), Color(0.7, 0.8, 1.0, 0.06))
	# curtains: soft folds gathered to the sides
	var cc := Color(0.30, 0.62, 0.62).lerp(Color(0.14, 0.24, 0.3), 1.0 - dim)
	for side in [-1.0, 1.0]:
		var cx: float = win.position.x - u * 0.03 if side < 0.0 else win.end.x + u * 0.03
		var pts := PackedVector2Array([Vector2(cx - side * u * 0.0, wy - u * 0.04), Vector2(cx + side * u * 0.07, wy - u * 0.04), Vector2(cx + side * u * 0.03, wy + wh * 0.55), Vector2(cx + side * u * 0.065, wy + wh + u * 0.04), Vector2(cx - side * u * 0.02, wy + wh + u * 0.04)])
		ci.draw_colored_polygon(pts, cc)
		ci.draw_line(Vector2(cx + side * u * 0.025, wy), Vector2(cx + side * u * 0.02, wy + wh), Color(0, 0, 0, 0.12), u * 0.008)
	ci.draw_line(Vector2(win.position.x - u * 0.08, wy - u * 0.045), Vector2(win.end.x + u * 0.08, wy - u * 0.045), Color(0.75, 0.6, 0.45).lerp(Color(0.25, 0.22, 0.3), 1.0 - dim), u * 0.012)
	# the map: two hearts and the dotted road between them
	var mr := Rect2(W * 0.07, H * 0.1, W * 0.22, H * 0.2)
	if mr.size.x > u * 0.12:
		ci.draw_rect(mr, Color(0.96, 0.90, 0.78).lerp(Color(0.3, 0.3, 0.4), 1.0 - dim))
		ci.draw_rect(mr, Color(0.5, 0.36, 0.3, 0.6), false, 1.5)
		var coast := PackedVector2Array()
		for i in 9:
			coast.append(mr.position + Vector2(mr.size.x * (0.05 + i * 0.11), mr.size.y * (0.7 + sin(i * 1.7) * 0.12)))
		ci.draw_polyline(coast, Color(0.45, 0.6, 0.8, 0.8 * dim), 1.5, true)
		var ha := mr.position + mr.size * Vector2(0.18, 0.62)
		var hb := mr.position + mr.size * Vector2(0.82, 0.3)
		for i in 9:
			var q := ha.lerp(hb, (i + 0.5) / 9.0) + Vector2(0, -sin((i + 0.5) / 9.0 * PI) * mr.size.y * 0.2)
			ci.draw_circle(q, maxf(1.2, u * 0.004), Color(0.85, 0.3, 0.4, 0.9 * dim + 0.1))
		KiteView._heart(ci, ha, maxf(4.0, u * 0.016), Color(0.3, 0.75, 0.8))
		KiteView._heart(ci, hb, maxf(4.0, u * 0.016), Color(1.0, 0.45, 0.65))
		ci.draw_rect(Rect2(mr.position + Vector2(mr.size.x * 0.42, -u * 0.01), Vector2(mr.size.x * 0.16, u * 0.022)), Color(1, 1, 0.85, 0.5))
	# a shelf: toolbox, a gear, a little plant
	var sy := H * 0.42
	var sx := W * 0.06
	ci.draw_rect(Rect2(sx, sy, W * 0.3, u * 0.016), frame_col)
	ci.draw_rect(Rect2(sx + W * 0.02, sy - u * 0.06, u * 0.1, u * 0.06), Color(0.95, 0.45, 0.30).lerp(Color(0.30, 0.22, 0.30), 1.0 - dim))
	ci.draw_rect(Rect2(sx + W * 0.02 + u * 0.03, sy - u * 0.08, u * 0.04, u * 0.02), Color(0.3, 0.3, 0.35))
	var gc := Vector2(sx + W * 0.16, sy - u * 0.035)
	for i in 8:
		var ang := i * TAU / 8.0 + t * 0.3
		ci.draw_circle(gc + Vector2(cos(ang), sin(ang)) * u * 0.028, u * 0.01, Color(0.7, 0.72, 0.78, dim))
	ci.draw_circle(gc, u * 0.026, Color(0.7, 0.72, 0.78, dim))
	ci.draw_circle(gc, u * 0.01, wall_t)
	var pp := Vector2(sx + W * 0.25, sy)
	ci.draw_rect(Rect2(pp + Vector2(-u * 0.022, -u * 0.04), Vector2(u * 0.044, u * 0.04)), Color(0.85, 0.55, 0.40, dim))
	for i in 3:
		ci.draw_colored_polygon(Art.ellipse(pp + Vector2((i - 1) * u * 0.018, -u * 0.06), Vector2(u * 0.012, u * 0.026), 10, (i - 1) * 0.5), Color(0.40, 0.75, 0.50, dim))
	# the desk: a lamp's warm pool and a blinking holo radio
	var dy := H * 0.7
	ci.draw_rect(Rect2(W * 0.03, dy, W * 0.3, u * 0.02), frame_col)
	ci.draw_rect(Rect2(W * 0.05, dy, u * 0.014, H - dy), frame_col.darkened(0.2))
	ci.draw_rect(Rect2(W * 0.31, dy, u * 0.014, H - dy), frame_col.darkened(0.2))
	var lp := Vector2(W * 0.09, dy - u * 0.1)
	if not dark:
		Art.glow(ci, lp + Vector2(0, u * 0.04), u * 0.45, Color(1.0, 0.78, 0.45, 0.22))
	ci.draw_line(Vector2(lp.x, dy), lp + Vector2(u * 0.02, u * 0.02), Color(0.25, 0.2, 0.25), u * 0.01)
	ci.draw_colored_polygon(PackedVector2Array([lp + Vector2(-u * 0.04, u * 0.03), lp + Vector2(u * 0.05, u * 0.03), lp + Vector2(u * 0.025, -u * 0.025), lp + Vector2(-u * 0.015, -u * 0.025)]), Color(1.0, 0.72, 0.42) if not dark else Color(0.3, 0.26, 0.32))
	var rp := Vector2(W * 0.24, dy)
	ci.draw_colored_polygon(Art.rrect(Rect2(rp + Vector2(-u * 0.04, -u * 0.05), Vector2(u * 0.08, u * 0.05)), u * 0.01, 3), Color(0.25, 0.28, 0.38))
	ci.draw_line(rp + Vector2(u * 0.025, -u * 0.05), rp + Vector2(u * 0.04, -u * 0.1), Color(0.6, 0.6, 0.7), 1.5)
	var bl := 0.5 + 0.5 * sin(t * 3.0)
	ci.draw_circle(rp + Vector2(u * 0.04, -u * 0.1), u * 0.008, Color(0.5, 1.0, 0.9, 0.4 + 0.6 * bl) if not dark else Color(1.0, 0.35, 0.35, 0.8))
	ci.draw_rect(Rect2(rp + Vector2(-u * 0.03, -u * 0.04), Vector2(u * 0.035, u * 0.025)), Color(0.4, 1.0, 0.9, 0.5 * dim + 0.2))
	# a plank floor and a round rug
	var fy := H * 0.82
	_grad(ci, Rect2(0, fy, W, H - fy), Color(0.42, 0.28, 0.26).lerp(Color(0.10, 0.10, 0.18), 1.0 - dim), Color(0.30, 0.19, 0.20).lerp(Color(0.06, 0.06, 0.12), 1.0 - dim))
	var pk := 0.0
	while pk < W:
		ci.draw_line(Vector2(pk, fy), Vector2(pk - u * 0.06, H), Color(0, 0, 0, 0.12), 1.0)
		pk += u * 0.14
	ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.5, fy + (H - fy) * 0.55), Vector2(W * 0.3, (H - fy) * 0.33), 32), Color(0.85, 0.45, 0.55, 0.45 * dim))
	ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.5, fy + (H - fy) * 0.55), Vector2(W * 0.22, (H - fy) * 0.22), 32), Color(1.0, 0.75, 0.6, 0.25 * dim))
	if dark:
		Art.glow(ci, Vector2(W * 0.5, H * 0.5), u * 0.6, Color(0.4, 0.6, 1.0, 0.10))

## Lia's room: lilac walls with tiny hearts, a round window with pink
## curtains and a star mobile, fairy lights, an easel with her sunrise
## painting, a little bookshelf, a heart pillow and a flower pot.
func _set_lia_room(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	_grad(ci, r, Color(0.40, 0.26, 0.48), Color(0.58, 0.34, 0.50))
	for i in 34:
		var q := Vector2(Art.hash01(i, 171) * W, Art.hash01(i, 172) * H * 0.75)
		KiteView._heart(ci, q, u * 0.008, Color(1, 0.8, 0.9, 0.08))
	var wide: bool = p.get("wide", false)
	var wc := Vector2(W * (0.24 if not wide else 0.5), H * 0.36)
	var wr := u * (0.2 if not wide else 0.22)
	ci.draw_colored_polygon(Art.ellipse(wc, Vector2(wr, wr) * 1.12, 32), Color(0.95, 0.80, 0.86))
	if not _world_window(ci, Art.ellipse(wc, Vector2(wr, wr), 48), Rect2(wc - Vector2(wr, wr), Vector2(wr, wr) * 2.0), p):
		ci.draw_colored_polygon(Art.ellipse(wc, Vector2(wr, wr), 32), Color(0.10, 0.10, 0.26))
		_stars(ci, Rect2(wc - Vector2(wr, wr) * 0.7, Vector2(wr, wr) * 1.4), 10, 41, 1.0)
	if not p.has("wtex"):
		_moon(ci, wc + Vector2(wr * 0.3, -wr * 0.25), wr * 0.18, 1.0)
	ci.draw_line(wc - Vector2(wr, 0), wc + Vector2(wr, 0), Color(0.95, 0.80, 0.86), u * 0.012)
	# pink curtains tied back with bows
	for side in [-1.0, 1.0]:
		var cx: float = wc.x + side * wr * 1.25
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - u * 0.05, wc.y - wr * 1.35), Vector2(cx + u * 0.05, wc.y - wr * 1.35), Vector2(cx + u * 0.02, wc.y + wr * 0.1), Vector2(cx + u * 0.06, wc.y + wr * 1.2), Vector2(cx - u * 0.06, wc.y + wr * 1.2), Vector2(cx - u * 0.02, wc.y + wr * 0.1)]), Color(1.0, 0.62, 0.78))
		ci.draw_circle(Vector2(cx, wc.y + wr * 0.1), u * 0.014, Color(1.0, 0.9, 0.5))
	ci.draw_line(Vector2(wc.x - wr * 1.6, wc.y - wr * 1.36), Vector2(wc.x + wr * 1.6, wc.y - wr * 1.36), Color(0.95, 0.85, 0.7), u * 0.01)
	# a star mobile turning slowly
	for i in 3:
		var mx := wc.x + (i - 1) * wr * 0.6
		var my := wc.y - wr * 1.36 + u * (0.07 + 0.03 * (i % 2))
		ci.draw_line(Vector2(mx, wc.y - wr * 1.36), Vector2(mx, my), Color(1, 1, 1, 0.4), 1.0)
		var st := PackedVector2Array()
		for j in 10:
			var ang := -PI * 0.5 + j * TAU / 10.0 + sin(t * 0.8 + i) * 0.3
			st.append(Vector2(mx, my) + Vector2(cos(ang), sin(ang)) * u * (0.022 if j % 2 == 0 else 0.01))
		ci.draw_colored_polygon(st, Color(1.0, 0.92, 0.55))
	# fairy lights along the top
	var n := 9
	for i in n + 1:
		var q := Vector2(W * (0.04 + 0.92 * i / float(n)), H * 0.05 + sin(PI * i / float(n)) * H * 0.05)
		if i < n:
			var q1 := Vector2(W * (0.04 + 0.92 * (i + 1) / float(n)), H * 0.05 + sin(PI * (i + 1) / float(n)) * H * 0.05)
			ci.draw_line(q, q1, Color(0.2, 0.15, 0.2, 0.6), 1.5)
		var cols := [Color(1.0, 0.82, 0.45), Color(1.0, 0.6, 0.8), Color(0.55, 0.95, 0.9)]
		var c: Color = cols[i % 3]
		var tw := 0.7 + 0.3 * sin(t * 2.0 + i * 1.7)
		Art.glow(ci, q + Vector2(0, u * 0.012), u * 0.05, Color(c, 0.35 * tw))
		ci.draw_circle(q + Vector2(0, u * 0.012), u * 0.01, Color(c, tw))
	# the floor: a soft carpet
	var fy := H * 0.82
	_grad(ci, Rect2(0, fy, W, H - fy), Color(0.50, 0.30, 0.44), Color(0.36, 0.20, 0.34))
	ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.5, fy + (H - fy) * 0.55), Vector2(W * 0.32, (H - fy) * 0.32), 32), Color(1.0, 0.85, 0.9, 0.18))
	# a little bookshelf with coloured spines
	var bx := W * (0.04 if not wide else 0.06)
	var by := fy
	ci.draw_rect(Rect2(bx, by - u * 0.22, u * 0.16, u * 0.22), Color(0.62, 0.42, 0.38))
	for row in 2:
		var yb := by - u * 0.02 - row * u * 0.1
		ci.draw_rect(Rect2(bx + u * 0.01, yb - u * 0.08, u * 0.14, u * 0.08), Color(0.40, 0.26, 0.30))
		for j in 6:
			var hh := u * (0.05 + Art.hash01(j + row * 7, 9) * 0.025)
			ci.draw_rect(Rect2(bx + u * (0.015 + j * 0.022), yb - hh, u * 0.018, hh), [Color(1, 0.6, 0.7), Color(0.6, 0.85, 1.0), Color(1.0, 0.85, 0.5), Color(0.7, 0.9, 0.6)][(j + row) % 4])
	# the easel with her sunrise painting ("I painted the sunrise for you")
	var ex := W * (0.78 if not wide else 0.8)
	var ey := fy
	ci.draw_line(Vector2(ex - u * 0.06, ey), Vector2(ex, ey - u * 0.3), Color(0.7, 0.5, 0.38), u * 0.01)
	ci.draw_line(Vector2(ex + u * 0.06, ey), Vector2(ex, ey - u * 0.3), Color(0.7, 0.5, 0.38), u * 0.01)
	var cv := Rect2(ex - u * 0.08, ey - u * 0.27, u * 0.16, u * 0.12)
	ci.draw_rect(cv.grow(u * 0.006), Color(0.95, 0.92, 0.85))
	ci.draw_polygon(PackedVector2Array([cv.position, Vector2(cv.end.x, cv.position.y), cv.end, Vector2(cv.position.x, cv.end.y)]),
		PackedColorArray([Color(0.55, 0.5, 0.9), Color(0.55, 0.5, 0.9), Color(1.0, 0.7, 0.55), Color(1.0, 0.7, 0.55)]))
	ci.draw_circle(Vector2(cv.get_center().x, cv.end.y - cv.size.y * 0.2), cv.size.y * 0.22, Color(1.0, 0.92, 0.6))
	ci.draw_rect(Rect2(cv.position.x, cv.end.y - cv.size.y * 0.18, cv.size.x, cv.size.y * 0.18), Color(0.45, 0.35, 0.55))
	# a heart pillow and a flower pot
	if not wide:
		KiteView._heart(ci, Vector2(W * 0.62, fy + (H - fy) * 0.15), u * 0.03, Color(1.0, 0.5, 0.65))
	var pot := Vector2(W * (0.92 if not wide else 0.94), fy + (H - fy) * 0.2)
	ci.draw_colored_polygon(PackedVector2Array([pot + Vector2(-u * 0.04, -u * 0.06), pot + Vector2(u * 0.04, -u * 0.06), pot + Vector2(u * 0.03, 0), pot + Vector2(-u * 0.03, 0)]), Color(0.86, 0.50, 0.40))
	ci.draw_line(pot + Vector2(0, -u * 0.06), pot + Vector2(0, -u * 0.17), Color(0.35, 0.7, 0.45), u * 0.008)
	for k2 in 5:
		var ang2 := k2 * TAU / 5.0 + t * 0.2
		ci.draw_circle(pot + Vector2(0, -u * 0.19) + Vector2(cos(ang2), sin(ang2)) * u * 0.02, u * 0.015, Color(1.0, 0.62, 0.78))
	ci.draw_circle(pot + Vector2(0, -u * 0.19), u * 0.012, Color(1.0, 0.86, 0.45))

## The shared sky: two little homes on two hills, far apart, under one moon.
func _set_sky(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	if p.get("world", false):
		_sky_world(ci, r, p)
		return
	var sky: Array = _night(p)
	_grad(ci, r, sky[0], sky[1])
	_stars(ci, Rect2(0, 0, W, H * 0.7), 70, 11, 1.0 - float(p.get("dawn", 0.0)))
	var mu: float = float(p.get("moon", 0.5))
	_moon(ci, Vector2(W * lerpf(0.15, 0.85, mu), H * (0.36 - sin(mu * PI) * 0.16)), u * 0.075, 1.0 - float(p.get("dawn", 0.0)) * 0.7)
	# far ridge with tiny relay masts and their blinking lights
	var far := PackedVector2Array()
	for i in 41:
		var x := W * i / 40.0
		far.append(Vector2(x, H * 0.66 + sin(x / W * 9.0 + 1.3) * H * 0.03))
	far.append(Vector2(W, H))
	far.append(Vector2(0, H))
	ci.draw_colored_polygon(far, Color(0.16, 0.15, 0.34).lerp(Color(0.5, 0.4, 0.55), float(p.get("dawn", 0.0)) * 0.5))
	for i in 5:
		var mx := W * (0.3 + i * 0.1)
		var my := H * 0.66 + sin(mx / W * 9.0 + 1.3) * H * 0.03
		ci.draw_line(Vector2(mx, my), Vector2(mx, my - H * 0.08), Color(0.25, 0.24, 0.45), maxf(1.5, u * 0.006))
		var on := 0.5 + 0.5 * sin(t * 3.0 + i)
		if p.get("lia_dark", false):
			on = 0.0
		ci.draw_circle(Vector2(mx, my - H * 0.08), maxf(2.0, u * 0.008), Color(0.5, 1.0, 0.9, 0.3 + 0.6 * on) if on > 0.0 else Color(1.0, 0.35, 0.35, 0.7))
	# the two home hills
	ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.12, H * 1.08), Vector2(W * 0.36, H * 0.3), 40), Color(0.10, 0.10, 0.24))
	ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.88, H * 1.08), Vector2(W * 0.36, H * 0.3), 40), Color(0.10, 0.10, 0.24))
	_little_house(ci, Vector2(W * 0.12, H * 0.82), u * 0.16, true)
	_little_house(ci, Vector2(W * 0.88, H * 0.82), u * 0.16, not p.get("lia_dark", false))

## The two homes far apart over the game world at night: the moon crossing
## the sky, the relays of the network between them (amber when it fails),
## and two home hills in the world's own ground colour with a rim of light.
func _sky_world(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var pal: Dictionary = p.get("wpal", Art.BIOMES[0])
	var mu: float = float(p.get("moon", 0.5))
	if not p.has("wtex"):
		_moon(ci, Vector2(W * lerpf(0.15, 0.85, mu), H * (0.30 - sin(mu * PI) * 0.14)), u * 0.06, 1.0 - float(p.get("dawn", 0.0)) * 0.7)
	var dark: bool = p.get("lia_dark", false)
	for i in 4:
		var x := W * (0.33 + i * 0.11)
		_far_relay(ci, Vector2(x, H * (0.80 + sin(i * 1.7) * 0.015)), H * 0.13, not dark, 20 + i, pal)
	var gcol: Color = pal.ground
	for side in [0.12, 0.88]:
		var c := Vector2(W * side, H * 1.08)
		var e := Art.ellipse(c, Vector2(W * 0.36, H * 0.3), 48)
		ci.draw_colored_polygon(e, gcol)
		var rim := PackedVector2Array()
		for q in e:
			if q.y < H * 0.98:
				rim.append(q)
		if rim.size() > 2:
			ci.draw_polyline(rim, Color(pal.rim, 0.45), maxf(2.0, u * 0.005), true)
	_little_house(ci, Vector2(W * 0.12, H * 0.82), u * 0.16, true)
	_little_house(ci, Vector2(W * 0.88, H * 0.82), u * 0.16, not dark)

func _little_house(ci: Node2D, base: Vector2, w: float, lit: bool) -> void:
	var col := Color(0.07, 0.07, 0.18)
	ci.draw_rect(Rect2(base + Vector2(-w * 0.5, -w * 0.6), Vector2(w, w * 0.6 + 2.0)), col)
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.62, -w * 0.58), base + Vector2(0, -w), base + Vector2(w * 0.62, -w * 0.58)]), col)
	var win := Rect2(base + Vector2(-w * 0.18, -w * 0.42), Vector2(w * 0.36, w * 0.24))
	if lit:
		Art.glow(ci, win.get_center(), w * 0.8, Color(1.0, 0.78, 0.45, 0.35))
		ci.draw_rect(win, Color(1.0, 0.82, 0.5))
	else:
		ci.draw_rect(win, Color(0.14, 0.15, 0.28))

## Kavi's holo screen, close up: a glowing teal glass with scanlines. The
## messages are written on it as a chat. Static: the screen glitches.
func _set_screen(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var cold: bool = p.get("cold", false)
	_grad(ci, r, Color(0.05, 0.06, 0.12), Color(0.09, 0.07, 0.16))
	var g := r.grow(-u * 0.05)
	ci.draw_colored_polygon(Art.rrect(g, u * 0.06, 6), Color(0.05, 0.22, 0.26, 0.92) if not cold else Color(0.05, 0.12, 0.2, 0.92))
	Art.glow(ci, g.get_center(), u * 0.8, Color(0.4, 1.0, 0.9, 0.08))
	var y := g.position.y
	while y < g.end.y:
		ci.draw_line(Vector2(g.position.x + u * 0.02, y), Vector2(g.end.x - u * 0.02, y), Color(0.6, 1.0, 0.95, 0.04), 1.0)
		y += 4.0
	# header: who the chat is with
	var hf: Font = main.font if main != null else ThemeDB.fallback_font
	var hs := maxi(int(24 * _s()), 12)
	ci.draw_string(hf, g.position + Vector2(u * 0.05, u * 0.09), "♡  Lia", HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(TEAL, 0.9))
	ci.draw_line(g.position + Vector2(u * 0.04, u * 0.12), Vector2(g.end.x - u * 0.04, g.position.y + u * 0.12), Color(TEAL, 0.25), 1.5)
	var dot := 0.5 + 0.5 * sin(t * 4.0)
	ci.draw_circle(Vector2(g.end.x - u * 0.07, g.position.y + u * 0.075), u * 0.012, Color(0.5, 1.0, 0.7, 0.4 + 0.5 * dot) if not cold else Color(1.0, 0.4, 0.4, 0.8))
	# static
	var st0: float = float(p.get("static_t", -1.0))
	if st0 >= 0.0:
		var k: float = float(p.get("static_k", 0.5)) * clampf(1.0 - (t - st0) / (2.5 + 4.0 * float(p.get("static_k", 0.5))), 0.25, 1.0)
		for i in int(26 * k):
			var yy := g.position.y + fmod(Art.hash01(i, int(t * 20.0)) * g.size.y + t * 300.0, g.size.y)
			ci.draw_rect(Rect2(g.position.x, yy, g.size.x, 2.0 + Art.hash01(i, 5) * 6.0), Color(0.8, 0.95, 1.0, 0.10 * k + 0.08))
		ci.draw_colored_polygon(Art.rrect(g, u * 0.06, 6), Color(1.0, 0.3, 0.3, 0.06 * k))

## A swirl of envelopes (and little hearts): one letter became a hundred.
func _set_letters(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	_grad(ci, r, Color(0.14, 0.12, 0.34), Color(0.40, 0.22, 0.46))
	_stars(ci, r, 30, 51, 0.6)
	var n: int = int(p.get("n", 30))
	for i in n:
		var ph := Art.hash01(i, 61) * TAU
		var sp := 0.08 + Art.hash01(i, 62) * 0.1
		var x := fmod(Art.hash01(i, 63) * W + t * sp * W * 0.35, W * 1.2) - W * 0.1
		var y := H * (0.15 + Art.hash01(i, 64) * 0.75) + sin(t * 0.9 + ph) * H * 0.05
		var sz := u * (0.05 + Art.hash01(i, 65) * 0.05)
		var rot := sin(t * 0.7 + ph) * 0.35
		if p.get("hearts", false) and i % 4 == 0:
			KiteView._heart(ci, Vector2(x, y), sz * 0.5, Color(1.0, 0.62, 0.82, 0.9))
		else:
			_envelope(ci, Vector2(x, y), sz, rot)

func _envelope(ci: Node2D, c: Vector2, sz: float, rot: float) -> void:
	var hw := sz * 0.7
	var hh := sz * 0.46
	var xf := Transform2D(rot, c)
	var body := PackedVector2Array([xf * Vector2(-hw, -hh), xf * Vector2(hw, -hh), xf * Vector2(hw, hh), xf * Vector2(-hw, hh)])
	ci.draw_colored_polygon(body, Color(1.0, 0.96, 0.88))
	ci.draw_polyline(PackedVector2Array([xf * Vector2(-hw, -hh), xf * Vector2(0, hh * 0.15), xf * Vector2(hw, -hh)]), Color(0.75, 0.62, 0.55), maxf(1.0, sz * 0.05), true)
	ci.draw_circle(xf * Vector2(0, hh * 0.1), sz * 0.11, Color(0.95, 0.35, 0.45))

## A sunny meadow for playing (a warm sunset for laughing).
func _set_meadow(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var sunset: bool = p.get("sunset", false)
	if p.get("world", false):
		_world_ground(ci, r, p, H * 0.84)
		for i in 30:
			var fp := Vector2(Art.hash01(i, 81) * W, H * (0.88 + Art.hash01(i, 82) * 0.11))
			ci.draw_circle(fp, u * 0.008, [Color(1, 0.6, 0.75), Color(1, 0.95, 0.6), Color(1, 1, 1)][i % 3])
		return
	_grad(ci, r, Color(0.45, 0.70, 0.98) if not sunset else Color(0.55, 0.45, 0.85), Color(0.90, 0.92, 0.95) if not sunset else Color(1.0, 0.70, 0.52))
	var sun := Vector2(W * 0.78, H * 0.25)
	Art.glow(ci, sun, u * 0.4, Color(1.0, 0.92, 0.6, 0.35))
	ci.draw_circle(sun, u * 0.07, Color(1.0, 0.95, 0.7))
	for k in 3:
		var cc := Vector2(fmod(W * (0.15 + k * 0.33) + t * 6.0, W * 1.2) - W * 0.1, H * (0.16 + k * 0.07))
		for j in 4:
			ci.draw_circle(cc + Vector2((j - 1.5) * u * 0.05, sin(j * 1.3) * u * 0.012), u * (0.035 + 0.01 * (j % 2)), Color(1, 1, 1, 0.85))
	var hill1 := PackedVector2Array()
	var hill2 := PackedVector2Array()
	for i in 33:
		var x := W * i / 32.0
		hill1.append(Vector2(x, H * 0.62 + sin(x / W * 5.0 + 0.6) * H * 0.05))
		hill2.append(Vector2(x, H * 0.76 + sin(x / W * 4.0 + 2.0) * H * 0.04))
	for pts in [[hill1, Color(0.45, 0.72, 0.45) if not sunset else Color(0.55, 0.52, 0.45)], [hill2, Color(0.36, 0.62, 0.38) if not sunset else Color(0.42, 0.40, 0.38)]]:
		var poly: PackedVector2Array = (pts[0] as PackedVector2Array).duplicate()
		poly.append(Vector2(W, H))
		poly.append(Vector2(0, H))
		ci.draw_colored_polygon(poly, pts[1])
	for i in 26:
		var fp := Vector2(Art.hash01(i, 81) * W, H * (0.8 + Art.hash01(i, 82) * 0.18))
		ci.draw_circle(fp, u * 0.008, [Color(1, 0.6, 0.75), Color(1, 0.95, 0.6), Color(1, 1, 1)][i % 3])

## The hills at night with the relay towers. "relays_dark": their lights go
## out one after another and the signal arcs fade.
func _set_hills(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var d0: float = float(p.get("dark_t", -1.0))
	if p.get("world", false):
		if not p.has("wtex"):
			_moon(ci, Vector2(W * 0.12, H * 0.22), u * 0.07, 0.9)
		_world_ground(ci, r, p, H * 0.86)
		for i in 5:
			var off2 := d0 >= 0.0 and t - d0 > 0.5 + i * 0.6
			_game_relay(ci, Vector2(W * (0.22 + i * 0.15), H * (0.86 + sin(W * (0.22 + i * 0.15) / W * 5.0 + 0.7) * 0.012)), H * (0.5 - absf(i - 2.0) * 0.04), not off2, 30 + i)
		return
	_grad(ci, r, Color(0.06, 0.07, 0.18), Color(0.16, 0.14, 0.34))
	_stars(ci, Rect2(0, 0, W, H * 0.6), 60, 91, 1.0)
	_moon(ci, Vector2(W * 0.12, H * 0.25), u * 0.08, 0.9)
	for layer_i in 3:
		var pts := PackedVector2Array()
		var base := H * (0.55 + layer_i * 0.14)
		for i in 49:
			var x := W * i / 48.0
			pts.append(Vector2(x, base + sin(x / W * (6.0 - layer_i) + layer_i * 1.7) * H * 0.05))
		pts.append(Vector2(W, H))
		pts.append(Vector2(0, H))
		ci.draw_colored_polygon(pts, Color(0.12, 0.12, 0.30).lerp(Color(0.05, 0.05, 0.14), layer_i / 2.0))
	for i in 5:
		var mx := W * (0.3 + i * 0.15)
		var base_y := H * (0.55 + sin(mx / W * 6.0) * 0.05)
		var th := H * 0.3
		var col := Color(0.30, 0.30, 0.50)
		ci.draw_line(Vector2(mx - u * 0.04, base_y), Vector2(mx, base_y - th), col, maxf(1.5, u * 0.008))
		ci.draw_line(Vector2(mx + u * 0.04, base_y), Vector2(mx, base_y - th), col, maxf(1.5, u * 0.008))
		for k in 3:
			var yy := base_y - th * (0.25 + k * 0.22)
			var hw := u * 0.04 * (1.0 - (0.25 + k * 0.22))
			ci.draw_line(Vector2(mx - hw, yy), Vector2(mx + hw, yy), col, 1.5)
		var off := d0 >= 0.0 and t - d0 > 0.5 + i * 0.6
		var top := Vector2(mx, base_y - th)
		if off:
			ci.draw_circle(top, u * 0.012, Color(0.6, 0.15, 0.15))
		else:
			var b := 0.5 + 0.5 * sin(t * 3.0 + i)
			Art.glow(ci, top, u * 0.08, Color(0.45, 1.0, 0.9, 0.3 * b))
			ci.draw_circle(top, u * 0.012, Color(0.6, 1.0, 0.92))
			for a in 2:
				var rr := u * (0.06 + fmod(t * 0.6 + a * 0.5 + i * 0.2, 1.0) * 0.12)
				ci.draw_arc(top, rr, -PI * 0.85, -PI * 0.15, 16, Color(0.5, 1.0, 0.9, 0.35 * (1.0 - fmod(t * 0.6 + a * 0.5 + i * 0.2, 1.0))), 2.0, true)

## A restored signal mast at night: a white spire with teal rings, glowing,
## sending signal arcs into the sky. forest / river / snow dress the ground
## for Bulgaria, the Danube and Romania; close: the mast's base, near.
func _set_mast(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var close: bool = p.get("close", false)
	var gy := H * (0.84 if not close else 0.9)
	if p.get("world", false):
		_world_ground(ci, r, p, gy)
		if main != null and main.maint != null:
			_game_tower(ci, W, H, gy, close, int(p.get("wb", 0)))
		else:
			_mast_body(ci, W, H, u, gy, close)
		return
	_grad(ci, r, Color(0.06, 0.08, 0.2), Color(0.18, 0.16, 0.38))
	_stars(ci, Rect2(0, 0, W, H * 0.6), 50, 131, 1.0)
	if not close:
		if not p.has("wtex"):
			_moon(ci, Vector2(W * 0.12, H * 0.22), u * 0.07, 0.9)
	var hill := PackedVector2Array()
	for i in 41:
		var x := W * i / 40.0
		hill.append(Vector2(x, gy - H * 0.06 + sin(x / W * 5.0 + 1.0) * H * 0.04))
	hill.append(Vector2(W, H))
	hill.append(Vector2(0, H))
	var gcol := Color(0.10, 0.14, 0.24)
	if p.get("forest", false):
		gcol = Color(0.08, 0.16, 0.16)
	ci.draw_colored_polygon(hill, gcol)
	if p.get("forest", false):
		for i in 9:
			var tx := W * (0.05 + i * 0.11)
			var ty := gy - H * 0.05 + sin(tx / W * 5.0 + 1.0) * H * 0.04
			var th := u * (0.16 + Art.hash01(i, 7) * 0.08)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - th * 0.3, ty), Vector2(tx, ty - th), Vector2(tx + th * 0.3, ty)]), Color(0.05, 0.12, 0.12))
	if p.get("river", false):
		ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.5, gy + H * 0.08), Vector2(W * 0.6, H * 0.05), 32), Color(0.35, 0.55, 0.85, 0.35))
	if p.get("snow", false):
		for i in 40:
			var sx := fmod(Art.hash01(i, 141) * W + t * 12.0, W)
			var sy := fmod(Art.hash01(i, 142) * H + t * (20.0 + Art.hash01(i, 143) * 20.0), H)
			ci.draw_circle(Vector2(sx, sy), maxf(1.0, u * 0.005), Color(1, 1, 1, 0.7))
		ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.62, gy), Vector2(W * 0.4, H * 0.03), 24), Color(0.9, 0.94, 1.0, 0.5))
	_mast_body(ci, W, H, u, gy, close)

## The restored tower exactly as the game draws it (maint.gd: pearl pylon,
## teal light seams, halo rings, the hovering core and the cabin with its
## name plate), scaled into the panel. A fake "online" station drives it.
func _game_tower(ci: Node2D, W: float, H: float, gy: float, close: bool, b: int) -> void:
	var st := {"x": -150.0, "state": "online", "restore_t": 7.0 + fmod(t, 6.0), "pulse_t": fmod(t * 0.5, 4.0),
		"id": 3 + b, "lights": 5, "door": 0.0, "tasks": [0, 1, 2], "variant": 0,
		"name": main.maint.COUNTRY_TOWERS[clampi(b, 0, 3)]}
	var sc := H * (0.80 if not close else 1.55) / 880.0
	var mx := W * (0.64 if not close else 0.74)
	ci.draw_set_transform(Vector2(mx, gy), 0.0, Vector2(sc, sc))
	main.maint._draw_tower(ci, st)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A relay as the game draws it, feet at `foot`, about `hgt` px tall.
## online false: the amber flicker of a relay that lost its signal.
func _game_relay(ci: Node2D, foot: Vector2, hgt: float, online: bool, id: int) -> void:
	if main == null or main.maint == null:
		ci.draw_line(foot, foot - Vector2(0, hgt), Color(0.3, 0.3, 0.5), 2.0)
		return
	var st := {"x": -28.0, "state": "online" if online else "offline", "restore_t": (7.0 + fmod(t + id, 6.0)) if online else -1.0,
		"pulse_t": -1.0, "id": id, "lights": 1 if online else 0, "door": 0.0, "tasks": [0], "variant": id % 3, "name": ""}
	var sc := hgt / 400.0
	ci.draw_set_transform(foot, 0.0, Vector2(sc, sc))
	main.maint._draw_relay(ci, st)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A relay far away, as the world draws distant things: a silhouette in the
## far hills' colour, a faint halo ring, and only its light in colour (teal
## when the network is up, a slow amber blink when it is down).
func _far_relay(ci: Node2D, foot: Vector2, hgt: float, online: bool, id: int, pal: Dictionary) -> void:
	var col: Color = (pal.layers[2] as Color).lerp(pal.ground, 0.4)
	var w0 := hgt * 0.06
	var w1 := hgt * 0.02
	ci.draw_colored_polygon(PackedVector2Array([foot + Vector2(-w0, 0), foot + Vector2(-w1, -hgt), foot + Vector2(w1, -hgt), foot + Vector2(w0, 0)]), col)
	var rc := foot + Vector2(0, -hgt * 0.8 + sin(t * 1.4 + id) * hgt * 0.02)
	var ring := Art.ellipse(rc, Vector2(hgt * 0.14, hgt * 0.035), 20)
	ring.append(ring[0])
	var lc := Color(0.45, 1.0, 0.9) if online else Color(1.0, 0.66, 0.3)
	ci.draw_polyline(ring, Color(lc, 0.35 if online else 0.15), maxf(1.0, hgt * 0.012), true)
	var top := foot + Vector2(0, -hgt - hgt * 0.06)
	var on := online or fmod(t + id * 0.37, 1.6) < 0.55
	if on:
		Art.glow(ci, top, hgt * (0.5 if online else 0.3), Color(lc, 0.45))
		ci.draw_circle(top, maxf(1.5, hgt * 0.035), lc)
	else:
		ci.draw_circle(top, maxf(1.5, hgt * 0.03), col.lightened(0.1))

func _mast_body(ci: Node2D, W: float, H: float, u: float, gy: float, close: bool) -> void:
	# the mast
	var mx := W * (0.62 if not close else 0.78)
	var top := H * (0.12 if not close else -0.2)
	var bw := u * (0.07 if not close else 0.2)
	Art.glow(ci, Vector2(mx, (top + gy) * 0.5), u * 0.7, Color(0.4, 1.0, 0.9, 0.12))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(mx - bw, gy), Vector2(mx - bw * 0.18, top), Vector2(mx + bw * 0.18, top), Vector2(mx + bw, gy)]), Color(0.92, 0.96, 1.0))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(mx, gy), Vector2(mx + bw * 0.12, top), Vector2(mx + bw * 0.18, top), Vector2(mx + bw, gy)]), Color(0.75, 0.82, 0.92))
	for k in 4:
		var ry := lerpf(gy, top, 0.25 + k * 0.2)
		var rw := lerpf(bw, bw * 0.18, 0.25 + k * 0.2) * 2.2
		var pulse := 0.6 + 0.4 * sin(t * 3.0 - k * 0.8)
		ci.draw_arc(Vector2(mx, ry), rw, 0.0, TAU, 32, Color(0.45, 1.0, 0.9, 0.75 * pulse), maxf(2.0, u * 0.008), true)
	if not close:
		var tp := Vector2(mx, top)
		Art.glow(ci, tp, u * 0.12, Color(0.5, 1.0, 0.92, 0.5))
		ci.draw_circle(tp, u * 0.014, Color(0.85, 1.0, 0.98))
		for a in 3:
			var k2 := fmod(t * 0.5 + a / 3.0, 1.0)
			ci.draw_arc(tp, u * (0.06 + k2 * 0.35), -PI * 0.9, -PI * 0.1, 24, Color(0.5, 1.0, 0.9, 0.45 * (1.0 - k2)), 2.5, true)

## The road at dawn: Kavi's door (door) or the road winding away to the
## horizon past the relay masts (far).
func _set_road(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	if p.get("world", false):
		if p.get("door", false):
			_world_ground(ci, r, p, H * 0.9, 0.004)
			_house_front(ci, W, H, u)
		else:
			_world_ground(ci, r, p, H * 0.86)
			for i in 3:
				_game_relay(ci, Vector2(W * (0.25 + i * 0.3), H * 0.86), H * 0.22, false, 40 + i)
		return
	_grad(ci, r, Color(0.34, 0.36, 0.70), Color(1.0, 0.70, 0.55))
	_stars(ci, Rect2(0, 0, W, H * 0.25), 18, 101, 0.4)
	var hy := H * 0.58
	var sun := Vector2(W * (0.7 if p.get("door", false) else 0.5), hy)
	Art.glow(ci, sun, u * 0.6, Color(1.0, 0.8, 0.5, 0.35))
	ci.draw_circle(sun, u * 0.09, Color(1.0, 0.88, 0.6))
	var far := PackedVector2Array()
	for i in 33:
		var x := W * i / 32.0
		far.append(Vector2(x, hy + sin(x / W * 7.0 + 0.4) * H * 0.02))
	far.append(Vector2(W, H))
	far.append(Vector2(0, H))
	ci.draw_colored_polygon(far, Color(0.42, 0.30, 0.46))
	_grad(ci, Rect2(0, hy + H * 0.06, W, H - hy - H * 0.06), Color(0.36, 0.42, 0.40), Color(0.22, 0.30, 0.28))
	# the road: wide at the bottom, a thin curve at the horizon
	var road := PackedVector2Array()
	var road_r := PackedVector2Array()
	for i in 21:
		var k := i / 20.0
		var y := lerpf(H * 1.02, hy + H * 0.02, k)
		var cx := W * 0.5 + sin(k * 3.0) * W * 0.12 * (1.0 - k)
		var hw := lerpf(W * 0.22, W * 0.006, k)
		road.append(Vector2(cx - hw, y))
		road_r.append(Vector2(cx + hw, y))
	road_r.reverse()
	road.append_array(road_r)
	ci.draw_colored_polygon(road, Color(0.78, 0.62, 0.52))
	# relay masts along the road, waiting to be fixed
	for i in 4:
		var k := 0.25 + i * 0.18
		var y := lerpf(H * 1.02, hy + H * 0.02, k)
		var x := W * 0.5 + sin(k * 3.0) * W * 0.12 * (1.0 - k) + lerpf(W * 0.3, W * 0.02, k) * (1.0 if i % 2 == 0 else -1.0)
		var mh := lerpf(H * 0.3, H * 0.04, k)
		ci.draw_line(Vector2(x, y), Vector2(x, y - mh), Color(0.25, 0.2, 0.3), maxf(1.0, u * 0.01 * (1.0 - k)))
		ci.draw_circle(Vector2(x, y - mh), maxf(1.5, u * 0.012 * (1.0 - k)), Color(1.0, 0.4, 0.4, 0.8))
	if p.get("door", false):
		_house_front(ci, W, H, u)

## Kavi's house, seen from the road: a cream wall under a tiled roof, the
## open door with warm light spilling out, a window with a flower box, a lamp
## and his courier mailbox with a heart letter waiting in it.
func _house_front(ci: Node2D, W: float, H: float, u: float) -> void:
	var hx := W * 0.36
	var gy := H * 0.9
	ci.draw_rect(Rect2(0, H * 0.18, hx, gy - H * 0.18), Color(0.96, 0.86, 0.74))
	for i in 14:
		var yy := H * 0.22 + i * u * 0.05
		if yy < gy:
			ci.draw_line(Vector2(0, yy), Vector2(hx, yy), Color(0.8, 0.66, 0.56, 0.25), 1.0)
	# the tiled roof edge
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, H * 0.06), Vector2(hx + u * 0.08, H * 0.2), Vector2(hx + u * 0.08, H * 0.24), Vector2(0, H * 0.24)]), Color(0.78, 0.36, 0.30))
	for i in 9:
		var tx := i * (hx + u * 0.08) / 8.0
		ci.draw_arc(Vector2(tx, H * 0.24), u * 0.03, 0.0, PI, 8, Color(0.6, 0.26, 0.22), 2.0, true)
	# the open door
	var d := Rect2(hx * 0.42, gy - H * 0.42, hx * 0.42, H * 0.42)
	ci.draw_rect(d.grow(u * 0.018), Color(0.55, 0.34, 0.28))
	Art.glow(ci, d.get_center() + Vector2(u * 0.1, 0), u * 0.45, Color(1.0, 0.8, 0.5, 0.3))
	ci.draw_rect(d, Color(1.0, 0.84, 0.56))
	ci.draw_colored_polygon(PackedVector2Array([d.position, d.position + Vector2(d.size.x * 0.32, d.size.y * 0.05), d.position + Vector2(d.size.x * 0.32, d.size.y * 0.95), Vector2(d.position.x, d.end.y)]), Color(0.35, 0.62, 0.62))
	ci.draw_circle(d.position + Vector2(d.size.x * 0.27, d.size.y * 0.55), u * 0.008, Color(1.0, 0.85, 0.4))
	# warm light on the path
	ci.draw_colored_polygon(PackedVector2Array([Vector2(d.position.x, gy), Vector2(d.end.x, gy), Vector2(d.end.x + u * 0.25, H), Vector2(d.position.x + u * 0.05, H)]), Color(1.0, 0.8, 0.5, 0.18))
	# the window with a flower box
	var w := Rect2(hx * 0.06, H * 0.34, hx * 0.28, H * 0.16)
	ci.draw_rect(w.grow(u * 0.012), Color(0.55, 0.34, 0.28))
	ci.draw_rect(w, Color(1.0, 0.78, 0.48))
	ci.draw_line(Vector2(w.get_center().x, w.position.y), Vector2(w.get_center().x, w.end.y), Color(0.55, 0.34, 0.28), 2.0)
	ci.draw_rect(Rect2(w.position.x - u * 0.01, w.end.y + u * 0.012, w.size.x + u * 0.02, u * 0.03), Color(0.7, 0.4, 0.3))
	for i in 6:
		ci.draw_circle(Vector2(w.position.x + w.size.x * (0.1 + i * 0.16), w.end.y + u * 0.01), u * 0.013, [Color(1, 0.55, 0.7), Color(1, 0.9, 0.5), Color(1, 1, 1)][i % 3])
	# a lamp by the door
	var lp := Vector2(d.end.x + u * 0.05, d.position.y + u * 0.02)
	Art.glow(ci, lp, u * 0.12, Color(1.0, 0.85, 0.5, 0.4))
	ci.draw_rect(Rect2(lp - Vector2(u * 0.014, u * 0.02), Vector2(u * 0.028, u * 0.04)), Color(1.0, 0.9, 0.6))
	# the courier mailbox with a heart letter
	var mb := Vector2(hx + u * 0.1, gy)
	ci.draw_line(mb, mb + Vector2(0, -u * 0.12), Color(0.35, 0.28, 0.3), u * 0.012)
	ci.draw_colored_polygon(Art.rrect(Rect2(mb + Vector2(-u * 0.045, -u * 0.17), Vector2(u * 0.09, u * 0.06)), u * 0.02, 4), Color(0.30, 0.75, 0.78))
	_envelope(ci, mb + Vector2(0, -u * 0.19), u * 0.05, -0.15)
	KiteView._heart(ci, mb + Vector2(u * 0.02, -u * 0.215), u * 0.008, Color(1.0, 0.5, 0.65))
	ci.draw_rect(Rect2(0, gy, hx + u * 0.02, H - gy), Color(0.55, 0.44, 0.42))

# ------------------------------------------------------------------ effects
func _draw_frame_fx(_ci: Node2D, _fi: int) -> void:
	pass

## Borders, caption boxes, balloons, the flying hearts and letters, the
## progress dots, the tap hint, and the title card.
func _draw_overlay(ci: Node2D) -> void:
	var s := _s()
	var vs := _vs()
	for f in frames:
		var a: float = f.holder.modulate.a
		if a <= 0.01:
			continue
		var R: Rect2 = f.rect
		ci.draw_rect(Rect2(R.position + Vector2(5, 7) * s, R.size), Color(0, 0, 0, 0.35 * a), false, 8.0 * s)
		ci.draw_rect(R, Color(CREAM, 0.95 * a), false, 3.5 * s)
	for b in bubbles:
		var a2: float = b.label.modulate.a * clampf((t - float(b.born) + 0.15) / 0.25, 0.0, 1.0)
		if a2 <= 0.01:
			continue
		var r: Rect2 = b.rect
		match str(b.kind):
			"narr":
				ci.draw_rect(Rect2(r.position + Vector2(4, 5) * s, r.size), Color(0, 0, 0, 0.25 * a2))
				ci.draw_rect(r, Color(1.0, 0.94, 0.80, 0.97 * a2))
				ci.draw_rect(r, Color(0.55, 0.40, 0.32, 0.6 * a2), false, 2.0 * s)
			"kavi", "lia":
				var rad := minf(r.size.y * 0.5, 34.0 * s)
				if b.tail != null:
					_tail(ci, r, b.tail, Color(0, 0, 0, 0.22 * a2), Vector2(4, 5) * s)
				ci.draw_colored_polygon(Art.rrect(Rect2(r.position + Vector2(4, 5) * s, r.size), rad, 6), Color(0, 0, 0, 0.22 * a2))
				if b.tail != null:
					_tail(ci, r, b.tail, Color(1.0, 0.98, 0.94, a2), Vector2.ZERO)
				ci.draw_colored_polygon(Art.rrect(r, rad, 6), Color(1.0, 0.98, 0.94, a2))
			"kholo", "lholo":
				var rad2 := minf(r.size.y * 0.5, 22.0 * s)
				Art.glow(ci, r.get_center(), r.size.x * 0.6, Color(0.4, 1.0, 0.9, 0.10 * a2))
				ci.draw_colored_polygon(Art.rrect(r, rad2, 5), Color(0.05, 0.25, 0.30, 0.92 * a2))
				var loop := Art.rrect(r, rad2, 5)
				loop.append(loop[0])
				ci.draw_polyline(loop, Color(TEAL, 0.85 * a2), 2.5 * s, true)
				if b.tail != null and str((frames[int(b.frame)].def as Dictionary).get("set", "")) != "screen":
					# thought-style dots down to whoever holds the holo
					var tp: Vector2 = b.tail
					var from := Vector2(clampf(tp.x, r.position.x + 20.0, r.end.x - 20.0), r.end.y)
					for k in 3:
						var q := from.lerp(tp + Vector2(0, -24.0 * s), (k + 1) / 4.0)
						ci.draw_circle(q, (6.0 - k * 1.5) * s, Color(TEAL, 0.8 * a2))
			"sys":
				ci.draw_rect(r, Color(0.16, 0.06, 0.04, 0.85 * a2))
				ci.draw_rect(r, Color(AMBER, 0.8 * a2), false, 2.0 * s)
	# flights across the page
	for fx in fxs:
		var u := (t - float(fx.get("t0", t))) / float(fx.get("dur", 1.0))
		match str(fx.kind):
			"fly":
				if u < 0.0 or u > 1.0:
					continue
				var e := u * u * (3.0 - 2.0 * u)
				var a3: Vector2 = fx.a
				var b3: Vector2 = fx.b
				var lift := a3.distance_to(b3) * 0.25
				for k in 9:
					var tu := maxf(e - k * 0.035, 0.0)
					var tp := a3.lerp(b3, tu) + Vector2(0, -sin(tu * PI) * lift)
					ci.draw_circle(tp, (7.0 - k * 0.7) * s, Color(fx.col, 0.5 * (1.0 - k / 9.0)))
				var hp := a3.lerp(b3, e) + Vector2(0, -sin(e * PI) * lift)
				if fx.get("heart", false):
					KiteView._heart(ci, hp, 24.0 * s * (1.0 + 0.1 * sin(t * 9.0)), fx.col)
				elif fx.get("env", false):
					_envelope(ci, hp, 46.0 * s, sin(t * 5.0) * 0.3)
				else:
					Art.glow(ci, hp, 40.0 * s, Color(fx.col, 0.5))
					ci.draw_circle(hp, 9.0 * s, Color(1, 1, 1, 0.95))
			"burst":
				var bu := (t - float(fx.t0)) / 1.2
				if bu < 0.0 or bu > 1.0:
					continue
				var n: int = int(fx.get("n", 10))
				for k in n:
					var ang := TAU * k / float(n) + Art.hash01(k, 3) * 0.6
					var dist := (40.0 + 60.0 * Art.hash01(k, 4)) * s * (1.0 - pow(1.0 - bu, 3.0))
					var q: Vector2 = fx.at + Vector2(cos(ang), sin(ang)) * dist + Vector2(0, -bu * 20.0 * s)
					var al := 1.0 - bu
					if fx.get("spark", false):
						var kk := 7.0 * s * al
						ci.draw_line(q - Vector2(kk, 0), q + Vector2(kk, 0), Color(fx.col, al), 2.0 * s)
						ci.draw_line(q - Vector2(0, kk), q + Vector2(0, kk), Color(fx.col, al), 2.0 * s)
					else:
						KiteView._heart(ci, q, 12.0 * s * (0.6 + 0.4 * al), Color(fx.col, al))
			"puff":
				var pu := (t - float(fx.t0)) / 1.4
				if pu < 0.0 or pu > 1.0:
					continue
				var c: Vector2 = fx.at
				var al2 := 1.0 - pu
				for k in 3:
					var ang2 := -PI * 0.5 + (k - 1) * 0.6
					ci.draw_line(c + Vector2(cos(ang2), sin(ang2)) * 14.0 * s, c + Vector2(cos(ang2), sin(ang2)) * (30.0 + pu * 12.0) * s, Color(1.0, 0.45, 0.4, al2), 4.0 * s, true)
	# progress dots, the tap hint
	if title_t < 0.0:
		var n2 := scenes.size()
		for i in n2:
			var dp := Vector2(vs.x * 0.5 + (i - (n2 - 1) * 0.5) * 22.0 * s, vs.y * 0.955)
			ci.draw_circle(dp, (6.0 if i == page_i else 4.0) * s, Color(CREAM, 0.95 if i == page_i else 0.35))
		if _ready_t >= 0.0 and turning < 0.0:
			var ha := clampf((t - _ready_t - 0.4) / 0.4, 0.0, 1.0) * (0.55 + 0.45 * sin(t * 4.0))
			var hf: Font = main.font_body if main != null else ThemeDB.fallback_font
			var hs := maxi(int(22 * s), 12)
			var hint: String = tr("Tap or Space to go on") + "  ▸"
			var hw := hf.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
			ci.draw_string(hf, Vector2(vs.x * 0.97 - hw, vs.y * 0.965), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(CREAM, ha))
	else:
		_draw_title(ci)

func _tail(ci: Node2D, r: Rect2, tip: Vector2, col: Color, off: Vector2) -> void:
	var s := _s()
	var bx := clampf(tip.x, r.position.x + 30.0 * s, r.end.x - 30.0 * s)
	var by := r.end.y - 4.0 * s
	var end := Vector2(lerpf(bx, tip.x, 0.6), minf(tip.y - 16.0 * s, by + 54.0 * s))
	if end.y < by:
		end.y = by + 30.0 * s
	ci.draw_colored_polygon(PackedVector2Array([Vector2(bx - 16.0 * s, by) + off, Vector2(bx + 16.0 * s, by) + off, end + off]), col)

## The last page: the comic fades into the real game world, and the game's
## own logo (the title screen's KAVI) rises with the first line of the journey.
func _draw_title(ci: Node2D) -> void:
	var vs := _vs()
	var s := _s()
	var a := clampf((t - title_t) / 1.2, 0.0, 1.0)
	if a <= 0.0:
		return
	# a soft shade at the top so the logo reads over any sky
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), Vector2(vs.x, vs.y * 0.55), Vector2(0, vs.y * 0.55)]),
		PackedColorArray([Color(0.02, 0.03, 0.08, 0.45 * a), Color(0.02, 0.03, 0.08, 0.45 * a), Color(0.02, 0.03, 0.08, 0.0), Color(0.02, 0.03, 0.08, 0.0)]))
	if end_mode:
		_draw_the_end(ci, vs, s, a)
		return
	var k := clampf((t - title_t - 0.4) / 0.9, 0.0, 1.0)
	if main != null and k > 0.0:
		main._draw_logo(ci, Vector2(vs.x * 0.5, vs.y * 0.27), t - title_t - 0.4, s * 1.05)
	var k3 := clampf((t - title_t - 2.0) / 0.9, 0.0, 1.0)
	if k3 > 0.0:
		var fb: Font = main.font_body if main != null else ThemeDB.fallback_font
		var fs := maxi(int(32 * s), 13)
		var line: String = tr("The adventure begins.")
		ci.draw_string_outline(fb, Vector2(0, vs.y * 0.45), line, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, int(8 * s), Color(0.02, 0.04, 0.1, 0.6 * k3))
		ci.draw_string(fb, Vector2(0, vs.y * 0.45), line, HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(1, 0.97, 0.9, k3))

## THE END: over the live finale (Kavi and Lia together in the game world),
## with how many of Lia's letters were found.
func _draw_the_end(ci: Node2D, vs: Vector2, s: float, a: float) -> void:
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(vs.x, 0), Vector2(vs.x, vs.y * 0.6), Vector2(0, vs.y * 0.6)]),
		PackedColorArray([Color(0.02, 0.03, 0.08, 0.55 * a), Color(0.02, 0.03, 0.08, 0.55 * a), Color(0.02, 0.03, 0.08, 0.0), Color(0.02, 0.03, 0.08, 0.0)]))
	var f: Font = main.font if main != null else ThemeDB.fallback_font
	var fb: Font = main.font_body if main != null else ThemeDB.fallback_font
	var k := clampf((t - title_t - 0.3) / 1.0, 0.0, 1.0)
	var y := vs.y * 0.3 + (1.0 - k) * 18.0 * s
	var big := maxi(int(120 * s), 32)
	ci.draw_string_outline(f, Vector2(0, y), tr("The End"), HORIZONTAL_ALIGNMENT_CENTER, vs.x, big, int(14 * s), Color(0.1, 0.06, 0.16, 0.7 * k))
	ci.draw_string(f, Vector2(0, y), tr("The End"), HORIZONTAL_ALIGNMENT_CENTER, vs.x, big, Color(1.0, 0.95, 0.88, k))
	KiteView._heart(ci, Vector2(vs.x * 0.5, y + 50.0 * s), 18.0 * s, Color(1.0, 0.6, 0.8, k))
	var k2 := clampf((t - title_t - 1.3) / 0.9, 0.0, 1.0)
	var found := 0
	if main != null:
		found = (main.save.data.story.get("letters", []) as Array).size()
	var lines := [tr("Thank you for playing KAVI: Letters to Lia."), tr("Letters found: %d of 8") % found]
	for i in lines.size():
		var fs := maxi(int((32 if i == 0 else 26) * s), 13)
		var ly := y + (110.0 + i * 46.0) * s
		ci.draw_string_outline(fb, Vector2(0, ly), lines[i], HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, int(8 * s), Color(0.02, 0.04, 0.1, 0.6 * k2))
		ci.draw_string(fb, Vector2(0, ly), lines[i], HORIZONTAL_ALIGNMENT_CENTER, vs.x, fs, Color(1, 0.97, 0.9, k2 if i == 0 else 0.85 * k2))

## A snowy night in Romania: a cosy wooden house with a steep snowy roof and
## a warm window. far: the house small on a hill at the end of the road;
## window: the window close up, with a little robot drawn in the frost;
## near: the house's warm light on the snow right in front of Kavi.
func _set_lia_house(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var world: bool = p.get("world", false) and not p.get("window", false)
	if not world:
		_grad(ci, r, Color(0.05, 0.06, 0.16), Color(0.16, 0.18, 0.34))
		_stars(ci, Rect2(0, 0, W, H * 0.6), 50, 151, 1.0)
	for i in (0 if world else 30):
		var sx := fmod(Art.hash01(i, 161) * W + sin(t * 0.6 + i) * u * 0.02, W)
		var sy := fmod(Art.hash01(i, 162) * H + t * (18.0 + Art.hash01(i, 163) * 18.0), H)
		ci.draw_circle(Vector2(sx, sy), maxf(1.0, u * 0.005), Color(1, 1, 1, 0.75))
	var warm := Color(1.0, 0.8, 0.48)
	if p.get("window", false):
		_cabin_window(ci, W, H, u, warm)
		return
	var gy := H * (0.72 if p.get("far", false) else 0.82)
	if world:
		gy = H * (0.84 if p.get("far", false) else 0.86)
		_world_ground(ci, r, p, gy, 0.0)
	var hill := PackedVector2Array()
	for i in 41:
		var x := W * i / 40.0
		hill.append(Vector2(x, gy - sin(x / W * PI) * H * (0.08 if p.get("far", false) else 0.02)))
	hill.append(Vector2(W, H))
	hill.append(Vector2(0, H))
	if not world:
		ci.draw_colored_polygon(hill, Color(0.86, 0.9, 0.98))
	for i in (0 if world else 7):
		var tx := W * (0.05 + i * 0.15)
		var th := u * (0.12 + Art.hash01(i, 171) * 0.06)
		var ty := gy - sin(tx / W * PI) * H * 0.05
		ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - th * 0.3, ty), Vector2(tx, ty - th), Vector2(tx + th * 0.3, ty)]), Color(0.1, 0.16, 0.2))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - th * 0.12, ty - th * 0.6), Vector2(tx, ty - th), Vector2(tx + th * 0.12, ty - th * 0.6)]), Color(0.95, 0.97, 1.0))
	var far: bool = p.get("far", false)
	var hc := Vector2(W * (0.78 if far else 0.86), gy - (sin(0.78 * PI) * H * 0.08 if far and not world else 0.0))
	var hw := u * (0.2 if far else 0.5)
	# the house: walls, a steep snowy roof, a chimney with smoke, the warm window
	ci.draw_rect(Rect2(hc - Vector2(hw * 0.5, hw * 0.55), Vector2(hw, hw * 0.55)), Color(0.42, 0.28, 0.22))
	ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-hw * 0.62, -hw * 0.52), hc + Vector2(0, -hw * 1.05), hc + Vector2(hw * 0.62, -hw * 0.52)]), Color(0.3, 0.2, 0.18))
	ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-hw * 0.62, -hw * 0.52), hc + Vector2(0, -hw * 1.05), hc + Vector2(hw * 0.62, -hw * 0.52), hc + Vector2(hw * 0.5, -hw * 0.6), hc + Vector2(0, -hw * 0.95), hc + Vector2(-hw * 0.5, -hw * 0.6)]), Color(0.95, 0.97, 1.0))
	ci.draw_rect(Rect2(hc + Vector2(hw * 0.2, -hw * 0.95), Vector2(hw * 0.1, hw * 0.25)), Color(0.35, 0.22, 0.2))
	for k in 4:
		var sp := fmod(t * 0.25 + k * 0.25, 1.0)
		ci.draw_circle(hc + Vector2(hw * 0.25 + sin(sp * 6.0) * hw * 0.05, -hw * (1.0 + sp * 0.6)), hw * (0.04 + sp * 0.06), Color(0.85, 0.88, 0.95, 0.35 * (1.0 - sp)))
	var win := Rect2(hc + Vector2(-hw * 0.32, -hw * 0.42), Vector2(hw * 0.26, hw * 0.2))
	Art.glow(ci, win.get_center(), hw * 1.1, Color(warm, 0.45))
	ci.draw_rect(win, warm)
	ci.draw_rect(Rect2(hc + Vector2(hw * 0.08, -hw * 0.38), Vector2(hw * 0.2, hw * 0.38)), Color(0.28, 0.18, 0.14))
	if not far:
		# the warm light falling on the snow towards Kavi
		ci.draw_colored_polygon(PackedVector2Array([win.position + Vector2(0, win.size.y), win.end, Vector2(W * 0.3, H), Vector2(W * 0.05, H)]), Color(warm, 0.12))
	else:
		# the road of footprints up to the house
		for i in 12:
			var fu := i / 12.0
			var fp := Vector2(lerpf(W * 0.22, hc.x - hw * 0.2, fu), lerpf(H * 0.95, gy, fu))
			ci.draw_circle(fp + Vector2(0, (i % 2) * u * 0.008), maxf(1.0, u * 0.005 * (1.0 - fu * 0.6)), Color(0.6, 0.66, 0.8, 0.7))

## Lia's open door on a snowy night: warm light spills out over the steps.
## close: just the warm light behind whoever stands in it; inside: from
## inside, the warm room around Lia.
func _set_doorway(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var warm := Color(1.0, 0.82, 0.52)
	if p.get("inside", false):
		_grad(ci, r, Color(0.55, 0.36, 0.42), Color(0.72, 0.46, 0.44))
		Art.glow(ci, Vector2(W * 0.3, H * 0.4), u * 0.7, Color(warm, 0.35))
		for i in 6:
			var q := Vector2(W * (0.1 + i * 0.16), H * 0.08 + sin(i * 1.1) * H * 0.03)
			Art.glow(ci, q, u * 0.05, Color([Color(1.0, 0.82, 0.45), Color(1.0, 0.6, 0.8), Color(0.55, 0.95, 0.9)][i % 3], 0.4))
			ci.draw_circle(q, u * 0.012, [Color(1.0, 0.82, 0.45), Color(1.0, 0.6, 0.8), Color(0.55, 0.95, 0.9)][i % 3])
		return
	var world: bool = p.get("world", false)
	if not world:
		_grad(ci, r, Color(0.05, 0.06, 0.16), Color(0.14, 0.15, 0.3))
	for i in 30:
		var sx := fmod(Art.hash01(i, 181) * W + sin(t * 0.6 + i) * u * 0.02, W)
		var sy := fmod(Art.hash01(i, 182) * H + t * (18.0 + Art.hash01(i, 183) * 18.0), H)
		ci.draw_circle(Vector2(sx, sy), maxf(1.0, u * 0.005), Color(1, 1, 1, 0.7))
	if p.get("close", false):
		Art.glow(ci, Vector2(W * 0.7, H * 0.5), u * 0.9, Color(warm, 0.35))
		ci.draw_rect(Rect2(W * 0.55, 0, W * 0.4, H), Color(warm, 0.25))
		return
	# the log cabin front and the open door
	_cabin_front(ci, W, H, u, warm, p)

## Together on a snowy hilltop under the northern lights; far away, the
## towers light up one by one across Europe. close: the sky behind one of them.
func _set_together(ci: Node2D, r: Rect2, p: Dictionary) -> void:
	var W := r.size.x
	var H := r.size.y
	var u := minf(W, H)
	var world: bool = p.get("world", false)
	if not world:
		_grad(ci, r, Color(0.04, 0.06, 0.16), Color(0.14, 0.14, 0.32))
		_stars(ci, Rect2(0, 0, W, H * 0.7), 70, 191, 1.0)
	# northern lights: soft drifting bands (the game's own sky has them in the mountains)
	for b in (0 if world else 3):
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in 25:
			var x := W * i / 24.0
			var y := H * (0.18 + b * 0.06) + sin(x / W * 4.0 + t * 0.4 + b) * H * 0.05
			pts.append(Vector2(x, y))
			cols.append(Color(0.35, 1.0, 0.75, 0.0))
		for i in range(24, -1, -1):
			var x2 := W * i / 24.0
			var y2 := H * (0.18 + b * 0.06) + sin(x2 / W * 4.0 + t * 0.4 + b) * H * 0.05 + H * 0.12
			pts.append(Vector2(x2, y2))
			cols.append(Color(0.35, 1.0, 0.75, 0.16 - b * 0.04))
		ci.draw_polygon(pts, cols)
	if not p.has("wtex"):
		_moon(ci, Vector2(W * 0.82, H * 0.2), u * (0.07 if not p.get("close", false) else 0.1), 0.95)
	if p.get("close", false):
		if world:
			_world_ground(ci, r, p, H * 0.86, 0.0)
		else:
			ci.draw_rect(Rect2(0, H * 0.86, W, H * 0.14), Color(0.88, 0.92, 0.99))
		return
	if world:
		# far away, the towers light up one by one across Europe
		for i in 9:
			var mx2 := W * (0.06 + i * 0.11)
			var on2 := clampf((t - 1.0 - i * 0.35) / 0.4, 0.0, 1.0)
			_far_relay(ci, Vector2(mx2, H * (0.74 + sin(i * 2.1) * 0.01)), H * 0.09, on2 > 0.5, 50 + i, p.get("wpal", Art.BIOMES[3]))
		_world_ground(ci, r, p, H * 0.9, 0.0)
		var tn: Array = p.get("wtint", [1.0, 1.0, 1.0])
		var top_c := Color(0.92, 0.95, 1.0) * Color(tn[0], tn[1], tn[2])
		var hill_t := Art.ellipse(Vector2(W * 0.5, H * 1.12), Vector2(W * 0.42, H * 0.24), 48)
		_grad_poly(ci, hill_t, H * 0.88, H, top_c, top_c.darkened(0.3))
		var rim_t := PackedVector2Array()
		for q in hill_t:
			if q.y < H * 0.99:
				rim_t.append(q)
		ci.draw_polyline(rim_t, Color(0.75, 1.0, 0.92, 0.35), maxf(2.0, u * 0.004), true)
		return
	# far hills with the towers lighting up one by one
	var far := PackedVector2Array()
	for i in 41:
		var x := W * i / 40.0
		far.append(Vector2(x, H * 0.66 + sin(x / W * 7.0 + 0.8) * H * 0.03))
	far.append(Vector2(W, H))
	far.append(Vector2(0, H))
	ci.draw_colored_polygon(far, Color(0.14, 0.15, 0.32))
	for i in 9:
		var mx := W * (0.06 + i * 0.11)
		var my := H * 0.66 + sin(mx / W * 7.0 + 0.8) * H * 0.03
		ci.draw_line(Vector2(mx, my), Vector2(mx, my - H * 0.07), Color(0.3, 0.3, 0.5), maxf(1.5, u * 0.005))
		var on := clampf((t - 1.0 - i * 0.35) / 0.4, 0.0, 1.0)
		if on > 0.0:
			Art.glow(ci, Vector2(mx, my - H * 0.07), u * 0.05, Color(0.45, 1.0, 0.9, 0.5 * on))
		ci.draw_circle(Vector2(mx, my - H * 0.07), maxf(2.0, u * 0.007), Color(0.5, 1.0, 0.9, 0.2 + 0.8 * on))
	# the snowy hilltop they stand on
	ci.draw_colored_polygon(Art.ellipse(Vector2(W * 0.5, H * 1.12), Vector2(W * 0.42, H * 0.24), 40), Color(0.9, 0.93, 1.0))

## Log walls as the mountain houses are built: round logs with a soft top
## highlight and a dark seam, warm-lit near `glow` (screen point, or none).
func _logs(ci: Node2D, rect: Rect2, u: float, glow: Vector2, warm: Color) -> void:
	var n := maxi(6, int(rect.size.y / (u * 0.075)))
	var lh := rect.size.y / n
	for i in n:
		var y := rect.position.y + i * lh
		var lr := Rect2(rect.position.x, y, rect.size.x, lh)
		_grad(ci, lr, Color(0.50, 0.33, 0.25), Color(0.32, 0.20, 0.16))
		ci.draw_line(Vector2(lr.position.x, y + lh * 0.18), Vector2(lr.end.x, y + lh * 0.18), Color(0.70, 0.50, 0.36, 0.5), maxf(1.0, lh * 0.08))
		ci.draw_line(Vector2(lr.position.x, y + lh), Vector2(lr.end.x, y + lh), Color(0.16, 0.09, 0.08), maxf(1.5, lh * 0.1))
		# a few knots
		for k in 2:
			var kx := lr.position.x + Art.hash01(i * 7 + k, 301) * lr.size.x
			ci.draw_circle(Vector2(kx, y + lh * 0.55), lh * 0.12, Color(0.26, 0.16, 0.12, 0.6))
	if glow.x > -9000.0:
		Art.glow(ci, glow, u * 0.9, Color(warm, 0.28))

## Lia's door from the snowy path: a log cabin wall with round log ends at
## the corner, a carved frame with a painted folk band, the door swung open
## on warm light, a lantern, a little lit window, and snow on the step.
func _cabin_front(ci: Node2D, W: float, H: float, u: float, warm: Color, p: Dictionary) -> void:
	var tn: Array = p.get("wtint", [1.0, 1.0, 1.0])
	var tc := Color(tn[0], tn[1], tn[2])
	var x0 := W * 0.42
	var gy := H * 0.9
	var d := Rect2(W * 0.52, H * 0.3, W * 0.28, H * 0.6)
	_logs(ci, Rect2(x0, 0, W - x0, gy), u, d.get_center(), warm)
	# round log ends at the corner
	var lh := gy / maxi(6, int(gy / (u * 0.075)))
	var yy := lh * 0.5
	while yy < gy:
		ci.draw_circle(Vector2(x0, yy), lh * 0.55, Color(0.62, 0.44, 0.30))
		ci.draw_arc(Vector2(x0, yy), lh * 0.36, 0.0, TAU, 16, Color(0.45, 0.30, 0.22), 1.5, true)
		ci.draw_arc(Vector2(x0, yy), lh * 0.55, 0.0, TAU, 20, Color(0.2, 0.12, 0.1), 2.0, true)
		yy += lh
	# carved frame with a painted folk band
	var fr := d.grow(u * 0.03)
	ci.draw_rect(fr, Color(0.28, 0.17, 0.13))
	var band := Rect2(fr.position.x, fr.position.y, fr.size.x, u * 0.03)
	ci.draw_rect(band, Color(0.82, 0.22, 0.24))
	var nd := 9
	for i in nd:
		var c := Vector2(band.position.x + band.size.x * (i + 0.5) / nd, band.get_center().y)
		var q := u * 0.011
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -q), c + Vector2(q, 0), c + Vector2(0, q), c + Vector2(-q, 0)]), Color(1.0, 0.95, 0.85) if i % 2 == 0 else Color(0.2, 0.3, 0.55))
	# warm room light in the doorway
	_grad(ci, d, Color(1.0, 0.90, 0.64), Color(1.0, 0.70, 0.42))
	Art.glow(ci, d.get_center(), u * 0.55, Color(warm, 0.35))
	# the open door leaf: planks and a little heart cut out
	var leaf := PackedVector2Array([Vector2(d.end.x, d.position.y), Vector2(d.end.x + W * 0.08, d.position.y + H * 0.03), Vector2(d.end.x + W * 0.08, d.end.y - H * 0.02), d.end])
	ci.draw_colored_polygon(leaf, Color(0.52, 0.30, 0.24))
	for k in 3:
		var fx := d.end.x + W * 0.08 * (k + 1) / 4.0
		ci.draw_line(Vector2(fx, d.position.y + H * 0.03 * (k + 1) / 4.0), Vector2(fx, d.end.y - H * 0.02 * (k + 1) / 4.0), Color(0.36, 0.20, 0.16), 1.5)
	KiteView._heart(ci, Vector2(d.end.x + W * 0.04, d.position.y + H * 0.14), u * 0.016, Color(1.0, 0.82, 0.55))
	# light falling out over the snow
	ci.draw_colored_polygon(PackedVector2Array([Vector2(d.position.x, d.end.y), d.end, Vector2(d.end.x + W * 0.1, H), Vector2(d.position.x - W * 0.25, H)]), Color(warm, 0.2))
	# a lantern by the door
	var lp := Vector2(d.position.x - u * 0.06, d.position.y + d.size.y * 0.12)
	ci.draw_line(lp + Vector2(0, -u * 0.05), lp + Vector2(0, -u * 0.02), Color(0.15, 0.1, 0.1), 2.0)
	Art.glow(ci, lp, u * 0.16, Color(1.0, 0.8, 0.45, 0.5))
	ci.draw_colored_polygon(Art.rrect(Rect2(lp - Vector2(u * 0.018, u * 0.025), Vector2(u * 0.036, u * 0.05)), u * 0.008, 3), Color(1.0, 0.86, 0.55))
	ci.draw_rect(Rect2(lp - Vector2(u * 0.022, u * 0.03), Vector2(u * 0.044, u * 0.008)), Color(0.15, 0.1, 0.1))
	# a little lit window to the right, snow on its sill
	var wn := Rect2(W * 0.86, H * 0.36, W * 0.1, H * 0.14)
	ci.draw_rect(wn.grow(u * 0.012), Color(0.28, 0.17, 0.13))
	_grad(ci, wn, Color(1.0, 0.86, 0.58), Color(1.0, 0.7, 0.45))
	ci.draw_line(Vector2(wn.get_center().x, wn.position.y), Vector2(wn.get_center().x, wn.end.y), Color(0.28, 0.17, 0.13), 2.0)
	ci.draw_colored_polygon(Art.rrect(Rect2(wn.position.x - u * 0.02, wn.end.y + u * 0.008, wn.size.x + u * 0.04, u * 0.022), u * 0.01, 3), Color(0.93, 0.96, 1.0) * tc)
	# snowy ground and a stone step dusted with snow
	var snow := Color(0.9, 0.93, 1.0) * tc
	_grad(ci, Rect2(0, gy, W, H - gy), snow, snow.darkened(0.25))
	ci.draw_colored_polygon(Art.rrect(Rect2(d.position.x - u * 0.03, gy - u * 0.02, d.size.x + u * 0.06, u * 0.045), u * 0.01, 3), Color(0.45, 0.45, 0.55))
	ci.draw_colored_polygon(Art.ellipse(Vector2(d.position.x + u * 0.02, gy - u * 0.02), Vector2(u * 0.06, u * 0.014), 12), snow)
	ci.draw_colored_polygon(Art.ellipse(Vector2(d.end.x - u * 0.01, gy - u * 0.02), Vector2(u * 0.05, u * 0.012), 12), snow)
	# snow along the eaves at the top
	var eave := PackedVector2Array()
	for i in 25:
		var ex := lerpf(x0 - u * 0.02, W, i / 24.0)
		eave.append(Vector2(ex, u * 0.03 + sin(i * 1.7) * u * 0.008))
	eave.append(Vector2(W, 0))
	eave.append(Vector2(x0 - u * 0.02, 0))
	ci.draw_colored_polygon(eave, snow)
	# falling snow in front
	for i in 30:
		var sx := fmod(Art.hash01(i, 191) * W + sin(t * 0.6 + i) * u * 0.02, W)
		var sy := fmod(Art.hash01(i, 192) * H + t * (18.0 + Art.hash01(i, 193) * 18.0), H)
		ci.draw_circle(Vector2(sx, sy), maxf(1.0, u * 0.005), Color(1, 1, 1, 0.75))

## Her window close up from the snow: log wall, painted folk shutters swung
## open, warm light and a glimpse of her room (a shelf, a lamp, a garland),
## a frost drawing of a little robot waving on the glass, snow on the sill.
func _cabin_window(ci: Node2D, W: float, H: float, u: float, warm: Color) -> void:
	var w := Rect2(W * 0.3, H * 0.14, W * 0.4, H * 0.66)
	_logs(ci, Rect2(0, 0, W, H), u, w.get_center(), warm)
	# shutters: blue with a red tulip, swung open
	for side in [-1.0, 1.0]:
		var sw := w.size.x * 0.42
		var sx: float = w.position.x - sw - u * 0.02 if side < 0.0 else w.end.x + u * 0.02
		var sh := Rect2(sx, w.position.y - u * 0.01, sw, w.size.y + u * 0.02)
		ci.draw_rect(sh.grow(u * 0.008), Color(0.14, 0.12, 0.2))
		_grad(ci, sh, Color(0.24, 0.40, 0.70), Color(0.18, 0.30, 0.56))
		ci.draw_rect(sh.grow(-u * 0.02), Color(0.9, 0.92, 1.0, 0.5), false, 2.0)
		var tc := sh.get_center()
		ci.draw_line(tc + Vector2(0, sh.size.y * 0.22), tc + Vector2(0, -sh.size.y * 0.02), Color(0.35, 0.7, 0.45), maxf(2.0, u * 0.008))
		ci.draw_colored_polygon(PackedVector2Array([tc + Vector2(-u * 0.04, -sh.size.y * 0.02), tc + Vector2(-u * 0.045, -sh.size.y * 0.12), tc + Vector2(-u * 0.015, -sh.size.y * 0.07), tc + Vector2(0, -sh.size.y * 0.14), tc + Vector2(u * 0.015, -sh.size.y * 0.07), tc + Vector2(u * 0.045, -sh.size.y * 0.12), tc + Vector2(u * 0.04, -sh.size.y * 0.02)]), Color(0.86, 0.24, 0.28))
	# frame
	ci.draw_rect(w.grow(u * 0.03), Color(0.92, 0.88, 0.80))
	ci.draw_rect(w.grow(u * 0.018), Color(0.30, 0.18, 0.14))
	# the room behind the glass
	_grad(ci, w, Color(1.0, 0.82, 0.58), Color(0.96, 0.62, 0.48))
	ci.draw_rect(Rect2(w.position.x, w.position.y + w.size.y * 0.62, w.size.x, u * 0.02), Color(0.55, 0.32, 0.30, 0.6))
	for i in 5:
		ci.draw_rect(Rect2(w.position.x + w.size.x * (0.08 + i * 0.07), w.position.y + w.size.y * (0.5 + 0.02 * (i % 2)), w.size.x * 0.05, w.size.y * (0.12 - 0.02 * (i % 2))), [Color(0.85, 0.35, 0.45, 0.6), Color(0.35, 0.55, 0.85, 0.6), Color(0.95, 0.75, 0.35, 0.6)][i % 3])
	var lamp := w.position + Vector2(w.size.x * 0.8, w.size.y * 0.45)
	Art.glow(ci, lamp, u * 0.22, Color(1.0, 0.92, 0.7, 0.6))
	ci.draw_colored_polygon(PackedVector2Array([lamp + Vector2(-u * 0.03, 0), lamp + Vector2(u * 0.03, 0), lamp + Vector2(u * 0.018, -u * 0.04), lamp + Vector2(-u * 0.018, -u * 0.04)]), Color(1.0, 0.7, 0.75))
	for i in 7:
		var gp := w.position + Vector2(w.size.x * (0.06 + i * 0.145), w.size.y * (0.08 + sin(i * 0.9) * 0.02))
		Art.glow(ci, gp, u * 0.04, Color([Color(1.0, 0.82, 0.45), Color(1.0, 0.6, 0.8), Color(0.55, 0.95, 0.9)][i % 3], 0.6))
		ci.draw_circle(gp, u * 0.008, [Color(1.0, 0.82, 0.45), Color(1.0, 0.6, 0.8), Color(0.55, 0.95, 0.9)][i % 3])
	# mullions
	ci.draw_line(Vector2(w.get_center().x, w.position.y), Vector2(w.get_center().x, w.end.y), Color(0.30, 0.18, 0.14), u * 0.014)
	ci.draw_line(Vector2(w.position.x, w.get_center().y), Vector2(w.end.x, w.get_center().y), Color(0.30, 0.18, 0.14), u * 0.014)
	# frost in the corners and the frost robot drawn by a finger on the glass
	for c in [w.position, Vector2(w.end.x, w.position.y), Vector2(w.position.x, w.end.y), w.end]:
		Art.glow(ci, c, u * 0.14, Color(0.92, 0.97, 1.0, 0.55))
	var fc := w.position + Vector2(w.size.x * 0.28, w.size.y * 0.3)
	var fk := Color(1, 1, 1, 0.95)
	var hs := u * 0.05
	var lw := maxf(2.0, u * 0.006)
	ci.draw_rect(Rect2(fc - Vector2(hs, hs * 0.8), Vector2(hs * 2, hs * 1.5)), fk, false, lw)
	ci.draw_circle(fc + Vector2(-hs * 0.4, -hs * 0.1), hs * 0.14, fk)
	ci.draw_circle(fc + Vector2(hs * 0.4, -hs * 0.1), hs * 0.14, fk)
	ci.draw_arc(fc + Vector2(0, hs * 0.2), hs * 0.32, 0.3, PI - 0.3, 8, fk, lw)
	ci.draw_line(fc - Vector2(0, hs * 0.8), fc - Vector2(0, hs * 1.3), fk, lw)
	ci.draw_circle(fc - Vector2(0, hs * 1.35), hs * 0.1, fk)
	ci.draw_rect(Rect2(fc + Vector2(-hs * 0.75, hs * 0.75), Vector2(hs * 1.5, hs * 1.4)), fk, false, lw)
	ci.draw_line(fc + Vector2(hs * 0.75, hs * 0.95), fc + Vector2(hs * 1.5, hs * 0.2 + sin(t * 3.0) * hs * 0.15), fk, lw)
	KiteView._heart(ci, fc + Vector2(hs * 1.9, -hs * 0.4), hs * 0.28, Color(1, 0.55, 0.7, 0.9))
	# snow on the sill and falling outside
	ci.draw_colored_polygon(Art.rrect(Rect2(w.position.x - u * 0.05, w.end.y + u * 0.02, w.size.x + u * 0.1, u * 0.05), u * 0.02, 4), Color(0.93, 0.95, 1.0))
	for i in 40:
		var sx := fmod(Art.hash01(i, 161) * W + sin(t * 0.6 + i) * u * 0.02, W)
		var sy := fmod(Art.hash01(i, 162) * H + t * (18.0 + Art.hash01(i, 163) * 18.0), H)
		ci.draw_circle(Vector2(sx, sy), maxf(1.0, u * 0.005), Color(1, 1, 1, 0.8))
