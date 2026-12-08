extends Node2D
## Screen-space layered background: sky, light, parallax silhouettes, haze.
## Lives on a CanvasLayer behind the world. Fed camera state by main.gd.

const Art = preload("res://scripts/art.gd")
const Painter = preload("res://scripts/painter.gd")

var pal: Dictionary = Art.biome(0)
var cam_x = 0.0
var cam_y = 0.0
var t = 0.0
var quality = 2 # 0 low, 1 medium, 2 high
var size = Vector2(1920, 1080)
var calm = 0.0 # 0 running, 1 recovery (warmer, softer)
var hero_x = -9999.0 # Kavi on screen: background people fade out behind him
var obs_screen_x: Array = []   # obstacles on screen (screen x): people fade out behind them too

const PAR := [0.06, 0.16, 0.36]
const BASE := [0.62, 0.71, 0.80]
const CELL := [560.0, 400.0, 300.0]
const DENS := [0.55, 0.65, 0.7]
const SCALE := [0.75, 0.9, 1.05]

const LANDMARKS := ["bridge", "castle", "ring", "spire", "lighthouse"]
const CLUSTER := ["pine", "cypress", "olive", "reed", "lily", "bush", "fern", "column", "rock", "birch", "windmill"]

var _lights: Array = [[], [], []]
var _beams: Array = [[], [], []]  # lighthouse lamps: slow sweeping beams
var _painters: Array = []

func _ready() -> void:
	var order = [
		[_draw_sky, false, "sky"], [_draw_sky_light, true, "sky_light"],
		[_draw_layer.bind(0), false, "layer0"], [_draw_lights.bind(0), true, "lights0"], [_draw_haze.bind(0), false, "haze0"], [_draw_hero, false, "hero"],
		[_draw_layer.bind(1), false, "layer1"], [_draw_lights.bind(1), true, "lights1"], [_draw_shafts, true, "shafts"], [_draw_haze.bind(1), false, "haze1"],
		[_draw_layer.bind(2), false, "layer2"], [_draw_lights.bind(2), true, "lights2"], [_draw_motes, true, "motes"],
	]
	for o in order:
		var p = Painter.new()
		p.fn = o[0]
		p.tag = o[2]
		p.material = Art.grade_material(o[1])
		if o[1]:
			p.modulate = Color(1, 1, 1, 0.6)
		add_child(p)
		_painters.append(p)

# ------------------------------------------------------------------ world transitions
## A new country sweeps in from the right: each layer has a seam that moves left
## with its parallax (at least SWEEP px/s). Right of the seam is the new world,
## left the old; props dissolve in a soft band around it, colours blend across it.
var tr_from: Dictionary = {}
var tr_to: Dictionary = {}
var tr_t0 := 0.0
var tr_c0 := 0.0
const SWEEP := 170.0
const BAND := 280.0

func begin_transition(from: Dictionary, to: Dictionary) -> void:
	tr_from = from
	tr_to = to
	tr_t0 = t
	tr_c0 = cam_x

func end_transition() -> void:
	tr_from = {}

func _seam(par: float) -> float:
	return size.x + BAND + 40.0 - maxf((cam_x - tr_c0) * par, (t - tr_t0) * SWEEP)

## 0 = old world, 1 = new world at screen x for a layer with this parallax.
func _mix(par: float, sx: float) -> float:
	if tr_from.is_empty():
		return 1.0
	return smoothstep(_seam(par) - BAND, _seam(par) + BAND, sx)

func _side(w: float) -> Dictionary:
	if tr_from.is_empty():
		return pal
	return tr_to if w >= 0.5 else tr_from

func _update_transition() -> void:
	if not tr_from.is_empty() and _seam(0.04) < -BAND - 300.0:
		tr_from = {}

## How much of the sun/moon disc is above the hills (0 hidden .. 1 clear).
## Light shafts, the water reflection and the rim glow all follow it.
var sun_vis := 1.0
var sun_position := Vector2.ZERO
var _peaks: Array = [] # screen-space mountain triangles that can hide the sun

func _peak_y(x: float) -> float:
	var y := INF
	for pk in _peaks:
		var l: float = pk[0]
		var tx: float = pk[1]
		var r: float = pk[3]
		if x > l and x < r:
			var f := (x - l) / (tx - l) if x <= tx else (r - x) / (r - tx)
			y = minf(y, lerpf(pk[4], pk[2], f))
	return y

## Direction and strength of the dominant sun or moon for scene details.
func sun_light(p: Vector2) -> Vector2:
	var d := sun_position - p
	var k := clampf(1.0 - d.length() / (size.x * 0.9), 0.15, 1.0) * sun_strength()
	return d.normalized() * k

## Smooth side of the sun for a point: -1 (sun far left) .. +1 (far right),
## easing through 0 over a few hundred pixels, so lit faces cross-fade as the
## sun passes instead of snapping from one side to the other (0.8.31).
func sun_side(p: Vector2) -> float:
	var x := clampf((sun_position.x - p.x) / 320.0, -1.0, 1.0)
	return x * (1.5 - 0.5 * x * x)

func sun_strength() -> float:
	return clampf(sun_vis * 1.2, 0.0, 1.0)

## The dominant sun/moon (during a transition: whichever is brighter).
func _sun_screen() -> Vector2:
	if tr_from.is_empty():
		return _sun_at(pal, 0.0)
	var k := _sky_k()
	var e := k * k * (3.0 - 2.0 * k)
	return _sun_at(tr_from, e * 120.0) if e < 0.5 else _sun_at(tr_to, (1.0 - e) * 120.0)

func _update_sun_vis() -> void:
	sun_position = _sun_screen()
	var sp := sun_position
	var r: float = pal.sun_r * 0.45
	var v := 0.0
	# sample three points across the disc; each counts for a third
	for dx in [-0.6, 0.0, 0.6]:
		var top := INF
		for i in 2:
			top = minf(top, _ridge_y(i, sp.x + dx * r + cam_x * PAR[i]))
		top = minf(top, _peak_y(sp.x + dx * r))
		v += clampf((top - (sp.y - r)) / (2.0 * r), 0.0, 1.0) / 3.0
	sun_vis = lerpf(sun_vis, v, 0.25)

## 0.8.35 (phone performance): with `stagger` on, the three hill layers and
## their lights take turns redrawing (far every 3rd frame, middle and near every
## 2nd, on alternate frames) and simply slide by their parallax in between, so
## movement stays smooth while the CPU builds about half as many shapes.
## Transitions and resizes always redraw.
var stagger := false
var sky_stagger := false
var _frame := 0
var _last_size := Vector2.ZERO
var _drawn := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
const GROUP := {"layer0": 0, "lights0": 0, "layer1": 1, "lights1": 1, "layer2": 2, "lights2": 2}
const CAD := [3, 2, 2]
const PHASE := [0, 0, 1]

func refresh() -> void:
	size = get_viewport_rect().size
	_update_transition()
	_update_sun_vis()
	_frame += 1
	var force: bool = not stagger or not tr_from.is_empty() or size != _last_size
	_last_size = size
	for p in _painters:
		var g: int = GROUP.get(p.tag, -1)
		if g < 0:
			# the sky is screen-fixed and changes slowly: every other frame in runs
			if not (sky_stagger and not force and p.tag == "sky" and _frame % 2 == 1):
				p.queue_redraw()
			continue
		var off := Vector2(cam_x * PAR[g], cam_y * PAR[g] * 0.25)
		if force or _frame % CAD[g] == PHASE[g]:
			_drawn[g] = off
			p.position = Vector2.ZERO
			p.queue_redraw()
		else:
			p.position = _drawn[g] - off

# ------------------------------------------------------------------ batching
## Many tiny leaves as ONE draw call: collect triangles, then flush.
var _bv := PackedVector2Array()
var _bi := PackedInt32Array()

func _b_quad(a: Vector2, b: Vector2, w0: float, w1: float) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var n := d.normalized().orthogonal()
	var i := _bv.size()
	_bv.append_array([a + n * w0, a - n * w0, b - n * w1, b + n * w1])
	_bi.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

func _b_leaf(c: Vector2, rx: float, ry: float, rot: float) -> void:
	# a 6-point leaf (diamond-ish ellipse) as 4 triangles
	var i := _bv.size()
	var ax := Vector2(cos(rot), sin(rot))
	var ay := ax.orthogonal()
	_bv.append_array([c + ax * rx, c + ax * rx * 0.4 + ay * ry, c - ax * rx * 0.4 + ay * ry, c - ax * rx, c - ax * rx * 0.4 - ay * ry, c + ax * rx * 0.4 - ay * ry])
	_bi.append_array([i, i + 1, i + 2, i, i + 2, i + 3, i, i + 3, i + 4, i, i + 4, i + 5])

var _pc := PackedColorArray([Color.WHITE])
var _p3 := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _nouv := PackedVector2Array()

## 0.8.27: batched shapes are drawn as small triangle "primitives" instead of
## one triangle array. Primitives go through Godot's batched instance path;
## triangle arrays create a new GPU polygon every frame, which some phone
## drivers dropped for whole frames (the front-row leaves flickering).
## 0.8.46 (desktop performance): on PCs the whole batch goes out as ONE
## triangle array instead of a GDScript loop issuing one primitive per triangle
## (thousands per frame). Phones and the web keep the primitive path above
## (Art.tri_arrays, set by main).
func _b_flush(ci: Node2D, col: Color) -> void:
	if _bi.size() > 0 and Art.tri_arrays:
		_pc[0] = col
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _bi, _bv, _pc)
		_bv.clear()
		_bi.clear()
		return
	if _bi.size() > 0:
		_pc[0] = col
		var i := 0
		var n := _bi.size()
		while i < n:
			_p3[0] = _bv[_bi[i]]
			_p3[1] = _bv[_bi[i + 1]]
			_p3[2] = _bv[_bi[i + 2]]
			ci.draw_primitive(_p3, _pc, _nouv)
			i += 3
	_bv.clear()
	_bi.clear()

func _ground_y() -> float:
	return size.y * BASE[2] - cam_y * 0.05

# ------------------------------------------------------------------ sky
## A few soft, flat clouds drifting slowly across the sky (0.8.31). White and
## crisp by day; at dusk they catch the sun's colour along their underside and
## sit dimmer against the sky. Parallax is very slow (they're far away).
func _draw_clouds(ci: Node2D) -> void:
	# 0.8.45 (review: flat outlined blob rows looked cheap): soft layered
	# clouds made of feathered puffs. At dusk and night the body sits dark
	# against the sky and its underside catches the sun or moon (brighter the
	# nearer it is); by day the tops are white and the undersides softly shaded.
	# A few long thin streaks lie low near the horizon.
	var day: bool = pal.get("day", false)
	var n: int = [3, 5, 6][Art.Q]
	var w: float = size.x
	var h: float = size.y
	var dot := Art.dot()
	var sp: Vector2 = sun_position
	var body: Color = Color(1, 1, 1) if day else pal.sky[1].lerp(pal.sky[0], 0.35).lerp(pal.fog, 0.12)
	var lit: Color = Color(0.80, 0.86, 0.95) if day else pal.sky[2].lerp(pal.rim, 0.5)
	# 0.8.45 (owner: the soft blurry clouds "kinda suck", Greece is the first
	# thing people see): flat illustrated clouds in the game's own style --
	# crisp puffs on a flat base. By day white with a soft blue-grey belly; at
	# dusk a dusky body whose underside glows in the sun's colour (brighter
	# the nearer the sun), drawn as a lit crescent under each puff.
	var under: Color = Color(0.76, 0.82, 0.92) if day else pal.sun.lerp(pal.rim, 0.35)
	var cbody: Color = Color(1, 1, 1) if day else pal.sky[1].lerp(pal.sky[0], 0.25).lerp(pal.sky[2], 0.12)
	for i in n:
		var span := w * 1.9
		var x: float = fposmod(Art.hash01(i, 801) * span - cam_x * (0.012 + 0.01 * Art.hash01(i, 803)) - t * (3.0 + 5.0 * Art.hash01(i, 804)), span) - w * 0.45
		var yk: float = Art.hash01(i, 802)
		var y: float = h * (0.10 + yk * 0.24)
		var sc: float = (0.9 + Art.hash01(i, 805) * 0.9) * lerpf(1.1, 0.65, yk)
		var fade: float = lerpf(1.0, 0.7, yk)
		var puffs := 4 + int(Art.hash01(i, 806) * 3.0)
		var base_w := 46.0 * sc * puffs
		var near: float = clampf(1.0 - Vector2(x, y).distance_to(sp) / (w * 0.6), 0.0, 1.0)
		# solid colours (no see-through overlaps between puffs); farther clouds
		# sink into the sky colour instead of turning transparent
		var skyc: Color = pal.sky[1]
		var bc: Color = cbody.lerp(skyc, 1.0 - fade)
		var uc: Color = under.lerp(skyc, 1.0 - fade) if day else cbody.lerp(under, 0.25 + 0.6 * near).lerp(skyc, 1.0 - fade)
		var shapes: Array = []
		for k in puffs:
			var u := (float(k) + 0.5) / float(puffs)
			var hf: float = exp(-pow((u - 0.5) / 0.32, 2.0))
			var r: float = (20.0 + 30.0 * hf + 8.0 * Art.hash01(i * 7 + k, 807)) * sc
			shapes.append([Vector2(x - base_w * 0.5 + u * base_w, y - r * 0.55 * hf), r])
		# the flat base: a long low ellipse
		var base_c := Vector2(x, y + 6.0 * sc)
		var base_r := Vector2(base_w * 0.62, 16.0 * sc)
		var drop := 7.0 * sc
		# 1) underside / lit crescent: everything a little lower
		ci.draw_colored_polygon(Art.ellipse(base_c + Vector2(0, drop), base_r, 28), uc)
		if day:
			for sh in shapes:
				ci.draw_circle(sh[0] + Vector2(0, drop), sh[1], uc)
		# 2) the body on top
		ci.draw_colored_polygon(Art.ellipse(base_c, base_r, 28), bc)
		for sh in shapes:
			ci.draw_circle(sh[0], sh[1], bc)
		# 3) a soft highlight on the top of the biggest puffs (day) / a faint rim (dusk)
		var hl := Color(1, 1, 1, 0.5 * fade) if day else Color(pal.rim, 0.12 * near * fade)
		for sh in shapes:
			if sh[1] > 30.0 * sc:
				ci.draw_circle(sh[0] + Vector2(-sh[1] * 0.18, -sh[1] * 0.28), sh[1] * 0.55, hl)
	# long low streaks near the horizon catch the last light
	if not day:
		for i in 3:
			var x2: float = fposmod(Art.hash01(i, 831) * w * 2.0 - cam_x * 0.008 - t * 2.0, w * 2.0) - w * 0.5
			var y2: float = h * (0.40 + Art.hash01(i, 832) * 0.12)
			var L: float = w * (0.35 + Art.hash01(i, 833) * 0.3)
			var near2: float = clampf(1.0 - absf(x2 - sp.x) / (w * 0.7), 0.0, 1.0)
			ci.draw_texture_rect(dot, Rect2(x2 - L * 0.5, y2 - 9.0, L, 18.0), false, Color(lit, 0.18 + 0.35 * near2))

func _draw_sky(ci: Node2D) -> void:
	var w = size.x
	var h = size.y
	var top: Color = pal.sky[0]
	var mid: Color = pal.sky[1]
	var hor: Color = pal.sky[2].lerp(Color(1.0, 0.8, 0.6), calm * 0.15)
	var hy = h * 0.66
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.38), Vector2(0, h * 0.38)]),
		PackedColorArray([top, top, mid, mid]))
	ci.draw_polygon(PackedVector2Array([Vector2(0, h * 0.38), Vector2(w, h * 0.38), Vector2(w, hy), Vector2(0, hy)]),
		PackedColorArray([mid, mid, hor, hor]))
	ci.draw_rect(Rect2(0, hy, w, h - hy), hor)
	# stars
	if pal.stars > 0.01:
		for i in [30, 70, 120][Art.Q]:
			var sx = fmod(Art.hash01(i, 11) * w * 1.3 - cam_x * 0.01, w * 1.3) - w * 0.15
			if sx < 0.0: sx += w * 1.3
			var sy = Art.hash01(i, 23) * h * 0.55
			var tw = 0.55 + 0.45 * sin(t * (1.0 + Art.hash01(i, 5) * 2.0) + i)
			var a: float = pal.stars * tw * (1.0 - sy / (h * 0.6)) * 0.85
			var sr = 1.0 + Art.hash01(i, 7) * 1.8
			ci.draw_rect(Rect2(sx - sr * 0.5, sy - sr * 0.5, sr, sr), Color(0.9, 0.95, 1.0, a))
	_draw_clouds(ci)
	_draw_air(ci)

## 0..1 progress of the sky part of a world transition (old sun sets, new rises).
func _sky_k() -> float:
	return 1.0 if tr_from.is_empty() else clampf((t - tr_t0) / 7.0, 0.0, 1.0)

## Clickable sky and sea (0.8.13): balloons hop and wave, the plane draws a
## smoke heart, ships toot, birds scatter. Hit rects are rebuilt every draw in
## screen space; reactions are keyed by object and read back while drawing.
var interactive := false
var rays_on := true     # graphics option (Custom)
var bokeh_on := true    # graphics option (Custom)
var debug_kind := ""   # capture/testing only (e.g. "bridge")
var _hits_air: Array = []
var _hits_sea: Array = []
var pokes: Dictionary = {}
var sky_fx: Array = []   # {kind, p, v, t0, life, layer}

func poke(pos: Vector2, quiet := false) -> String:
	if not interactive:
		return ""
	for list in [_hits_air, _hits_sea]:
		for i in range(list.size() - 1, -1, -1):
			var h: Dictionary = list[i]
			if not (h.rect as Rect2).grow(16.0).has_point(pos):
				continue
			var key: String = h.key
			var pk: Dictionary = pokes.get(key, {})
			if quiet and pk.has("t0") and t - float(pk.t0) < 1.6:
				return ""
			if h.kind == "plane" and pk.has("t0") and t - float(pk.t0) < 3.2:
				return ""
			var n := 1
			if pk.has("last") and t - float(pk.last) < 1.2:
				n = int(pk.n) + 1
			pk = {"t0": t, "last": t, "n": n, "rocket": pk.get("rocket", -99.0)}
			var kind: String = h.kind
			if kind == "balloon":
				var bot: Vector2 = h.basket
				sky_fx.append({"kind": "heart", "p": bot + Vector2(0, -6), "v": Vector2(randf_range(-12, 12), -70), "t0": t, "life": 1.6, "layer": "air"})
				if n >= 3 and t - float(pk.rocket) > 12.0:
					pk.rocket = t
					kind = "balloon_rocket"
			elif kind == "ship":
				var top: Vector2 = h.top
				for q in 3:
					sky_fx.append({"kind": "puff", "p": top + Vector2(0, -q * 6), "v": Vector2(-14, -34 - q * 12), "t0": t + q * 0.18, "life": 1.8, "layer": "sea"})
				sky_fx.append({"kind": "note", "p": top + Vector2(14, -10), "v": Vector2(18, -46), "t0": t, "life": 2.0, "layer": "sea"})
			elif kind == "plane":
				pk.emit = 0.0
			pokes[key] = pk
			return kind
	return ""

static func _heart(u: float) -> Vector2:
	return Vector2(16.0 * pow(sin(u), 3.0), -(13.0 * cos(u) - 5.0 * cos(2.0 * u) - 2.0 * cos(3.0 * u) - cos(4.0 * u)))

