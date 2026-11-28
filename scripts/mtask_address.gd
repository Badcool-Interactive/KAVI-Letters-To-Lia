extends "res://scripts/mtask.gd"
## Mini-game C: Configure the relay address.
## A dispatch tag shows where the signal must go (e.g. 2 · 0 · 6). Roll the
## brass number drums to match it, then press SEND. A drum that already
## matches shows a tick; a wrong SEND only blinks the drums that differ.
## Params: digits (2-5), top (highest number on a drum, 3-9).

var target: Array = []
var val: Array = []
var spin: Array = []      # unwrapped drum position (val = spin mod count)
var roll: Array = []      # animated drum position, eases toward spin
var wrong_t := 0.0
var send_t := 0.0
var _drums: Array = []
var _send := Rect2()
var _tag := Rect2()

func setup(params: Dictionary, seed_v: int) -> void:
	super.setup(params, seed_v)
	title = "Set the relay address"
	hint = "Roll the drums to match the tag, then press SEND"
	var n := clampi(int(p.get("digits", 3)), 2, 5)
	var top := clampi(int(p.get("top", 9)), 3, 9)
	target.clear()
	val.clear()
	roll.clear()
	for i in n:
		target.append(rng.randi_range(0, top))
		val.append(rng.randi_range(0, top))
	# at least half of the drums start wrong
	var need := int(ceil(n * 0.5))
	var guard := 0
	while _wrong_count() < need and guard < 50:
		var i2 := rng.randi() % n
		val[i2] = (int(target[i2]) + rng.randi_range(1, top)) % (top + 1)
		guard += 1
	spin.clear()
	for i in n:
		spin.append(int(val[i]))
		roll.append(float(val[i]))
	cursor = 0

func _top() -> int:
	return clampi(int(p.get("top", 9)), 3, 9)

func _wrong_count() -> int:
	var c := 0
	for i in target.size():
		if val[i] != target[i]:
			c += 1
	return c

func layout(r: Rect2) -> void:
	super.layout(r)
	var n := target.size()
	var dw := minf((r.size.x - 260.0) / n, 150.0)
	var dh := minf(r.size.y - 240.0, 300.0)
	# 0.8.44.2: centre the tag + drums block in a tall (full-screen) panel
	var oy := r.position.y + maxf((r.size.y - (dh + 250.0)) * 0.5, 0.0)
	_tag = Rect2(r.get_center().x - 260.0, oy - 8.0 + (16.0 if oy > r.position.y else 0.0), 520.0, 84.0)
	var x0 := r.position.x + (r.size.x - 240.0 - dw * n) * 0.5
	_drums.clear()
	for i in n:
		_drums.append(Rect2(x0 + dw * i + 10.0, oy + 150.0 + (16.0 if oy > r.position.y else 0.0), dw - 20.0, dh))
	_send = Rect2(r.end.x - 220.0, (_drums[0] as Rect2).get_center().y - 70.0, 200.0, 140.0)

func tick(dt: float) -> void:
	super.tick(dt)
	for i in roll.size():
		roll[i] = lerpf(roll[i], float(spin[i]), 1.0 - exp(-dt * 16.0))
	wrong_t = maxf(wrong_t - dt, 0.0)
	send_t = maxf(send_t - dt, 0.0)

func _turn(i: int, d: int) -> void:
	if done or i < 0 or i >= val.size():
		return
	spin[i] = int(spin[i]) + d
	var nv := posmod(int(spin[i]), _top() + 1)
	val[i] = nv
	_snd("tick", 0.9 + 0.05 * nv, -6.0)
	if val[i] == target[i]:
		_snd("plug", 1.4, -12.0)

func _press_send() -> void:
	if done:
		return
	send_t = 0.25
	if _wrong_count() == 0:
		_snd("switch", 1.2, -3.0)
		_finish()
	else:
		wrong_t = 1.2
		_snd("buzz", 1.0, -10.0)

func pointer(pos: Vector2, kind: String) -> void:
	if kind != "down":
		return
	if _send.grow(10.0).has_point(pos):
		cursor = target.size()
		_press_send()
		return
	for i in _drums.size():
		var d0: Rect2 = _drums[i]
		var r := Rect2(d0.position.x - 8.0, d0.position.y - 70.0, d0.size.x + 16.0, d0.size.y + 140.0)
		if r.has_point(pos):
			cursor = i
			_turn(i, 1 if pos.y < (_drums[i] as Rect2).get_center().y else -1)
			return

func nav(d: Vector2i) -> void:
	super.nav(d)
	if d.x != 0:
		cursor = clampi(cursor + d.x, 0, target.size())
	elif d.y != 0 and cursor < target.size():
		_turn(cursor, -d.y)

func activate() -> void:
	super.activate()
	if cursor >= target.size():
		_press_send()
	else:
		_turn(cursor, 1)

