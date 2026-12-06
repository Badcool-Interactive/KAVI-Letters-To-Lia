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

## 0.8.46 (owner: the panel "looks kinda lazy"): a proper patch board. Same
## layout, rules and hit areas as before; only the drawing changed.
func _cable_pts(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var sag := 40.0 + a.distance_to(b) * 0.12
	var c1 := a + Vector2(80.0, sag)
	var c2 := b + Vector2(-90.0, sag * 0.6)
	for s in 23:
		var u := s / 22.0
		var q := a.lerp(c1, u).lerp(c1.lerp(c2, u), u).lerp(c1.lerp(c2, u).lerp(c2.lerp(b, u), u), u)
		pts.append(q)
	return pts

func _offset_line(pts: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for q in pts:
		o.append(q + off)
	return o

## A rubber cable: soft shadow on the board, ink outline, a darker underside,
## the colour, and a glossy highlight along the top.
func _cable(ci: CanvasItem, a: Vector2, b: Vector2, col: Color) -> void:
	var pts := _cable_pts(a, b)
	ci.draw_polyline(_offset_line(pts, Vector2(6, 14)), Color(0, 0, 0, 0.22), 18.0, Art.AA)
	ci.draw_polyline(pts, Color(0.01, 0.01, 0.03, 0.9), 19.0, Art.AA)
	ci.draw_polyline(pts, col.darkened(0.42), 14.0, Art.AA)
	ci.draw_polyline(_offset_line(pts, Vector2(0, -1.5)), col.darkened(0.08), 10.0, Art.AA)
	ci.draw_polyline(_offset_line(pts, Vector2(0, -4.0)), Color(col.lightened(0.55), 0.55), 2.6, Art.AA)

## The plug: a two-tone moulded body with grip ridges, a strain-relief sleeve
## where the cable enters, two metal pins, and the shape on a cream label.
func _plug(ci: CanvasItem, pp: Vector2, col: Color, kind: int, lifted: bool) -> void:
	var head := Rect2(pp - Vector2(34.0, 26.0), Vector2(68.0, 52.0))
	if lifted:
		ci.draw_colored_polygon(Art.rrect(head.grow(6.0), 18.0), Color(0, 0, 0, 0.28))
		Art.glow(ci, pp, 70.0, Color(col, 0.22))
	else:
		ci.draw_colored_polygon(Art.rrect(Rect2(head.position + Vector2(5, 10), head.size), 14.0), Color(0, 0, 0, 0.3))
	# strain relief: a tapered sleeve behind the body
	ci.draw_colored_polygon(Art.rrect(Rect2(pp + Vector2(-52.0, -12.0), Vector2(22.0, 24.0)), 8.0), Color(0.01, 0.01, 0.03))
	ci.draw_colored_polygon(Art.rrect(Rect2(pp + Vector2(-50.0, -10.0), Vector2(20.0, 20.0)), 7.0), col.darkened(0.5))
	for k in 3:
		ci.draw_line(pp + Vector2(-46.0 + k * 5.0, -9.0), pp + Vector2(-46.0 + k * 5.0, 9.0), Color(0, 0, 0, 0.35), 1.5)
	# pins
	for py in [-8.0, 8.0]:
		ci.draw_rect(Rect2(pp + Vector2(33.0, py - 3.5), Vector2(22.0, 7.0)), METAL.darkened(0.25))
		ci.draw_rect(Rect2(pp + Vector2(33.0, py - 3.5), Vector2(22.0, 2.5)), METAL.lightened(0.3))
	# body: ink rim, lower (shadow) half, upper half, a glossy band
	ci.draw_colored_polygon(Art.rrect(head.grow(3.0), 15.0), Color(0.01, 0.01, 0.03))
	ci.draw_colored_polygon(Art.rrect(head, 12.0), col.darkened(0.3))
	ci.draw_colored_polygon(Art.rrect(Rect2(head.position, Vector2(head.size.x, head.size.y * 0.62)), 12.0), col)
	ci.draw_colored_polygon(Art.rrect(Rect2(head.position + Vector2(6, 4), Vector2(head.size.x - 12, 9)), 4.5), Color(1, 1, 1, 0.32))
	# grip ridges on the back of the body
	for k in 3:
		var gx := head.position.x + 8.0 + k * 6.0
		ci.draw_line(Vector2(gx, head.position.y + 16.0), Vector2(gx, head.end.y - 10.0), Color(0, 0, 0, 0.22), 2.0, Art.AA)
	# the label with the shape
	ci.draw_circle(pp + Vector2(8.0, 0.0), 15.0, Color(0.01, 0.01, 0.03, 0.6))
	ci.draw_circle(pp + Vector2(8.0, 0.0), 13.5, CREAM)
	symbol(ci, kind, pp + Vector2(8.0, 0.0), 8.5, INK, true)

## A panel-mount socket: a metal bezel lit from the top left, a deep dark
## port with an inner shadow, and the shape stamped in the middle. A connected
## socket glows in the cable's colour.
func _socket(ci: CanvasItem, sc: Vector2, col: Color, kind: int, filled: bool) -> void:
	ci.draw_circle(sc + Vector2(3, 6), 52.0, Color(0, 0, 0, 0.3))
	ci.draw_circle(sc, 52.0, METAL.darkened(0.45))
	ci.draw_arc(sc, 50.0, PI * 0.95, PI * 1.75, 28, Color(1, 1, 1, 0.28), 4.0, Art.AA)
	ci.draw_arc(sc, 50.0, PI * -0.05, PI * 0.75, 28, Color(0, 0, 0, 0.35), 4.0, Art.AA)
	ci.draw_circle(sc, 43.0, Color(0.015, 0.02, 0.04))
	ci.draw_arc(sc, 40.0, 0.0, TAU, 40, Color(0, 0, 0, 0.6), 6.0, Art.AA)          # inner shadow
	if filled:
		Art.glow(ci, sc, 92.0, Color(col, 0.28))
		ci.draw_arc(sc, 46.5, 0.0, TAU, 44, Color(col, 0.95), 3.5, Art.AA)
	else:
		ci.draw_arc(sc, 46.5, 0.0, TAU, 44, Color(col, 0.5), 2.5, Art.AA)
	symbol(ci, kind, sc, 18.0, col if filled else Color(col, 0.75), filled)
	# two little fixing screws on the bezel
	for sa in [-PI * 0.25, PI * 0.75]:
		var sp := sc + Vector2(cos(sa), sin(sa)) * 49.0
		ci.draw_circle(sp, 4.5, METAL.darkened(0.1))
		ci.draw_line(sp - Vector2(2.8, 0), sp + Vector2(2.8, 0), Color(0, 0, 0, 0.5), 1.4)

func draw(ci: CanvasItem) -> void:
	var n := kinds.size()
	# the board: a faint engineering grid and copper traces running to the sockets
	var gx0 := area.position.x + 70.0
	var gx1 := area.end.x - 150.0
	var gy := area.position.y + 20.0
	while gy < area.end.y - 10.0:
		ci.draw_line(Vector2(gx0, gy), Vector2(gx1, gy), Color(1, 1, 1, 0.025), 1.0)
		gy += 40.0
	var gxx := gx0
	while gxx < gx1:
		ci.draw_line(Vector2(gxx, area.position.y + 10.0), Vector2(gxx, area.end.y - 10.0), Color(1, 1, 1, 0.025), 1.0)
		gxx += 40.0
	for j in n:
		var sc0: Vector2 = _sock[j]
		var col0: Color = SYMBOL_COLS[sockets[j]]
		var lit := _socket_taken(j)
		var tr := PackedVector2Array([sc0 + Vector2(-60.0, 0.0), sc0 + Vector2(-150.0, 0.0), sc0 + Vector2(-190.0, 30.0 * (1 if j % 2 == 0 else -1)), sc0 + Vector2(-330.0, 30.0 * (1 if j % 2 == 0 else -1))])
		ci.draw_polyline(tr, Color(col0, 0.28 if lit else 0.06), 3.0, Art.AA)
		ci.draw_circle(tr[3], 5.0, Color(col0, 0.35 if lit else 0.08))
	# patch bay on the left: a metal strip with a grommet for every cable
	_plate(ci, Rect2(area.position.x, area.position.y, 44.0, area.size.y), 18.0, Color(0.14, 0.16, 0.22))
	ci.draw_line(Vector2(area.position.x + 6.0, area.position.y + 20.0), Vector2(area.position.x + 6.0, area.end.y - 20.0), Color(1, 1, 1, 0.06), 2.0)
	for i in n:
		var g: Vector2 = _anchor[i]
		ci.draw_circle(g, 15.0, METAL.darkened(0.35))
		ci.draw_arc(g, 14.0, PI, PI * 1.6, 12, Color(1, 1, 1, 0.3), 2.0, Art.AA)
		ci.draw_circle(g, 10.0, Color(0.01, 0.01, 0.03))
	# socket rail
	_plate(ci, Rect2(area.end.x - 140.0, area.position.y, 140.0, area.size.y), 28.0, Color(0.12, 0.14, 0.20))
	ci.draw_line(Vector2(area.end.x - 132.0, area.position.y + 24.0), Vector2(area.end.x - 132.0, area.end.y - 24.0), Color(1, 1, 1, 0.05), 2.0)
	for j in n:
		var sc: Vector2 = _sock[j] + Vector2(sin(t * 40.0) * 7.0 * shake[j], 0.0)
		var kind: int = sockets[j]
		var col: Color = SYMBOL_COLS[kind]
		var filled := _socket_taken(j)
		_socket(ci, sc, col, kind, filled)
		var assist: bool = held >= 0 and misses >= 2 and kinds[held] == kind and not filled
		if assist:
			ci.draw_arc(sc, 60.0 + 4.0 * sin(t * 5.0), 0.0, TAU, 40, Color(col, 0.55), 3.0, Art.AA)
		_lamp(ci, sc + Vector2(64.0, -34.0), 7.0, filled, OK)
		if side == 1 and j == cursor2 and held >= 0:
			_focus(ci, Rect2(sc - Vector2(54, 54), Vector2(108, 108)), 54.0)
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
		_cable(ci, _anchor[i], pp + Vector2(-44.0, 0.0), col2)
		_plug(ci, pp, col2, kind2, i == held)
		var head := Rect2(pp - Vector2(34.0, 26.0), Vector2(68.0, 52.0))
		if i == held:
			ci.draw_polyline(Art.rrect(head.grow(8.0), 19.0), Color(CREAM, 0.8), 3.0, Art.AA)
		if side == 0 and i == cursor and conn[i] < 0:
			_focus(ci, head.grow(4.0), 16.0)
	_txt(ci, "%d / %d connected" % [n - conn.count(-1), n], Vector2(area.get_center().x, area.end.y + 4.0), 24, DIM, font_body)
