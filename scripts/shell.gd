extends Control
## Display shell (0.8.35): the game renders into a SubViewport shown here.
## Landscape: the game fills the window exactly as before (rendered at the
## window's real pixel size, so nothing gets blurrier).
## Portrait (owner: "Game Boy style"): a tall window or a phone held upright
## shows the game on a little console: a screen with a bezel at the top and a
## controller below. Hide tucks the controller away (remembered); a pill brings
## it back. Works on PC too.
##
## 0.8.36 (owner: "on menus give normal arrows, Enter and Back so players don't
## reach for the screen; swap to game controls when you enter"): one controller
## with two modes that swap with a little animation:
##   menus: D-pad = arrow keys, A = Enter, B = Back, Hide
##   game:  D-pad up = Hop, down = Scoot, A = Gust, B = Letter, Pause, Hide
## While the controller shows, the on-screen pause button and touch overlay hide.

const MAIN := preload("res://main.tscn")
const Art = preload("res://scripts/art.gd")

## 0.8.37 (owner: phones have little room at the sides; looks pixelated; make
## the light a power button; "handheld but modernized"): the screen nearly
## fills the width under a thin glass bezel with rounded corners, every shape
## gets an anti-aliased edge, the power light is a hold-to-turn-off button,
## and the body is an even, matte, rounded modern handheld.
const INK := Color(0.03, 0.03, 0.07)
const BODY_TOP := Color(0.15, 0.15, 0.26)
const BODY_BOT := Color(0.09, 0.09, 0.17)
const PLASTIC := Color(0.22, 0.22, 0.35)
const BEZEL := Color(0.05, 0.05, 0.10)
const POWER_HOLD := 0.9
const DECK_U := 6.8       # deck height in deck units (chip, pad + buttons, pills)
const MARQUEE := 0.085   # marquee height above the screen (x screen width)
const STRIP := 0.092     # power + score display strip under the screen
const LCD_BG := Color(0.04, 0.09, 0.10)
const LCD_ON := Color(0.45, 1.0, 0.92)
const MAX_TALL := 1.5     # tallest game screen, height / width (fills a 20:9 phone)
const ORANGE := Color(1.0, 0.48, 0.22)
const TEAL := Color(0.30, 0.86, 0.82)
const PINK := Color(1.0, 0.45, 0.70)
const GREEN := Color(0.36, 0.88, 0.60)
const LILAC := Color(0.70, 0.58, 1.0)
const GAME_STATES := ["run", "recovery", "rescue", "fail"]

var sub: SubViewport
var view: TextureRect
var game: Node
var portrait := false
var game_rect := Rect2()
var deck_rect := Rect2()
var _held := {}          # pointer id -> zone
var _pill_rect := Rect2()
var _mode_k := 0.0       # 0 = menu controls, 1 = game controls (animated)
var _mode := "menu"
var _swap_t := 9.0       # time since the last swap (button bounce)
var _repeat := {}        # zone -> [next repeat time, keycode]
var _t := 0.0
var _over: Control       # drawn above the game screen (rounded glass corners)
var _power_t := -1.0     # >= 0 while the power button is held
var _speaker_lvl := 0.0
var _aa := 1.5           # one real pixel, in layout units (smooth edges)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	sub = SubViewport.new()
	sub.size_2d_override_stretch = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sub.physics_object_picking = false
	add_child(sub)
	view = TextureRect.new()
	view.texture = sub.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	add_child(_over)
	_layout()
	game = MAIN.instantiate()
	sub.add_child(game)

## Deck size unit (button radius scale): set by the phone's width.
## 0.8.41: the size unit actually used (shrinks when the window is short).
var _u := 0.0

static func _deck_u(S: Vector2) -> float:
	return S.x * 0.095

func _max_tall() -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--max-tall="):
			return float(a.get_slice("=", 1))
	return MAX_TALL

func _deck_hidden() -> bool:
	if game == null or not ("save" in game) or game.save == null:
		return false
	return bool(game.save.data.settings.get("deck_hidden", false))

func _deck_on() -> bool:
	return portrait and not _deck_hidden()