func solve_step() -> void:
	for i in val.size():
		if val[i] != target[i]:
			_turn(i, 1)
			return
	_press_send()

func key_help() -> String:
	return "Left / Right to choose  ·  Up / Down to roll  ·  Enter / A on SEND"

func draw(ci: CanvasItem) -> void:
	var n := target.size()
	# dispatch tag (a luggage-label shape with a string hole)
	var tag := _tag
	ci.draw_colored_polygon(Art.rrect(tag, 16.0), Color(0.95, 0.89, 0.76))
	ci.draw_circle(Vector2(tag.position.x + 34.0, tag.get_center().y), 12.0, CASE)
	ci.draw_arc(Vector2(tag.position.x + 34.0, tag.get_center().y), 12.0, 0.0, TAU, 20, Color(0.55, 0.45, 0.3), 3.0, Art.AA)
	_txt(ci, "SEND SIGNAL TO", Vector2(tag.get_center().x + 20.0, tag.position.y + 26.0), 20, Color(0.30, 0.22, 0.18), font_body)
	var s := ""
	for i in n:
		s += ("  ·  " if i > 0 else "") + str(target[i])
	_txt(ci, s, Vector2(tag.get_center().x + 20.0, tag.position.y + 72.0), 46, Color(0.16, 0.10, 0.10))
	# drums
	for i in n:
		var r: Rect2 = _drums[i]
		var ok: bool = val[i] == target[i]
		var blink := wrong_t > 0.0 and not ok and fmod(wrong_t, 0.3) > 0.15
		_plate(ci, r, 22.0)
		# rolling numbers: the current one big in the window, neighbours fading
		var top := _top() + 1
		var base := floorf(roll[i])
		var frac: float = roll[i] - base
		for o in range(-1, 3):
			var num := posmod(int(base) + o, top)
			var y := r.get_center().y - (o - frac) * r.size.y * 0.36
			var a := clampf(1.0 - absf(o - frac) * 0.75, 0.0, 1.0)
			if y > r.position.y + 10.0 and y < r.end.y - 10.0:
				_txt(ci, str(num), Vector2(r.get_center().x, y + 28.0), 84, Color(CREAM if not blink else WAIT, a))
		# window glass + shading top and bottom
		ci.draw_rect(Rect2(r.position + Vector2(6, 6), Vector2(r.size.x - 12, r.size.y * 0.22)), Color(0, 0, 0, 0.35))
		ci.draw_rect(Rect2(Vector2(r.position.x + 6, r.end.y - 6 - r.size.y * 0.22), Vector2(r.size.x - 12, r.size.y * 0.22)), Color(0, 0, 0, 0.35))
		ci.draw_polyline(Art.rrect(r, 22.0), Color(OK, 0.85) if ok else Color(1, 1, 1, 0.12), 4.0 if ok else 2.0, Art.AA)
		# roll buttons above and below
		var cx := r.get_center().x
		for sgn in [-1, 1]:
			var by := (r.position.y - 34.0) if sgn < 0 else (r.end.y + 34.0)
			var tri := PackedVector2Array([Vector2(cx, by + 14.0 * sgn), Vector2(cx - 22.0, by - 10.0 * sgn), Vector2(cx + 22.0, by - 10.0 * sgn)])
			ci.draw_circle(Vector2(cx, by), 30.0, CASE_HI)
			ci.draw_colored_polygon(tri, METAL)
		# tick when it matches (shape, not only colour)
		if ok:
			var c := Vector2(r.end.x - 16.0, r.position.y + 16.0)
			ci.draw_circle(c, 16.0, OK)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(9, -7)]), INK, 4.0, Art.AA)
		if i == cursor:
			_focus(ci, Rect2(r.position - Vector2(0, 70), r.size + Vector2(0, 140)), 26.0)
	# SEND button: glows once everything matches
	var ready := _wrong_count() == 0
	var sr := _send.grow(-6.0 * send_t)
	if ready:
		Art.glow(ci, sr.get_center(), 150.0 + 12.0 * sin(t * 4.0), Color(OK, 0.35))
	ci.draw_colored_polygon(Art.rrect(sr.grow(4.0), 30.0), Color(0, 0, 0, 0.5))
	ci.draw_colored_polygon(Art.rrect(sr, 28.0), OK if ready else CASE_HI)
	ci.draw_colored_polygon(Art.rrect(Rect2(sr.position + Vector2(8, 6), Vector2(sr.size.x - 16, 26)), 13.0), Color(1, 1, 1, 0.22))
	_txt(ci, "SEND", sr.get_center() + Vector2(0, 18), 52, INK if ready else CREAM)
	if cursor >= n:
		_focus(ci, _send, 30.0)
	_txt(ci, "%d / %d drums match" % [n - _wrong_count(), n], Vector2(area.get_center().x - 110.0, area.end.y + 10.0), 24, DIM, font_body)
