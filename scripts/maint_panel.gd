extends Control
## The maintenance device (0.8.44): a chunky handheld service panel that
## slides up beside Kavi, with a header (station + status), task steps, the
## task's title and hint, the task itself, and a calm footer. Mouse / touch go
## straight to the task; keys come in through maint.key(). The scenery stays
## visible around it (only a light dim), so a repair still feels like a break.

const I18n = preload("res://scripts/i18n.gd")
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
var _from := Vector2(400, 600)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func show_task(tk, st: Dictionary, i: int) -> void:
	task = tk
	station = st
	index = i
	if k < 0.05 and ctrl != null and ctrl.main != null:
		# 0.8.44.2: the device grows out of the cabinet Kavi is standing at
		_from = ctrl.main._world_to_screen(Vector2(float(st.get("x", 0.0)) - 40.0, -150.0))
	want = 1.0
	visible = true
	_ok_t = -1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_relayout(true)

func close(instant := false) -> void:
	want = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_press = false
	if ctrl != null and ctrl.main != null:
		ctrl.main.set_world_rest(false)
	if instant:
		k = 0.0
		visible = false
		task = null

## 0.8.44.2 (owner): the panel fills the screen, so the world behind it is
## hidden and the frame rate drops: a real rest for the device (battery, heat).
func full() -> bool:
	return visible and k >= 1.0 and want > 0.0

func _relayout(force := false) -> void:
	var sz := get_viewport_rect().size
	var narrow := sz.x / sz.y < 1.35
	var w := minf(sz.x - 36.0, 1560.0) if not narrow else sz.x - 24.0
	var h := minf(sz.y - 36.0, 1000.0) if not narrow else minf(sz.y * 0.86, w * 1.9)
	var dev := Rect2((sz.x - w) * 0.5, (sz.y - h) * 0.5, w, h)
	if dev != _dev or force:
		_dev = dev
		var ah := minf(h - 290.0, 820.0)
		_area = Rect2(dev.position.x + 60.0, dev.position.y + 200.0 + (h - 290.0 - ah) * 0.5, w - 120.0, ah)
		if task != null:
			task.layout(_area)

func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	k = move_toward(k, want, dt * (2.6 if want > 0.0 else 4.0))
	if k <= 0.0 and want <= 0.0:
		visible = false
		task = null
		return
	if ctrl != null and ctrl.main != null:
		ctrl.main.set_world_rest(full())
	if task != null and task.done and _ok_t < 0.0:
		_ok_t = 0.0
	if _ok_t >= 0.0:
		_ok_t += dt
	_relayout()
	queue_redraw()

func _paused() -> bool:
	return ctrl != null and ctrl.main != null and ctrl.main.state == "paused"

func _gui_input(event: InputEvent) -> void:
	if task == null or k < 1.0 or task.done or _paused():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press = event.pressed
		task.keys_used = false
		task.pointer(event.position, "down" if event.pressed else "up")
		accept_event()
	elif event is InputEventMouseMotion and _press:
		task.pointer(event.position, "drag")
		accept_event()

## Grow-from-the-cabinet transform (scale about the cabinet's screen point).
func _scale() -> float:
	return lerpf(0.1, 1.0, 1.0 - pow(1.0 - k, 3.0))

func _offset() -> Vector2:
	return _from * (1.0 - _scale())

## The pause button sits in the device header, never under a dim.
func pause_center() -> Vector2:
	return Vector2(_dev.end.x - 78.0, _dev.position.y + 52.0)

func pause_hit(p: Vector2) -> bool:
	return visible and k > 0.5 and p.distance_to(pause_center()) < 52.0

