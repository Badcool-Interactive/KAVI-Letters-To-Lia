extends "res://scripts/mtask.gd"
## Mini-game B: Reconnect damaged cables.
## Loose cables hang on the left, each with a coloured plug AND a shape
## (circle, triangle, square, diamond, star). Plug each into the socket with
## the same shape. Drag it, or tap the plug and then the socket. A wrong
## socket just bounces the plug back; after two misses the right socket
## glows softly (a gentle built-in assist). Params: cables (2-5).

var kinds: Array = []     # symbol kind per cable (left, top to bottom)
var sockets: Array = []   # symbol kind per socket (right, top to bottom)
var conn: Array = []      # socket index per cable, or -1
var held := -1            # cable being dragged / selected
var dragging := false
var drag_pos := Vector2.ZERO
var down_pos := Vector2.ZERO
var plug_pos: Array = []  # animated plug positions
var shake: Array = []     # per socket, wrong-socket wobble
var misses := 0
var side := 0             # keys: 0 choosing a cable, 1 choosing a socket
var cursor2 := 0
var _anchor: Array = []
var _rest: Array = []
var _sock: Array = []

func setup(params: Dictionary, seed_v: int) -> void:
	super.setup(params, seed_v)
	title = "Reconnect the cables"
	hint = "Plug each cable into the socket with the same shape"
	var n := clampi(int(p.get("cables", 3)), 2, 5)
	var pool := [0, 1, 2, 3, 4]
	_shuffle(pool)
	kinds = pool.slice(0, n)
	sockets = kinds.duplicate()
	while sockets == kinds:        # never straight across
		_shuffle(sockets)
	conn.clear()
	plug_pos.clear()
	shake.clear()
	for i in n:
		conn.append(-1)
		plug_pos.append(Vector2.ZERO)
		shake.append(0.0)

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp

func layout(r: Rect2) -> void:
	super.layout(r)
	var n := kinds.size()
	_anchor.clear()
	_rest.clear()
	_sock.clear()
	var step := r.size.y / n
	for i in n:
		var y := r.position.y + step * (i + 0.5)
		_anchor.append(Vector2(r.position.x + 20.0, y))
		_rest.append(Vector2(r.position.x + r.size.x * 0.26, y + 10.0))
		_sock.append(Vector2(r.end.x - 70.0, y))
	for i in n:
		if plug_pos[i] == Vector2.ZERO:
			plug_pos[i] = _rest[i]

func _target(i: int) -> Vector2:
	if conn[i] >= 0:
		return _sock[conn[i]] + Vector2(-58.0, 0.0)
	if i == held and dragging:
		return drag_pos
	if i == held:
		return _rest[i] + Vector2(26.0, -6.0 + 4.0 * sin(t * 5.0))
	return _rest[i]

func tick(dt: float) -> void:
	super.tick(dt)
	for i in kinds.size():
		var tgt := _target(i)
		var sp := 40.0 if (i == held and dragging) else 14.0
		plug_pos[i] = (plug_pos[i] as Vector2).lerp(tgt, 1.0 - exp(-dt * sp))
	for j in shake.size():
		shake[j] = maxf(shake[j] - dt * 2.5, 0.0)

func _plug_at(pos: Vector2) -> int:
	for i in kinds.size():
		if conn[i] < 0 and (plug_pos[i] as Vector2).distance_to(pos) < 64.0:
			return i
	return -1

func _socket_at(pos: Vector2) -> int:
	for j in _sock.size():
		if (_sock[j] as Vector2).distance_to(pos) < 74.0:
			return j
	return -1

func _socket_taken(j: int) -> bool:
	return conn.has(j)

func _try(i: int, j: int) -> void:
	if i < 0 or j < 0 or done:
		return
	if kinds[i] == sockets[j] and not _socket_taken(j):
		conn[i] = j
		_snd("plug", 1.0 + 0.06 * conn.count(-1), -2.0)
		held = -1
		dragging = false
		if not conn.has(-1):
			_finish()
	else:
		misses += 1
		shake[j] = 1.0
		_snd("buzz", 1.0, -10.0)
		held = -1
		dragging = false

func pointer(pos: Vector2, kind: String) -> void:
	match kind:
		"down":
			var i := _plug_at(pos)
			if i >= 0:
				held = i
				dragging = true
				drag_pos = pos
				down_pos = pos
				_snd("tick", 1.3, -1.0)
				return
			var j := _socket_at(pos)
			if held >= 0 and j >= 0:
				_try(held, j)
				return
			held = -1
		"drag":
			if dragging:
				drag_pos = pos
		"up":
			if not dragging:
				return
			dragging = false
			if pos.distance_to(down_pos) < 24.0:
				return               # a tap: stay selected, then tap a socket
			var j2 := _socket_at(pos)
			if j2 >= 0:
				_try(held, j2)
			else:
				held = -1

func _free_cables() -> Array:
	var out: Array = []
	for i in kinds.size():
		if conn[i] < 0:
			out.append(i)
	return out