func _layout() -> void:
	var S := get_viewport_rect().size
	var win := Vector2(get_window().size)
	var f := win / S if get_window().content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS else Vector2.ONE
	portrait = S.y > S.x * 1.05
	var r := Rect2(Vector2.ZERO, S)
	if portrait:
		# the screen sits inside a bezel, a little in from the console's edges
		# 0.8.38: the controls sit at the bottom like a keyboard (thumb
		# reach) and the screen grows taller into the space above them, up
		# to MAX_TALL (height / width); the game simply sees more world.
		# 0.8.41 (owner): almost no side border; the top border earns its place
		# as an arcade marquee (neon name + Tailwind lights), and the strip
		# under the screen holds the power button and a score display
		var gw := S.x * 0.985
		var gx := (S.x - gw) * 0.5
		var top := S.x * MARQUEE
		var strip := S.x * STRIP
		_u = _deck_u(S)
		var deck_h := _u * DECK_U
		# 0.8.41 (owner screenshots): in a not-so-tall window the controls
		# overlapped the screen. Shrink them to fit (down to 60 %), and if even
		# that doesn't fit, use the normal full-screen layout instead.
		if not _deck_hidden():
			var avail := S.y - top - strip - S.x * 0.02 - gw * 9.0 / 16.0
			if avail < deck_h * 0.6:
				portrait = false
			elif avail < deck_h:
				_u *= avail / deck_h
				deck_h = avail
		var room := S.y - top - strip - S.x * 0.02 - (0.0 if _deck_hidden() else deck_h)
		if _deck_hidden():
			room -= S.x * 0.14            # the "Show controls" pill
		var gh := clampf(room, gw * 9.0 / 16.0, gw * _max_tall())
		r = Rect2(gx, (S.y - gh) * 0.42, gw, gh) if _deck_hidden() else Rect2(gx, top, gw, gh)
		deck_rect = Rect2(0, S.y - deck_h, S.x, deck_h)
		if not portrait:
			r = Rect2(Vector2.ZERO, S)
			deck_rect = Rect2()
	else:
		deck_rect = Rect2()
	game_rect = r
	_aa = S.x / maxf(win.x, 1.0) * 1.1
	view.position = r.position
	view.size = r.size
	var logical := Vector2i(r.size.round())
	var px := Vector2i((r.size * f).round())
	if sub.size_2d_override != logical:
		sub.size_2d_override = logical
	if sub.size != px:
		sub.size = px

func _process(dt: float) -> void:
	_t += dt
	_layout()
	if game == null or not ("touch" in game) or game.touch == null:
		return
	var on := _deck_on()
	game.touch.deck_mode = on
	game.set_meta("deck_active", on)
	# which controls: game controls only while actually running
	var want := "game" if (str(game.state) in GAME_STATES and not game.loading) else "menu"
	if want != _mode:
		_mode = want
		_swap_t = 0.0
		_release_all()
	_swap_t += dt
	if _power_t >= 0.0:
		_power_t += dt
		if _power_t >= POWER_HOLD:
			_power_t = -1.0
			_release_all()
			_buzz(60, 0.9)
			game.quit_game()
	_over.queue_redraw()
	_mode_k = move_toward(_mode_k, 1.0 if _mode == "game" else 0.0, dt / 0.28)
	# held arrows repeat like a keyboard
	for zn in _repeat.keys():
		if _t >= float(_repeat[zn][0]):
			_repeat[zn][0] = _t + 0.11
			_key(int(_repeat[zn][1]), true, true)
	queue_redraw()

# ------------------------------------------------------------------ input
func _to_game(ev: InputEvent) -> InputEvent:
	var k := Vector2(sub.size) / game_rect.size
	return ev.xformed_by(Transform2D.IDENTITY.translated(-game_rect.position).scaled(k))

func _gui_input(ev: InputEvent) -> void:
	# controller buttons first (portrait), everything else goes to the game
	if portrait and _deck_event(ev):
		accept_event()
		return
	if ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if not game_rect.has_point(ev.position) and ev.is_pressed():
			return
	sub.push_input(_to_game(ev), false)

func _unhandled_input(ev: InputEvent) -> void:
	# keys, gamepad and anything else not positional
	if not (ev is InputEventMouse or ev is InputEventScreenTouch or ev is InputEventScreenDrag or ev is InputEventGesture):
		sub.push_input(ev, false)
		get_viewport().set_input_as_handled()

func _key(code: int, pressed: bool, echo := false) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = pressed
	k.echo = echo
	# through Input, exactly like a real key (menus also read Input's key
	# state); it then reaches the game via _unhandled_input below
	Input.parse_input_event(k)

func _zones() -> Dictionary:
	# laid out in deck units from the top: chip 0.25-0.67, pad + buttons
	# around 2.95, Hide / Pause pills at 5.35, a little room for the
	# phone's gesture bar below
	var d := deck_rect
	var u := _u if _u > 0.0 else _deck_u(get_viewport_rect().size)
	var cy := d.position.y + u * 2.95
	return {
		"u": u,
		"dpad": Vector2(d.position.x + d.size.x * 0.26, cy),
		"b": Vector2(d.position.x + d.size.x * 0.64, cy + u * 0.55),
		"a": Vector2(d.position.x + d.size.x * 0.82, cy - u * 0.55),
		"hide": Rect2(d.position.x + d.size.x * 0.5 - u * 1.85, d.position.y + u * 5.35, u * 1.6, u * 0.55),
		"pause": Rect2(d.position.x + d.size.x * 0.5 + u * 0.25, d.position.y + u * 5.35, u * 1.6, u * 0.55),
	}

func _zone_at(p: Vector2) -> String:
	if portrait and _can_power() and p.distance_to(_power_pos()) < get_viewport_rect().size.x * 0.045:
		return "power"
	if _deck_hidden():
		return "show" if _pill_rect.grow(20).has_point(p) else ""
	if not deck_rect.has_point(p):
		return ""
	var z := _zones()
	var u: float = z.u
	if (z.hide as Rect2).grow(18).has_point(p):
		return "hide"
	if (z.pause as Rect2).grow(18).has_point(p):
		return "pause" if _mode == "game" else ""
	if p.distance_to(z.a) < u * 0.95:
		return "a"
	if p.distance_to(z.b) < u * 0.95:
		return "b"
	var v: Vector2 = p - z.dpad
	if v.length() < u * 2.1:
		if absf(v.x) > absf(v.y):
			return "right" if v.x > 0 else "left"
		return "down" if v.y > 0 else "up"
	return ""