func hover_hit(pos: Vector2) -> bool:
	if not interactive:
		return false
	for list in [_hits_air, _hits_sea]:
		for h in list:
			if (h.rect as Rect2).grow(16.0).has_point(pos):
				return true
	return false

func _age(key: String) -> float:
	var pk: Dictionary = pokes.get(key, {})
	return t - float(pk.t0) if pk.has("t0") else 999.0

func _draw_sky_fx(ci: Node2D, layer: String) -> void:
	var keep: Array = []
	for f in sky_fx:
		var a: float = t - float(f.t0)
		if a > float(f.life):
			continue
		keep.append(f)
		if f.layer != layer or a < 0.0:
			continue
		var k: float = a / float(f.life)
		var p: Vector2 = f.p + f.v * a
		match f.kind:
			"heart":
				p.x += sin(a * 5.0) * 6.0
				var hc := Color(1.0, 0.55, 0.72, (1.0 - k) * 0.95)
				var r := 6.0 + 3.0 * minf(a * 4.0, 1.0)
				ci.draw_circle(p + Vector2(-r * 0.5, 0), r * 0.62, hc)
				ci.draw_circle(p + Vector2(r * 0.5, 0), r * 0.62, hc)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 1.08, r * 0.2), p + Vector2(r * 1.08, r * 0.2), p + Vector2(0, r * 1.3)]), hc)
			"puff":
				ci.draw_circle(p, 7.0 + 16.0 * k, Color(1, 1, 1, 0.42 * (1.0 - k)))
			"smoke":
				ci.draw_circle(p, 4.0 + 5.0 * k, Color(1, 0.97, 0.95, 0.75 * (1.0 - k * k)))
			"note":
				p.x += sin(a * 6.0) * 5.0
				var nc := Color(1.0, 0.92, 0.7, 1.0 - k)
				ci.draw_circle(p, 4.5, nc)
				ci.draw_line(p + Vector2(4, 0), p + Vector2(4, -16), nc, 2.0)
				ci.draw_line(p + Vector2(4, -16), p + Vector2(11, -11), nc, 2.0)
	sky_fx = keep

var sun_shift := 0.0 # title screen: the sun sets behind Kavi, away from the menu

func _sun_at(P: Dictionary, sink: float) -> Vector2:
	return Vector2(P.sun_pos.x * size.x - cam_x * 0.004 + sun_shift, P.sun_pos.y * size.y - cam_y * 0.02 + sink)

func _draw_sun(ci: Node2D, sp: Vector2, sc: Color, r: float, a: float) -> void:
	if a < 0.01:
		return
	# wide atmospheric halo
	Art.glow(ci, sp, r * 6.0, Color(sc, 0.30 * a))
	Art.glow(ci, sp, r * 2.6, Color(sc, 0.30 * a))
	ci.draw_circle(sp, r * 0.62, Color(sc, 0.35 * a))
	ci.draw_circle(sp, r * 0.44, Color(Art.hdr(sc, 1.05), a))
	ci.draw_circle(sp, r * 0.30, Color(Art.hdr(sc.lerp(Color(1, 1, 1), 0.6), 1.25), a))

func _draw_sky_light(ci: Node2D) -> void:
	var w = size.x
	var h = size.y
	var sp: Vector2 = _sun_screen()
	var sc: Color = pal.sun
	var r: float = pal.sun_r
	if tr_from.is_empty():
		_draw_sun(ci, sp, sc, r, 1.0)
	else:
		# the old sun/moon sinks and fades, the new one rises into place
		var k := _sky_k()
		var e := k * k * (3.0 - 2.0 * k)
		_draw_sun(ci, _sun_at(tr_from, e * 120.0), tr_from.sun, tr_from.sun_r, 1.0 - e)
		_draw_sun(ci, _sun_at(tr_to, (1.0 - e) * 120.0), tr_to.sun, tr_to.sun_r, e)
	# horizon glow line
	ci.draw_polygon(PackedVector2Array([Vector2(0, h * 0.52), Vector2(w, h * 0.52), Vector2(w, h * 0.70), Vector2(0, h * 0.70)]),
		PackedColorArray([Color(sc, 0.0), Color(sc, 0.0), Color(sc, 0.22), Color(sc, 0.22)]))
	# aurora ribbons
	if pal.aurora > 0.01:
		for band in 3:
			var pts = PackedVector2Array()
			var cols = PackedColorArray()
			var base_y = h * (0.16 + band * 0.07)
			var na = [10, 20, 40][Art.Q]
			for k in na + 1:
				var x = -40.0 + (w + 80.0) * k / float(na)
				var lx = x + cam_x * 0.02
				var y = base_y + sin(lx * 0.004 + t * 0.35 + band) * 50.0 + sin(lx * 0.011 - t * 0.6) * 18.0
				pts.append(Vector2(x, y))
			var ac = Color(0.3, 1.0, 0.75) if band != 1 else Color(0.75, 0.45, 1.0)
			# 0.8.45 (review: the old vertical strokes read as stripes): one soft,
			# continuous curtain per band, bright at its upper edge and fading down,
			# its brightness rippling slowly along its length
			var verts := PackedVector2Array()
			var vcols := PackedColorArray()
			var idx := PackedInt32Array()
			var L: float = 170.0 + band * 50.0
			for k in pts.size():
				var a = 0.55 + 0.45 * sin(k * 0.35 + t * 0.6 + band * 2.0)
				var p = pts[k]
				var ak: float = a * pal.aurora
				verts.append_array([p + Vector2(0, -10), p + Vector2(0, 14), p + Vector2(0, L * 0.45), p + Vector2(0, L)])
				vcols.append_array([Color(ac, 0.0), Color(ac, 0.20 * ak), Color(ac, 0.08 * ak), Color(ac, 0.0)])
				if k > 0:
					var b0 := (k - 1) * 4
					for rq in 3:
						idx.append_array([b0 + rq, b0 + 4 + rq, b0 + rq + 1, b0 + rq + 1, b0 + 4 + rq, b0 + 5 + rq])
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, verts, vcols)
	_draw_glints(ci, sp)
	_draw_shooting_star(ci)
	# water shimmer under the horizon
	if pal.water > 0.01:
		var wy = size.y * BASE[0] + 6.0 - cam_y * 0.01
		for i in [12, 26, 46][Art.Q]:
			var yy = wy + pow(Art.hash01(i, 3), 1.6) * (h * 0.12)
			var spread = 40.0 + (yy - wy) * 2.2
			var cx = sp.x + (Art.hash01(i, 9) - 0.5) * spread * 2.0 + sin(t * 1.5 + i) * 10.0
			var ln = 10.0 + Art.hash01(i, 4) * 60.0
			ci.draw_line(Vector2(cx - ln, yy), Vector2(cx + ln, yy), Color(sc, 0.35 * pal.water * (0.5 + 0.5 * sin(t * 2.0 + i))), 2.0)

## Eye candy (0.8.46, owner: "make the game prettier").
## Now and then a shooting star crosses the upper sky on starry evenings and
## nights. Deterministic from the clock (no state): one chance per slot.
const SHOOT_SLOT := 6.5
var shoot_debug := -1.0   # captures (--shootstar): always show one at this phase

func _draw_shooting_star(ci: Node2D) -> void:
	if pal.stars < 0.25 or not tr_from.is_empty() or Art.Q < 1:
		return
	var slot := int(floor(t / SHOOT_SLOT))
	var k := 0.0
	if shoot_debug >= 0.0:
		slot = 4
		k = shoot_debug
	else:
		if Art.hash01(slot, 901) > 0.6:
			return
		var life := 0.8 + Art.hash01(slot, 902) * 0.5
		k = (t - slot * SHOOT_SLOT - Art.hash01(slot, 903) * 3.0) / life
		if k < 0.0 or k > 1.0:
			return
	var w: float = size.x
	var h: float = size.y
	var dir := Vector2.from_angle(PI * (0.08 + Art.hash01(slot, 906) * 0.10))
	if Art.hash01(slot, 907) < 0.5:
		dir.x = -dir.x
	var p0 := Vector2(w * (0.2 + Art.hash01(slot, 904) * 0.6), h * (0.05 + Art.hash01(slot, 905) * 0.18))
	var head: Vector2 = p0 + dir * w * (0.16 + Art.hash01(slot, 908) * 0.12) * k
	var a := sin(PI * k) * clampf(pal.stars, 0.0, 1.0)
	var tail: float = (90.0 + 160.0 * minf(k * 2.0, 1.0)) * (w / 1920.0)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 6:
		var f := i / 5.0
		pts.append(head - dir * tail * f)
		cols.append(Color(0.85, 0.93, 1.0, a * (1.0 - f) * (1.0 - f)))
	ci.draw_polyline_colors(pts, cols, 2.4, Art.AA)
	Art.glow(ci, head, 12.0, Color(0.8, 0.9, 1.0, 0.8 * a))
	ci.draw_circle(head, 1.9, Color(1, 1, 1, a))

## Low sun, soft lens glints: a few faint discs along the line from the sun
## through the middle of the screen (photographic, very subtle; never at night).
func _draw_glints(ci: Node2D, sp: Vector2) -> void:
	if sun_vis < 0.05 or not tr_from.is_empty() or pal.stars > 0.6 or Art.Q < 2:
		return
	var axis: Vector2 = size * 0.5 - sp
	var sc: Color = pal.sun
	var base_a: float = 0.15 * sun_vis * (0.5 if pal.get("day", false) else 1.0)
	var fs := [0.6, 0.95, 1.3, 1.7]
	var rs := [0.42, 0.2, 0.7, 0.3]
	var ws := [1.0, 1.5, 0.55, 1.1]
	for i in 4:
		var q: Vector2 = sp + axis * float(fs[i])
		var tint := sc.lerp(Color(0.55, 0.8, 1.0), i * 0.22)
		Art.glow(ci, q, float(pal.sun_r) * float(rs[i]), Color(tint, base_a * float(ws[i])))

# ------------------------------------------------------------------ layers
func _layer_base(i: int) -> float:
	var drop = size.y * 0.06 * pal.water if i == 1 else 0.0  # opens a band of sea/river
	return size.y * BASE[i] - cam_y * PAR[i] * 0.25 + drop

func _ridge_y(i: int, lx: float) -> float:
	var amp = [70.0, 46.0, 26.0][i]
	var fr = [0.0016, 0.0026, 0.004][i]
	if i == 0:
		var w := _mix(PAR[0], lx - cam_x * PAR[0])
		var a_new: float = 150.0 if _side(1.0).kinds[0].has("peak") else amp
		var a_old: float = 150.0 if _side(0.0).kinds[0].has("peak") else amp
		amp = lerpf(a_old, a_new, w)
	return _layer_base(i) - Art.ridge(lx, 3.1 + i * 7.7, amp, fr) - amp * 0.6

func _draw_layer(ci: Node2D, i: int) -> void:
	_lights[i] = []
	_beams[i] = []
	if i == 0:
		_peaks = []
	var col: Color = pal.layers[i]
	var par: float = PAR[i]
	var off = cam_x * par
	var pts = PackedVector2Array()
	var x = -60.0
	while x <= size.x + 60.0:
		pts.append(Vector2(x, _ridge_y(i, x + off)))
		x += 24.0
	# features behind the ridge fill so their bases are hidden
	var cw: float = CELL[i]
	var c0 = int(floor((off - 700.0) / cw))
	var c1 = int(floor((off + size.x + 700.0) / cw))
	for c in range(c0, c1 + 1):
		var r = Art.hash01(c, 101 + i * 31)
		if r > DENS[i] * [0.55, 0.92, 1.0][Art.Q]:
			continue
		var lx = c * cw + Art.hash01(c, 13 + i) * cw * 0.7
		var w := _mix(par, lx - off)
		var side := _side(w)
		var fade := 1.0 if tr_from.is_empty() else absf(w - 0.5) * 2.0
		if fade < 0.03:
			continue
		var kinds: Array = side.kinds[i]
		var lcol: Color = _side(0.0).layers[i].lerp(_side(1.0).layers[i], w)
		var kind: String = kinds[int(Art.hash01(c, 7 + i) * kinds.size()) % kinds.size()]
		# landmarks (bridge, castle, ring, spire) are rare so they never look tiled
		if LANDMARKS.has(kind) and Art.hash01(c, 211 + i) > 0.38:
			var alt: Array = kinds.filter(func(k): return not LANDMARKS.has(k))
			if alt.is_empty():
				continue
			kind = alt[int(Art.hash01(c, 223 + i) * alt.size()) % alt.size()]
		if debug_kind != "" and i == 0:
			kind = debug_kind   # capture/testing only: show one feature kind everywhere
		# small groves: trees and props often come in twos and threes
		var n := 1
		if CLUSTER.has(kind) and Art.Q >= 1:
			n += int(Art.hash01(c, 29 + i) < 0.45) + int(Art.hash01(c, 31 + i) < 0.18)
		var nl: int = _lights[i].size()
		for m in n:
			var seed: int = c * 7 + m * 131
			var mx = lx + (m * (46.0 + Art.hash01(seed, 37) * 60.0) * (1.0 if Art.hash01(c, 41) < 0.5 else -1.0)) * SCALE[i]
			var s: float = SCALE[i] * (0.62 + Art.hash01(seed, 19 + i) * 0.6) * (1.0 - m * 0.16)
			# per-instance depth tint: some props sit a little further back in the haze
			var fc: Color = lcol.lerp(pal.fog, Art.hash01(seed, 43) * 0.12)
			fc.a = fade
			_feature(ci, i, kind, Vector2(mx - off, _ridge_y(i, mx) + 14.0), s, fc, seed)
		for li in range(nl, _lights[i].size()):
			_lights[i][li][2] = Color(_lights[i][li][2], _lights[i][li][2].a * fade)
	if i == 0:
		_draw_town(ci, off, col)
	elif i == 2 and Art.Q >= 1:
		_draw_life(ci, off, col)
	# aerial perspective: lighter, hazier at the ridge, deeper towards the bottom.
	# Drawn as a strip so the colour can change across a world transition.
	var lift: float = [0.20, 0.12, 0.06][i]
	var deep: float = [0.12, 0.18, 0.22][i]
	if tr_from.is_empty():
		# fast path (no transition): one polygon, as before
		var poly := pts.duplicate()
		poly.append(Vector2(size.x + 60.0, size.y + 10.0))
		poly.append(Vector2(-60.0, size.y + 10.0))
		var pc := PackedColorArray()
		pc.resize(poly.size())
		pc.fill(col.lerp(pal.fog, lift))
		pc[poly.size() - 1] = col.darkened(deep)
		pc[poly.size() - 2] = col.darkened(deep)
		ci.draw_polygon(poly, pc)
		_draw_rims(ci, i, pts)
		return
	var verts := PackedVector2Array()
	var vcols := PackedColorArray()
	var idx := PackedInt32Array()
	var c_old: Color = _side(0.0).layers[i]
	var c_new: Color = _side(1.0).layers[i]
	for k in pts.size():
		var q: Vector2 = pts[k]
		var lc: Color = c_old.lerp(c_new, _mix(par, q.x))
		verts.append(q)
		verts.append(Vector2(q.x, size.y + 10.0))
		vcols.append(lc.lerp(pal.fog, lift))
		vcols.append(lc.darkened(deep))
		if k > 0:
			var b0 := (k - 1) * 2
			idx.append_array([b0, b0 + 1, b0 + 2, b0 + 1, b0 + 3, b0 + 2])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, verts, vcols)
	_draw_rims(ci, i, pts)

func _draw_rims(ci: Node2D, i: int, rim_pts: PackedVector2Array) -> void:
	# rim light along the ridge, facing the sun
	var rim: Color = pal.rim
	ci.draw_polyline(rim_pts, Color(rim, 0.05 + 0.05 * i), 1.5 + i * 0.5, Art.AA)
	# silver lining: the ridge right in front of a low sun/moon catches its light
	if i < 2:
		var sp := _sun_screen()
		var reach: float = pal.sun_r * 2.6
		var seg := PackedVector2Array()
		var segc := PackedColorArray()
		for q in rim_pts:
			var dxs = absf(q.x - sp.x)
			var dys = q.y - sp.y
			if dxs < reach and dys > -pal.sun_r * 1.2 and dys < pal.sun_r * 1.6:
				seg.append(q)
				var k = (1.0 - dxs / reach) * (1.0 - clampf(absf(dys) / (pal.sun_r * 1.6), 0.0, 1.0))
				segc.append(Color(Art.hdr(pal.sun, 1.4), k * (1.0 - sun_vis * 0.6) * (0.9 if i == 0 else 0.6)))
		if seg.size() >= 2:
			ci.draw_polyline_colors(seg, segc, 2.5, Art.AA)

