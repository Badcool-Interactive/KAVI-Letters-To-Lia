extends Control
## The maintenance device (0.8.44): a chunky handheld service panel that
## slides up beside Kavi, with a header (station + status), task steps, the
## task's title and hint, the task itself, and a calm footer. Mouse / touch go
## straight to the task; keys come in through maint.key(). The scenery stays
## visible around it (only a light dim), so a repair still feels like a break.

const Art = preload("res://scripts/art.gd")
const MTask = preload("res://scripts/mtask.gd")

var ctrl
var font: Font
var font_body: Font
var task = null
var station: Dictionary = {}
var index := 0
var k := 0.0          # slide-in 0..1
var want := 0.0
var t := 0.0
var _dev := Rect2()
var _area := Rect2()
var _ok_t := -1.0     # "done" stamp animation
var _press := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func show_task(tk, st: Dictionary, i: int) -> void:
	task = tk
	station = st
	index = i
	want = 1.0
	visible = true
	_ok_t = -1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_relayout(true)

func close(instant := false) -> void:
	want = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_press = false
	if instant:
		k = 0.0
		visible = false
		task = null

func _relayout(force := false) -> void:
	var sz := get_viewport_rect().size
	var narrow := sz.x / sz.y < 1.35
	var w := minf(sz.x * (0.92 if narrow else 0.62), 1180.0)
	var h := minf(sz.y * (0.70 if narrow else 0.80), 780.0)
	var cx := sz.x * (0.5 if narrow else 0.61)
	var cy := sz.y * (0.56 if narrow else 0.52)
	var dev := Rect2(cx - w * 0.5, cy - h * 0.5, w, h)
	if dev != _dev or force:
		_dev = dev
		_area = Rect2(dev.position.x + 60.0, dev.position.y + 200.0, w - 120.0, h - 290.0)
		if task != null:
			task.layout(_area)

func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	k = move_toward(k, want, dt * (3.2 if want > 0.0 else 4.0))
	if k <= 0.0 and want <= 0.0:
		visible = false
		task = null
		return
	if task != null and task.done and _ok_t < 0.0:
		_ok_t = 0.0
	if _ok_t >= 0.0:
		_ok_t += dt
	_relayout()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if task == null or k < 0.6 or task.done:
		return
	var off := _offset()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press = event.pressed
		task.keys_used = false
		task.pointer(event.position - off, "down" if event.pressed else "up")
		accept_event()
	elif event is InputEventMouseMotion and _press:
		task.pointer(event.position - off, "drag")
		accept_event()

func _offset() -> Vector2:
	return Vector2(0.0, (1.0 - ease(k, 0.4)) * get_viewport_rect().size.y * 0.7)

func _txt(s: String, pos: Vector2, size: int, col: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_CENTER, w := 2000.0) -> void:
	var fo: Font = f if f != null else font
	var x := pos.x - w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (pos.x if align == HORIZONTAL_ALIGNMENT_LEFT else pos.x - w)
	draw_string(fo, Vector2(x, pos.y), s, align, w, size, col)