func nav(d: Vector2i) -> void:
	super.nav(d)
	if side == 0:
		var free := _free_cables()
		if free.is_empty():
			return
		var at := free.find(cursor)
		at = 0 if at < 0 else clampi(at + d.y, 0, free.size() - 1)
		cursor = free[at]
		if d.x > 0 and held >= 0:
			side = 1
	else:
		if d.y != 0:
			cursor2 = clampi(cursor2 + d.y, 0, _sock.size() - 1)
		if d.x < 0:
			side = 0
			held = -1

func activate() -> void:
	super.activate()
	if side == 0:
		if conn[cursor] >= 0:
			var free := _free_cables()
			if free.is_empty():
				return
			cursor = free[0]
		held = cursor
		side = 1
		_snd("tick", 1.3, -1.0)
	else:
		_try(held, cursor2)
		side = 0
		var free2 := _free_cables()
		if not free2.is_empty():
			cursor = free2[0]

func solve_step() -> void:
	var free := _free_cables()
	if free.is_empty():
		return
	var i: int = free[0]
	_try(i, sockets.find(kinds[i]))

func key_help() -> String:
	return ("Up / Down to choose a cable  ·  Enter / A to pick it up" if side == 0
		else "Up / Down to choose a socket  ·  Enter / A to plug in  ·  Left to put it back")

func _cable(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	var sag := 40.0 + a.distance_to(b) * 0.12
	var c1 := a + Vector2(80.0, sag)
	var c2 := b + Vector2(-90.0, sag * 0.6)
	for s in 19:
		var u := s / 18.0
		var q := a.lerp(c1, u).lerp(c1.lerp(c2, u), u).lerp(c1.lerp(c2, u).lerp(c2.lerp(b, u), u), u)
		pts.append(q)
	ci.draw_polyline(pts, Color(0, 0, 0, 0.55), 16.0, Art.AA)
	ci.draw_polyline(pts, col.darkened(0.25), 11.0, Art.AA)
	ci.draw_polyline(pts, Color(col.lightened(0.35), 0.5), 3.0, Art.AA)

func draw(ci: CanvasItem) -> void:
	var n := kinds.size()
	# backplate rails
	_plate(ci, Rect2(area.position.x, area.position.y, 44.0, area.size.y), 18.0)
	_plate(ci, Rect2(area.end.x - 140.0, area.position.y, 140.0, area.size.y), 28.0)
	# sockets
	for j in n:
		var sc: Vector2 = _sock[j] + Vector2(sin(t * 40.0) * 7.0 * shake[j], 0.0)
		var kind: int = sockets[j]
		var col: Color = SYMBOL_COLS[kind]
		var filled := _socket_taken(j)
		ci.draw_circle(sc, 46.0, Color(0.02, 0.03, 0.06))
		ci.draw_arc(sc, 46.0, 0.0, TAU, 40, Color(col, 0.9 if filled else 0.55), 4.0, Art.AA)
		var assist: bool = held >= 0 and misses >= 2 and kinds[held] == kind and not filled
		if assist:
			ci.draw_arc(sc, 56.0 + 4.0 * sin(t * 5.0), 0.0, TAU, 40, Color(col, 0.55), 3.0, Art.AA)
		symbol(ci, kind, sc, 18.0, col if filled else Color(col, 0.8), filled)
		_lamp(ci, sc + Vector2(64.0, -30.0), 7.0, filled, OK)
		if side == 1 and j == cursor2 and held >= 0:
			_focus(ci, Rect2(sc - Vector2(50, 50), Vector2(100, 100)), 50.0)
	# cables (unconnected last so the held one is on top)
	var order: Array = []
	for i in n:
		if conn[i] >= 0:
			order.append(i)
	for i in n:
		if conn[i] < 0 and i != held:
			order.append(i)
	if held >= 0:
		order.append(held)
	for i in order:
		var kind2: int = kinds[i]
		var col2: Color = SYMBOL_COLS[kind2]
		var pp: Vector2 = plug_pos[i]
		_cable(ci, _anchor[i], pp, col2)
		var head := Rect2(pp - Vector2(34.0, 26.0), Vector2(68.0, 52.0))
		ci.draw_colored_polygon(Art.rrect(head.grow(3.0), 14.0), Color(0, 0, 0, 0.55))
		ci.draw_colored_polygon(Art.rrect(head, 12.0), col2)
		ci.draw_colored_polygon(Art.rrect(Rect2(head.position + Vector2(5, 4), Vector2(head.size.x - 10, 12)), 6.0), Color(1, 1, 1, 0.3))
		ci.draw_rect(Rect2(pp + Vector2(34.0, -9.0), Vector2(20.0, 18.0)), METAL)
		symbol(ci, kind2, pp, 13.0, INK, true)
		if i == held:
			ci.draw_polyline(Art.rrect(head.grow(7.0), 18.0), Color(CREAM, 0.8), 3.0, Art.AA)
		if side == 0 and i == cursor and conn[i] < 0:
			_focus(ci, head.grow(4.0), 16.0)
	_txt(ci, "%d / %d connected" % [n - conn.count(-1), n], Vector2(area.get_center().x, area.end.y + 4.0), 24, DIM, font_body)