func _feature(ci: Node2D, layer: int, kind: String, p: Vector2, s: float, col: Color, seed: int) -> void:
	var acc: Color = pal.accent
	var L: Array = _lights[layer]
	var lt = Art.hdr(pal.mote, 1.0)
	match kind:
		"spire":
			var hgt = (380.0 + Art.hash01(seed, 3) * 260.0) * s
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-22 * s, 0), p + Vector2(-7 * s, -hgt * 0.8), p + Vector2(0, -hgt), p + Vector2(7 * s, -hgt * 0.8), p + Vector2(22 * s, 0)]), col)
			var ring = Art.ellipse(p + Vector2(0, -hgt * 0.55), Vector2(48 * s, 12 * s), 24)
			ring.append(ring[0])
			ci.draw_polyline(ring, col.lightened(0.15), 4.0 * s, Art.AA)
			L.append([p + Vector2(0, -hgt), 7.0 * s, acc])
			L.append([p + Vector2(0, -hgt * 0.55), 4.0 * s, acc])
		"temple":
			# Greek temple: stepped base, columns, beam and pediment
			var tw = (150.0 + Art.hash01(seed, 2) * 70.0) * s
			var th = (80.0 + Art.hash01(seed, 3) * 30.0) * s
			var nc := 5 + int(Art.hash01(seed, 4) * 3.0)
			var x0 = p.x - tw * 0.5
			ci.draw_rect(Rect2(x0 - 10 * s, p.y - 8 * s, tw + 20 * s, 30 * s), col)
			ci.draw_rect(Rect2(x0 - 4 * s, p.y - 15 * s, tw + 8 * s, 8 * s), col)
			var cw2 = tw / (nc * 1.9)
			for k in nc:
				var cx = x0 + cw2 * 0.5 + k * (tw - cw2) / float(nc - 1)
				ci.draw_rect(Rect2(cx - cw2 * 0.5, p.y - 15 * s - th, cw2, th), col)
				ci.draw_rect(Rect2(cx - cw2 * 0.75, p.y - 15 * s - th - 5 * s, cw2 * 1.5, 6 * s), col)
			var top = p.y - 20 * s - th
			ci.draw_rect(Rect2(x0 - 4 * s, top - 14 * s, tw + 8 * s, 15 * s), col)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 8 * s, top - 13 * s), Vector2(p.x, top - 13 * s - tw * 0.2), Vector2(x0 + tw + 8 * s, top - 13 * s)]), col)
			var sun := sun_light(Vector2(p.x, top))
			var sd := sun_side(Vector2(p.x, top))
			for side in [1.0, -1.0]:
				var wgt := maxf(sd * side, 0.0)
				if wgt > 0.02:
					var sun_x: float = x0 + tw + 8 * s if side > 0.0 else x0 - 8 * s
					ci.draw_line(Vector2(sun_x, top - 13 * s), Vector2(p.x, top - 13 * s - tw * 0.2), Color(pal.rim, 0.65 * wgt * sun.length() * col.a), 2.0, Art.AA)
			if Art.hash01(seed, 9) < 0.5:
				L.append([Vector2(p.x, top - 22 * s), 4.0 * s, Art.hdr(pal.mote, 1.0)])
		"lighthouse":
			var lh = (300.0 + Art.hash01(seed, 2) * 80.0) * s
			var b0 = 34.0 * s
			var b1 = 20.0 * s
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-b0, 20), p + Vector2(-b1, -lh), p + Vector2(b1, -lh), p + Vector2(b0, 20)]), col)
			for k in 3:
				var yy = -lh * (0.25 + k * 0.25)
				var ww = lerpf(b0, b1, (0.25 + k * 0.25)) + 1.0
				ci.draw_rect(Rect2(p.x - ww, p.y + yy, ww * 2.0, 14 * s), col.lightened(0.10))
			ci.draw_rect(Rect2(p.x - b1 - 8 * s, p.y - lh - 6 * s, (b1 + 8 * s) * 2.0, 7 * s), col)
			ci.draw_rect(Rect2(p.x - 12 * s, p.y - lh - 30 * s, 24 * s, 24 * s), col.lightened(0.05))
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-16 * s, -lh - 30 * s), p + Vector2(0, -lh - 50 * s), p + Vector2(16 * s, -lh - 30 * s)]), col)
			var lamp = p + Vector2(0, -lh - 18 * s)
			L.append([lamp, 9.0 * s, Art.hdr(Color(1.0, 0.92, 0.7), 1.6)])
			_beams[layer].append([lamp, s])
		"windmill":
			var mh = (110.0 + Art.hash01(seed, 2) * 40.0) * s
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-26 * s, 20), p + Vector2(-20 * s, -mh), p + Vector2(20 * s, -mh), p + Vector2(26 * s, 20)]), col)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-24 * s, -mh), p + Vector2(0, -mh - 30 * s), p + Vector2(24 * s, -mh)]), col)
			var hub = p + Vector2(0, -mh - 6 * s)
			var rot = t * (0.35 + Art.hash01(seed, 5) * 0.3) + seed
			for k in 6:
				var a = rot + TAU * k / 6.0
				var tip = hub + Vector2(cos(a), sin(a)) * 70.0 * s
				var side = Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5)) * 9.0 * s
				ci.draw_line(hub, tip, col, 2.5 * s)
				ci.draw_colored_polygon(PackedVector2Array([hub.lerp(tip, 0.3), tip, tip + side, hub.lerp(tip, 0.3) + side]), Color(col.lightened(0.18), col.a * 0.9))
			if Art.hash01(seed, 7) < 0.6:
				L.append([p + Vector2(0, -mh * 0.45), 4.0 * s, Art.hdr(pal.mote, 1.0)])
		"dome":
			var bw = (110.0 + Art.hash01(seed, 4) * 70.0) * s
			var bh = (80.0 + Art.hash01(seed, 5) * 80.0) * s
			ci.draw_rect(Rect2(p.x - bw * 0.5, p.y - bh, bw, bh), col)
			ci.draw_colored_polygon(Art.ellipse(p + Vector2(0, -bh), Vector2(bw * 0.34, bw * 0.3), 20), col)
			ci.draw_line(p + Vector2(0, -bh - bw * 0.3), p + Vector2(0, -bh - bw * 0.55), col, 3.0 * s)
			for k in 3:
				if Art.hash01(seed, 40 + k) < 0.6:
					L.append([p + Vector2(-bw * 0.3 + k * bw * 0.3, -bh * 0.55), 6.0 * s, lt])
			L.append([p + Vector2(0, -bh - bw * 0.55), 3.5 * s, acc])
		"ring":
			var c = p + Vector2(0, -(330.0 + Art.hash01(seed, 8) * 120.0) * s)
			var R = (120.0 + Art.hash01(seed, 9) * 70.0) * s
			ci.draw_line(p, c + Vector2(0, R), col, 10.0 * s)
			ci.draw_arc(c, R, 0.0, TAU, 48, col, 14.0 * s, Art.AA)
			ci.draw_arc(c, R - 9.0 * s, PI * 1.1, PI * 1.9, 20, Color(pal.rim, 0.35), 3.0 * s, Art.AA)
			L.append([c + Vector2(0, -R), 6.0 * s, acc])
			L.append([c, 3.0 * s, Color(acc, 0.5)])
		"column":
			var hh = (150.0 + Art.hash01(seed, 6) * 110.0) * s
			if Art.hash01(seed, 7) < 0.35:
				# broken column: shorter, slanted top, no capital
				hh *= 0.55
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-15 * s, 0), p + Vector2(-15 * s, -hh), p + Vector2(15 * s, -hh * 0.82), p + Vector2(15 * s, 0)]), col)
			else:
				ci.draw_rect(Rect2(p.x - 15 * s, p.y - hh, 30 * s, hh), col)
				ci.draw_rect(Rect2(p.x - 26 * s, p.y - hh - 14 * s, 52 * s, 14 * s), col)
			if Art.hash01(seed, 66) < 0.5:
				L.append([p + Vector2(0, -hh - 30 * s), 5.0 * s, acc])
		"grove":
			# 0.8.45 (owner liked the far-away trees of the premium test): a row of
			# small trees along the hill, the country's own kind, getting smaller
			# and hazier toward the back
			var tree_kind: String = {"pavers": "olive", "moss": "pine", "boards": "birch", "snow": "pine"}.get(str(pal.get("surface", "")), "olive")
			var nt := 5 + int(Art.hash01(seed, 71) * 6.0)
			var span := (260.0 + Art.hash01(seed, 72) * 260.0) * s
			for k in nt:
				var u := float(k) / maxf(nt - 1, 1)
				var q: Vector2 = p + Vector2((u - 0.5) * span + (Art.hash01(seed * 5 + k, 73) - 0.5) * 30.0 * s, Art.hash01(seed * 5 + k, 74) * 14.0 * s)
				var ks := s * (0.26 + Art.hash01(seed * 5 + k, 75) * 0.12)
				var kk := tree_kind
				if tree_kind == "olive" and Art.hash01(seed * 5 + k, 76) < 0.3:
					kk = "cypress"
				_feature(ci, layer, kk, q, ks, col, seed * 7 + k)
		"olive":
			ci.draw_line(p, p + Vector2(6 * s, -70 * s), col, 12.0 * s)
			ci.draw_line(p + Vector2(4 * s, -50 * s), p + Vector2(-30 * s, -90 * s), col, 7.0 * s)
			for k in 7:
				var a = float(k) / 7.0 * TAU
				ci.draw_circle(p + Vector2(cos(a) * 52 * s, -110 * s + sin(a) * 28 * s), (30.0 + Art.hash01(seed, k) * 16.0) * s, col)
			ci.draw_circle(p + Vector2(0, -112 * s), 46 * s, col)
		"cypress":
			var cyh = (100.0 + Art.hash01(seed, 2) * 80.0) * s
			var cyw = (20.0 + Art.hash01(seed, 3) * 12.0) * s
			ci.draw_colored_polygon(Art.ellipse(p + Vector2(0, -cyh), Vector2(cyw, cyh), 20), col)
		"pine":
			var ph = (220.0 + Art.hash01(seed, 2) * 230.0) * s
			var tiers := 4 + int(Art.hash01(seed, 8) * 3.0)
			var wf = 0.75 + Art.hash01(seed, 9) * 0.55
			var lean = (Art.hash01(seed, 10) - 0.5) * 0.12
			ci.draw_line(p, p + Vector2(lean * ph, -ph), col, 8.0 * s)
			for k in tiers:
				var f = float(k) / float(tiers)
				var yy = p.y - ph * (0.18 + 0.8 * f)
				var cx = p.x + lean * ph * (0.18 + 0.8 * f)
				var ww = (84.0 - 62.0 * f) * s * wf * (0.9 + Art.hash01(seed, 50 + k) * 0.25)
				var dip = (10.0 + Art.hash01(seed, 60 + k) * 18.0) * s
				ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - ww, yy + 26 * s + dip), Vector2(cx - ww * 0.45, yy + 22 * s), Vector2(cx, yy - ph * 0.24), Vector2(cx + ww * 0.45, yy + 22 * s), Vector2(cx + ww, yy + 26 * s + dip * 0.6)]), col)
		"birch":
			var bh = (200.0 + Art.hash01(seed, 2) * 140.0) * s
			ci.draw_line(p, p + Vector2(6 * s, -bh), col, 6.0 * s)
			for k in 5:
				var a = float(k) / 5.0 * TAU + Art.hash01(seed, 3)
				ci.draw_circle(p + Vector2(6 * s + cos(a) * 34 * s, -bh + sin(a) * 30 * s), (24.0 + Art.hash01(seed, 20 + k) * 14.0) * s, col)
		"bush":
			var bw = (50.0 + Art.hash01(seed, 2) * 50.0) * s
			var nb := 3 + int(Art.hash01(seed, 3) * 3.0)
			for k in nb:
				var f = (float(k) / float(nb - 1)) - 0.5
				var rr = bw * (0.42 + Art.hash01(seed, 10 + k) * 0.3) * (1.0 - absf(f) * 0.6)
				ci.draw_circle(p + Vector2(f * bw * 1.6, -rr * 0.7), rr, col)
			if Art.hash01(seed, 9) < 0.35:
				L.append([p + Vector2((Art.hash01(seed, 11) - 0.5) * bw, -bw * 0.5), 3.0 * s, Art.hdr(pal.mote, 1.0)])
		"rock":
			var rw = (40.0 + Art.hash01(seed, 2) * 70.0) * s
			var rh = rw * (0.45 + Art.hash01(seed, 3) * 0.5)
			var pts := PackedVector2Array()
			for k in 7:
				var a = PI + PI * float(k) / 6.0
				pts.append(p + Vector2(cos(a) * rw, sin(a) * rh * (0.75 + Art.hash01(seed, 20 + k) * 0.4) + 10 * s))
			ci.draw_colored_polygon(pts, col)
			ci.draw_polyline(pts.slice(1, 4), Color(pal.rim, 0.25), 2.0, Art.AA)
		"house":
			var hw = (60.0 + Art.hash01(seed, 2) * 40.0) * s
			var hh = (50.0 + Art.hash01(seed, 3) * 40.0) * s
			var flip = 1.0 if Art.hash01(seed, 4) < 0.5 else -1.0
			ci.draw_rect(Rect2(p.x - hw * 0.5, p.y - hh, hw, hh + 20 * s), col)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-hw * 0.65, -hh), p + Vector2(0, -hh - hw * 0.55), p + Vector2(hw * 0.65, -hh)]), col)
			ci.draw_rect(Rect2(p.x + flip * hw * 0.18 - 5 * s, p.y - hh - hw * 0.5, 10 * s, 26 * s), col)
			if Art.hash01(seed, 5) < 0.7:
				L.append([p + Vector2(-flip * hw * 0.18, -hh * 0.55), 5.0 * s, Art.hdr(pal.mote, 1.1)])
		"peak":
			# 0.8.45 (owner: "the mountains aren't polished"): a real mountain
			# instead of a flat triangle: a jagged ridgeline with a shoulder
			# peak, a sunlit and a shadowed face, crease lines, haze at the
			# foot and (in snowy countries) a jagged snow cap.
			var pw: float = (380.0 + Art.hash01(seed, 2) * 300.0) * s
			var phh: float = (300.0 + Art.hash01(seed, 3) * 260.0) * s
			var top: Vector2 = p + Vector2(Art.hash01(seed, 4) * 60.0 - 30.0, -phh)
			var lf: Vector2 = p + Vector2(-pw, 60)
			var rf: Vector2 = p + Vector2(pw, 60)
			if layer < 2:
				_peaks.append([p.x - pw, top.x, top.y, p.x + pw, p.y + 60.0])
			var shoulder_side := -1.0 if Art.hash01(seed, 5) < 0.5 else 1.0
			var edge := func(foot: Vector2, sgn: float) -> PackedVector2Array:
				var e := PackedVector2Array()
				var n := 9
				for k in range(1, n):
					var u := float(k) / n
					var q: Vector2 = foot.lerp(top, u)
					# rocky steps along the ridge
					var j: float = (Art.hash01(seed * 7 + k, 11 if sgn < 0 else 12) - 0.5) * 0.10 * pw * (1.0 - u)
					q += Vector2(0, j)
					# a shoulder: a little sub-peak part-way up one side
					if sgn == shoulder_side:
						q.y -= sin(clampf((u - 0.35) / 0.3, 0.0, 1.0) * PI) * phh * 0.10
					e.append(q)
				return e
			var left: PackedVector2Array = edge.call(lf, -1.0)
			var right: PackedVector2Array = edge.call(rf, 1.0)
			var sil := PackedVector2Array([lf])
			sil.append_array(left)
			sil.append(top)
			var rr: PackedVector2Array = right.duplicate()
			rr.reverse()
			sil.append_array(rr)
			sil.append(rf)
			var fogc: Color = pal.get("fog", col)
			var cols := PackedColorArray()
			for q in sil:
				var hk := clampf((q.y - top.y) / maxf(lf.y - top.y, 1.0), 0.0, 1.0)
				var c2: Color = col.lightened(0.05 * (1.0 - hk)).lerp(Color(fogc, col.a), 0.22 * hk * hk)
				c2.a = col.a
				cols.append(c2)
			ci.draw_polygon(sil, cols)
			var sun := sun_light(top)
			var sd := sun_side(top)
			var light: float = sun.length() * col.a
			var foot: Vector2 = p + Vector2((Art.hash01(seed, 6) - 0.5) * pw * 0.3, 60)
			# the face away from the sun in shade, the sunny face warmed by the rim light
			for side in [1.0, -1.0]:
				# the edge runs foot -> summit; the face goes summit -> down the edge -> foot
				var e: PackedVector2Array = (right if side > 0.0 else left).duplicate()
				e.reverse()
				var face := PackedVector2Array([top])
				face.append_array(e)
				face.append(rf if side > 0.0 else lf)
				face.append(foot)
				var wgt := maxf(sd * side, 0.0)
				if wgt > 0.02:
					ci.draw_colored_polygon(face, Color(pal.rim, 0.10 * light * wgt))
				else:
					ci.draw_colored_polygon(face, Color(0, 0, 0, 0.16 * col.a))
			# bright ridge on the sunny edge
			var sunny: PackedVector2Array = right if sd > 0.0 else left
			var ridge_line := PackedVector2Array([top])
			for k in mini(4, sunny.size()):
				ridge_line.append(sunny[sunny.size() - 1 - k])
			ci.draw_polyline(ridge_line, Color(pal.rim, 0.2 * light * absf(sd)), 2.0, Art.AA)
			# a jagged snow cap where it snows: the silhouette above the snow
			# line (so it follows every bump of the ridge), with a dripping
			# lower edge inside the mountain
			if str(pal.get("surface", "")) == "snow":
				var cap_k := 0.30
				var ys: float = top.y + (lf.y - top.y) * cap_k
				var i0 := -1
				var i1 := -1
				for k in sil.size():
					if sil[k].y < ys:
						if i0 < 0:
							i0 = k
						i1 = k
				if i0 > 0 and i1 < sil.size() - 1:
					var cut := func(pa: Vector2, pb: Vector2) -> Vector2:
						return pa.lerp(pb, clampf((ys - pa.y) / (pb.y - pa.y), 0.0, 1.0))
					var ca: Vector2 = cut.call(sil[i0 - 1], sil[i0])
					var cb: Vector2 = cut.call(sil[i1 + 1], sil[i1])
					var ridge_up := PackedVector2Array([ca])
					for k in range(i0, i1 + 1):
						ridge_up.append(sil[k])
					ridge_up.append(cb)
					# lower edge from cb back to ca, with drips down into the slope
					var jag := PackedVector2Array()
					var m := 8
					for k in range(1, m):
						var u := float(k) / m
						var q: Vector2 = cb.lerp(ca, u)
						q.y += (Art.hash01(seed * 3 + k, 40) * 0.5 + (0.5 if k % 2 == 1 else 0.1)) * phh * cap_k * 0.35
						jag.append(q)
					var cap := ridge_up.duplicate()
					cap.append_array(jag)
					var snow := Color(0.88, 0.92, 1.0, col.a).lerp(col, 0.35)
					ci.draw_colored_polygon(cap, snow)
					# the half away from the sun in shade
					var ti := 0
					for k in ridge_up.size():
						if ridge_up[k].y < ridge_up[ti].y:
							ti = k
					var tp: Vector2 = ridge_up[ti]
					var shade := PackedVector2Array()
					if sd > 0.0:
						for k in range(ti, -1, -1):
							shade.append(ridge_up[k])
						for k in range(jag.size() - 1, -1, -1):
							if jag[k].x < tp.x:
								shade.append(jag[k])
					else:
						for k in range(ti, ridge_up.size()):
							shade.append(ridge_up[k])
						for k in jag.size():
							if jag[k].x > tp.x:
								shade.append(jag[k])
					if shade.size() >= 3:
						ci.draw_colored_polygon(shade, Color(0.2, 0.25, 0.4, 0.25 * col.a))
		"lantern":
			var bob = sin(t * 1.3 + seed) * 12.0
			var lp = p + Vector2(0, -(120.0 + Art.hash01(seed, 2) * 160.0) * s + bob)
			ci.draw_circle(lp, 7.0 * s, col.lightened(0.2))
			L.append([lp, 10.0 * s, Art.hdr(acc, 1.3)])
		"fern":
			# arching fronds with paired leaflets that shrink towards the tip
			var nf := 5 + int(Art.hash01(seed, 3) * 3.0)
			for k in nf:
				var f = (float(k) / float(nf - 1)) - 0.5
				var a = -PI * 0.5 + f * 1.9
				var dir = Vector2(cos(a), sin(a))
				var L0 = (70.0 + Art.hash01(seed, 10 + k) * 40.0) * s * (1.0 - absf(f) * 0.35)
				var bend = Vector2(f * 46.0 * s, 0) + Vector2(0, 28.0 * s * absf(f))
				var sway = Vector2(sin(t * 0.9 + seed + k) * 3.0 * s, 0)
				var prev = p
				var steps := 8 if Art.Q >= 2 else 5
				for j in range(1, steps + 1):
					var u = float(j) / steps
					var q = p + dir * L0 * u + bend * u * u + sway * u
					var d = (q - prev).normalized()
					var nrm = d.orthogonal()
					var lw = (1.0 - u) * 10.0 * s + 2.0 * s
					_b_quad(prev, q, maxf(1.5 * s * (1.0 - u), 0.6), maxf(1.5 * s * (1.0 - u), 0.6))
					_b_leaf(q + nrm * lw * 0.7, lw, lw * 0.38, nrm.angle() - 0.4)
					_b_leaf(q - nrm * lw * 0.7, lw, lw * 0.38, nrm.angle() + PI + 0.4)
					prev = q
			_b_flush(ci, col)
		"bridge":
			# Tied-arch bridge: the arch springs from the deck, hangers hold the
			# deck, and piers/towers go down into the hill (bases hidden by the
			# ridge fill drawn after features), so nothing floats.
			var bl = 700.0 * s
			var deck = p.y - 150.0 * s
			var rise = 190.0 * s
			var x0 = p.x - bl * 0.5
			var arc = PackedVector2Array()
			for k in 25:
				var f = float(k) / 24.0
				arc.append(Vector2(x0 + bl * f, deck - sin(f * PI) * rise))
			for px in [x0, x0 + bl * 0.34, x0 + bl * 0.66, x0 + bl]:
				ci.draw_rect(Rect2(px - 11.0 * s, deck, 22.0 * s, 420.0 * s), col)
				ci.draw_rect(Rect2(px - 16.0 * s, deck + 4.0 * s, 32.0 * s, 10.0 * s), col)
			for ex in [x0, x0 + bl]:
				ci.draw_rect(Rect2(ex - 15.0 * s, deck - 70.0 * s, 30.0 * s, 70.0 * s), col)
				L.append([Vector2(ex, deck - 78.0 * s), 4.0 * s, acc])
			# 0.8.22: approach roads on embankments slope down from both ends into
			# the hills (their feet are hidden by the ridge fill), so the bridge
			# connects land to land instead of ending in mid-air
			for side in [[x0, -1.0], [x0 + bl, 1.0]]:
				var ex2: float = side[0]
				var dx: float = side[1]
				var run := 330.0 * s
				ci.draw_colored_polygon(PackedVector2Array([Vector2(ex2, deck - 3.0 * s), Vector2(ex2 + dx * run, deck + 200.0 * s),
					Vector2(ex2 + dx * run, deck + 480.0 * s), Vector2(ex2, deck + 480.0 * s)]), col)
				ci.draw_line(Vector2(ex2, deck - 1.0 * s), Vector2(ex2 + dx * run, deck + 202.0 * s), col, 10.0 * s)
			ci.draw_line(Vector2(x0 - 30.0 * s, deck), Vector2(x0 + bl + 30.0 * s, deck), col, 14.0 * s)
			ci.draw_polyline(arc, col, 9.0 * s, Art.AA)
			for k in range(2, 23, 2):
				var q: Vector2 = arc[k]
				ci.draw_line(q, Vector2(q.x, deck), col, 2.0)
				L.append([q, 3.5 * s, Art.hdr(pal.mote, 1.2)])
		"turbine":
			var th = (300.0 + Art.hash01(seed, 3) * 140.0) * s
			var hub = p + Vector2(0, -th)
			ci.draw_line(p, hub, col, 7.0 * s)
			var rot = t * (0.4 + Art.hash01(seed, 5) * 0.5) + seed
			for k in 3:
				var a = rot + TAU * k / 3.0
				ci.draw_line(hub, hub + Vector2(cos(a), sin(a)) * 110.0 * s, col, 6.0 * s)
			L.append([hub, 6.0 * s, acc])
		"reed":
			var nr := 3 + int(Art.hash01(seed, 21) * 6.0)
			var lean = (Art.hash01(seed, 22) - 0.5) * 14.0
			for k in nr:
				var bx = p.x + (k - nr * 0.5) * (6.0 + Art.hash01(seed, 30 + k) * 8.0) * s
				var hh = (50.0 + Art.hash01(seed, k) * 90.0) * s
				var sway = sin(t * 1.2 + k + seed) * 6.0 + lean
				ci.draw_line(Vector2(bx, p.y), Vector2(bx + sway, p.y - hh), col, 3.0 * s)
				if Art.hash01(seed, 40 + k) < 0.6:
					ci.draw_colored_polygon(Art.ellipse(Vector2(bx + sway, p.y - hh), Vector2(4 * s, 13 * s), 10), col)
				else:
					ci.draw_line(Vector2(bx + sway, p.y - hh), Vector2(bx + sway * 1.8 + 14 * s, p.y - hh * 0.7), col, 2.0 * s)
		"lily":
			var lh = (120.0 + Art.hash01(seed, 2) * 140.0) * s
			var tip = p + Vector2(sin(t * 0.8 + seed) * 8.0, -lh)
			ci.draw_line(p, tip, col, 4.0 * s)
			ci.draw_colored_polygon(Art.ellipse(tip, Vector2(14 * s, 20 * s), 14), col)
			L.append([tip, 9.0 * s, Art.hdr(pal.mote, 1.4)])
		"castle":
			var ch = (240.0 + Art.hash01(seed, 2) * 160.0) * s
			ci.draw_rect(Rect2(p.x - 36 * s, p.y - ch, 72 * s, ch), col)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-46 * s, -ch), p + Vector2(0, -ch - 120 * s), p + Vector2(46 * s, -ch)]), col)
			ci.draw_rect(Rect2(p.x + 50 * s, p.y - ch * 0.6, 50 * s, ch * 0.6), col)
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(44 * s, -ch * 0.6), p + Vector2(75 * s, -ch * 0.6 - 70 * s), p + Vector2(106 * s, -ch * 0.6)]), col)
			L.append([p + Vector2(0, -ch * 0.62), 6.0 * s, Art.hdr(pal.mote, 1.1)])
			L.append([p + Vector2(0, -ch - 120 * s), 5.0 * s, acc])
			var fl = p + Vector2(0, -ch - 120 * s)
			ci.draw_line(fl, fl + Vector2(0, -40 * s), col, 3.0)
			var wv = sin(t * 3.0 + seed) * 6.0 * s
			ci.draw_colored_polygon(PackedVector2Array([fl + Vector2(0, -40 * s), fl + Vector2(40 * s, -32 * s + wv), fl + Vector2(0, -22 * s)]), Color(acc, 0.8))