func _draw() -> void:
	if task == null or k <= 0.0:
		return
	var sz := get_viewport_rect().size
	# light dim so the scenery stays visible
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.02, 0.05, 0.28 * k))
	draw_set_transform(_offset(), 0.0, Vector2.ONE)
	var d := _dev
	var teal := MTask.OK
	# casing: soft shadow, dark body, a warm rim on top, teal trim (Kavi's colour)
	draw_colored_polygon(Art.rrect(Rect2(d.position + Vector2(0, 18), d.size), 54.0), Color(0, 0, 0, 0.35))
	draw_colored_polygon(Art.rrect(d.grow(6.0), 58.0), Color(0.03, 0.04, 0.07))
	draw_colored_polygon(Art.rrect(d, 52.0), MTask.CASE)
	draw_colored_polygon(Art.rrect(Rect2(d.position + Vector2(10, 8), Vector2(d.size.x - 20, 60)), 44.0), Color(1, 1, 1, 0.05))
	draw_polyline(Art.rrect(d.grow(-10.0), 44.0), Color(teal, 0.22), 2.0, Art.AA)
	for c in [d.position + Vector2(30, 30), Vector2(d.end.x - 30, d.position.y + 30), Vector2(d.position.x + 30, d.end.y - 30), d.end - Vector2(30, 30)]:
		draw_circle(c, 9.0, Color(0.05, 0.06, 0.1))
		draw_line(c - Vector2(5, 5), c + Vector2(5, 5), MTask.METAL, 2.0)
	# header: station name left, status right
	var online: bool = task.done
	var hy := d.position.y + 62.0
	var lc := Vector2(d.position.x + 70.0, hy - 10.0)
	var lit: bool = online or fmod(t, 1.4) < 0.7
	if lit:
		Art.glow(self, lc, 34.0, Color(teal if online else MTask.WAIT, 0.4))
		draw_circle(lc, 10.0, teal if online else MTask.WAIT)
	draw_arc(lc, 12.0, 0.0, TAU, 20, Color(1, 1, 1, 0.25), 2.0, Art.AA)
	_txt(str(station.get("name", "Relay")).to_upper(), Vector2(d.position.x + 96.0, hy), 28, MTask.CREAM, font, HORIZONTAL_ALIGNMENT_LEFT, 600.0)
	var last: bool = index >= station.get("tasks", []).size() - 1
	var status := ("ONLINE" if last else "STEP DONE") if online else ("OFFLINE" if index == 0 else "REPAIRING")
	_txt(status, Vector2(d.end.x - 70.0, hy), 28, teal if online else MTask.WAIT, font, HORIZONTAL_ALIGNMENT_RIGHT, 400.0)
	# task steps (towers have several)
	var n: int = station.get("tasks", []).size()
	if n > 1:
		var sx := d.get_center().x - (n - 1) * 22.0
		for i in n:
			var c2 := Vector2(sx + i * 44.0, hy - 10.0)
			var done_i: bool = i < index or (i == index and online)
			draw_circle(c2, 11.0 if i == index else 8.0, teal if done_i else (MTask.CREAM if i == index else Color(1, 1, 1, 0.2)))
	draw_line(Vector2(d.position.x + 40, hy + 26), Vector2(d.end.x - 40, hy + 26), Color(1, 1, 1, 0.08), 2.0)
	# title + hint
	_txt(task.title, Vector2(d.get_center().x, hy + 84.0), 50, MTask.CREAM)
	_txt(task.hint, Vector2(d.get_center().x, hy + 124.0), 28, Color(MTask.CREAM, 0.7), font_body)
	# the task itself
	task.draw(self)
	# footer: what the keys do, or a calm reminder
	var foot: String = task.key_help() if task.keys_used else ("Step %d of %d  ·  No rush, Kavi is safe here" % [index + 1, n] if n > 1 else "No rush, Kavi is safe here")
	_txt(foot, Vector2(d.get_center().x, d.end.y - 30.0), 24, Color(1, 1, 1, 0.42), font_body)
	# done stamp
	if _ok_t >= 0.0:
		var a := clampf(_ok_t / 0.25, 0.0, 1.0)
		var sc := 1.0 + 0.25 * (1.0 - a)
		var c3 := _area.get_center()
		draw_rect(Rect2(d.position + Vector2(12, 160), Vector2(d.size.x - 24, d.size.y - 230)), Color(MTask.CASE, 0.72 * a))
		draw_set_transform(_offset() + c3, 0.0, Vector2(sc, sc))
		draw_circle(Vector2(0, -40), 64.0, Color(teal, a))
		draw_polyline(PackedVector2Array([Vector2(-28, -40), Vector2(-8, -18), Vector2(30, -62)]), Color(MTask.INK, a), 12.0, Art.AA)
		var msg := {"power": "Power restored", "cables": "Connection established", "address": "Address confirmed"}
		var key := str(station.get("tasks", ["power"])[index])
		_txt(msg.get(key, "Done"), Vector2(0, 76), 46, Color(MTask.CREAM, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