## The open cabinet: metal back plate, DIN rails with breakers and LEDs,
## cable looms down both sides, vents, bolts and a hazard stripe. Drawn at full
## screen size; the caller scales it while it opens. Mostly seen at the sides.
func _cabinet_inside(sz: Vector2, a: float) -> void:
	var plate := Color(0.16, 0.18, 0.23, a)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]),
		PackedColorArray([plate.lightened(0.08), plate.lightened(0.08), plate.darkened(0.25), plate.darkened(0.25)]))
	# soft vignette toward the edges
	for i in 6:
		var g := 40.0 * i
		draw_rect(Rect2(Vector2(g, g), sz - Vector2(g, g) * 2.0), Color(1, 1, 1, 0.012 * a), false, 40.0)
	# frame
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.08, 0.09, 0.12, a), false, 28.0)
	# vents along the top
	var vx := 120.0
	while vx < sz.x - 140.0:
		draw_rect(Rect2(vx, 22.0, 46.0, 9.0), Color(0.04, 0.05, 0.07, a))
		vx += 66.0
	# DIN rails with breakers (left and right columns show around the device).
	# 0.8.46 (owner: "looks kinda lazy"): a real breaker board instead of one
	# beige block repeated: grey modules of 1, 2 and 3 widths in groups, lever
	# caps and label strips in group colours, small meter units with a lit
	# readout, spare blanking plates, and a shadow under each rail.
	var groups := [Color(0.45, 1.0, 0.82), Color(1.0, 0.70, 0.32), Color(0.45, 0.70, 1.0), Color(1.0, 0.50, 0.62)]
	var casing := Color(0.70, 0.72, 0.75, a)
	var casing_dk := Color(0.52, 0.54, 0.58, a)
	var r_i := 0
	for ry in [sz.y * 0.22, sz.y * 0.52, sz.y * 0.80]:
		draw_rect(Rect2(30.0, ry + 62.0, sz.x - 60.0, 14.0), Color(0, 0, 0, 0.16 * a))
		draw_rect(Rect2(30.0, ry - 10.0, sz.x - 60.0, 20.0), Color(0.55, 0.58, 0.64, a))
		draw_rect(Rect2(30.0, ry - 10.0, sz.x - 60.0, 3.0), Color(0.78, 0.80, 0.85, a))
		draw_rect(Rect2(30.0, ry - 3.0, sz.x - 60.0, 6.0), Color(0.40, 0.43, 0.50, a))
		var bx := 54.0
		var n := 0
		while bx < sz.x - 90.0:
			var gi := (floori(n / 7.0) + r_i) % groups.size()
			var gc: Color = groups[gi]
			var kind := (n * 7 + r_i * 3 + floori(n / 5.0)) % 13
			var wm := 1 if kind < 8 else (2 if kind < 11 else 3)
			var w := 40.0 * wm + 6.0 * (wm - 1)
			if bx + w > sz.x - 90.0:
				break
			var br := Rect2(bx, ry - 62.0, w, 124.0)
			draw_rect(Rect2(br.position + Vector2(3, 5), br.size), Color(0, 0, 0, 0.22 * a))   # drop shadow
			if kind == 12:
				# a spare slot: a dark blanking plate with vents
				draw_rect(br, Color(0.30, 0.32, 0.37, a))
				for k in 5:
					draw_rect(Rect2(bx + 8.0, ry - 44.0 + k * 18.0, w - 16.0, 5.0), Color(0.16, 0.17, 0.21, a))
			else:
				draw_rect(br, casing)
				draw_rect(Rect2(br.position, Vector2(w, 16.0)), casing.lightened(0.12))          # top face
				draw_rect(Rect2(bx + w - 6.0, br.position.y, 6.0, br.size.y), casing_dk)         # side shading
				draw_rect(Rect2(bx, br.end.y - 22.0, w, 22.0), casing_dk)                        # lower terminal cover
				for tsx in range(wm):
					draw_circle(Vector2(bx + 20.0 + tsx * 46.0, br.end.y - 11.0), 4.0, Color(0.30, 0.32, 0.36, a))   # terminal screws
				if wm == 3:
					# a meter: dark readout with lit bars
					var lcd := Rect2(bx + 10.0, ry - 40.0, w - 20.0, 34.0)
					draw_rect(lcd, Color(0.03, 0.06, 0.06, a))
					for k in 6:
						var hb := 6.0 + 18.0 * absf(sin(t * 1.3 + k * 0.9 + n))
						draw_rect(Rect2(lcd.position.x + 8.0 + k * (lcd.size.x - 16.0) / 6.0, lcd.end.y - 4.0 - hb, (lcd.size.x - 16.0) / 6.0 - 4.0, hb), Color(gc, 0.85 * a))
				else:
					var on := (n * 7 + int(ry)) % 5 != 0
					for lv in range(wm):
						var lx := bx + 12.0 + lv * 46.0
						draw_rect(Rect2(lx, ry - 26.0, 16.0, 30.0), Color(0.10, 0.11, 0.14, a))      # lever slot
						var cap := Rect2(lx + 1.0, (ry - 26.0) if on else (ry - 8.0), 14.0, 14.0)
						draw_rect(cap, Color(gc.darkened(0.15), a) if on else Color(0.22, 0.23, 0.27, a))
						draw_rect(Rect2(cap.position, Vector2(14.0, 3.0)), Color(1, 1, 1, 0.35 * a))
					var led := Color(MTask.OK, a) if on else Color(1.0, 0.62, 0.28, a * (0.5 + 0.5 * sin(t * 4.0 + n)))
					draw_circle(Vector2(bx + w * 0.5, ry - 46.0), 4.5, Color(0, 0, 0, 0.4 * a))
					draw_circle(Vector2(bx + w * 0.5, ry - 46.0), 3.5, led)
					Art.glow(self, Vector2(bx + w * 0.5, ry - 46.0), 13.0, Color(led, led.a * 0.55))   # 0.8.46: LEDs glow
				# a label strip in the group's colour
				draw_rect(Rect2(bx + 4.0, ry + 16.0, w - 8.0, 8.0), Color(gc, 0.55 * a))
			bx += w + 6.0
			n += 1
			if n % 7 == 0:
				bx += 18.0   # a gap between groups
		r_i += 1
	# cable looms running down both sides (0.8.46 premium pass, owner: "make
	# the wire grids better"): a cable tray behind, round shaded wires that
	# twist round each other, and real ties with a buckle
	var cols := [Color(1.0, 0.55, 0.30), Color(0.40, 0.80, 1.0), Color(1.0, 0.85, 0.30), Color(0.75, 0.55, 1.0), Color(0.50, 1.0, 0.60)]
	for side in [0, 1]:
		var cx := 102.0 if side == 0 else sz.x - 102.0
		# the tray: a recessed channel with mounting holes
		var tray := Rect2(cx - 58.0, 0.0, 116.0, sz.y)
		draw_rect(tray, Color(0.06, 0.07, 0.10, 0.9 * a))
		draw_rect(Rect2(tray.position.x, 0, 6.0, sz.y), Color(1, 1, 1, 0.05 * a))
		draw_rect(Rect2(tray.end.x - 6.0, 0, 6.0, sz.y), Color(0, 0, 0, 0.35 * a))
		var hy := 40.0
		while hy < sz.y:
			draw_circle(Vector2(cx, hy), 5.0, Color(0.02, 0.02, 0.04, a))
			hy += 64.0
		for j in 5:
			var base_x := cx - 32.0 + j * 16.0
			var pts := PackedVector2Array()
			for q in 41:
				var y := sz.y * q / 40.0
				pts.append(Vector2(base_x + sin(y * 0.011 + j * 1.25) * 9.0 + sin(y * 0.004 + j) * 4.0, y))
			var wc: Color = cols[j]
			var sh := PackedVector2Array()
			for p in pts:
				sh.append(p + Vector2(5.0, 3.0))
			draw_polyline(sh, Color(0, 0, 0, 0.28 * a), 12.0, Art.AA)
			draw_polyline(pts, Color(0.02, 0.02, 0.04, 0.9 * a), 12.0, Art.AA)
			draw_polyline(pts, Color(wc.darkened(0.25), a), 9.5, Art.AA)
			var mid := PackedVector2Array()
			var hi := PackedVector2Array()
			for p in pts:
				mid.append(p + Vector2(-0.8, 0))
				hi.append(p + Vector2(-2.4, 0))
			draw_polyline(mid, Color(wc, a), 6.0, Art.AA)
			draw_polyline(hi, Color(wc.lerp(Color.WHITE, 0.6), 0.55 * a), 2.0, Art.AA)
		# cable ties: a band round the bundle, a buckle, a little shadow
		for q in 6:
			var ty := sz.y * (0.1 + q * 0.16)
			var band := Rect2(cx - 52.0, ty - 6.0, 104.0, 12.0)
			draw_colored_polygon(Art.rrect(Rect2(band.position + Vector2(3, 5), band.size), 5.0), Color(0, 0, 0, 0.3 * a))
			draw_colored_polygon(Art.rrect(band, 5.0), Color(0.09, 0.09, 0.11, a))
			draw_line(band.position + Vector2(5, 2.5), Vector2(band.end.x - 5, band.position.y + 2.5), Color(1, 1, 1, 0.16 * a), 1.5)
			var bk := Rect2(Vector2(cx + (30.0 if side == 0 else -46.0), ty - 9.0), Vector2(16.0, 18.0))
			draw_colored_polygon(Art.rrect(bk, 3.0), Color(0.13, 0.13, 0.16, a))
			draw_line(bk.position + Vector2(3, 3), Vector2(bk.end.x - 3, bk.position.y + 3), Color(1, 1, 1, 0.2 * a), 1.5)
	# hazard stripe along the bottom
	var hx := 0.0
	draw_rect(Rect2(0, sz.y - 34.0, sz.x, 34.0), Color(0.95, 0.75, 0.2, a))
	while hx < sz.x:
		draw_colored_polygon(PackedVector2Array([Vector2(hx, sz.y), Vector2(hx + 34.0, sz.y - 34.0), Vector2(hx + 64.0, sz.y - 34.0), Vector2(hx + 30.0, sz.y)]), Color(0.08, 0.08, 0.1, a))
		hx += 68.0
	# corner bolts
	for c in [Vector2(46, 60), Vector2(sz.x - 46, 60), Vector2(46, sz.y - 70), Vector2(sz.x - 46, sz.y - 70)]:
		_bolt(c, 14.0, a)