func _draw_lights(ci: Node2D, i: int) -> void:
	if pal.get("day", false):
		return   # lamps, windows and lighthouse beams are off in daylight (0.8.27)
	var fade = [0.55, 0.8, 1.0][i]
	for b in _beams[i]:
		# a lighthouse beam slowly sweeping round (two opposite beams)
		var lp: Vector2 = b[0]
		var bs: float = b[1]
		var a0: float = t * 0.6
		for side in [0.0, PI]:
			var a: float = a0 + side
			var dir := Vector2(cos(a), sin(a) * 0.35)
			var w := 0.5 + 0.5 * absf(cos(a))  # longer when pointing sideways
			var e := lp + dir * 900.0 * bs * w
			var n := Vector2(-dir.y, dir.x)
			ci.draw_polygon(PackedVector2Array([lp + n * 4.0, lp - n * 4.0, e - n * 70.0 * bs, e + n * 70.0 * bs]),
				PackedColorArray([Color(1.0, 0.92, 0.7, 0.22 * fade), Color(1.0, 0.92, 0.7, 0.22 * fade), Color(1.0, 0.92, 0.7, 0.0), Color(1.0, 0.92, 0.7, 0.0)]))
	for L in _lights[i]:
		var c: Color = L[2]
		Art.glow(ci, L[0], L[1] * 4.0, Color(c, 0.6 * fade), 5)
		ci.draw_circle(L[0], L[1] * 0.6, Art.hdr(c, 1.6 * fade))

## Sea (Greece) / river (Danube) between the far hills and the middle layer,
## with the sun's reflection column and drifting glints.
func _draw_water(ci: Node2D) -> void:
	var w = size.x
	var y0 = _layer_base(0) - 6.0
	var y1 = size.y
	var hor: Color = pal.sky[2]
	var sc: Color = pal.sun
	var near: Color = pal.layers[1].lerp(pal.sky[1], 0.35)
	var top_c: Color = hor.lerp(sc, 0.25)
	var mid_c: Color = hor.lerp(near, 0.55)
	ci.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y0 + 90.0), Vector2(0, y0 + 90.0)]),
		PackedColorArray([top_c, top_c, mid_c, mid_c]))
	ci.draw_rect(Rect2(0, y0 + 90.0, w, y1 - y0), mid_c)
	ci.draw_line(Vector2(0, y0 + 1.0), Vector2(w, y0 + 1.0), Color(sc.lightened(0.3), 0.55), 2.0)
	var sx: float = _sun_screen().x
	var a: float = 0.55 * pal.water * (0.25 + 0.75 * sun_vis)
	ci.draw_polygon(PackedVector2Array([Vector2(sx - 70, y0), Vector2(sx + 70, y0), Vector2(sx + 150, y0 + 140), Vector2(sx - 150, y0 + 140)]),
		PackedColorArray([Color(sc, a), Color(sc, a), Color(sc, 0.0), Color(sc, 0.0)]))
	for i in [10, 22, 40][Art.Q]:
		var yy = y0 + 4.0 + pow(Art.hash01(i, 3), 1.5) * 120.0
		var spread = 30.0 + (yy - y0) * 1.8
		var cx = sx + (Art.hash01(i, 9) - 0.5) * spread * 2.0 + sin(t * 1.3 + i) * 8.0
		var ln = 8.0 + Art.hash01(i, 4) * 46.0 * (0.4 + (yy - y0) / 120.0)
		var al = (0.35 + 0.35 * sin(t * 2.2 + i * 1.7)) * pal.water * (0.3 + 0.7 * sun_vis)
		ci.draw_line(Vector2(cx - ln, yy), Vector2(cx + ln, yy), Color(sc.lightened(0.4), al), 2.0)
	# slow ripple lines across the whole surface
	for k in 4:
		var yy = y0 + 18.0 + k * 26.0
		var off = fposmod(-cam_x * (0.08 + k * 0.03) + k * 211.0, 260.0)
		var x = off - 260.0
		while x < w:
			ci.draw_line(Vector2(x, yy), Vector2(x + 60.0 + k * 20.0, yy), Color(hor.lightened(0.2), 0.10), 1.5)
			x += 260.0
	_draw_ships(ci, y0)

func _draw_haze(ci: Node2D, i: int) -> void:
	if i == 0 and pal.water > 0.01:
		_draw_water(ci)
	var fog: Color = pal.fog
	var y = _layer_base(i) - 80.0
	var h = 220.0
	ci.draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y), Vector2(size.x, y + h), Vector2(0, y + h)]),
		PackedColorArray([Color(fog, 0.0), Color(fog, 0.0), Color(fog, 0.30 - i * 0.08), Color(fog, 0.30 - i * 0.08)]))
	ci.draw_rect(Rect2(0, y + h, size.x, size.y), Color(fog, 0.30 - i * 0.08))
	_draw_mist_ridge(ci, i)

## 0.8.45 (review: the layers jumped from the horizon straight to the dark
## near shapes): a soft hill of mist between this layer and the next, lighter
## than the hills in front of it, so depth builds up step by step.
func _draw_mist_ridge(ci: Node2D, i: int) -> void:
	if Art.Q == 0 or i > 1:
		return
	var par: float = (PAR[i] + PAR[i + 1]) * 0.5
	var off: float = cam_x * par
	var y0: float = lerpf(_layer_base(i), _layer_base(i + 1), 0.45) - cam_y * par * 0.05
	var amp: float = [56.0, 34.0][i]
	var fog: Color = pal.fog.lerp(pal.sky[2], 0.25)
	var a_top: float = [0.34, 0.24][i] * (0.75 if pal.get("day", false) else 1.0)
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var x := -40.0
	var k := 0
	while x <= size.x + 40.0:
		var ry: float = y0 - Art.ridge(x + off, 11.3 + i * 5.1, amp, 0.0021 + i * 0.0012) - amp * 0.4
		verts.append_array([Vector2(x, ry), Vector2(x, y0 + 150.0)])
		cols.append_array([Color(fog, a_top), Color(fog, a_top * 0.25)])
		if k > 0:
			var b0 := (k - 1) * 2
			idx.append_array([b0, b0 + 2, b0 + 1, b0 + 1, b0 + 2, b0 + 3])
		x += 32.0
		k += 1
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, verts, cols)

func _draw_shafts(ci: Node2D) -> void:
	if sun_vis < 0.02 or not rays_on:
		return
	# rays start at the sun/moon disc itself (same position as _draw_sky_light)
	var c0 = _sun_screen()
	var sc: Color = pal.sun
	if pal.get("day", false):
		sc = Color(sc, sc.a * 0.3)   # softer beams in daylight (0.8.45: 0.45 -> 0.3)
	var swap := 1.0 if tr_from.is_empty() else absf(_sky_k() - 0.5) * 2.0
	var r0: float = pal.sun_r * 0.35
	for k in 7:
		var a = 1.80 + (k - 3) * 0.20 + sin(t * 0.13 + k * 1.7) * 0.03
		var len = size.y * 0.95   # 0.8.45: the cones reached the ground and washed it out
		var w0 = 6.0 + Art.hash01(k, 3) * 14.0
		var w1 = 180.0 + Art.hash01(k, 4) * 220.0
		var dir = Vector2(cos(a), sin(a))
		var nrm = Vector2(-dir.y, dir.x)
		var sp = c0 + dir * r0
		var e = sp + dir * len
		var al = (0.014 + 0.008 * sin(t * 0.4 + k * 2.1)) * (1.0 + calm * 0.5) * sun_vis * swap
		ci.draw_polygon(PackedVector2Array([sp + nrm * w0, sp - nrm * w0, e - nrm * w1, e + nrm * w1]),
			PackedColorArray([Color(sc, al), Color(sc, al), Color(sc, 0.0), Color(sc, 0.0)]))

var _rm_frame := -999
var _rm := false
## Reduced motion, read from the game's settings (cached; checked twice a second).
func _reduced() -> bool:
	if _frame - _rm_frame > 30:
		_rm_frame = _frame
		var m = get_tree().current_scene if is_inside_tree() else null
		_rm = m != null and "save" in m and m.save != null and bool(m.save.data.get("settings", {}).get("reduced_motion", false))
	return _rm

func _draw_motes(ci: Node2D) -> void:
	var rm: bool = _reduced()
	var n = [8, 18, 30][Art.Q]
	var mc: Color = pal.mote
	for i in n:
		var par = 0.25 + Art.hash01(i, 1) * 0.9
		var sx = fposmod(Art.hash01(i, 2) * size.x * 1.5 - cam_x * par + sin(t * 0.3 + i) * 30.0, size.x * 1.5) - size.x * 0.25
		var sy = fposmod(Art.hash01(i, 3) * size.y - t * (8.0 + Art.hash01(i, 4) * 20.0) + sin(t * 0.7 + i) * 20.0, size.y * 0.9)
		var r = 1.2 + Art.hash01(i, 5) * 3.0 * par
		var a = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.0 + i * 1.3))
		Art.glow(ci, Vector2(sx, sy), r * 4.0, Color(mc, 0.45 * a), 3)
	_draw_weather(ci, rm)
	if not tr_from.is_empty():
		_draw_border_veil(ci)

## Country weather. Each is tiny and sits in the upper two thirds of the sky or on the far
## edges, never over the road. Which one shows depends on the country at that screen x.
func _draw_weather(ci: Node2D, rm: bool) -> void:
	if rm:
		return
	var q: int = Art.Q
	var cnt: int = [4, 8, 14][q]
	var gy: float = _ground_y()
	for i in cnt:
		var sx0: float = Art.hash01(i, 21) * size.x * 1.4 - size.x * 0.2
		var par: float = 0.2 + Art.hash01(i, 22) * 0.5
		var sx: float = fposmod(sx0 - cam_x * par * 0.5, size.x * 1.4) - size.x * 0.2
		var nm: String = _side(_mix(0.36, sx)).get("name", "")
		var f: float = 1.0 if tr_from.is_empty() else absf(_mix(0.36, sx) - 0.5) * 2.0
		var h: float = Art.hash01(i, 23)
		match nm:
			"The Amber Shore":
				if i % 3 == 0:
					# a gull gliding with slow wingbeats
					var gx: float = fposmod(sx0 + t * (14.0 + h * 10.0) - cam_x * 0.05, size.x * 1.4) - size.x * 0.2
					var gyy: float = gy * (0.22 + h * 0.3) + sin(t * 0.6 + i) * 14.0
					var fl: float = sin(t * 3.0 + i * 2.0) * 5.0
					ci.draw_polyline(PackedVector2Array([Vector2(gx - 9, gyy - fl), Vector2(gx, gyy), Vector2(gx + 9, gyy - fl)]), Color(pal.rim, 0.45 * f), 1.6, Art.AA)
				else:
					# a falling petal
					var py: float = fposmod(h * gy - t * -(14.0 + h * 14.0), gy * 0.9)
					var px: float = sx + sin(t * 0.9 + i) * 24.0
					var rot: float = t * 1.5 + i
					ci.draw_colored_polygon(Art.ellipse(Vector2(px, py), Vector2(4.0, 2.0), 6, rot), Color(1.0, 0.72, 0.78, 0.5 * f))
			"Lanternwood":
				# fireflies: warm, slow, blinking
				var fx: float = sx + sin(t * 0.5 + i * 1.7) * 40.0
				var fy: float = gy * (0.42 + h * 0.5) + cos(t * 0.4 + i * 2.3) * 26.0
				var bl: float = maxf(0.0, sin(t * 1.3 + i * 4.1))
				if bl > 0.05:
					Art.glow(ci, Vector2(fx, fy), 8.0 + 6.0 * bl, Color(1.0, 0.95, 0.5, 0.75 * bl * f), 3)
			"Mirrorwater":
				# dandelion seeds drifting up and across; mist is drawn below
				var dx: float = fposmod(sx0 + t * (10.0 + h * 8.0), size.x * 1.4) - size.x * 0.2
				var dy: float = gy * (0.3 + h * 0.5) + sin(t * 0.8 + i) * 18.0 - fposmod(t * 4.0 + h * 50.0, 50.0)
				var dp := Vector2(dx, dy)
				ci.draw_circle(dp, 1.2, Color(1, 1, 1, 0.5 * f))
				ci.draw_line(dp, dp + Vector2(-4.0, 5.0), Color(1, 1, 1, 0.3 * f), 1.0)
				ci.draw_line(dp, dp + Vector2(0.0, 6.0), Color(1, 1, 1, 0.3 * f), 1.0)
				ci.draw_line(dp, dp + Vector2(4.0, 5.0), Color(1, 1, 1, 0.3 * f), 1.0)
			"Starfall Heights":
				# gentle snow: round soft flakes sinking and swaying
				var sy: float = fposmod(h * gy + t * (20.0 + h * 22.0), gy)
				var snx: float = sx + sin(t * 0.7 + i * 1.9) * 26.0
				ci.draw_circle(Vector2(snx, sy), 2.0 + h * 1.8, Color(0.95, 0.97, 1.0, 0.8 * f))
	# Danube mist: a few soft slow bands low over the water
	if q >= 1 and (pal.get("name", "") == "Mirrorwater" or not tr_from.is_empty()):
		for k in 3:
			var mx: float = fposmod(k * size.x * 0.5 + t * 6.0 - cam_x * 0.08, size.x * 1.6) - size.x * 0.3
			var f2: float = 1.0 if tr_from.is_empty() else absf(_mix(0.36, mx) - 0.5) * 2.0
			if _side(_mix(0.36, mx)).get("name", "") != "Mirrorwater":
				continue
			var my: float = gy * (0.60 + 0.04 * k) + sin(t * 0.3 + k) * 5.0
			Art.glow(ci, Vector2(mx, my), 260.0, Color(pal.fog, 0.10 * f2), 3)
	# Greek sea spray: tiny white sparks off the surf
	if q >= 1 and pal.get("name", "") == "The Amber Shore":
		for k in 5:
			var ph: float = fposmod(t * 0.7 + k * 0.2, 1.0)
			var sx2: float = fposmod(k * 397.0 - cam_x * 0.15, size.x)
			ci.draw_circle(Vector2(sx2 + ph * 14.0, gy * 0.74 - sin(ph * PI) * 16.0), 1.4, Color(1, 1, 1, 0.4 * (1.0 - ph)))

