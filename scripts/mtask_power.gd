extends "res://scripts/mtask.gd"
## Mini-game A: Restore electrical power.
## A row of chunky lever switches, each feeding one circuit. Flip them all to
## ON and the main bus fills up. Params: switches (3-6).

var on: Array = []      # bool per switch
var k: Array = []       # lever animation 0 (down/off) .. 1 (up/on)
var _rects: Array = []

func setup(params: Dictionary, seed_v: int) -> void:
	super.setup(params, seed_v)
	title = "Restore power"
	hint = "Flip every switch up to ON"
	var n := clampi(int(p.get("switches", 4)), 2, 6)
	on.clear()
	k.clear()
	for i in n:
		on.append(rng.randf() < 0.35)
	# never solved at the start: at least two circuits are down (one if tiny)
	var need := 1 if n <= 2 else 2
	while _off_count() < need:
		on[rng.randi() % n] = false
	for i in n:
		k.append(1.0 if on[i] else 0.0)
	cursor = on.find(false)

func _off_count() -> int:
	return on.count(false)

func layout(r: Rect2) -> void:
	super.layout(r)
	_rects.clear()
	var n := on.size()
	var w := minf(r.size.x / n, 190.0)
	var x0 := r.get_center().x - w * n * 0.5
	for i in n:
		_rects.append(Rect2(x0 + w * i + 10.0, r.position.y + r.size.y * 0.20, w - 20.0, r.size.y * 0.80))

func tick(dt: float) -> void:
	super.tick(dt)
	for i in on.size():
		k[i] = move_toward(k[i], 1.0 if on[i] else 0.0, dt * 7.0)

func _flip(i: int, want := -1) -> void:
	if done or i < 0 or i >= on.size():
		return
	var to: bool = (not on[i]) if want < 0 else want == 1
	if to == on[i]:
		_snd("tick", 0.8, -10.0)
		return
	on[i] = to
	_snd("switch", 1.0 if to else 0.85, -3.0)
	if to:
		_snd("hum", 0.9 + 0.08 * (on.size() - _off_count()), -12.0)
	if _off_count() == 0:
		_finish()

func pointer(pos: Vector2, kind: String) -> void:
	if kind != "down":
		return
	for i in _rects.size():
		if (_rects[i] as Rect2).grow(6.0).has_point(pos):
			cursor = i
			_flip(i)
			return

func nav(d: Vector2i) -> void:
	super.nav(d)
	if d.x != 0:
		cursor = clampi(cursor + d.x, 0, on.size() - 1)
	elif d.y < 0:
		_flip(cursor, 1)
	elif d.y > 0:
		_flip(cursor, 0)

func activate() -> void:
	super.activate()
	_flip(cursor)

func solve_step() -> void:
	_flip(on.find(false), 1)

func key_help() -> String:
	return "Left / Right to choose  ·  Up or Enter / A to flip"

func draw(ci: CanvasItem) -> void:
	var n := on.size()
	var lit := n - _off_count()
	# main bus: a segmented gauge across the top
	var bus := Rect2(area.position.x + area.size.x * 0.12, area.position.y, area.size.x * 0.76, 34.0)
	_plate(ci, bus, 17.0)
	var sw := (bus.size.x - 12.0) / n
	for i in n:
		var seg := Rect2(bus.position.x + 6.0 + sw * i + 3.0, bus.position.y + 7.0, sw - 6.0, 20.0)
		var c := OK if i < lit else Color(1, 1, 1, 0.08)
		ci.draw_colored_polygon(Art.rrect(seg, 8.0), c)
		if i < lit:
			Art.glow(ci, seg.get_center(), sw * 0.6, Color(OK, 0.25))
	_txt(ci, "MAIN BUS  %d / %d" % [lit, n], Vector2(area.get_center().x, bus.end.y + 34.0), 24, DIM, font_body)
	for i in n:
		var r: Rect2 = _rects[i]
		var cx := r.get_center().x
		var kk: float = k[i]
		var is_on: bool = on[i]
		# circuit lamp + word (state never by colour alone)
		var lamp_c := Vector2(cx, r.position.y + 46.0)
		_lamp(ci, lamp_c, 15.0, is_on, OK if is_on else WAIT)
		_txt(ci, "ON" if is_on else "OFF", lamp_c + Vector2(0, 48), 26, OK if is_on else WAIT)
		# lever slot
		var slot := Rect2(cx - 34.0, r.position.y + 112.0, 68.0, r.size.y - 170.0)
		_plate(ci, slot, 30.0)
		ci.draw_line(Vector2(cx, slot.position.y + 26.0), Vector2(cx, slot.end.y - 26.0), Color(0, 0, 0, 0.6), 10.0)
		# the lever handle slides between the slot ends
		var hy := lerpf(slot.end.y - 38.0, slot.position.y + 38.0, ease(kk, -1.8))
		var handle := Rect2(cx - 44.0, hy - 26.0, 88.0, 52.0)
		ci.draw_colored_polygon(Art.rrect(handle.grow(2.0), 18.0), Color(0, 0, 0, 0.5))
		ci.draw_colored_polygon(Art.rrect(handle, 16.0), Art.mixc(METAL, CREAM, kk * 0.5))
		ci.draw_colored_polygon(Art.rrect(Rect2(handle.position + Vector2(6, 5), Vector2(handle.size.x - 12, 14)), 7.0), Color(1, 1, 1, 0.35))
		for g in 3:
			var gy := handle.position.y + 28.0 + g * 7.0
			ci.draw_line(Vector2(cx - 22, gy), Vector2(cx + 22, gy), Color(0, 0, 0, 0.25), 2.0)
		# arrow showing which way is ON
		if not is_on:
			var ay := slot.position.y + 8.0 - 10.0 * absf(sin(t * 3.0 + i))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(cx, ay - 14), Vector2(cx + 12, ay), Vector2(cx - 12, ay)]), Color(WAIT, 0.7))
		_txt(ci, "L%d" % (i + 1), Vector2(cx, r.end.y - 14.0), 24, DIM, font_body)
		if i == cursor:
			_focus(ci, Rect2(cx - 54.0, r.position.y + 10.0, 108.0, r.size.y - 2.0), 24.0)