## Premium helpers (0.8.46).
## A polygon shaded from top_col (its highest point) to bot_col (its lowest).
func _grad_poly(pts: PackedVector2Array, top_col: Color, bot_col: Color) -> void:
	var y0 := INF
	var y1 := -INF
	for p in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top_col.lerp(bot_col, (p.y - y0) / maxf(y1 - y0, 1.0)))
	draw_polygon(pts, cols)

## A bevel: light along the upper half of an outline, shade along the lower.
func _bevel(pts: PackedVector2Array, r: Rect2) -> void:
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var cy := r.get_center().y
	for p in pts:
		if p.y <= cy:
			top.append(p)
		else:
			bot.append(p)
	if top.size() > 1:
		draw_polyline(top, Color(1, 1, 1, 0.13), 2.0, Art.AA)
	if bot.size() > 1:
		draw_polyline(bot, Color(0, 0, 0, 0.35), 2.0, Art.AA)

## A cross-head screw: a recessed ring, a domed head lit from the top left,
## a cross slot with a lit lower edge.
func _screw(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(0, 1.5), r + 2.5, Color(0, 0, 0, 0.45))
	draw_circle(c, r + 1.5, Color(0.04, 0.05, 0.08))
	draw_circle(c, r, Color(0.50, 0.54, 0.62))
	draw_circle(c + Vector2(-r * 0.18, -r * 0.18), r * 0.78, Color(0.62, 0.66, 0.74))
	draw_circle(c + Vector2(-r * 0.35, -r * 0.4), r * 0.28, Color(1, 1, 1, 0.35))
	var rot := 0.35
	for k in 2:
		var dv := Vector2.from_angle(rot + k * PI * 0.5) * r * 0.62
		draw_line(c - dv, c + dv, Color(0.14, 0.15, 0.19), 2.6, true)
		draw_line(c - dv + Vector2(0, 1.2), c + dv + Vector2(0, 1.2), Color(1, 1, 1, 0.18), 1.0, true)