## While a new country sweeps in, a soft travelling streak of its light marks the
## border, like crossing into new air.
func _draw_border_veil(ci: Node2D) -> void:
	var sx: float = _seam(0.36)
	if sx < -200.0 or sx > size.x + 200.0:
		return
	var c: Color = Color(tr_to.get("mote", Color.WHITE), 0.0)
	var c2: Color = Color(c, 0.13)
	var w: float = 170.0
	var h: float = size.y * 0.8
	ci.draw_polygon(PackedVector2Array([Vector2(sx - w, 0), Vector2(sx, 0), Vector2(sx, h), Vector2(sx - w, h)]), PackedColorArray([c, c2, c2, c]))
	ci.draw_polygon(PackedVector2Array([Vector2(sx, 0), Vector2(sx + w, 0), Vector2(sx + w, h), Vector2(sx, h)]), PackedColorArray([c2, c, c, c2]))

# ------------------------------------------------------------------ foreground
## Dark framing silhouettes drawn in front of gameplay (below the ground line
## and in the top corners only, so readability is never hurt).
## Close foreground plants framing the bottom of the screen (in front of the
## gameplay, below the ground line). Each country has its own plants, tinted
## with its colours and caught by a thin rim of light, so they read as plants
## rather than black spikes.
var fg_plants := 0   # debug: plants drawn in the last foreground pass

func draw_foreground(ci: Node2D, gy: float) -> void:
	fg_plants = 0
	var off = cam_x * 1.55
	# 0.8.15: the near plants carry the scene's colour (not near-black), with a
	# stronger sunlit rim, little grass clumps between them, and soft
	# out-of-focus light specks drifting in front of the lens.
	var col: Color = pal.layers[2].darkened(0.35).lerp(pal.ground, 0.2).lerp(pal.sky[0], 0.15)
	col.a = 0.97
	var rim: Color = Color(pal.rim.lightened(0.15), 0.55)
	_draw_fg_clumps(ci, off * 0.9, col.lightened(0.04))
	var kind: String = pal.get("surface", "pavers")
	var cw = 820.0
	var c0 = int(floor((off - 400.0) / cw))
	var c1 = int(floor((off + size.x + 400.0) / cw))
	for c in range(c0, c1 + 1):
		var r = Art.hash01(c, 501)
		if r > 0.6:
			continue
		var sx = c * cw + r * 420.0 - off
		if sx > -500.0 and sx < size.x + 500.0:
			fg_plants += 1
		var base = Vector2(sx, size.y + 30.0)
		var sway = sin(t * 0.8 + c) * 0.04
		var tall = 0.75 + Art.hash01(c, 504) * 0.5
		# 0.8.45 (review: cattails and agave cut into the play area and covered
		# Kavi): front plants stay low, and duck further around Kavi's column
		tall *= 0.72 * lerpf(0.5, 1.0, clampf((absf(sx - hero_x) - 120.0) / 260.0, 0.0, 1.0))
		match kind:
			"moss":
				# a big fern: arching fronds with leaflets
				var nf: int = 6 if Art.Q >= 1 else 4
				for k in nf:
					var f = k / float(nf - 1) - 0.5
					var tip = base + Vector2(f * 300.0, -230.0 * tall * (1.0 - absf(f) * 0.5)).rotated(sway)
					_frond(ci, base, tip, Vector2(f * 120.0, 60.0), 14.0, col, rim)
				_b_flush(ci, col)
			"boards":
				# reeds and cattails by the water
				for k in 7:
					var bx = base + Vector2((k - 3) * 22.0, 0)
					var h = (200.0 + Art.hash01(c, 520 + k) * 140.0) * tall
					var tip = bx + Vector2(sin(t * 1.1 + k + c) * 10.0 + (k - 3) * 8.0, -h)
					_leaf(ci, bx, tip, Vector2((k - 3) * 10.0, 0), 7.0, col, rim)
					if k % 2 == 0:
						ci.draw_colored_polygon(Art.ellipse(tip + Vector2(0, 26), Vector2(7, 22), 12), col)
			"snow":
				# a snowy pine bough sweeping in from below
				var tip = base + Vector2(320.0, -200.0 * tall).rotated(sway)
				_leaf(ci, base, tip, Vector2(80, 40), 10.0, col, rim)
				var snowy := PackedVector2Array()
				for k in range(1, 9):
					var u = k / 9.0
					var q = base.lerp(tip, u) + Vector2(80, 40) * (u - u * u) * 4.0
					for sd in [-1.0, 1.0]:
						var nt = q + Vector2(30.0 * (1.0 - u) + 10.0, sd * (40.0 * (1.0 - u) + 12.0)).rotated(-0.5)
						_b_quad(q, nt, 6.0 * (1.0 - u * 0.5), 1.0)
						snowy.append(q.lerp(nt, 0.3))
						snowy.append(nt)
				_b_flush(ci, col)
				ci.draw_multiline(snowy, Color(0.92, 0.95, 1.0, 0.55), 2.0)
			_:
				# Greece: an agave / wild lily clump with broad curved leaves
				var nl := 5 + int(Art.hash01(c, 502) * 3.0)
				for k in nl:
					var f = (float(k) / float(nl - 1)) - 0.5
					var tip = base + Vector2(f * 340.0, -(170.0 + Art.hash01(c, 530 + k) * 110.0) * tall * (1.0 - absf(f) * 0.4)).rotated(sway)
					_leaf(ci, base + Vector2(f * 40.0, 0), tip, Vector2(f * 70.0, -20.0), 26.0, col, rim)

func _draw_fg_clumps(ci: Node2D, off: float, col: Color) -> void:
	var cw := 300.0
	var c0 := int(floor((off - 200.0) / cw))
	var c1 := int(floor((off + size.x + 200.0) / cw))
	for c in range(c0, c1 + 1):
		if Art.hash01(c, 541) > 0.55:
			continue
		var bx: float = c * cw + Art.hash01(c, 542) * 180.0 - off
		# separate blade triangles (0.8.23: one zigzag outline could fail to
		# triangulate while swaying and blink out for a frame)
		var n := 7
		for k in n:
			var u := float(k) / (n - 1)
			var h := (50.0 + Art.hash01(c, 550 + k) * 70.0) * (1.0 - absf(u - 0.5) * 0.9)
			var x := bx - 50.0 + u * 100.0
			var lean := sin(t * 1.1 + c + k * 0.4) * 10.0 + (u - 0.5) * 30.0
			var i := _bv.size()
			_bv.append_array([Vector2(x - 9.0, size.y + 10.0), Vector2(x + 9.0, size.y + 10.0), Vector2(x + lean, size.y - h)])
			_bi.append_array([i, i + 1, i + 2])
		_b_flush(ci, col)

## Out-of-focus light specks (bokeh) close to the camera: big, soft, slow.
func draw_bokeh(ci: Node2D) -> void:
	if not bokeh_on:
		return
	var n: int = [4, 6, 10][Art.Q]
	var warm: Color = pal.rim.lerp(pal.mote, 0.5)
	for i in n:
		var h1 := Art.hash01(i, 701)
		var h2 := Art.hash01(i, 702)
		var depth := 0.5 + Art.hash01(i, 703) * 0.5
		var x: float = fposmod(h1 * size.x * 1.4 - cam_x * 1.2 * depth - t * 6.0, size.x * 1.4) - size.x * 0.2
		var y: float = size.y * (0.15 + h2 * 0.8) + sin(t * 0.4 + i * 1.7) * 18.0
		var r: float = 18.0 + depth * 34.0
		var a: float = (0.035 + 0.05 * pal.stars) * (0.6 + 0.4 * sin(t * 0.7 + i * 2.3))
		Art.glow(ci, Vector2(x, y), r * 1.3, Color(warm, a * 2.2))

## A curved, tapering leaf from base to tip (bend pushes the middle sideways).
func _leaf(ci: Node2D, base: Vector2, tip: Vector2, bend: Vector2, w: float, col: Color, rim: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var n := 9
	for k in n + 1:
		var u := float(k) / n
		var q := base.lerp(tip, u) + bend * (u - u * u) * 4.0
		var q2 := base.lerp(tip, minf(u + 0.05, 1.0)) + bend * ((u + 0.05) - (u + 0.05) * (u + 0.05)) * 4.0
		var nrm := (q2 - q).normalized().orthogonal() if k < n else Vector2.ZERO
		var ww := w * sin(PI * minf(u * 0.9 + 0.1, 1.0)) * (1.0 - u * 0.4)
		left.append(q + nrm * ww)
		right.append(q - nrm * ww)
	# 0.8.23: built from triangles between the two edges instead of one outline
	# polygon. As a leaf sways its outline sometimes couldn't be triangulated
	# (pointed tip) and the engine silently skipped the fill for that frame:
	# the front-row leaves "appeared and disappeared" (owner's phone recording).
	var flush_after := _bi.is_empty()
	for k in n:
		var i := _bv.size()
		_bv.append_array([left[k], right[k], right[k + 1], left[k + 1]])
		_bi.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	if flush_after:
		_b_flush(ci, col)
	ci.draw_polyline(left, rim, 1.5, Art.AA)

## A fern frond: a curved stem with paired leaflets shrinking to the tip.
func _frond(ci: Node2D, base: Vector2, tip: Vector2, bend: Vector2, w: float, col: Color, rim: Color) -> void:
	# batched: the caller flushes once per plant
	var prev := base
	for k in range(1, 11):
		var u := k / 10.0
		var q := base.lerp(tip, u) + bend * (u - u * u) * 4.0
		_b_quad(prev, q, maxf(2.5 * (1.0 - u), 0.8), maxf(2.5 * (1.0 - u), 0.8))
		var d := (q - prev).normalized()
		var lw := w * (1.1 - u)
		for sd in [-1.0, 1.0]:
			var dir2: Vector2 = (d.orthogonal() * sd * 1.6 + d * 0.6).normalized()
			_b_leaf(q + dir2 * lw * 1.1, lw * 1.15, lw * 0.42, dir2.angle())
		prev = q

# ------------------------------------------------------------------ living world
## Distant towns, little people doing things, ships and things in the sky.
## All are silhouettes in the layer colour with a few warm lights. They are
## rare and slow, so they stay special, and they never reach the play line.
const TOWN_CELL := 1700.0
const LIFE_CELL := 950.0
const SHIP_CELL := 1500.0
const WARM := Color(1.0, 0.80, 0.50)

func _warm(k := 1.15) -> Color:
	if pal.get("day", false):
		return Color(WARM, 0.25)   # town windows barely show in daylight
	return Art.hdr(WARM, k)

## Far-layer skyline: city blocks (Greece, Danube) or villages (Bulgaria,
## Carpathians), with windows that slowly switch on and off.
func _draw_town(ci: Node2D, off: float, col: Color) -> void:
	var c0 = int(floor((off - 900.0) / TOWN_CELL))
	var c1 = int(floor((off + size.x + 300.0) / TOWN_CELL))
	var win0 := _warm(1.1)
	for c in range(c0, c1 + 1):
		if Art.hash01(c, 601) > [0.25, 0.48, 0.55][Art.Q]:
			continue
		var x = c * TOWN_CELL + Art.hash01(c, 602) * TOWN_CELL * 0.4
		var w := _mix(PAR[0], x - off)
		var fade := 1.0 if tr_from.is_empty() else absf(w - 0.5) * 2.0
		if fade < 0.03:
			continue
		var village: bool = _side(w).get("town", "city") == "village"
		var tc: Color = _side(0.0).layers[0].lerp(_side(1.0).layers[0], w).lerp(pal.fog, 0.10)
		tc.a = fade
		var win := Color(win0, fade)
		var n := (4 if village else 6) + int(Art.hash01(c, 603) * (5.0 if village else 9.0))
		for b in n:
			var sd := c * 97 + b
			var bw = (30.0 if village else 24.0) + Art.hash01(sd, 1) * 34.0
			var bh: float
			if village:
				bh = 22.0 + Art.hash01(sd, 2) * 26.0
			else:
				# taller in the middle of the skyline
				var mid = 1.0 - absf(float(b) / float(n - 1) - 0.5) * 1.4
				bh = 40.0 + Art.hash01(sd, 2) * 90.0 * maxf(mid, 0.25)
			var sx = x - off
			var by = _ridge_y(0, x + bw * 0.5) + 18.0
			ci.draw_rect(Rect2(sx, by - bh, bw, bh + 40.0), tc)
			var sun := sun_light(Vector2(sx + bw * 0.5, by - bh * 0.5))
			var sdir := sun_side(Vector2(sx + bw * 0.5, by - bh * 0.5))
			for side in [1.0, -1.0]:
				var wgt := maxf(sdir * side, 0.0)
				if wgt > 0.02:
					var face_x: float = sx + bw * 0.72 if side > 0.0 else sx
					ci.draw_rect(Rect2(face_x, by - bh, bw * 0.28, bh + 40.0), Color(pal.rim, 0.25 * wgt * sun.length() * fade))
			var r = Art.hash01(sd, 3)
			if village:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(sx - 5, by - bh), Vector2(sx + bw * 0.5, by - bh - bw * 0.5), Vector2(sx + bw + 5, by - bh)]), tc)
				if r < 0.15:
					# little church tower
					ci.draw_rect(Rect2(sx + bw * 0.35, by - bh - bw * 0.5 - 40.0, bw * 0.3, 40.0), tc)
					ci.draw_colored_polygon(PackedVector2Array([Vector2(sx + bw * 0.3, by - bh - bw * 0.5 - 40.0), Vector2(sx + bw * 0.5, by - bh - bw * 0.5 - 62.0), Vector2(sx + bw * 0.7, by - bh - bw * 0.5 - 40.0)]), tc)
			elif r < 0.18:
				ci.draw_colored_polygon(Art.ellipse(Vector2(sx + bw * 0.5, by - bh), Vector2(bw * 0.45, bw * 0.4), 14), tc)
			elif r < 0.32:
				ci.draw_line(Vector2(sx + bw * 0.5, by - bh), Vector2(sx + bw * 0.5, by - bh - 34.0), tc, 2.0)
				if fmod(t + sd, 2.0) < 1.0:
					ci.draw_rect(Rect2(sx + bw * 0.5 - 1.5, by - bh - 36.0, 3, 3), Color(Art.hdr(Color(1.0, 0.35, 0.3), 1.4), fade))
			x += bw + 2.0 + Art.hash01(sd, 4) * (14.0 if village else 6.0)
			if Art.Q == 0:
				continue
			# windows: a handful per building, a few slowly blink on/off
			var nw := int(bw * bh / (260.0 if village else 420.0) / (1.0 if Art.Q >= 1 else 1.8))
			for k in nw:
				var on = sin(t * 0.25 + Art.hash01(sd, 40 + k) * 40.0) > -0.75
				if not on:
					continue
				var wx = sx + 4.0 + floor(Art.hash01(sd, 60 + k) * (bw - 10.0) / 7.0) * 7.0
				var wy = by - bh + 6.0 + floor(Art.hash01(sd, 80 + k) * maxf(bh - 22.0, 1.0) / 10.0) * 10.0
				ci.draw_rect(Rect2(wx, wy, 3.0, 4.0), Color(win, (0.55 + 0.45 * Art.hash01(sd, 90 + k)) * fade))


## A silhouette person. p = feet. Returns the right hand position.
## 0.8.46 (owner: "the background people look cheap"): real proportions (a
## smaller head, shoulders wider than the waist), knees and elbows, and a look
## of their own: short hair, a bun, a ponytail, a cap or a sun hat, a dress or
## trousers. The look comes from the life cell (_life_seed) and the order the
## people are drawn in, so it never changes from frame to frame.
var _life_seed := 0
var _person_n := 0

func _person(ci: Node2D, p: Vector2, s: float, col: Color, arm_l: float, arm_r: float, sit := false, kid := false) -> Vector2:
	var k: float = s * (0.74 if kid else 1.0)
	var sd: int = _life_seed * 7 + _person_n
	_person_n += 1
	var look := int(Art.hash01(sd, 952) * 5.0)   # 0 short, 1 bun, 2 ponytail, 3 cap, 4 sun hat
	var dress: bool = not kid and Art.hash01(sd, 951) < 0.35
	var build: float = lerpf(0.9, 1.12, Art.hash01(sd, 954))
	var hip: Vector2 = p + Vector2(0, -(15.0 if sit else 25.0) * k)
	var neck: Vector2 = hip + Vector2(0, -21.0 * k)
	# legs with knees
	if sit:
		var knee: Vector2 = hip + Vector2(12 * k, -0.5 * k)
		var foot: Vector2 = p + Vector2(12 * k, -2 * k)
		_limb_s(ci, hip, knee, 5.2 * k, 4.4 * k, col)
		_limb_s(ci, knee, foot, 4.2 * k, 3.2 * k, col)
		ci.draw_colored_polygon(Art.ellipse(foot + Vector2(3 * k, 0.5 * k), Vector2(4.4 * k, 2.1 * k), 10), col)
	else:
		for fx in [-1.0, 1.0]:
			var hp: Vector2 = hip + Vector2(fx * 2.2 * k, 0)
			var ft: Vector2 = p + Vector2(fx * 4.2 * k, -2 * k)
			var kn: Vector2 = (hp + ft) * 0.5 + Vector2(1.3 * k, 0)
			_limb_s(ci, hp, kn, 4.9 * k, 4.0 * k, col)
			_limb_s(ci, kn, ft, 4.0 * k, 3.0 * k, col)
			ci.draw_colored_polygon(Art.ellipse(ft + Vector2(2.2 * k, 0.6 * k), Vector2(4.4 * k, 2.1 * k), 10), col)
	# torso: shoulders wider than the waist, rounded shoulder caps
	var sh: Vector2 = neck + Vector2(0, 3.5 * k)
	var sw: float = 7.4 * k * build
	var ww: float = 5.0 * k
	ci.draw_colored_polygon(PackedVector2Array([sh + Vector2(-sw, -1.0 * k), sh + Vector2(sw, -1.0 * k), hip + Vector2(ww, 1.0 * k), hip + Vector2(-ww, 1.0 * k)]), col)
	ci.draw_circle(sh + Vector2(-sw + 2.4 * k, 1.0 * k), 2.6 * k, col)
	ci.draw_circle(sh + Vector2(sw - 2.4 * k, 1.0 * k), 2.6 * k, col)
	if dress:
		var hem: float = (8.0 if sit else 11.0) * k
		ci.draw_colored_polygon(PackedVector2Array([hip + Vector2(-ww, -3 * k), hip + Vector2(ww, -3 * k), hip + Vector2(ww + 4.5 * k, hem), hip + Vector2(-ww - 4.5 * k, hem)]), col)
	# neck and head
	ci.draw_line(neck + Vector2(0, 1 * k), neck + Vector2(0, -3 * k), col, 3.2 * k)
	var head: Vector2 = neck + Vector2(0.4 * k, -7.6 * k)
	ci.draw_circle(head, 5.4 * k, col)
	match look:
		1:
			ci.draw_circle(head + Vector2(-2.0 * k, -5.0 * k), 2.6 * k, col)   # a bun
		2:
			var sway: float = sin(t * 2.0 + sd) * 1.0 * k
			_limb_s(ci, head + Vector2(-4.2 * k, -1.0 * k), head + Vector2(-8.0 * k + sway, 5.0 * k), 3.0 * k, 1.4 * k, col)   # a ponytail
		3:
			ci.draw_colored_polygon(Art.ellipse(head + Vector2(0, -2.6 * k), Vector2(5.6 * k, 3.4 * k), 12), col)   # a cap
			_limb_s(ci, head + Vector2(2.0 * k, -2.4 * k), head + Vector2(8.6 * k, -2.0 * k), 2.0 * k, 1.4 * k, col)
		4:
			ci.draw_colored_polygon(Art.ellipse(head + Vector2(0, -3.0 * k), Vector2(9.5 * k, 1.7 * k), 14), col)   # a sun hat
			ci.draw_colored_polygon(Art.ellipse(head + Vector2(0, -5.2 * k), Vector2(4.6 * k, 3.2 * k), 12), col)
		_:
			ci.draw_circle(head + Vector2(-1.2 * k, -1.4 * k), 5.3 * k, col)   # short hair, a fuller back of the head
	# arms with elbows; the hands land where they always did
	var hl: Vector2 = sh + Vector2(cos(arm_l), sin(arm_l)) * 15.0 * k
	var hr: Vector2 = sh + Vector2(cos(arm_r), sin(arm_r)) * 15.0 * k
	for hand in [hl, hr]:
		var d: Vector2 = (hand - sh)
		var el: Vector2 = sh + d * 0.5 + d.orthogonal().normalized() * 1.8 * k * (1.0 if d.x >= 0.0 else -1.0)
		_limb_s(ci, sh, el, 3.4 * k, 2.9 * k, col)
		_limb_s(ci, el, hand, 2.9 * k, 2.3 * k, col)
		ci.draw_circle(hand, 2.4 * k, col)
	return hr