func _deck_event(ev: InputEvent) -> bool:
	var id := -1
	var pos := Vector2.ZERO
	var down := false
	var drag := false
	if ev is InputEventScreenTouch:
		id = ev.index
		pos = ev.position
		down = ev.pressed
	elif ev is InputEventScreenDrag:
		id = ev.index
		pos = ev.position
		drag = true
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
		id = 1000
		pos = ev.position
		down = ev.pressed
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION and _held.has(1000):
		id = 1000
		pos = ev.position
		drag = true
	else:
		return false
	if drag:
		if not _held.has(id):
			return false
		# slide a thumb around the D-pad without lifting it
		var zn2 := _zone_at(pos)
		if zn2 in ["up", "down", "left", "right"] and zn2 != _held[id] and _held[id] in ["up", "down", "left", "right"]:
			_up(_held[id])
			_held[id] = zn2
			_down(zn2)
		return true
	if down:
		var zn := _zone_at(pos)
		if zn == "":
			return false
		_held[id] = zn
		_down(zn)
		return true
	if _held.has(id):
		_up(_held[id])
		_held.erase(id)
		return true
	return false

const KEYS := {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "a": KEY_ENTER, "b": KEY_ESCAPE}
const GAME_ZONES := {"up": "jump", "down": "down", "a": "gust", "b": "letter"}

func _can_power() -> bool:
	return game != null and game.has_method("can_quit") and game.can_quit()

func _power_pos() -> Vector2:
	var S := get_viewport_rect().size
	return Vector2(game_rect.position.x + S.x * 0.045, game_rect.end.y + S.x * STRIP * 0.5)

## 0.8.41: a tiny buzz under the thumb, like a real button (Settings ›
## Controls › Vibration). Phones only; ignored where there is no motor.
func _buzz(ms: int, amp := 0.5) -> void:
	if game == null or not ("save" in game) or game.save == null:
		return
	if not bool(game.save.data.settings.get("vibration", true)):
		return
	Input.vibrate_handheld(ms, amp)

func _down(zn: String) -> void:
	_buzz(14 if zn in ["up", "down", "left", "right"] else 22, 0.45)
	match zn:
		"power":
			_power_t = 0.0
			return
		"hide":
			_set_hidden(true)
			return
		"show":
			_set_hidden(false)
			return
		"pause":
			game.toggle_pause()
			return
	if _mode == "game":
		if GAME_ZONES.has(zn):
			game.touch.deck_press(GAME_ZONES[zn])
		return
	if KEYS.has(zn):
		_key(KEYS[zn], true)
		if zn in ["up", "down", "left", "right"]:
			_repeat[zn] = [_t + 0.4, KEYS[zn]]

func _up(zn: String) -> void:
	_repeat.erase(zn)
	if zn == "power":
		_power_t = -1.0   # let go early: nothing happens
		return
	if _mode == "game":
		if GAME_ZONES.has(zn):
			game.touch.deck_release(GAME_ZONES[zn])
		return
	if KEYS.has(zn):
		_key(KEYS[zn], false)

func _release_all() -> void:
	for id in _held.keys():
		_up(_held[id])
	_held.clear()
	_repeat.clear()
	if game != null and game.touch != null:
		game.touch.release_all()

func _set_hidden(h: bool) -> void:
	game.save.data.settings.deck_hidden = h
	game.save.save()
	_release_all()

func _pressed(zn: String) -> bool:
	for id in _held:
		if _held[id] == zn:
			return true
	return false