## A hex bolt with a washer, lit from the top left.
func _bolt(c: Vector2, r: float, a: float) -> void:
	draw_circle(c + Vector2(1.5, 2.5), r + 5.0, Color(0, 0, 0, 0.35 * a))
	draw_circle(c, r + 4.0, Color(0.42, 0.45, 0.52, a))
	draw_arc(c, r + 4.0, PI * 1.0, PI * 1.75, 12, Color(1, 1, 1, 0.25 * a), 1.5, true)
	var hexp := PackedVector2Array()
	for k in 6:
		hexp.append(c + Vector2.from_angle(PI / 6.0 + k * PI / 3.0) * r)
	_grad_poly(hexp, Color(0.78, 0.81, 0.88, a), Color(0.40, 0.43, 0.50, a))
	draw_polyline(_closed_pts(hexp), Color(0.18, 0.19, 0.24, a), 1.5, true)
	draw_circle(c, r * 0.42, Color(0.55, 0.58, 0.66, a))
	draw_circle(c + Vector2(-r * 0.15, -r * 0.15), r * 0.18, Color(1, 1, 1, 0.3 * a))

static func _closed_pts(p: PackedVector2Array) -> PackedVector2Array:
	var c := p.duplicate()
	c.append(p[0])
	return c

func _txt(s: String, pos: Vector2, size: int, col: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_CENTER, w := 2000.0) -> void:
	var fo: Font = f if f != null else font
	var x := pos.x - w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else (pos.x if align == HORIZONTAL_ALIGNMENT_LEFT else pos.x - w)
	draw_string(fo, Vector2(x, pos.y), tr(s), align, w, size, col)