## Tapered limb with rounded ends.
func _limb_s(ci: Node2D, a: Vector2, b: Vector2, w0: float, w1: float, col: Color) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var n := d.normalized().orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([a + n * w0 * 0.5, b + n * w1 * 0.5, b - n * w1 * 0.5, a - n * w0 * 0.5]), col)
	ci.draw_circle(a, w0 * 0.5, col)
	ci.draw_circle(b, w1 * 0.5, col)

func _draw_life(ci: Node2D, off: float, col: Color) -> void:
	var c0 = int(floor((off - 500.0) / LIFE_CELL))
	var c1 = int(floor((off + size.x + 300.0) / LIFE_CELL))
	var s: float = SCALE[2] * 1.75
	var base_col: Color = col
	for c in range(c0, c1 + 1):
		if Art.hash01(c, 701) > [0.25, 0.50, 0.60][Art.Q]:
			continue
		var lx = c * LIFE_CELL + 80.0 + Art.hash01(c, 703) * LIFE_CELL * 0.6
		var p = Vector2(lx - off, _ridge_y(2, lx) + 3.0)
		var w := _mix(PAR[2], p.x)
		var fade := 1.0 if tr_from.is_empty() else absf(w - 0.5) * 2.0
		var life: Array = _side(w).get("life", [])
		if life.is_empty() or fade < 0.03:
			continue
		var kind: String = life[int(Art.hash01(c, 702) * life.size()) % life.size()]
		_life_seed = c
		_person_n = 0
		# fade out while passing behind Kavi, so nothing reads as part of him
		var near = 1.0 - clampf((absf(p.x - hero_x) - 110.0) / 170.0, 0.0, 1.0)
		# 0.8.45 (review): also fade behind obstacles, so no ghost figure muddies their outline
		for ox in obs_screen_x:
			near = maxf(near, 1.0 - clampf((absf(p.x - float(ox)) - 90.0) / 140.0, 0.0, 1.0))
		col = Color(base_col, (1.0 - near * 0.95) * fade)
		var lamps: bool = near < 0.5 and fade > 0.5
		var flip = 1.0 if Art.hash01(c, 704) < 0.5 else -1.0
		var ph = Art.hash01(c, 705) * TAU
		match kind:
			"waver":
				_person(ci, p, s, col, PI * 0.55, -PI * 0.5 + sin(t * 7.0 + ph) * 0.55)
			"kite_kid":
				var hand = _person(ci, p, s, col, PI * 0.6, -PI * 0.25 * (1.0 + 0.5 * flip) - 0.3, false, true)
				var kp = hand + Vector2(70.0 * flip + sin(t * 1.3 + ph) * 14.0, -150.0 + cos(t * 1.1 + ph) * 10.0) * s
				var mid = (hand + kp) * 0.5 + Vector2(0, 18.0 * s)
				ci.draw_polyline(PackedVector2Array([hand, mid, kp]), Color(col.lightened(0.25), 0.8 * col.a), 1.2, Art.AA)
				var rot = sin(t * 1.7 + ph) * 0.25
				var d = Vector2(0, -16.0 * s).rotated(rot)
				var e = Vector2(11.0 * s, 0).rotated(rot)
				ci.draw_colored_polygon(PackedVector2Array([kp + d, kp + e, kp - d * 1.3, kp - e]), Color(pal.accent.lerp(Color(1, 0.5, 0.45), Art.hash01(c, 706)), col.a))
				var tail := PackedVector2Array()
				for q in 6:
					tail.append(kp - d * 1.3 + Vector2(-q * 7.0 * flip * s, q * 7.0 * s + sin(t * 4.0 + q) * 4.0 * s))
				ci.draw_polyline(tail, Color(pal.accent, 0.8 * col.a), 1.5, Art.AA)
			"fisher":
				# sitting on the end of a little wooden jetty, sun hat on, a bucket
				# beside him; the rod bends and the float bobs on the water
				var fl: float = flip
				var jx = p.x - 30 * s * fl
				ci.draw_colored_polygon(Art.rrect(Rect2(minf(jx, p.x + 16 * s * fl) - 4 * s, p.y - 14 * s, absf(p.x + 16 * s * fl - jx) + 8 * s, 6 * s), 2.0 * s), col)
				for px in [jx, p.x + 10 * s * fl]:
					ci.draw_rect(Rect2(px - 2.5 * s, p.y - 10 * s, 5 * s, 40 * s), col)
				var seat = p + Vector2(4 * s * fl, -13 * s)
				var hand = _person(ci, seat, s, col, PI * 0.5, (-0.35 if fl > 0 else PI + 0.35), true)
				# sun hat: brim + crown
				var hd = seat + Vector2(0.5 * s, -30 * s)
				ci.draw_colored_polygon(Art.ellipse(hd + Vector2(0, -4 * s), Vector2(11 * s, 2.6 * s), 12), col)
				ci.draw_colored_polygon(Art.ellipse(hd + Vector2(0, -7 * s), Vector2(6 * s, 4.5 * s), 12), col)
				# bucket
				var bk = p + Vector2(-16 * s * fl, -14 * s)
				ci.draw_colored_polygon(PackedVector2Array([bk + Vector2(-5 * s, -9 * s), bk + Vector2(5 * s, -9 * s), bk + Vector2(4 * s, 0), bk + Vector2(-4 * s, 0)]), col)
				ci.draw_arc(bk + Vector2(0, -9 * s), 5 * s, PI, TAU, 8, col, 1.2)
				# rod: a gentle curve, then the line down to a bobbing float
				var rod := PackedVector2Array()
				for k in 7:
					var u = k / 6.0
					rod.append(hand + Vector2(70.0 * fl * u, -40.0 * u + 18.0 * u * u) * s)
				ci.draw_polyline(rod, col, 2.2, Art.AA)
				var tip: Vector2 = rod[6]
				var bob = sin(t * 2.0 + ph) * 2.5
				var fpos = tip + Vector2(10.0 * fl * s, 64.0 * s + bob)
				ci.draw_line(tip, fpos, Color(col.lightened(0.35), 0.55 * col.a), 1.0)
				ci.draw_circle(fpos, 3.0 * s, Color(1.0, 0.45, 0.4, col.a))
				ci.draw_arc(fpos + Vector2(0, 3 * s), 8 * s + absf(bob), PI * 0.1, PI * 0.9, 8, Color(col.lightened(0.4), 0.35 * col.a), 1.0)
			"bench":
				ci.draw_rect(Rect2(p.x - 30 * s, p.y - 16 * s, 60 * s, 4 * s), col)
				ci.draw_rect(Rect2(p.x - 30 * s, p.y - 30 * s, 60 * s, 3 * s), col)
				ci.draw_line(p + Vector2(-26 * s, -14 * s), p + Vector2(-26 * s, 0), col, 3.0 * s)
				ci.draw_line(p + Vector2(26 * s, -14 * s), p + Vector2(26 * s, 0), col, 3.0 * s)
				_person(ci, p + Vector2(-14 * s, -2 * s), s, col, PI * 0.6, PI * 0.25, true)
				_person(ci, p + Vector2(8 * s, -2 * s), s * 0.92, col, PI * 0.7, PI * 0.4, true)
				var lamp = p + Vector2(52 * s * flip, 0)
				ci.draw_line(lamp, lamp + Vector2(0, -92 * s), col, 3.0 * s)
				if lamps:
					_lights[2].append([lamp + Vector2(0, -96 * s), 5.0 * s, _warm(1.0)])
			"cafe":
				ci.draw_line(p + Vector2(0, -36 * s), p, col, 3.0 * s)
				ci.draw_rect(Rect2(p.x - 18 * s, p.y - 36 * s, 36 * s, 4 * s), col)
				ci.draw_line(p + Vector2(0, -36 * s), p + Vector2(0, -88 * s), col, 2.0 * s)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-46 * s, -78 * s), p + Vector2(0, -96 * s), p + Vector2(46 * s, -78 * s)]), Color(pal.accent.lerp(base_col, 0.55), col.a))
				_person(ci, p + Vector2(-30 * s, 0), s, col, -0.2, PI * 0.3 + sin(t * 1.5 + ph) * 0.2, true)
				_person(ci, p + Vector2(30 * s, 0), s, col, PI + 0.2, PI * 0.6, true)
				if lamps:
					_lights[2].append([p + Vector2(0, -42 * s), 3.5 * s, _warm(1.2)])
			"cart":
				# donkey grazing beside a cart, farmer resting on the wheel
				var dp = p + Vector2(-50 * s * flip, 0)
				ci.draw_colored_polygon(Art.ellipse(dp + Vector2(0, -26 * s), Vector2(24 * s, 11 * s), 14), col)
				for lxo in [-16, -8, 10, 17]:
					ci.draw_line(dp + Vector2(lxo * s, -20 * s), dp + Vector2(lxo * s, 0), col, 3.5 * s)
				var nib = sin(t * 1.6 + ph) * 4.0 * s
				var hd = dp + Vector2(-30 * s * flip, -8 * s + nib)
				ci.draw_line(dp + Vector2(-18 * s * flip, -30 * s), hd, col, 7.0 * s)
				ci.draw_line(hd, hd + Vector2(-4 * s * flip, -12 * s), col, 2.5 * s)
				ci.draw_rect(Rect2(p.x - 10 * s, p.y - 40 * s, 52 * s, 16 * s), col)
				var wc = p + Vector2(16 * s, -14 * s)
				ci.draw_arc(wc, 14 * s, 0.0, TAU, 16, col, 3.0 * s, Art.AA)
				for q in 3:
					var a = q * PI / 3.0
					ci.draw_line(wc - Vector2(cos(a), sin(a)) * 13 * s, wc + Vector2(cos(a), sin(a)) * 13 * s, col, 1.5 * s)
				_person(ci, p + Vector2(48 * s, 0), s, col, PI * 0.9, PI * 0.5)
			"dog":
				_person(ci, p, s, col, PI * 0.5, PI * 0.25 * (1 if flip > 0 else 3))
				var dg = p + Vector2(30 * s * flip, 0)
				ci.draw_colored_polygon(Art.ellipse(dg + Vector2(0, -12 * s), Vector2(12 * s, 6 * s), 12), col)
				for lxo in [-8, 8]:
					ci.draw_line(dg + Vector2(lxo * s, -10 * s), dg + Vector2(lxo * s, 0), col, 2.5 * s)
				ci.draw_circle(dg + Vector2(13 * s * flip, -18 * s), 5.5 * s, col)
				var wag = sin(t * 12.0 + ph) * 0.6
				ci.draw_line(dg + Vector2(-11 * s * flip, -14 * s), dg + Vector2(-11 * s * flip, -14 * s) + Vector2(-flip * 8 * s, -6 * s).rotated(wag), col, 2.5 * s)
				ci.draw_line(p + Vector2(10 * s * flip, -34 * s), dg + Vector2(10 * s * flip, -16 * s), Color(col, 0.7 * col.a), 1.0)
			"cat_wall":
				# a low stone wall with a cat sitting on it, tail swishing
				ci.draw_rect(Rect2(p.x - 36 * s, p.y - 22 * s, 72 * s, 22 * s), col)
				for q in 4:
					ci.draw_rect(Rect2(p.x - 36 * s + q * 19 * s, p.y - 27 * s, 12 * s, 6 * s), col)
				_cat(ci, p + Vector2(8 * s * flip, -27 * s), s, col, flip, ph)
				_person(ci, p + Vector2(-58 * s * flip, 0), s * 0.9, col, PI * 0.55, -PI * 0.5 + sin(t * 5.0 + ph) * 0.5, false, true)
			"goats":
				# a small flock on the hill: two goats and a lamb, heads dipping to graze
				for gi in 3:
					var gs: float = s * (0.62 if gi == 2 else 0.85)
					var gp: Vector2 = p + Vector2((gi - 1) * 46.0 * s * flip, 0.0)
					_goat(ci, gp, gs, col, -flip if gi != 1 else flip, ph + gi * 1.7, gi == 0)
			"stork":
				# a chimney with a nest and a stork standing on one leg, now and then clapping its bill
				var cx2: float = p.x
				ci.draw_colored_polygon(PackedVector2Array([Vector2(cx2 - 34 * s, p.y), Vector2(cx2 - 34 * s, p.y - 50 * s), Vector2(cx2, p.y - 78 * s), Vector2(cx2 + 34 * s, p.y - 50 * s), Vector2(cx2 + 34 * s, p.y)]), col)
				ci.draw_rect(Rect2(cx2 + 12 * s, p.y - 98 * s, 12 * s, 40 * s), col)
				var nb := Vector2(cx2 + 18 * s, p.y - 98 * s)
				ci.draw_colored_polygon(Art.ellipse(nb + Vector2(0, -3 * s), Vector2(17 * s, 5 * s), 12), col)
				var bob: float = sin(t * 1.4 + ph) * 1.2 * s
				var kn: Vector2 = nb + Vector2(0, -6 * s)
				ci.draw_line(kn, kn + Vector2(0, -22 * s), col, 1.8 * s)
				ci.draw_colored_polygon(Art.ellipse(kn + Vector2(0, -32 * s + bob), Vector2(6 * s, 10 * s), 10, 0.5 * flip), col)
				var hd2: Vector2 = kn + Vector2(5 * s * flip, -46 * s + bob)
				ci.draw_line(kn + Vector2(3 * s * flip, -38 * s + bob), hd2, col, 2.6 * s)
				var clap: float = maxf(0.0, sin(t * 3.0 + ph * 2.0) - 0.7) * 3.0
				ci.draw_line(hd2, hd2 + Vector2(14 * s * flip, 1.5 * s + clap * s), col, 1.8 * s)
				ci.draw_line(hd2, hd2 + Vector2(14 * s * flip, 0.5 * s), col, 1.8 * s)
			"ducks":
				# a duck family paddling along the bank, ripples behind them
				for di in 4:
					var dd: Vector2 = p + Vector2((-di * 22.0 + sin(t * 0.5 + ph) * 8.0) * s * flip, -2.0 * s + sin(t * 2.0 + di) * 1.0 * s)
					var ds: float = s * (0.62 if di > 0 else 0.9)
					ci.draw_colored_polygon(Art.ellipse(dd, Vector2(11 * ds, 6 * ds), 10), col)
					ci.draw_circle(dd + Vector2(9 * ds * flip, -7 * ds), 4.4 * ds, col)
					ci.draw_line(dd + Vector2(12 * ds * flip, -7 * ds), dd + Vector2(17 * ds * flip, -6 * ds), col, 2.0 * ds)
					ci.draw_line(dd + Vector2(-9 * ds * flip, -3 * ds), dd + Vector2(-14 * ds * flip, -8 * ds), col, 2.4 * ds)
					ci.draw_line(dd + Vector2(-12 * ds * flip, 3 * ds), dd + Vector2(-26 * ds * flip, 3 * ds), Color(col.lightened(0.4), 0.3 * col.a), 1.0)
			"baker":
				# a baker at a bread stall with a striped awning; she waves a loaf
				ci.draw_rect(Rect2(p.x - 26 * s, p.y - 34 * s, 52 * s, 5 * s), col)
				ci.draw_line(p + Vector2(-22 * s, -30 * s), p + Vector2(-22 * s, 0), col, 3.0 * s)
				ci.draw_line(p + Vector2(22 * s, -30 * s), p + Vector2(22 * s, 0), col, 3.0 * s)
				for q in 4:
					ci.draw_colored_polygon(Art.ellipse(p + Vector2((-15 + q * 10) * s, -39 * s), Vector2(5 * s, 4 * s), 8), col)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-32 * s, -88 * s), p + Vector2(32 * s, -88 * s), p + Vector2(38 * s, -74 * s), p + Vector2(-38 * s, -74 * s)]), Color(pal.accent.lerp(base_col, 0.5), col.a))
				ci.draw_line(p + Vector2(-22 * s, -74 * s), p + Vector2(-22 * s, -34 * s), col, 2.0 * s)
				ci.draw_line(p + Vector2(22 * s, -74 * s), p + Vector2(22 * s, -34 * s), col, 2.0 * s)
				var bh := _person(ci, p + Vector2(46 * s * flip, 0), s, col, PI * 0.5, -PI * 0.5 + sin(t * 2.5 + ph) * 0.25)
				ci.draw_colored_polygon(Art.ellipse(bh + Vector2(0, -5 * s), Vector2(7 * s, 3 * s), 8, 0.3), col)
				if lamps:
					_lights[2].append([p + Vector2(0, -46 * s), 3.5 * s, _warm(1.3)])
			"cyclist":
				# a cyclist rolling slowly along the ridge path, loops back and forth
				var span: float = 150.0 * s
				var ph2: float = fposmod(t * 0.07 + ph, 1.0)
				var dirn: float = 1.0 if ph2 < 0.5 else -1.0
				var u: float = (ph2 * 2.0) if ph2 < 0.5 else (2.0 - ph2 * 2.0)
				var bp: Vector2 = p + Vector2((u - 0.5) * span, 0.0)
				var wr: float = 13.0 * s
				for wx in [-17.0, 17.0]:
					var wc2: Vector2 = bp + Vector2(wx * s, -wr)
					ci.draw_arc(wc2, wr, 0.0, TAU, 14, col, 2.0 * s, Art.AA)
					var sa: float = t * 6.0 * dirn
					ci.draw_line(wc2 - Vector2(cos(sa), sin(sa)) * wr, wc2 + Vector2(cos(sa), sin(sa)) * wr, Color(col, 0.6 * col.a), 1.0)
				var sd2: Vector2 = bp + Vector2(-17 * s, -wr)
				var fr: Vector2 = bp + Vector2(17 * s, -wr)
				var seat: Vector2 = bp + Vector2(-6 * s * dirn, -32 * s)
				ci.draw_polyline(PackedVector2Array([sd2, seat, bp + Vector2(6 * s * dirn, -wr), fr]), col, 2.0 * s, Art.AA)
				var hb: Vector2 = bp + Vector2(10 * s * dirn, -34 * s)
				ci.draw_line(fr, hb, col, 2.0 * s)
				var pt: Vector2 = seat + Vector2(0, -3 * s)
				var nk: Vector2 = pt + Vector2(5 * s * dirn, -20 * s)
				_limb_s(ci, pt, nk, 7.0 * s, 6.0 * s, col)
				ci.draw_circle(nk + Vector2(3 * s * dirn, -6 * s), 5.0 * s, col)
				_limb_s(ci, nk, hb, 3.0 * s, 2.4 * s, col)
				var pa: Vector2 = bp + Vector2(cos(t * 5.0 * dirn) * 6.0 * s, -wr + sin(t * 5.0 * dirn) * 6.0 * s)
				_limb_s(ci, pt, pa + Vector2(2 * s, -2 * s), 4.0 * s, 3.0 * s, col)