# ------------------------------------------------------------------ console art
## Smooth shapes: a filled polygon plus a one-pixel anti-aliased rim in the
## same colour (Godot fills polygons without anti-aliasing).
func _fill(pts: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(pts, col)
	draw_polyline(_closed(pts), col, _aa, true)

func _disc(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, col, true, -1.0, true)

func _rr(r: Rect2, rad: float, col: Color) -> void:
	_fill(Art.rrect(r, rad, 8), col)

func _draw() -> void:
	if not portrait:
		return
	var S := get_viewport_rect().size
	var font: Font = game.font if game != null and "font" in game and game.font != null else ThemeDB.fallback_font
	# modern matte body: even rounded corners, soft vertical gradient, a faint
	# top highlight
	draw_rect(Rect2(Vector2.ZERO, S), Color(0.03, 0.03, 0.06))
	var body := Art.rrect(Rect2(Vector2(2, 2), S - Vector2(4, 4)), S.x * 0.06, 10)
	var cols := PackedColorArray()
	for p in body:
		cols.append(BODY_TOP.lerp(BODY_BOT, clampf(p.y / S.y, 0.0, 1.0)))
	draw_polygon(body, cols)
	draw_polyline(_closed(body), Color(1, 1, 1, 0.07), _aa * 2.0, true)
	# 0.8.46: a moulded edge: light catches the top rim, the lower rim falls
	# into shadow, and a soft sheen runs down the left side
	var rim := Art.rrect(Rect2(Vector2(S.x * 0.012, S.x * 0.012), S - Vector2(S.x * 0.024, S.x * 0.024)), S.x * 0.052, 10)
	var top_rim := PackedVector2Array()
	var low_rim := PackedVector2Array()
	for q in rim:
		if q.y < S.y * 0.5:
			top_rim.append(q)
		else:
			low_rim.append(q)
	if top_rim.size() > 1:
		draw_polyline(top_rim, Color(1, 1, 1, 0.06), _aa * 3.0, true)
	if low_rim.size() > 1:
		draw_polyline(low_rim, Color(0, 0, 0, 0.35), _aa * 3.0, true)
	var sheen := PackedColorArray([Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.035)])
	draw_polygon(PackedVector2Array([Vector2(S.x * 0.02, S.y * 0.08), Vector2(S.x * 0.09, S.y * 0.08), Vector2(S.x * 0.09, S.y * 0.92), Vector2(S.x * 0.02, S.y * 0.92)]), sheen)
	# glass front: marquee + screen + strip are one dark glass panel
	var g := game_rect
	var pad := (S.x - g.size.x) * 0.5
	var b := Rect2(Vector2(pad * 0.5, pad * 0.5), Vector2(S.x - pad, g.end.y + S.x * STRIP - pad * 0.5))
	_rr(b.grow(S.x * 0.004), S.x * 0.05, Color(0, 0, 0, 0.45))
	_rr(b, S.x * 0.048, BEZEL)
	# a diagonal glass reflection across the top-left of the panel
	_fill(PackedVector2Array([b.position + Vector2(S.x * 0.08, 0), b.position + Vector2(S.x * 0.30, 0), b.position + Vector2(S.x * 0.12, S.x * MARQUEE), b.position + Vector2(-S.x * 0.10 + S.x * 0.08, S.x * MARQUEE)]), Color(1, 1, 1, 0.025))
	_draw_marquee(S, font, Rect2(b.position.x, b.position.y, b.size.x, g.position.y - b.position.y))
	_draw_lcd(S, font, Rect2(g.position.x + S.x * 0.10, g.end.y + S.x * 0.014, g.size.x - S.x * 0.115, S.x * STRIP - S.x * 0.028))
	_draw_power(S, font)
	if game == null or game.loading:
		return
	if _deck_hidden():
		_pill_rect = Rect2(S.x * 0.5 - S.x * 0.12, b.end.y + S.x * 0.05, S.x * 0.24, S.x * 0.045)
		_rr(_pill_rect, _pill_rect.size.y * 0.5, PLASTIC)
		draw_string(font, _pill_rect.position + Vector2(0, _pill_rect.size.y * 0.68), tr("Show controls"), HORIZONTAL_ALIGNMENT_CENTER, _pill_rect.size.x, int(S.x * 0.02), Color(1, 1, 1, 0.8))
		return
	var z := _zones()
	var u: float = z.u
	var k := ease(_mode_k, -2.0)   # 0 menu .. 1 game, eased
	var bounce := 1.0 + 0.08 * sin(clampf(_swap_t / 0.3, 0.0, 1.0) * PI)
	# a thin accent line where the deck begins, glowing in the mode's colour
	var chip_c := GREEN if _mode == "game" else ORANGE
	var ly := deck_rect.position.y + u * 0.08
	draw_line(Vector2(S.x * 0.08, ly), Vector2(S.x * 0.92, ly), Color(chip_c, 0.10), u * 0.06, true)
	draw_line(Vector2(S.x * 0.30, ly), Vector2(S.x * 0.70, ly), Color(chip_c, 0.35), _aa * 2.0, true)
	# mode chip: a small rounded tag with a status dot
	var chip := "GAME CONTROLS" if _mode == "game" else "MENU CONTROLS"
	var cw := u * 2.8
	var cr := Rect2(deck_rect.position.x + deck_rect.size.x * 0.5 - cw * 0.5, deck_rect.position.y + u * 0.3, cw, u * 0.42)
	_rr(cr, cr.size.y * 0.5, Color(chip_c, 0.14))
	_disc(cr.position + Vector2(cr.size.y * 0.55, cr.size.y * 0.5), cr.size.y * 0.14, Color(chip_c, 0.6 + 0.4 * sin(_t * 3.0)))
	draw_string(font, cr.position + Vector2(cr.size.y * 0.3, cr.size.y * 0.7), tr(chip), HORIZONTAL_ALIGNMENT_CENTER, cw, int(u * 0.19), Color(chip_c, 0.9))
	_draw_dpad(z.dpad, u * bounce, k, font)
	_draw_ab(z, u, k, bounce, font)
	_pill(z.hide, "HIDE", 1.0, _pressed("hide"), font, u)
	_pill(z.pause, "PAUSE", k, _pressed("pause"), font, u)
	# speaker: holes that glow softly with the music's loudness
	var lvl := clampf((AudioServer.get_bus_peak_volume_left_db(0, 0) + 42.0) / 36.0, 0.0, 1.0)
	_speaker_lvl = lerpf(_speaker_lvl, lvl, 0.35)
	var sp := Vector2(deck_rect.end.x - u * 1.9, deck_rect.position.y + u * 5.3)
	for row in 3:
		for col in 5:
			var hp := sp + Vector2(col * u * 0.26 + (row % 2) * u * 0.13, row * u * 0.24)
			_disc(hp + Vector2(0, u * 0.012), u * 0.07, Color(1, 1, 1, 0.05))   # lit lower lip of each hole
			_disc(hp, u * 0.065, Color(0, 0, 0, 0.7))
			_disc(hp, u * 0.035, Color(TEAL, 0.06 + 0.40 * _speaker_lvl * (0.6 + 0.4 * sin(_t * 9.0 + col + row * 2.0))))
	# a small embossed studio mark under the speaker (light edge + dark face)
	var mark := sp + Vector2(-u * 0.1, u * 0.95)
	draw_string(font, mark + Vector2(0, u * 0.012), "BADCOOL", HORIZONTAL_ALIGNMENT_LEFT, -1, int(u * 0.17), Color(1, 1, 1, 0.08))
	draw_string(font, mark, "BADCOOL", HORIZONTAL_ALIGNMENT_LEFT, -1, int(u * 0.17), Color(0, 0, 0, 0.35))
	# four screws in the deck's corners
	for sc in [Vector2(u * 0.45, deck_rect.position.y + u * 0.45), Vector2(S.x - u * 0.45, deck_rect.position.y + u * 0.45),
			Vector2(u * 0.45, deck_rect.end.y - u * 0.45), Vector2(S.x - u * 0.45, deck_rect.end.y - u * 0.45)]:
		_disc(sc + Vector2(0, u * 0.02), u * 0.1, Color(1, 1, 1, 0.05))
		_disc(sc, u * 0.1, Color(0, 0, 0, 0.45))
		_disc(sc, u * 0.075, PLASTIC.darkened(0.15))
		draw_line(sc + Vector2(-u * 0.045, -u * 0.045), sc + Vector2(u * 0.045, u * 0.045), Color(0, 0, 0, 0.5), _aa * 1.6, true)

