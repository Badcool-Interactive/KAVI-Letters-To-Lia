extends RefCounted
## Maintenance mini-game: the shared interface (Maintenance Phase I, 0.8.44).
##
## Every repair task extends this file and is registered in Maint.TASKS. The
## encounter controller (maint.gd) and the device panel (maint_panel.gd) only
## talk to this interface, so a new task (antenna, battery, frequency...) is
## one new file plus one registry line; the controller never changes.
##
## Rules for every task (the brief: breaks must feel like breaks):
## - no timers, no fail state, wrong moves cost nothing and can be undone;
## - always solvable from any state (solve_step() proves it in the tests);
## - pointer (mouse / touch) and keys / D-pad / gamepad both work;
## - state is never shown by colour alone (symbols and words too).

const Art = preload("res://scripts/art.gd")

const INK := Color(0.05, 0.06, 0.11)
const CASE := Color(0.10, 0.12, 0.20)
const CASE_HI := Color(0.17, 0.20, 0.31)
const CREAM := Color(1.0, 0.96, 0.88)
const DIM := Color(1.0, 0.96, 0.88, 0.45)
const OK := Color(0.45, 1.0, 0.82)        # teal: restored / connected
const WAIT := Color(1.0, 0.70, 0.32)      # amber: needs attention
const METAL := Color(0.62, 0.66, 0.74)

signal sound(name: String, pitch: float, vol_db: float)

var done := false
var title := ""          # big line on the panel, e.g. "Restore power"
var hint := ""           # how to do it, e.g. "Flip every switch to ON"
var p: Dictionary = {}   # parameters (counts, lengths); see each task
var rng := RandomNumberGenerator.new()
var area := Rect2()      # where the task draws, in panel pixels
var cursor := 0          # keyboard / D-pad focus
var keys_used := false   # show the focus ring only once keys are used
var t := 0.0
var font: Font
var font_body: Font

## Build a fresh random puzzle. Must never start already solved.
func setup(_params: Dictionary, seed_v: int) -> void:
	p = _params
	rng.seed = seed_v

func layout(r: Rect2) -> void:
	area = r

func tick(dt: float) -> void:
	t += dt

func draw(_ci: CanvasItem) -> void:
	pass

## Pointer: kind is "down", "drag" or "up"; pos in panel pixels.
func pointer(_pos: Vector2, _kind: String) -> void:
	pass

## Keys / D-pad: move the focus. Then activate() = A / Enter / Space.
func nav(_d: Vector2i) -> void:
	keys_used = true

func activate() -> void:
	keys_used = true

## For tests and the capture autopilot: make one correct move.
func solve_step() -> void:
	pass

## One short line for the footer: what the keys do right now.
func key_help() -> String:
	return "Arrows to choose  ·  Enter / A to use"

func _snd(name: String, pitch := 1.0, vol := 0.0) -> void:
	sound.emit(name, pitch, vol)

func _finish() -> void:
	if not done:
		done = true
		_snd("restore_small", 1.0, -4.0)

# ---------------------------------------------------------------- drawing helpers
func _txt(ci: CanvasItem, s: String, pos: Vector2, size: int, col: Color, f: Font = null) -> void:
	var fo: Font = f if f != null else font
	ci.draw_string(fo, Vector2(pos.x - 1000.0, pos.y), String(TranslationServer.translate(s)), HORIZONTAL_ALIGNMENT_CENTER, 2000.0, size, col)

## A recessed plate (where a control sits).
func _plate(ci: CanvasItem, r: Rect2, rad: float, col := INK) -> void:
	ci.draw_colored_polygon(Art.rrect(r.grow(3.0), rad + 3.0), Color(1, 1, 1, 0.06))
	ci.draw_colored_polygon(Art.rrect(r, rad), col)

## A status lamp: lit = filled dot with a soft glow; off = a dark lens with a ring.
func _lamp(ci: CanvasItem, c: Vector2, r: float, lit: bool, col: Color) -> void:
	if lit:
		Art.glow(ci, c, r * 3.2, Color(col, 0.45))
		ci.draw_circle(c, r, col)
		ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.35, Color(1, 1, 1, 0.55))
	else:
		ci.draw_circle(c, r, Color(0.03, 0.04, 0.07))
		ci.draw_arc(c, r - 1.5, 0.0, TAU, 24, Color(col, 0.55), 2.5, Art.AA)

## The keyboard focus ring (only after a key was used).
func _focus(ci: CanvasItem, r: Rect2, rad: float) -> void:
	if not keys_used:
		return
	var a := 0.65 + 0.35 * sin(t * 6.0)
	ci.draw_polyline(Art.rrect(r.grow(8.0), rad + 8.0), Color(1.0, 0.92, 0.6, a), 4.0, Art.AA)

## Shape symbols, so colour is never the only clue (cables, addresses).
static func symbol(ci: CanvasItem, kind: int, c: Vector2, r: float, col: Color, filled := true) -> void:
	var pts := PackedVector2Array()
	match kind % 5:
		0:   # circle
			if filled:
				ci.draw_circle(c, r, col)
			else:
				ci.draw_arc(c, r, 0.0, TAU, 28, col, 3.0, Art.AA)
			return
		1:   # triangle
			for i in 3:
				var a := -PI * 0.5 + TAU * i / 3.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 1.15)
		2:   # square
			var s := r * 0.88
			pts = PackedVector2Array([c + Vector2(-s, -s), c + Vector2(s, -s), c + Vector2(s, s), c + Vector2(-s, s)])
		3:   # diamond
			pts = PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r, 0), c + Vector2(0, r * 1.15), c + Vector2(-r, 0)])
		4:   # star
			for i in 10:
				var a2 := -PI * 0.5 + TAU * i / 10.0
				pts.append(c + Vector2(cos(a2), sin(a2)) * (r * 1.2 if i % 2 == 0 else r * 0.52))
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, 3.0, Art.AA)

const SYMBOL_COLS := [Color(1.0, 0.55, 0.30), Color(0.40, 0.80, 1.0), Color(1.0, 0.85, 0.30), Color(0.75, 0.55, 1.0), Color(0.50, 1.0, 0.60)]
const SYMBOL_NAMES := ["circle", "triangle", "square", "diamond", "star"]