## A sitting cat (tail swishes, ears up).
func _cat(ci: Node2D, p: Vector2, s: float, col: Color, f: float, ph: float) -> void:
	ci.draw_colored_polygon(Art.ellipse(p + Vector2(0, -8 * s), Vector2(8 * s, 10 * s), 10), col)
	var hd: Vector2 = p + Vector2(2 * s * f, -22 * s)
	ci.draw_circle(hd, 6 * s, col)
	for ex in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([hd + Vector2(ex * 6 * s, -2 * s), hd + Vector2(ex * 5 * s, -11 * s), hd + Vector2(ex * 1.5 * s, -5 * s)]), col)
	var sw: float = sin(t * 2.2 + ph) * 5.0 * s
	ci.draw_polyline(PackedVector2Array([p + Vector2(-6 * s * f, -3 * s), p + Vector2(-16 * s * f, -4 * s), p + Vector2(-20 * s * f, -14 * s + sw * 0.5), p + Vector2(-17 * s * f + sw, -22 * s)]), col, 2.6 * s, Art.AA)

## A goat or lamb, facing f, dipping its head to graze.
func _goat(ci: Node2D, p: Vector2, s: float, col: Color, f: float, ph: float, horns: bool) -> void:
	ci.draw_colored_polygon(Art.ellipse(p + Vector2(0, -20 * s), Vector2(17 * s, 9 * s), 12), col)
	for lx in [-11.0, -6.0, 8.0, 13.0]:
		ci.draw_line(p + Vector2(lx * s, -15 * s), p + Vector2(lx * s, 0), col, 2.6 * s)
	var graze: float = maxf(0.0, sin(t * 0.9 + ph)) * 12.0 * s
	var nk: Vector2 = p + Vector2(14 * s * f, -24 * s)
	var hd: Vector2 = nk + Vector2(7 * s * f, -5 * s + graze)
	ci.draw_line(nk, hd, col, 5.0 * s)
	ci.draw_colored_polygon(Art.ellipse(hd + Vector2(3 * s * f, 1 * s), Vector2(6 * s, 3.6 * s), 8, 0.5 * f), col)
	if horns:
		ci.draw_line(hd + Vector2(-1 * s * f, -3 * s), hd + Vector2(-5 * s * f, -10 * s), col, 1.8 * s)
	ci.draw_line(p + Vector2(-16 * s * f, -22 * s), p + Vector2(-20 * s * f, -26 * s + sin(t * 6.0 + ph) * 1.5 * s), col, 2.0 * s)

## Ships on the Greek sea and the Danube: they drift slowly on their own and
## with the camera; lights reflect in the water.
func _draw_ships(ci: Node2D, y0: float) -> void:
	_hits_sea.clear()
	var off = cam_x * 0.11 + t * 9.0
	var c0 = int(floor((off - 500.0) / SHIP_CELL))
	var c1 = int(floor((off + size.x + 500.0) / SHIP_CELL))
	var sc: Color = pal.layers[1].darkened(0.15)
	sc.a = pal.water
	for c in range(c0, c1 + 1):
		if Art.hash01(c, 801) > 0.6:
			continue
		var wsh := _mix(0.11, c * SHIP_CELL + 350.0 - off)
		var ships: Array = _side(wsh).get("ships", [])
		if ships.is_empty():
			continue
		var kind: String = ships[int(Art.hash01(c, 802) * ships.size()) % ships.size()]
		var s = 0.55 + Art.hash01(c, 803) * 0.35
		var p = Vector2(c * SHIP_CELL + Art.hash01(c, 804) * 700.0 - off, y0 + 14.0 + Art.hash01(c, 805) * 22.0 * s)
		p.y += sin(t * 1.2 + c) * 1.2
		var skey := "ship:%d" % c
		var sa := _age(skey)
		if sa < 2.0:
			p.y += sin(sa * 9.0) * 4.0 * exp(-sa * 2.0)
		# 0.8.46 (owner: "why do all the boats look the same"): two more kinds and
		# per-ship variety (masts, decks, funnels, cargo) from the ship's own hash
		var v1 := Art.hash01(c, 806)
		var v2 := Art.hash01(c, 807)
		var top_h := {"sail": 80.0, "ferry": 62.0, "barge": 34.0, "steamer": 62.0, "fishing": 58.0, "yacht": 32.0}
		var half_w := {"sail": 34.0, "ferry": 92.0, "barge": 110.0, "steamer": 72.0, "fishing": 42.0, "yacht": 70.0}
		var hh: float = top_h.get(kind, 50.0) * s
		var hw: float = half_w.get(kind, 60.0) * s
		_hits_sea.append({"kind": "ship", "key": skey, "rect": Rect2(p.x - hw, p.y - hh, hw * 2.0, hh + 6.0),
			"top": p + Vector2((10.0 * s) if kind == "steamer" else 0.0, -hh)})
		var lights: Array = []
		match kind:
			"sail":
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-34 * s, -8 * s), p + Vector2(34 * s, -8 * s), p + Vector2(24 * s, 0), p + Vector2(-26 * s, 0)]), sc)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-2 * s, -12 * s), p + Vector2(-2 * s, -78 * s), p + Vector2(28 * s, -12 * s)]), sc)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-6 * s, -14 * s), p + Vector2(-6 * s, -62 * s), p + Vector2(-26 * s, -14 * s)]), sc)
				if v1 > 0.5:
					# a ketch: a smaller mizzen sail astern
					ci.draw_colored_polygon(PackedVector2Array([p + Vector2(22 * s, -12 * s), p + Vector2(22 * s, -46 * s), p + Vector2(36 * s, -12 * s)]), sc)
				if v2 > 0.6:
					ci.draw_line(p + Vector2(-2 * s, -76 * s), p + Vector2(-2 * s + 4 * s, -84 * s), sc, 2.0)   # a pennant
				lights.append(p + Vector2(-2 * s, -80 * s))
			"ferry":
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-90 * s, -18 * s), p + Vector2(96 * s, -18 * s), p + Vector2(80 * s, 0), p + Vector2(-84 * s, 0)]), sc)
				var decks := 1 + int(v1 * 2.99)
				for dk in decks:
					var dw: float = (110.0 - dk * 26.0) * s
					ci.draw_rect(Rect2(p.x - 60 * s + dk * 10 * s, p.y - (32 + dk * 12) * s, dw, 13 * s), sc)
					for k in int(dw / (12.0 * s)) - 1:
						lights.append(p + Vector2((-54 + dk * 10 + k * 12) * s, -(26 + dk * 12) * s))
				var fxo := lerpf(-20.0, 30.0, v2)
				ci.draw_rect(Rect2(p.x + fxo * s, p.y - (50 + decks * 12) * s, 12 * s, 20 * s), sc)
			"barge":
				ci.draw_rect(Rect2(p.x - 110 * s, p.y - 9 * s, 220 * s, 9 * s), sc)
				ci.draw_rect(Rect2(p.x - 100 * s, p.y - 16 * s, 150 * s, 7 * s), sc)
				# cargo: a few containers or a low pile, different on every barge
				var nbox := 1 + int(v1 * 3.99)
				for bi in nbox:
					var bh: float = (8.0 + Art.hash01(c * 5 + bi, 808) * 12.0) * s
					ci.draw_rect(Rect2(p.x + (-96 + bi * 38) * s, p.y - 16 * s - bh, 34 * s, bh), sc)
				ci.draw_rect(Rect2(p.x + 70 * s, p.y - 34 * s, 28 * s, 25 * s), sc)
				lights.append(p + Vector2(84 * s, -26 * s))
				lights.append(p + Vector2(-108 * s, -12 * s))
			"steamer":
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-70 * s, -14 * s), p + Vector2(74 * s, -14 * s), p + Vector2(62 * s, 0), p + Vector2(-64 * s, 0)]), sc)
				ci.draw_rect(Rect2(p.x - 50 * s, p.y - 28 * s, 90 * s, 14 * s), sc)
				ci.draw_rect(Rect2(p.x - 8 * s, p.y - 58 * s, 10 * s, 30 * s), sc)
				if v1 > 0.5:
					ci.draw_rect(Rect2(p.x + 14 * s, p.y - 52 * s, 9 * s, 24 * s), sc)
				var wc = p + Vector2(-38 * s, -14 * s)
				ci.draw_arc(wc, 15 * s, PI, TAU, 10, sc, 4.0 * s)
				for q in 6:
					var pf = fmod(t * 0.4 + q / 6.0, 1.0)
					var sp = p + Vector2(-3 * s - pf * 60.0 * s, -62 * s - pf * 50.0 * s)
					ci.draw_circle(sp, (5.0 + pf * 12.0) * s, Color(pal.fog, 0.22 * (1.0 - pf) * pal.water))
				for k in 6:
					lights.append(p + Vector2((-44 + k * 14) * s, -21 * s))
			"fishing":
				# a little fishing boat: wheelhouse, a mast with outrigger booms
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-40 * s, -12 * s), p + Vector2(42 * s, -14 * s), p + Vector2(32 * s, 0), p + Vector2(-34 * s, 0)]), sc)
				var whx := lerpf(-24.0, 6.0, v1)
				ci.draw_rect(Rect2(p.x + whx * s, p.y - 30 * s, 20 * s, 18 * s), sc)
				ci.draw_line(p + Vector2(-8 * s, -12 * s), p + Vector2(-8 * s, -56 * s), sc, 2.5 * s)
				ci.draw_line(p + Vector2(-8 * s, -50 * s), p + Vector2(-46 * s, -22 * s), sc, 1.5)
				ci.draw_line(p + Vector2(-8 * s, -50 * s), p + Vector2(28 * s, -24 * s), sc, 1.5)
				lights.append(p + Vector2((whx + 10.0) * s, -24 * s))
				lights.append(p + Vector2(-8 * s, -57 * s))
			"yacht":
				# a sleek motor yacht: long low hull, a swept cabin with a window band
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-66 * s, -12 * s), p + Vector2(72 * s, -10 * s), p + Vector2(54 * s, 0), p + Vector2(-60 * s, 0)]), sc)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-40 * s, -12 * s), p + Vector2(30 * s, -12 * s), p + Vector2(14 * s, -26 * s), p + Vector2(-30 * s, -26 * s)]), sc)
				if v1 > 0.45:
					ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-26 * s, -26 * s), p + Vector2(6 * s, -26 * s), p + Vector2(-4 * s, -34 * s), p + Vector2(-20 * s, -34 * s)]), sc)
				for k in 5:
					lights.append(p + Vector2((-30 + k * 11) * s, -18 * s))
		for lp in lights:
			ci.draw_rect(Rect2(lp.x - 1.5, lp.y - 1.5, 3.0, 3.0), Color(_warm(1.3), pal.water))
			# reflection streak
			var ry = p.y + (p.y - lp.y) * 0.25 + 4.0
			ci.draw_line(Vector2(lp.x, ry), Vector2(lp.x, ry + 6.0 + sin(t * 3.0 + lp.x) * 2.0), Color(WARM, 0.35 * pal.water), 1.5)
	_draw_sky_fx(ci, "sea")

## Sky traffic: one plane at a time with blinking lights, hot-air balloons
## drifting with the wind, or a flock of birds.
func _draw_air(ci: Node2D) -> void:
	_hits_air.clear()
	if tr_from.is_empty():
		_draw_air_set(ci, pal.get("air", []), 1.0)
	else:
		var k := clampf((t - tr_t0) / 6.0, 0.0, 1.0)
		_draw_air_set(ci, tr_from.get("air", []), 1.0 - k)
		_draw_air_set(ci, tr_to.get("air", []), k)
	_draw_sky_fx(ci, "air")

func _draw_air_set(ci: Node2D, air: Array, alpha: float) -> void:
	if air.is_empty() or alpha < 0.02:
		return
	var w = size.x
	var h = size.y
	var sil: Color = Color(pal.sky[0].darkened(0.35), alpha)
	# plane: crosses every 24 s, skips some cycles
	var P := 24.0
	var n := int(floor((t + 5.0) / P))
	var ph := fmod(t + 5.0, P) / P
	if air.has("plane") and Art.hash01(n, 901) < 0.7:
		var dir = 1.0 if Art.hash01(n, 902) < 0.5 else -1.0
		var x = lerpf(-120.0, w + 120.0, ph) if dir > 0 else lerpf(w + 120.0, -120.0, ph)
		var y = h * (0.08 + Art.hash01(n, 903) * 0.16) - ph * 30.0
		var p = Vector2(x, y)
		var pkey := "plane:%d" % n
		var pa := _age(pkey)
		var vb := Vector2(dir * (w + 240.0) / P, -30.0 / P)   # cruise velocity
		var vel := vb
		var hmir := Vector2(dir, 1.0)   # planes flying left draw the heart mirrored
		if pa < 3.0:
			# fly a heart; the smoke is laid along the plane's own path every few
			# pixels (0.8.22: it came from a point behind the tail at fixed time
			# steps, which kinked and gapped at the heart's sharp turns)
			var u := pa / 3.0 * TAU
			var ho: Vector2 = (_heart(u) - _heart(0.0)) * 4.2 * hmir
			p += ho
			vel = vb + (_heart(u + 0.01) - _heart(u)) / 0.01 * (TAU / 3.0) * 4.2 * hmir
			var pk: Dictionary = pokes[pkey]
			var last: Vector2 = pk.get("last_ho", Vector2.ZERO)
			var dist := last.distance_to(ho)
			if dist > 5.0:
				var n_puffs := int(ceil(dist / 5.0))
				for k in n_puffs:
					var q: Vector2 = (p - ho) + last.lerp(ho, float(k + 1) / n_puffs)
					sky_fx.append({"kind": "smoke", "p": q, "v": vb, "t0": t, "life": 3.6, "layer": "air"})
				pk.last_ho = ho
		var ang := vel.angle()
		var fwd := Vector2.from_angle(ang)
		if alpha > 0.5:
			_hits_air.append({"kind": "plane", "key": pkey, "rect": Rect2(p - Vector2(24, 18), Vector2(48, 36))})
		if pal.stars < 0.35 and pa >= 3.0:
			ci.draw_line(p - fwd * 18.0, p - fwd * 260.0 + Vector2(0, 6), Color(1, 1, 1, 0.10 * alpha), 2.0)
		# draw in the plane's own frame: +x is the nose. Planes flying left are
		# mirrored once (not per frame), so they roll through the loop properly.
		var rot := vb.angle() if pa >= 3.0 else ang
		ci.draw_set_transform(p, rot, Vector2(1, -1) if dir < 0 else Vector2.ONE)
		ci.draw_line(Vector2(-16, 0), Vector2(16, 0), sil, 3.0)
		ci.draw_line(Vector2(2, 0), Vector2(-6, 7), sil, 2.0)
		ci.draw_line(Vector2(-14, 0), Vector2(-18, -6), sil, 2.0)
		# sunlit edge on the side facing the sun
		var sl := sun_light(p)
		var up_side := 1.0 if sl.y < 0.0 else -1.0
		ci.draw_line(Vector2(-15, -1.6 * up_side * (-1.0 if dir < 0 else 1.0)), Vector2(15, -1.6 * up_side * (-1.0 if dir < 0 else 1.0)), Color(pal.rim.lightened(0.2), 0.55 * sl.length() * alpha), 1.5)
		# navigation lights: red and green wingtips, white tail strobe
		ci.draw_rect(Rect2(-8.5, 6, 3, 3), Color(Art.hdr(Color(1.0, 0.3, 0.3), 1.5), alpha))
		ci.draw_rect(Rect2(-5.5, -8, 3, 3), Color(Art.hdr(Color(0.3, 1.0, 0.45), 1.5), alpha))
		if fmod(t, 1.1) < 0.12:
			ci.draw_rect(Rect2(13, -2, 4, 4), Color(Art.hdr(Color(1, 1, 1), 2.0), alpha))
		if fmod(t + 0.5, 1.4) < 0.1:
			ci.draw_rect(Rect2(-19, -2, 4, 4), Color(Art.hdr(Color(1, 1, 1), 2.0), alpha))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Art.glow(ci, p + Vector2(-7 * dir, 7), 10.0, Color(1.0, 0.3, 0.3, 0.5 * alpha))
		Art.glow(ci, p + Vector2(-4 * dir, -7), 10.0, Color(0.3, 1.0, 0.45, 0.4 * alpha))
	if air.has("balloon"):
		for b in 2:
			# 0.8.22: a balloon's look and whether it flies are decided once per
			# lap across the sky, and a lap only changes while it is off-screen
			# (it used to switch every 72 s, popping balloons in mid-air)
			var raw: float = Art.hash01(b, 911) * w * 1.6 - cam_x * 0.025 - t * 7.0
			var lap := int(floor(raw / (w * 1.6)))
			if Art.hash01(b, 910 + lap * 7) > 0.62:
				continue
			var bx = raw - lap * w * 1.6 - w * 0.3
			var by = h * (0.155 + Art.hash01(b, 912) * 0.04) + sin(t * 0.5 + b * 2.0) * 5.0   # 0.8.45: between the top HUD band and the headline/tutorial area
			# 0.8.46 (owner: "same for the balloons"): six colours and four patterns,
			# picked per lap like the rest of the balloon's look
			var hues := [Color(0.95, 0.42, 0.35), Color(1.0, 0.72, 0.30), Color(0.35, 0.75, 0.80), Color(0.62, 0.45, 0.90), Color(0.55, 0.85, 0.45), Color(1.0, 0.55, 0.72)]
			var hi0 := int(Art.hash01(b, 913 + lap) * 6.0) % 6
			var bc: Color = hues[hi0].lerp(pal.sky[1], 0.35)
			bc.a = alpha
			var bc2: Color = hues[(hi0 + 2 + int(Art.hash01(b, 916 + lap) * 3.0)) % 6].lerp(pal.sky[1], 0.30)
			bc2.a = alpha
			var pat := int(Art.hash01(b, 915 + lap) * 4.0) % 4
			var bkey := "balloon:%d" % b
			var ba := _age(bkey)
			if ba < 1.3:
				by -= sin(ba / 1.3 * PI) * 46.0
			var rk: float = t - float(pokes.get(bkey, {}).get("rocket", -99.0))
			if rk < 13.0:
				# whoosh! up and away, then a slow float back down
				by -= 620.0 * smoothstep(0.0, 2.2, rk) * (1.0 - smoothstep(6.0, 13.0, rk))
			var bp = Vector2(bx, by)
			var r = 24.0 + Art.hash01(b, 914) * 10.0
			var squash: float = exp(-ba * 4.0) * sin(ba * 22.0) * 0.12 if ba < 1.5 else 0.0
			r *= 1.0 + squash
			# teardrop envelope: round crown narrowing to the throat
			var env := PackedVector2Array()
			for k in 17:
				var u = lerpf(-PI * 1.18, PI * 0.18, k / 16.0)
				env.append(bp + Vector2(cos(u), sin(u)) * r)
			env.append(bp + Vector2(r * 0.28, r * 1.35))
			env.append(bp + Vector2(-r * 0.28, r * 1.35))
			ci.draw_colored_polygon(env, bc)
			# 0.8.25: burner light inside the envelope (stronger when it roars) and
			# a sunlit rim on the side facing the sun
			var burn: float = 0.35 + 0.25 * sin(t * 7.0 + b * 3.0) * sin(t * 2.3 + b)
			if ba < 0.6 or rk < 2.5 or fmod(t * 0.7 + b, 3.0) < 0.6:
				burn = 1.0
			ci.draw_colored_polygon(Art.ellipse(bp + Vector2(0, r * 0.55), Vector2(r * 0.62, r * 0.55), 16), Color(_warm(1.0).lerp(bc, 0.35), 0.32 * burn * alpha))
			var sl := sun_light(bp)
			if sl.length() > 0.05:
				var sa0 := sl.angle()
				ci.draw_arc(bp, r * 0.97, sa0 - 0.9, sa0 + 0.9, 12, Color(pal.rim.lightened(0.25), 0.6 * sl.length() * alpha), 2.5)
			match pat:
				0:
					# vertical gores in a lighter colour
					ci.draw_colored_polygon(Art.ellipse(bp + Vector2(0, r * 0.1), Vector2(r * 0.32, r * 1.05), 14), Color(bc.lightened(0.22), alpha))
				1:
					# a belt band round the middle in the second colour
					var band := PackedVector2Array()
					for q in 7:
						var yy: float = lerpf(-0.12, 0.30, q / 6.0) * r
						band.append(bp + Vector2(-sqrt(maxf(r * r - yy * yy, 0.0)), yy))
					for q in 7:
						var yy: float = lerpf(0.30, -0.12, q / 6.0) * r
						band.append(bp + Vector2(sqrt(maxf(r * r - yy * yy, 0.0)), yy))
					ci.draw_colored_polygon(band, bc2)
				2:
					# two-tone: the right half in the second colour
					var half := PackedVector2Array()
					for q in 11:
						var u2 := lerpf(-PI * 0.5, PI * 0.18, q / 10.0)
						half.append(bp + Vector2(cos(u2), sin(u2)) * r)
					half.append(bp + Vector2(r * 0.28, r * 1.35))
					half.append(bp + Vector2(0, r * 1.35))   # closes back to the crown (first point)
					ci.draw_colored_polygon(half, bc2)
				_:
					# polka dots
					for q in 6:
						var dp: Vector2 = bp + Vector2((Art.hash01(q, 917) - 0.5) * r * 1.2, (Art.hash01(q, 918) - 0.6) * r * 1.3)
						ci.draw_circle(dp, r * 0.13, Color(bc2.lightened(0.15), alpha))
			ci.draw_arc(bp, r * 0.78, PI * 1.15, PI * 1.55, 8, Color(1, 1, 1, 0.22 * alpha), 2.0)
			var thr = bp + Vector2(0, r * 1.35)
			var bk = thr + Vector2(0, 14)
			ci.draw_line(thr + Vector2(-r * 0.26, 0), bk + Vector2(-5, 0), sil, 1.0)
			ci.draw_line(thr + Vector2(r * 0.26, 0), bk + Vector2(5, 0), sil, 1.0)
			# a tiny passenger peeking over the basket; waves when poked
			var head: Vector2 = bk + Vector2(2, -3)
			ci.draw_circle(head, 3.2, sil)
			if ba < 2.4 or rk < 13.0:
				var wv := sin(t * 14.0) * 0.6
				ci.draw_line(head + Vector2(2, 1), head + Vector2(2, 1) + Vector2.from_angle(-PI * 0.5 + wv) * 7.0, sil, 1.6)
			ci.draw_rect(Rect2(bk.x - 6, bk.y, 12, 9), sil)
			if fmod(t * 0.7 + b, 3.0) < 0.6 or ba < 0.6 or rk < 2.5:
				var fl: float = 3.5 + (6.0 if (ba < 0.6 or rk < 2.5) else 0.0) * (0.7 + 0.3 * sin(t * 30.0))
				ci.draw_circle(thr + Vector2(0, 3), fl, Color(_warm(1.8), alpha))
				Art.glow(ci, thr + Vector2(0, 2), r * 1.3, Color(1.0, 0.72, 0.35, 0.45 * alpha))
			if alpha > 0.5:
				_hits_air.append({"kind": "balloon", "key": bkey, "rect": Rect2(bp - Vector2(r, r), Vector2(r * 2.0, r * 2.35 + 23.0)), "basket": bk})
	if air.has("birds"):
		var fx = fposmod(-t * 40.0 + 300.0, w + 600.0) - 300.0
		var fy = h * 0.22 + sin(t * 0.3) * 20.0
		var sa := _age("birds")
		var scat := sin(clampf(sa / 3.2, 0.0, 1.0) * PI) if sa < 3.2 else 0.0
		if alpha > 0.5:
			_hits_air.append({"kind": "birds", "key": "birds", "rect": Rect2(Vector2(w - fx - 12.0, fy - 14.0), Vector2(90, 56))})
		for k in 7:
			var row = absi(k - 3)
			var bp = Vector2(w - fx + row * 22.0, fy + row * 12.0 + (k - 3) * 2.0)
			if scat > 0.0:
				var ang := -PI * 0.5 + (k - 3) * 0.42 + sin(k * 3.1) * 0.2
				bp += Vector2.from_angle(ang) * 240.0 * scat
			var flap = sin(t * (8.0 + 14.0 * scat) + k) * 5.0
			ci.draw_polyline(PackedVector2Array([bp + Vector2(-8, -flap), bp, bp + Vector2(8, -flap)]), sil, 2.0, Art.AA)
			var sun := sun_light(bp)
			ci.draw_line(bp, bp + Vector2(8.0 * sun_side(bp), -flap), Color(pal.rim, 0.65 * sun.length() * alpha), 1.5, Art.AA)