## The top border as an arcade marquee: the game's name in soft neon, and
## four Tailwind lights (lit by tier in a run, a slow chase in menus).
func _draw_marquee(S: Vector2, font: Font, r: Rect2) -> void:
	var cy := r.position.y + r.size.y * 0.56
	var fs := int(S.x * 0.040)
	var flick := 0.92 + 0.08 * sin(_t * 1.7) * sin(_t * 5.3)
	var title := "KAVI"
	var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tx := r.position.x + S.x * 0.06
	for gl in [[0.30, 6.0], [0.18, 3.0]]:
		draw_string_outline(font, Vector2(tx, cy + fs * 0.35), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(S.x * 0.004 * gl[1]), Color(ORANGE, gl[0] * flick))
	draw_string(font, Vector2(tx, cy + fs * 0.35), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.93, 0.82, flick))
	draw_string(font, Vector2(tx + tw + S.x * 0.02, cy + fs * 0.28), "LETTERS TO LIA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(S.x * 0.019), Color(TEAL, 0.75 * flick))
	# Tailwind lights
	var tier := 0
	if game != null and not game.loading and str(game.state) in ["run", "recovery", "rescue", "junction", "paused"]:
		tier = int(game.tw.tier())
	var lx := r.end.x - S.x * 0.06
	draw_string(font, Vector2(lx - S.x * 0.20, cy - S.x * 0.019), tr("TAILWIND"), HORIZONTAL_ALIGNMENT_RIGHT, S.x * 0.20 + S.x * 0.012, int(S.x * 0.014), Color(1, 1, 1, 0.35))
	for i in 4:
		var c := Vector2(lx - (3 - i) * S.x * 0.034, cy + S.x * 0.006)
		var on := 0.0
		if tier > 0:
			on = 1.0 if i < tier else 0.0
		else:
			on = 0.5 + 0.5 * sin(_t * 2.2 - i * 0.9)
			on *= 0.35
		var lc: Color = [TEAL, GREEN, ORANGE, PINK][i]
		_disc(c, S.x * 0.011, Color(0, 0, 0, 0.6))
		if on > 0.02:
			_disc(c, S.x * 0.017, Color(lc, 0.14 * on))
		_disc(c, S.x * 0.008, Color(lc, 0.15 + 0.85 * on))

## Score display under the screen, like an arcade cabinet's LCD: in menus the
## wallet and best score, in a run the live score, metres and Tailwind.
func _draw_lcd(S: Vector2, font: Font, r: Rect2) -> void:
	_rr(r, r.size.y * 0.22, LCD_BG)
	_rr(Rect2(r.position + Vector2(0, r.size.y * 0.06), Vector2(r.size.x, r.size.y * 0.12)).grow(-r.size.y * 0.1), r.size.y * 0.06, Color(1, 1, 1, 0.03))
	if game == null or game.loading or not ("save" in game) or game.save == null:
		return
	var fields: Array = []
	if str(game.state) in ["run", "recovery", "rescue", "junction", "paused", "fail"]:
		var m := int(maxf(game.sim.x - game.dist_start, 0.0) / 40.0) if "sim" in game and game.sim != null else 0
		fields = [["SCORE", "%06d" % int(game.score)], ["M", "%04d" % mini(m, 9999)], ["STAMPS", "%04d" % mini(int(game.save.data.stamps), 9999)]]
	else:
		fields = [["STAMPS", "%04d" % mini(int(game.save.data.stamps), 9999)], ["SPARKS", "%03d" % mini(int(game.save.data.sparks), 999)], ["HI-SCORE", "%06d" % mini(int(game.best_any()), 999999)]]
	var n := fields.size()
	var cw := r.size.x / n
	# 0.8.46 (owner: console mode needed polish): bigger slanted digits, and
	# leading zeros blank like a real LCD (only their faint ghosts show)
	var dh := r.size.y * 0.52
	for i in n:
		var x0 := r.position.x + cw * i
		draw_string(font, Vector2(x0 + r.size.y * 0.25, r.position.y + r.size.y * 0.30), tr(fields[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(r.size.y * 0.19), Color(LCD_ON, 0.5))
		var digits: String = fields[i][1]
		var dw := dh * 0.52
		var dx := x0 + r.size.y * 0.25
		var lead := true
		for j in digits.length():
			var dgt := int(digits[j])
			if dgt != 0 or j == digits.length() - 1:
				lead = false
			_seg(Vector2(dx, r.position.y + r.size.y * 0.38), dw, dh, -1 if lead else dgt)
			dx += dw * 1.32
		if i > 0:
			draw_line(Vector2(x0, r.position.y + r.size.y * 0.2), Vector2(x0, r.end.y - r.size.y * 0.2), Color(LCD_ON, 0.10), _aa * 1.5, true)

## One seven-segment digit; unlit segments stay as faint ghosts (real LCD).
## 0.8.46: proper tapered segments with a slight italic slant (they were plain
## lines), a soft glow on lit ones. d = -1 draws a blank digit (ghosts only).
func _seg(p: Vector2, w: float, h: float, d: int) -> void:
	const MAP := [0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F]
	var bits: int = MAP[clampi(d, 0, 9)] if d >= 0 else 0
	var t := w * 0.2
	var hh := h * 0.5
	var g := t * 0.18   # gap between segments
	var segs := [
		[Vector2(g, 0), Vector2(w - g, 0)],                 # a
		[Vector2(w, g), Vector2(w, hh - g)],                # b
		[Vector2(w, hh + g), Vector2(w, h - g)],            # c
		[Vector2(g, h), Vector2(w - g, h)],                 # d
		[Vector2(0, hh + g), Vector2(0, h - g)],            # e
		[Vector2(0, g), Vector2(0, hh - g)],                # f
		[Vector2(g, hh), Vector2(w - g, hh)],               # g
	]
	for i in 7:
		var on := ((bits >> i) & 1) == 1
		var a: Vector2 = segs[i][0]
		var b2: Vector2 = segs[i][1]
		var dir := (b2 - a).normalized()
		var nrm := dir.orthogonal() * t * 0.5
		var tip := dir * t * 0.5
		var pts := PackedVector2Array([a, a + tip + nrm, b2 - tip + nrm, b2, b2 - tip - nrm, a + tip - nrm])
		for k in pts.size():
			pts[k] = p + Vector2(pts[k].x + (h - pts[k].y) * 0.10, pts[k].y)   # italic slant
		var col := Color(LCD_ON, 0.95) if on else Color(LCD_ON, 0.06)
		if on:
			var c0 := (pts[0] + pts[3]) * 0.5
			draw_line(pts[0].lerp(c0, 0.2), pts[3].lerp(c0, 0.2), Color(LCD_ON, 0.16), t * 2.4, true)
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, col, _aa, true)

## Power: a round button with the power symbol and a status light. Hold it
## (a ring fills) to save and quit; letting go early does nothing.
func _draw_power(S: Vector2, font: Font) -> void:
	var c := _power_pos()
	var r := S.x * 0.024
	if not _can_power():
		var glow := 0.75 + 0.25 * sin(_t * 2.0)
		_disc(c, r * 0.5, Color(TEAL, 0.25 * glow))
		_disc(c, r * 0.25, Color(TEAL, glow))
		return
	var held := _power_t >= 0.0
	var f := clampf(_power_t / POWER_HOLD, 0.0, 1.0) if held else 0.0
	_disc(c + Vector2(0, r * 0.12), r, INK)
	_disc(c, r, PLASTIC.lightened(0.08) if held else PLASTIC)
	var ic := Color(TEAL, 0.75 + 0.25 * sin(_t * 2.0)) if not held else Color(1.0, 0.45, 0.35)
	draw_arc(c, r * 0.48, -PI * 0.5 + 0.7, PI * 1.5 - 0.7, 20, ic, r * 0.13, true)
	draw_line(c + Vector2(0, -r * 0.62), c + Vector2(0, -r * 0.12), ic, r * 0.13, true)
	if held:
		draw_arc(c, r * 1.25, -PI * 0.5, -PI * 0.5 + TAU * f, 40, Color(1.0, 0.45, 0.35), r * 0.16, true)
		draw_string(font, c + Vector2(r * 1.7, r * 0.35), tr("Hold to turn off"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(S.x * 0.02), Color(1, 1, 1, 0.75))

## Above the game: round the screen's corners like modern glass.
func _draw_over() -> void:
	if not portrait:
		return
	var g := game_rect
	var rad := get_viewport_rect().size.x * 0.022
	for e in [[g.position, Vector2(1, 1)], [Vector2(g.end.x, g.position.y), Vector2(-1, 1)], [g.end, Vector2(-1, -1)], [Vector2(g.position.x, g.end.y), Vector2(1, -1)]]:
		var corner: Vector2 = e[0]
		var d: Vector2 = e[1]
		var center := corner + d * rad
		var pts := PackedVector2Array([corner])
		var a0 := atan2(-d.y, -d.x)
		for i in 9:
			var a := a0 - PI * 0.25 + PI * 0.5 * i / 8.0
			pts.append(center + Vector2(cos(a), sin(a)) * rad)
		_over.draw_colored_polygon(pts, BEZEL)
		_over.draw_arc(center, rad, a0 - PI * 0.25, a0 + PI * 0.25, 9, BEZEL, _aa, true)
	# a faint glass sheen across the top
	_over.draw_line(g.position + Vector2(rad, 2), Vector2(g.end.x - rad, g.position.y + 2), Color(1, 1, 1, 0.05), 3.0, true)

func _draw_dpad(c: Vector2, u: float, k: float, font: Font) -> void:
	var L := u * 1.35
	var w := u * 0.95
	# 0.8.41: the cross sits in a soft round well, like a real handheld
	_disc(c, L * 1.18, Color(0, 0, 0, 0.16))
	draw_arc(c, L * 1.18, PI * 0.15, PI * 0.85, 32, Color(1, 1, 1, 0.05), _aa * 2.0, true)
	for r in [Rect2(c.x - w * 0.5, c.y - L, w, L * 2.0), Rect2(c.x - L, c.y - w * 0.5, L * 2.0, w)]:
		_rr(r.grow(u * 0.1), u * 0.28, Color(0, 0, 0, 0.35))
	for r in [Rect2(c.x - w * 0.5, c.y - L, w, L * 2.0), Rect2(c.x - L, c.y - w * 0.5, L * 2.0, w)]:
		_rr(Rect2(r.position + Vector2(0, u * 0.1), r.size), u * 0.22, INK)
	for r in [Rect2(c.x - w * 0.5, c.y - L, w, L * 2.0), Rect2(c.x - L, c.y - w * 0.5, L * 2.0, w)]:
		_rr(r, u * 0.22, PLASTIC)
	# a soft top sheen on the cross
	_rr(Rect2(c.x - w * 0.5 + u * 0.08, c.y - L + u * 0.06, w - u * 0.16, u * 0.18), u * 0.09, Color(1, 1, 1, 0.06))
	_disc(c, u * 0.24, PLASTIC.darkened(0.22))
	for e in [["up", Vector2(0, -1)], ["down", Vector2(0, 1)], ["left", Vector2(-1, 0)], ["right", Vector2(1, 0)]]:
		var dir: Vector2 = e[1]
		var arm := c + dir * L * 0.62
		var on := _pressed(e[0])
		var col := Color(1, 1, 1, 0.88)
		if e[0] == "up":
			col = col.lerp(TEAL, k)
		elif e[0] == "down":
			col = col.lerp(PINK, k)
		else:
			col.a = lerpf(0.88, 0.22, k)   # left / right do nothing in a run
		if on:
			_disc(arm, w * 0.75, Color(col, 0.12))
			_rr(Rect2(arm - Vector2(w, w) * 0.42, Vector2(w, w) * 0.84), u * 0.16, Color(col, 0.3))
		var tip := arm + dir * u * 0.2
		var side := Vector2(-dir.y, dir.x) * u * 0.2
		_fill(PackedVector2Array([tip, arm - dir * u * 0.12 + side, arm - dir * u * 0.12 - side]), col)
	var fs := int(u * 0.22)
	if k > 0.01:
		draw_string(font, Vector2(c.x - u * 1.5, c.y - L - u * 0.25), tr("HOP"), HORIZONTAL_ALIGNMENT_CENTER, u * 3.0, fs, Color(TEAL, k))
		draw_string(font, Vector2(c.x - u * 1.5, c.y + L + u * 0.5), tr("SCOOT"), HORIZONTAL_ALIGNMENT_CENTER, u * 3.0, fs, Color(PINK, k))

func _draw_ab(z: Dictionary, u: float, k: float, bounce: float, font: Font) -> void:
	var a: Vector2 = z.a
	var b: Vector2 = z.b
	# soft rounded recess behind the two buttons
	var mid := (a + b) * 0.5
	var ang := (a - b).angle()
	var len := a.distance_to(b)
	var recess := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var ex := Vector2(cos(t) * (len * 0.5 + u * 0.95), sin(t) * u * 0.95)
		recess.append(mid + ex.rotated(ang))
	_fill(recess, Color(0, 0, 0, 0.18))
	var fs := int(u * 0.22)
	for e in [["a", a, ORANGE.lerp(GREEN, k), "OK", "GUST"], ["b", b, LILAC.lerp(ORANGE, k), "BACK", "LETTER"]]:
		var c: Vector2 = e[1]
		var col: Color = e[2]
		var on: bool = _pressed(e[0]) or (k > 0.5 and game.touch.flash("gust" if e[0] == "a" else "letter") > 0.5)
		var r := u * 0.74 * bounce
		var drop := u * (0.03 if on else 0.1)
		var top := c + Vector2(0, u * 0.1 - drop)
		if on:
			_disc(top, r * 1.45, Color(col, 0.10))
			_disc(top, r * 1.22, Color(col, 0.16))
		_disc(c + Vector2(0, u * 0.1), r, col.darkened(0.55))
		_disc(top, r, col.darkened(0.25 if on else 0.08))
		_disc(top + Vector2(0, -r * 0.08), r * 0.86, col.lightened(0.04 if on else 0.1))
		draw_arc(top + Vector2(-r * 0.1, -r * 0.14), r * 0.62, PI * 1.05, PI * 1.5, 16, Color(1, 1, 1, 0.45), r * 0.07, true)
		var ic := top
		if e[0] == "a":
			if k < 0.99:
				draw_polyline(PackedVector2Array([ic + Vector2(-r * 0.3, 0), ic + Vector2(-r * 0.08, r * 0.24), ic + Vector2(r * 0.34, -r * 0.24)]), Color(1, 1, 1, 0.95 * (1.0 - k)), r * 0.13, true)
			if k > 0.01:
				for i in 3:
					draw_arc(ic + Vector2(-r * 0.25 + i * r * 0.16, 0), r * (0.2 + i * 0.12), -0.8, 0.8, 14, Color(1, 1, 1, 0.92 * k), r * 0.08, true)
		else:
			if k < 0.99:
				draw_arc(ic + Vector2(r * 0.05, r * 0.02), r * 0.3, -PI * 0.5, PI * 0.5, 16, Color(1, 1, 1, 0.95 * (1.0 - k)), r * 0.11, true)
				_fill(PackedVector2Array([ic + Vector2(-r * 0.32, -r * 0.28), ic + Vector2(0.0, -r * 0.48), ic + Vector2(0.0, -r * 0.08)]), Color(1, 1, 1, 0.95 * (1.0 - k)))
			if k > 0.01:
				var s := r * 0.034
				_fill(PackedVector2Array([ic + Vector2(16, 0) * s, ic + Vector2(-13, -11) * s, ic + Vector2(-6, 0) * s, ic + Vector2(-13, 11) * s]), Color(1, 1, 1, 0.92 * k))
				for i in 3:
					_disc(c + Vector2((-1 + i) * u * 0.2, u * 1.05), u * 0.055, Color(1.0, 0.85, 0.4, (0.9 if i < int(game.touch.letters) else 0.18) * k))
		var ly: float = c.y + r + u * (0.55 if e[0] == "a" else 0.62) + (u * 0.2 if e[0] == "b" else 0.0)
		draw_string(font, Vector2(c.x - u * 1.5, ly), tr(e[3]), HORIZONTAL_ALIGNMENT_CENTER, u * 3.0, fs, Color(1, 1, 1, 0.6 * (1.0 - k)))
		draw_string(font, Vector2(c.x - u * 1.5, ly), tr(e[4]), HORIZONTAL_ALIGNMENT_CENTER, u * 3.0, fs, Color(1, 1, 1, 0.6 * k))

## Hide / Pause: rubber pills in a moulded slot (0.8.46 polish, was a flat
## grey lozenge): the slot is cut into the shell, the pill sits proud of it
## with a soft shadow, a glossy top and a lit upper edge; pressed, it sinks
## into the slot and the gloss dims.
func _pill(r: Rect2, text: String, alpha: float, on: bool, font: Font, u: float) -> void:
	if alpha < 0.02:
		return
	var c := r.get_center()
	var rot := -0.42
	var base := Art.rrect(Rect2(-r.size * 0.5, r.size), r.size.y * 0.5, 10)
	var slot := PackedVector2Array()
	var shadow := PackedVector2Array()
	var body := PackedVector2Array()
	var gloss := PackedVector2Array()
	var rim := PackedVector2Array()
	var sink := u * (0.035 if on else 0.0)
	for q in base:
		slot.append(c + (q * Vector2(1.1, 1.32)).rotated(rot))
		shadow.append(c + (q * 0.98).rotated(rot) + Vector2(0, u * 0.07))
		body.append(c + (q * 0.94).rotated(rot) + Vector2(0, sink - u * 0.02))
		if q.y < 0.0:
			rim.append(c + (q * 0.9).rotated(rot) + Vector2(0, sink - u * 0.02))
		gloss.append(c + (q * Vector2(0.8, 0.42) + Vector2(0, -r.size.y * 0.16)).rotated(rot) + Vector2(0, sink - u * 0.02))
	_fill(slot, Color(BODY_BOT.darkened(0.45), alpha))
	if not on:
		_fill(shadow, Color(INK, 0.75 * alpha))
	var pc := PLASTIC.lightened(0.02 if on else 0.08)
	_fill(body, Color(pc, alpha))
	_fill(gloss, Color(1, 1, 1, (0.05 if on else 0.11) * alpha))
	if rim.size() > 1:
		draw_polyline(rim, Color(1, 1, 1, (0.10 if on else 0.22) * alpha), maxf(1.0, u * 0.025), true)
	# the label, debossed into the shell under the slot
	var lp := Vector2(r.position.x, r.end.y + u * 0.42)
	var fs := int(u * 0.2)
	draw_string(font, lp + Vector2(0, maxf(1.0, u * 0.015)), tr(text), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(INK, 0.7 * alpha))
	draw_string(font, lp, tr(text), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, 0.62 * alpha))

static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var c := p.duplicate()
	c.append(p[0])
	return c