func _draw() -> void:
	if task == null or k <= 0.0:
		return
	var sz := get_viewport_rect().size
	# 0.8.44.2 (owner: "it's just black"): the inside of the cabinet, opening
	# out of the real cabinet until it fills the screen behind the device
	var e := 1.0 - pow(1.0 - k, 3.0)
	var cab := Rect2(_from - Vector2(60, 90), Vector2(120, 180))
	var r := Rect2(cab.position.lerp(Vector2.ZERO, e), cab.size.lerp(sz, e))
	draw_set_transform(r.position, 0.0, r.size / sz)
	_cabinet_inside(sz, smoothstep(0.0, 0.35, k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sc0 := _scale()
	draw_set_transform(_offset(), 0.0, Vector2(sc0, sc0))
	var d := _dev
	var teal := MTask.OK
	# 0.8.46: a soft teal light from the device falls on the cabinet wall
	Art.glow(self, d.get_center(), maxf(d.size.x, d.size.y) * 0.85, Color(teal, 0.10))
	# casing (0.8.46 premium pass): a deep soft shadow, a brushed-metal bezel
	# lit from above, a bevelled face with a gentle top-to-bottom gradient, a
	# glass sheen across the upper left, teal trim (Kavi's colour), and real
	# cross-head screws in the corners
	for i in 3:
		draw_colored_polygon(Art.rrect(Rect2(d.position + Vector2(0, 14 + i * 8), d.size).grow(4.0 + i * 10.0), 60.0 + i * 10.0), Color(0, 0, 0, 0.16))
	_grad_poly(Art.rrect(d.grow(9.0), 61.0), Color(0.36, 0.40, 0.50), Color(0.10, 0.11, 0.16))
	_grad_poly(Art.rrect(d.grow(3.0), 55.0), Color(0.05, 0.06, 0.10), Color(0.02, 0.03, 0.05))
	_grad_poly(Art.rrect(d, 52.0), MTask.CASE.lightened(0.07), MTask.CASE.darkened(0.18))
	_bevel(Art.rrect(d.grow(-2.0), 50.0), d)
	# glass sheen: one soft diagonal band
	var gl := PackedVector2Array([d.position + Vector2(40, 6), d.position + Vector2(d.size.x * 0.42, 6), d.position + Vector2(d.size.x * 0.22, d.size.y * 0.55), d.position + Vector2(6, d.size.y * 0.55)])
	draw_polygon(gl, PackedColorArray([Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.02)]))
	draw_polyline(Art.rrect(d.grow(-10.0), 44.0), Color(teal, 0.22), 2.0, Art.AA)
	for c in [d.position + Vector2(30, 30), Vector2(d.end.x - 30, d.position.y + 30), Vector2(d.position.x + 30, d.end.y - 30), d.end - Vector2(30, 30)]:
		_screw(c, 10.0)
	# header: station name left, status right
	var online: bool = task.done
	var hy := d.position.y + 62.0
	var lc := Vector2(d.position.x + 70.0, hy - 10.0)
	var lit: bool = online or fmod(t, 1.4) < 0.7
	if lit:
		Art.glow(self, lc, 34.0, Color(teal if online else MTask.WAIT, 0.4))
		draw_circle(lc, 10.0, teal if online else MTask.WAIT)
	draw_arc(lc, 12.0, 0.0, TAU, 20, Color(1, 1, 1, 0.25), 2.0, Art.AA)
	_txt(I18n.upper(tr(str(station.get("name", "Relay")))), Vector2(d.position.x + 96.0, hy), 28, MTask.CREAM, font, HORIZONTAL_ALIGNMENT_LEFT, 600.0)
	var last: bool = index >= station.get("tasks", []).size() - 1
	var status := ("ONLINE" if last else "STEP DONE") if online else ("OFFLINE" if index == 0 else "REPAIRING")
	_txt(status, Vector2(d.end.x - 132.0, hy), 28, teal if online else MTask.WAIT, font, HORIZONTAL_ALIGNMENT_RIGHT, 400.0)
	# pause: always bright and tappable (owner, 0.8.44.2)
	if not (ctrl != null and ctrl.main != null and ctrl.main.get_meta("deck_active", false)):
		var pc := pause_center()
		draw_circle(pc, 32.0, MTask.CASE_HI)
		draw_arc(pc, 32.0, 0.0, TAU, 32, Color(MTask.CREAM, 0.55), 2.5, Art.AA)
		draw_rect(Rect2(pc.x - 11, pc.y - 13, 8, 26), MTask.CREAM)
		draw_rect(Rect2(pc.x + 3, pc.y - 13, 8, 26), MTask.CREAM)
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
		draw_set_transform(_offset() + c3 * sc0, 0.0, Vector2(sc * sc0, sc * sc0))
		draw_circle(Vector2(0, -40), 64.0, Color(teal, a))
		draw_polyline(PackedVector2Array([Vector2(-28, -40), Vector2(-8, -18), Vector2(30, -62)]), Color(MTask.INK, a), 12.0, Art.AA)
		var msg := {"power": "Power restored", "cables": "Connection established", "address": "Address confirmed"}
		var key := str(station.get("tasks", ["power"])[index])
		_txt(msg.get(key, "Done"), Vector2(0, 76), 46, Color(MTask.CREAM, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