# ------------------------------------------------------------------ hero landmarks
## 0.8.45 (review: "nothing feels huge"): one big landmark per country between
## the far hills and the middle layer, so every stretch has a sense of scale:
## a whitewashed cliff village (Greece), a jagged ridge with a lit monastery
## and mist in the valleys (Bulgaria), a long stone bridge mirrored in the
## river (Danube), a snowy peak wall with a castle on its crag (Romania).
## Silhouettes in the layers' own colours, with lit windows and a sun rim.
const HERO_PAR := 0.10
const HERO_CELL := 2800.0

func _draw_hero(ci: Node2D) -> void:
	if Art.Q == 0 and stagger:
		return
	var off: float = cam_x * HERO_PAR
	var base_y: float = lerpf(_layer_base(0), _layer_base(1), 0.35) + 8.0 - cam_y * HERO_PAR * 0.25
	var c0 := int(floor((off - 1400.0) / HERO_CELL))
	var c1 := int(floor((off + size.x + 1400.0) / HERO_CELL))
	for c in range(c0, c1 + 1):
		if c != 0 and Art.hash01(c, 951) > 0.8:
			continue   # now and then, open sky (never at the start: the first view shows one)
		var lx: float = c * HERO_CELL + 300.0 + Art.hash01(c, 952) * (HERO_CELL - 1600.0)
		var sx: float = lx - off
		if sx < -1400.0 or sx > size.x + 1400.0:
			continue
		var w := _mix(HERO_PAR, sx)
		var side := _side(w)
		var fade := 1.0 if tr_from.is_empty() else absf(w - 0.5) * 2.0
		if fade < 0.03:
			continue
		var sil: Color = side.layers[0].lerp(side.layers[1], 0.55).lerp(side.fog, 0.10)
		sil.a = fade
		var rimc: Color = Color(side.rim, 0.10 * fade)   # 0.8.45: was 0.32, read as a wireframe
		var sc: float = 0.85 + Art.hash01(c, 953) * 0.35
		match str(side.get("surface", "pavers")):
			"pavers": pass   # owner (0.8.45 playtest): the hill village looked ugly; Greece keeps its own skyline
			"moss": _hero_ridge(ci, Vector2(sx, base_y), sc, sil, rimc, c, fade, side)
			"boards": _hero_bridge(ci, Vector2(sx, base_y), sc, sil, rimc, c, fade)
			"snow": _hero_peaks(ci, Vector2(sx, base_y), sc, sil, rimc, c, fade)

func _hero_profile(p: Vector2, half_w: float, hgt: float, seed: int, steep := 1.4) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 40
	for k in n + 1:
		var u: float = float(k) / n * 2.0 - 1.0
		var hh: float = hgt * pow(maxf(1.0 - absf(u), 0.0), 0.65) * (1.0 + 0.08 * sin(u * 9.0 + seed)) * (1.0 - smoothstep(0.82, 1.0, absf(u)) * 0.0)
		if u > 0.55:
			hh *= 1.0 - smoothstep(0.55, 0.95, u) * 0.85 * steep * 0.5   # a cliff on the sea side
		pts.append(p + Vector2(u * half_w, -hh))
	return pts

func _fill_profile(ci: Node2D, pts: PackedVector2Array, bottom: float, col: Color, rim: Color) -> void:
	var poly := pts.duplicate()
	poly.append(Vector2(pts[pts.size() - 1].x, bottom))
	poly.append(Vector2(pts[0].x, bottom))
	var pc := PackedColorArray()
	pc.resize(poly.size())
	pc.fill(col)
	var deep: Color = Color(col.darkened(0.25), col.a)
	pc[poly.size() - 1] = deep
	pc[poly.size() - 2] = deep
	ci.draw_polygon(poly, pc)
	ci.draw_polyline(pts, rim, 2.0, Art.AA)

func _hero_village(ci: Node2D, p: Vector2, sc: float, sil: Color, rim: Color, seed: int, fade: float) -> void:
	var hw := 420.0 * sc
	var hh := 230.0 * sc
	var pts := _hero_profile(p, hw, hh, seed)
	_fill_profile(ci, pts, size.y + 10.0, sil, rim)
	# a whitewashed village crowning the hill: houses packed in terraces that
	# follow the slope, lit faces towards the sky, blue domes, warm windows
	var lit: Color = Color(sil.lerp(Color(0.95, 0.90, 0.86), 0.50).lerp(side_rim_tint(), 0.08), fade)
	var shade: Color = Color(lit.darkened(0.16), fade)
	var rows: int = [2, 3, 4][Art.Q]
	for r in rows:
		var span: float = 0.70 - r * 0.10
		var n: int = 7 + (rows - r) * 2
		for k in n:
			var u: float = -0.15 - span * 0.5 + span * (float(k) + Art.hash01(seed * 13 + r * 31 + k, 961) * 0.6) / n
			var gx: float = p.x + u * hw
			var top_y: float = p.y - hh * pow(maxf(1.0 - absf(u), 0.0), 0.65)
			var bw: float = (26.0 + Art.hash01(seed * 13 + r * 31 + k, 964) * 18.0) * sc
			var bh: float = (15.0 + Art.hash01(seed * 13 + r * 31 + k, 965) * 9.0) * sc
			var gy: float = top_y + bh * 0.85 + 2.0 * sc + r * 22.0 * sc   # sits into the hill, never above its outline
			ci.draw_rect(Rect2(gx - bw * 0.5, gy - bh, bw, bh + 10.0 * sc), lit)
			ci.draw_rect(Rect2(gx - bw * 0.5, gy - bh, bw * 0.2, bh + 10.0 * sc), shade)
			ci.draw_rect(Rect2(gx - bw * 0.5 - 1.0, gy - bh - 2.5 * sc, bw + 2.0, 2.5 * sc), Color(lit.lightened(0.12), fade))
			if Art.hash01(seed * 13 + r * 31 + k, 966) < 0.55:
				ci.draw_rect(Rect2(gx + bw * 0.08, gy - bh * 0.62, 3.5 * sc, 5.0 * sc), Color(WARM, 0.95 * fade))
			if Art.hash01(seed * 13 + r * 31 + k, 967) < 0.35:
				ci.draw_rect(Rect2(gx - bw * 0.1, gy - bh * 0.5, 4.0 * sc, bh * 0.5), Color(0.20, 0.38, 0.70, fade).lerp(sil, 0.3))
	# the church on the summit
	var top := p + Vector2(-0.12 * hw, -hh * pow(0.88, 0.65) - 4.0)
	ci.draw_rect(Rect2(top.x - 20 * sc, top.y - 30 * sc, 40 * sc, 30 * sc), lit)
	ci.draw_colored_polygon(Art.ellipse(Vector2(top.x, top.y - 30 * sc), Vector2(17 * sc, 16 * sc), 16), Color(0.25, 0.45, 0.85, fade).lerp(sil, 0.25))
	ci.draw_rect(Rect2(top.x - 1.2 * sc, top.y - 54 * sc, 2.4 * sc, 10 * sc), lit)

func side_rim_tint() -> Color:
	return pal.rim

func _hero_ridge(ci: Node2D, p: Vector2, sc: float, sil: Color, rim: Color, seed: int, fade: float, side: Dictionary) -> void:
	var hw := 640.0 * sc
	var pts := PackedVector2Array()
	var n := 48
	for k in n + 1:
		var u: float = float(k) / n * 2.0 - 1.0
		var env: float = pow(maxf(1.0 - absf(u), 0.0), 0.5)
		var jag: float = absf(sin(u * 7.0 + seed)) * 0.55 + absf(sin(u * 17.0 + seed * 2.0)) * 0.25 + 0.2
		pts.append(p + Vector2(u * hw, -env * jag * 300.0 * sc))
	_fill_profile(ci, pts, size.y + 10.0, sil, rim)
	# mist pooling in the valley at its foot
	var mist: Color = side.fog
	for m in 3:
		var my: float = p.y - 40.0 - m * 26.0
		ci.draw_texture_rect(Art.dot(), Rect2(p.x - hw * (0.9 - m * 0.2), my - 30.0, hw * (1.8 - m * 0.4), 70.0), false, Color(mist, 0.22 * fade))
	# 0.8.45: the monastery block and the lantern string are gone (they read as random shapes)
	pass

func _hero_bridge(ci: Node2D, p: Vector2, sc: float, sil: Color, rim: Color, seed: int, fade: float) -> void:
	var span := 900.0 * sc
	var deck_y: float = p.y - 70.0 * sc
	var x0: float = p.x - span * 0.5
	var arches := 6
	var aw: float = span / arches
	var stone: Color = Color(sil.lightened(0.08), fade)
	# deck and parapet
	ci.draw_rect(Rect2(x0 - 30, deck_y - 16 * sc, span + 60, 16 * sc), stone)
	ci.draw_line(Vector2(x0 - 30, deck_y - 16 * sc), Vector2(x0 + span + 30, deck_y - 16 * sc), rim, 2.0, Art.AA)
	# piers with arches between, and their reflections in the river
	for k in arches + 1:
		var px: float = x0 + k * aw
		ci.draw_rect(Rect2(px - 9 * sc, deck_y, 18 * sc, p.y - deck_y + 8.0), stone)
		ci.draw_rect(Rect2(px - 9 * sc, p.y + 8.0, 18 * sc, (p.y - deck_y) * 0.8), Color(stone, 0.28 * fade))
	for k in arches:
		var ax: float = x0 + k * aw + aw * 0.5
		var arc := PackedVector2Array()
		var R: float = aw * 0.5 - 9 * sc
		var spring: float = deck_y + minf(R, (p.y - deck_y) * 0.85)
		for j in 17:
			var a: float = PI - PI * j / 16.0
			arc.append(Vector2(ax + cos(a) * R, spring - sin(a) * (spring - deck_y - 4.0)))
		# the wall above each arch, then the arch ring catching the light
		var wall := arc.duplicate()
		wall.append(Vector2(ax + R, deck_y))
		wall.append(Vector2(ax - R, deck_y))
		ci.draw_colored_polygon(wall, stone)
		ci.draw_polyline(arc, Color(stone.lightened(0.10), fade), 5.0 * sc, Art.AA)
	# a watchtower at one end, warm lamps along the deck
	var tx: float = x0 + span + 20
	ci.draw_rect(Rect2(tx - 22 * sc, deck_y - 110 * sc, 44 * sc, 110 * sc), stone)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(tx - 28 * sc, deck_y - 110 * sc), Vector2(tx, deck_y - 150 * sc), Vector2(tx + 28 * sc, deck_y - 110 * sc)]), Color(stone.darkened(0.15), fade))
	ci.draw_rect(Rect2(tx - 5 * sc, deck_y - 80 * sc, 10 * sc, 14 * sc), Color(WARM, 0.9 * fade))
	for k in 9:
		var lx: float = x0 + k * span / 8.0
		Art.glow(ci, Vector2(lx, deck_y - 22 * sc), 12.0 * sc, Color(WARM, 0.6 * fade))
		Art.glow(ci, Vector2(lx, p.y + (p.y - deck_y) * 0.55), 10.0 * sc, Color(WARM, 0.22 * fade))

func _hero_peaks(ci: Node2D, p: Vector2, sc: float, sil: Color, rim: Color, seed: int, fade: float) -> void:
	var hw := 760.0 * sc
	var pts := PackedVector2Array()
	var peaks := [[-0.62, 0.62], [-0.25, 1.0], [0.12, 0.78], [0.48, 0.92], [0.8, 0.5]]
	var n := 56
	for k in n + 1:
		var u: float = float(k) / n * 2.0 - 1.0
		var hh := 0.0
		for pk in peaks:
			hh = maxf(hh, float(pk[1]) * maxf(1.0 - absf(u - float(pk[0])) * 2.6, 0.0))
		hh *= 1.0 - smoothstep(0.85, 1.0, absf(u))
		hh += 0.03 * sin(u * 31.0 + seed)
		pts.append(p + Vector2(u * hw, -hh * 360.0 * sc))
	_fill_profile(ci, pts, size.y + 10.0, sil, rim)
	# snow on the upper slopes
	var snow := Color(0.86, 0.90, 1.0, 0.85 * fade).lerp(sil, 0.25)
	for pk in peaks:
		var top := p + Vector2(float(pk[0]) * hw, -float(pk[1]) * 360.0 * sc)
		var dd: float = 60.0 * sc * float(pk[1])
		ci.draw_colored_polygon(PackedVector2Array([top, top + Vector2(dd * 1.0, dd * 1.25), top + Vector2(dd * 0.35, dd * 1.0), top + Vector2(-dd * 0.2, dd * 1.2), top + Vector2(-dd * 0.9, dd * 1.2)]), snow)
	# a castle on the crag of the second peak
	var cp := p + Vector2(-0.25 * hw, -360.0 * sc) + Vector2(70 * sc, 130 * sc)
	var cs: Color = Color(sil.darkened(0.25), fade)
	ci.draw_rect(Rect2(cp.x - 40 * sc, cp.y - 40 * sc, 80 * sc, 40 * sc), cs)
	for tx in [-36.0, 0.0, 34.0]:
		var th: float = (70.0 if tx == 0.0 else 54.0) * sc
		ci.draw_rect(Rect2(cp.x + tx * sc - 9 * sc, cp.y - th, 18 * sc, th), cs)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cp.x + tx * sc - 12 * sc, cp.y - th), Vector2(cp.x + tx * sc, cp.y - th - 26 * sc), Vector2(cp.x + tx * sc + 12 * sc, cp.y - th)]), cs)
		ci.draw_rect(Rect2(cp.x + tx * sc - 2.5 * sc, cp.y - th * 0.7, 5 * sc, 8 * sc), Color(WARM, 0.95 * fade))
