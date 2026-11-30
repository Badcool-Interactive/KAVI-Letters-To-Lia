extends Control
## ART EXPERIMENT (0.8.45): a painterly night valley for the first-goodnight
## moment, rendered by GPU shaders (shaders/story/*) in parallax layers, with
## the real Kavi (KiteView, moonlit) and Lia (Chars.lia), glowing windows,
## fireflies, the goodnight light and Lia's heart. Used by Concept A (one
## camera) and Concept C (several framed cameras, each in its own viewport).
##
## World = the 1920 x 1080 design space. Kavi's home stands on the near left
## hill (depth 1.0), Lia's on the hill across the river (depth 0.82).

const KiteView = preload("res://scripts/kite_view.gd")
const Chars = preload("res://scripts/chars.gd")
const Looks = preload("res://scripts/looks.gd")
const Painter = preload("res://scripts/painter.gd")
const Art = preload("res://scripts/art.gd")

const MOON := Vector2(1040, 210)
const KAVI_AT := Vector2(470, 846)       # his feet, on the near hill (depth 1.0)
const LIA_AT := Vector2(1480, 790)       # her feet, across the river (depth 0.82)
const KAVI_DEPTH := 1.0
const LIA_DEPTH := 0.82

var main
var cam := Vector3(960, 540, 1.0)       # centre x, y and zoom
var t := 0.0
var layers: Array = []                  # [ColorRect, depth]
var world: Node2D                       # houses, characters, lights (positioned per depth)
var kavi: Node2D
var lia_mood := "normal"
var lia_base: Node2D
var lia_add: Node2D
var props: Node2D
var props_add: Node2D
var fireflies: CPUParticles2D
var heart_trail: CPUParticles2D
var glows := {}                          # name -> [ColorRect, world pos, depth, size, colour, k]

# story state
var goodnight_u := -1.0                  # 0..1: Kavi's goodnight light rising
var thanks_u := -1.0                     # 0..1: his little thank-you light drifting back to her
var heart_u := -1.0                      # 0..1: the heart crossing the valley
var heart_form := 0.0                    # 0..1: the heart forming in Lia's hands
var burst_t := -1.0
var star_born := false
# the film (0.8.45 Director's Cut): colour script, relays, montage, hearts meeting, the moving moon
var lia_facing := -1.0
var moon := MOON
var relay_out_t := -1.0                  # the relay lights on the far ridge die one by one
var letters_t := -1.0                    # a hundred letters flying both ways
var meet_t := -1.0                       # two hearts rise from both homes and meet above the river
var pal_from := {}
var pal_to := {}
var pal_k := 1.0
var pal_dur := 2.5
const RELAYS := [560.0, 690.0, 820.0, 950.0, 1080.0, 1210.0, 1340.0]
const PALETTES := {
	"night": {"top": Color(0.03, 0.05, 0.13), "mid": Color(0.10, 0.12, 0.28), "hor": Color(0.38, 0.26, 0.42), "fog": Color(0.26, 0.27, 0.48), "mist": Color(0.55, 0.58, 0.80), "land": Color(1.0, 1.0, 1.0), "moon": 0.0},
	"rose": {"top": Color(0.09, 0.05, 0.17), "mid": Color(0.30, 0.13, 0.32), "hor": Color(0.86, 0.44, 0.56), "fog": Color(0.50, 0.30, 0.50), "mist": Color(0.98, 0.66, 0.80), "land": Color(1.3, 0.95, 1.15), "moon": 0.0},
	"cold": {"top": Color(0.015, 0.02, 0.05), "mid": Color(0.05, 0.07, 0.12), "hor": Color(0.15, 0.17, 0.23), "fog": Color(0.15, 0.17, 0.23), "mist": Color(0.32, 0.36, 0.44), "land": Color(0.8, 0.86, 0.98), "moon": 0.35},
	"dawn": {"top": Color(0.20, 0.30, 0.56), "mid": Color(0.64, 0.56, 0.72), "hor": Color(1.0, 0.74, 0.54), "fog": Color(0.66, 0.54, 0.62), "mist": Color(1.0, 0.86, 0.76), "land": Color(1.9, 1.55, 1.45), "moon": 0.9},
}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sky := _layer("sky", 0.05)
	sky.material.set_shader_parameter("moon", MOON)
	_ridge(0.10, 560.0, 190.0, 0.0008, 3.0, Color(0.19, 0.20, 0.38), Color(0.14, 0.15, 0.30), 0.62, 0.0)
	_ridge(0.18, 640.0, 120.0, 0.0012, 5.0, Color(0.14, 0.15, 0.31), Color(0.10, 0.11, 0.24), 0.48, 0.35, 40.0)
	_mist(0.20, 640.0, 70.0, 0.35)
	_ridge(0.32, 700.0, 70.0, 0.0016, 7.0, Color(0.10, 0.12, 0.25), Color(0.07, 0.08, 0.18), 0.38, 0.75, 52.0)
	var water := _layer("water", 0.52)
	water.material.set_shader_parameter("y_top", 742.0)
	water.material.set_shader_parameter("y_bot", 846.0)
	water.material.set_shader_parameter("moon", Vector2(MOON.x, 800.0))
	_mist(0.55, 752.0, 34.0, 0.45)
	# Lia's hill across the river, then Kavi's near hill
	_ridge(LIA_DEPTH, 1010.0, 9.0, 0.0012, 11.0, Color(0.075, 0.08, 0.17), Color(0.035, 0.04, 0.09), 0.12, 0.55, 64.0, Vector3(1480.0, 380.0, 225.0), Vector3(1900.0, 300.0, 120.0))
	_ridge(1.0, 1120.0, 7.0, 0.0010, 13.0, Color(0.055, 0.06, 0.13), Color(0.02, 0.025, 0.06), 0.0, 0.35, 74.0, Vector3(470.0, 520.0, 276.0), Vector3(-80.0, 300.0, 200.0))
	world = Node2D.new()
	add_child(world)
	props = Painter.new()
	props.tag = "valley_props"
	props.fn = _draw_props.bind(false)
	world.add_child(props)
	kavi = KiteView.new()
	world.add_child(kavi)
	kavi.trail_on = false
	kavi.speed = 0.0
	kavi.pose = "idle"
	kavi.expr = "calm"
	kavi.ambient = Color(0.70, 0.76, 0.98)
	lia_base = Painter.new()
	lia_base.fn = _draw_lia.bind(false)
	world.add_child(lia_base)
	lia_add = Painter.new()
	lia_add.fn = _draw_lia.bind(true)
	lia_add.material = Art.grade_material(true)
	world.add_child(lia_add)
	props_add = Painter.new()
	props_add.tag = "valley_props_add"
	props_add.fn = _draw_props.bind(true)
	props_add.material = Art.grade_material(true)
	world.add_child(props_add)
	# warm windows and lights
	_glow("kavi_win", Vector2(318, 790), 1.0, 160.0, Color(1.0, 0.72, 0.40), 0.9)
	_glow("lia_win", Vector2(1640, 742), LIA_DEPTH, 140.0, Color(1.0, 0.70, 0.45), 0.85)
	_glow("lia_hands", LIA_AT + Vector2(-18, -70), LIA_DEPTH, 120.0, Color(1.0, 0.50, 0.78), 0.0)
	_glow("heart", Vector2.ZERO, 1.0, 150.0, Color(1.0, 0.52, 0.78), 0.0)
	_glow("goodnight", Vector2.ZERO, 1.0, 90.0, Color(0.55, 1.0, 0.95), 0.0)
	_glow("thanks", Vector2.ZERO, 0.9, 70.0, Color(0.55, 1.0, 0.95), 0.0)
	_glow("meet", Vector2(980, 360), 0.6, 420.0, Color(1.0, 0.55, 0.78), 0.0)
	for i in RELAYS.size():
		_glow("relay%d" % i, Vector2(RELAYS[i], _relay_y(i)), 0.32, 46.0, Color(0.45, 1.0, 0.92), 0.75)
	fireflies = CPUParticles2D.new()
	fireflies.amount = 46
	fireflies.lifetime = 6.0
	fireflies.preprocess = 6.0
	fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fireflies.emission_rect_extents = Vector2(900, 120)
	fireflies.direction = Vector2(0, -1)
	fireflies.spread = 180.0
	fireflies.gravity = Vector2.ZERO
	fireflies.initial_velocity_min = 4.0
	fireflies.initial_velocity_max = 16.0
	fireflies.scale_amount_min = 0.25
	fireflies.scale_amount_max = 0.6
	fireflies.texture = _dot_tex()
	var fc := Gradient.new()
	fc.set_color(0, Color(1.0, 0.85, 0.45, 0.0))
	fc.set_color(1, Color(1.0, 0.85, 0.45, 0.0))
	fc.add_point(0.3, Color(1.0, 0.88, 0.5, 0.9))
	fc.add_point(0.7, Color(1.0, 0.88, 0.5, 0.7))
	fireflies.color_ramp = fc
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fireflies.material = cm
	world.add_child(fireflies)
	heart_trail = CPUParticles2D.new()
	heart_trail.amount = 60
	heart_trail.lifetime = 1.4
	heart_trail.local_coords = false
	heart_trail.emitting = false
	heart_trail.direction = Vector2(0, 1)
	heart_trail.spread = 60.0
	heart_trail.gravity = Vector2(0, 30)
	heart_trail.initial_velocity_min = 8.0
	heart_trail.initial_velocity_max = 30.0
	heart_trail.scale_amount_min = 0.12
	heart_trail.scale_amount_max = 0.32
	heart_trail.texture = _dot_tex()
	var hc := Gradient.new()
	hc.set_color(0, Color(1.0, 0.75, 0.9, 1.0))
	hc.set_color(1, Color(1.0, 0.5, 0.8, 0.0))
	heart_trail.color_ramp = hc
	heart_trail.material = cm
	world.add_child(heart_trail)

## The colour script: blend the whole valley to another palette.
func set_palette(name: String, dur := 2.5) -> void:
	pal_from = _pal_now()
	pal_to = PALETTES[name]
	pal_k = 0.0
	pal_dur = maxf(dur, 0.01)

func _pal_now() -> Dictionary:
	if pal_to.is_empty():
		return PALETTES.night.duplicate()
	if pal_k >= 1.0:
		return pal_to.duplicate()
	var out := {}
	var e := pal_k * pal_k * (3.0 - 2.0 * pal_k)
	for k in pal_to:
		if pal_to[k] is Color:
			out[k] = (pal_from[k] as Color).lerp(pal_to[k], e)
		else:
			out[k] = lerpf(float(pal_from[k]), float(pal_to[k]), e)
	return out

func _apply_palette() -> void:
	var p := _pal_now()
	for l in layers:
		var r: ColorRect = l[0]
		var m: ShaderMaterial = r.material
		var path: String = m.shader.resource_path
		if path.ends_with("sky.gdshader"):
			m.set_shader_parameter("c_top", p.top)
			m.set_shader_parameter("c_mid", p.mid)
			m.set_shader_parameter("c_hor", p.hor)
			m.set_shader_parameter("dawn", p.moon)
			m.set_shader_parameter("stars_k", 1.0 - float(p.moon) * 0.9)
			m.set_shader_parameter("moon", moon)
		elif path.ends_with("ridge.gdshader"):
			m.set_shader_parameter("c_fog", p.fog)
			var land: Color = p.land
			var top: Color = r.get_meta("top")
			var bot: Color = r.get_meta("bot")
			m.set_shader_parameter("c_top", Color(top.r * land.r, top.g * land.g, top.b * land.b))
			m.set_shader_parameter("c_bot", Color(bot.r * land.r, bot.g * land.g, bot.b * land.b))
			m.set_shader_parameter("moon", moon)
		elif path.ends_with("mist.gdshader"):
			m.set_shader_parameter("c_mist", p.mist)
			m.set_shader_parameter("moon", moon)
		elif path.ends_with("water.gdshader"):
			m.set_shader_parameter("c_sky", p.mid.lerp(p.hor, 0.4))
			m.set_shader_parameter("moon", Vector2(moon.x, 800.0))

func setup(m) -> void:
	main = m
	if main != null:
		kavi.set_look(Looks.compose(main.save.data.wear, "", -1))

static func _dot_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	return gt

func _layer(shader: String, depth: float) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/story/%s.gdshader" % shader)
	m.set_shader_parameter("depth", depth)
	r.material = m
	add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layers.append([r, depth])
	return r

func _ridge(depth: float, base_y: float, amp: float, freq: float, seed: float, top: Color, bot: Color, fog: float,
		trees := 0.0, tree_h := 60.0, bump := Vector3(0, 1, 0), bump2 := Vector3(0, 1, 0)) -> void:
	var r := _layer("ridge", depth)
	var m: ShaderMaterial = r.material
	m.set_shader_parameter("base_y", base_y)
	m.set_shader_parameter("amp", amp)
	m.set_shader_parameter("freq", freq)
	m.set_shader_parameter("seed", seed)
	m.set_shader_parameter("c_top", top)
	m.set_shader_parameter("c_bot", bot)
	r.set_meta("top", top)
	r.set_meta("bot", bot)
	m.set_shader_parameter("c_fog", Color(0.26, 0.27, 0.48))
	m.set_shader_parameter("fog_k", fog)
	m.set_shader_parameter("trees_k", trees)
	m.set_shader_parameter("tree_h", tree_h)
	m.set_shader_parameter("tree_w", tree_h * 0.42)
	m.set_shader_parameter("bump", bump)
	m.set_shader_parameter("bump2", bump2)
	m.set_shader_parameter("moon", MOON)
	m.set_shader_parameter("rim_k", 0.55 if depth > 0.5 else 0.35)

func _mist(depth: float, y: float, thick: float, k: float) -> void:
	var r := _layer("mist", depth)
	r.material.set_shader_parameter("y_c", y)
	r.material.set_shader_parameter("thick", thick)
	r.material.set_shader_parameter("k", k)
	r.material.set_shader_parameter("moon", MOON)

func _glow(name: String, at: Vector2, depth: float, size: float, col: Color, k: float) -> void:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/story/glow.gdshader")
	m.set_shader_parameter("c", col)
	m.set_shader_parameter("k", k)
	r.material = m
	world.add_child(r)
	glows[name] = [r, at, depth, size, col, k]

func set_glow(name: String, at: Vector2, k: float) -> void:
	var g: Array = glows[name]
	g[1] = at
	g[5] = k

# ------------------------------------------------------------------ camera and projection
func _scale() -> float:
	return minf(size.x / 1920.0, size.y / 1080.0) if size.x > 0.0 else 1.0

## A world point on a layer at `depth` -> local pixel position.
func to_px(p: Vector2, depth: float) -> Vector2:
	var z := 1.0 + (cam.z - 1.0) * depth
	var shifted := p - Vector2(960, 540) - (Vector2(cam.x, cam.y) - Vector2(960, 540)) * Vector2(depth, depth * 0.6)
	return size * 0.5 + shifted * z * _scale()

func px_scale(depth: float) -> float:
	return (1.0 + (cam.z - 1.0) * depth) * _scale()

func _process(dt: float) -> void:
	t += dt
	var s := _scale()
	for l in layers:
		var m: ShaderMaterial = l[0].material
		m.set_shader_parameter("cam", cam)
		m.set_shader_parameter("scale", s)
		m.set_shader_parameter("screen", size)
	# the heart's reflection in the river
	var water: ShaderMaterial = null
	for l in layers:
		if (l[0].material as ShaderMaterial).shader.resource_path.ends_with("water.gdshader"):
			water = l[0].material
	if water != null:
		water.set_shader_parameter("extra_x", heart_pos().x if heart_u >= 0.0 and heart_u <= 1.0 else -9999.0)
	# characters
	kavi.position = to_px(KAVI_AT, KAVI_DEPTH)
	var ks := px_scale(KAVI_DEPTH) * 1.0
	kavi.scale = Vector2(ks, ks)
	kavi.light_dir = (MOON - KAVI_AT).normalized() * 0.85
	kavi.tick(dt)
	# glows
	for name in glows:
		var g: Array = glows[name]
		var r: ColorRect = g[0]
		var dpt: float = g[2]
		var sz: float = float(g[3]) * px_scale(dpt)
		r.size = Vector2(sz, sz)
		r.position = to_px(g[1], dpt) - Vector2(sz, sz) * 0.5
		(r.material as ShaderMaterial).set_shader_parameter("k", g[5])
		r.visible = float(g[5]) > 0.01
	fireflies.position = to_px(Vector2(980, 780), 0.6)
	fireflies.scale = Vector2.ONE * px_scale(0.6)
	if pal_k < 1.0:
		pal_k = minf(pal_k + dt / pal_dur, 1.0)
	_apply_palette()
	if relay_out_t >= 0.0:
		relay_out_t += dt
	if letters_t >= 0.0:
		letters_t += dt
	if meet_t >= 0.0:
		meet_t += dt
	else:
		set_glow("meet", Vector2(980, 360), 0.0)   # gone at once when the film cuts away (the outage)
	for i in RELAYS.size():
		set_glow("relay%d" % i, Vector2(RELAYS[i], _relay_y(i)), relay_k(i) * 0.75)
	_story(dt)
	for p in [props, props_add, lia_base, lia_add]:
		p.queue_redraw()

func _story(dt: float) -> void:
	# Kavi's goodnight: a little teal light from his antenna up to the stars
	if goodnight_u >= 0.0:
		goodnight_u = minf(goodnight_u + dt / 3.2, 1.0)
		var a := KAVI_AT + Vector2(10, -190)
		var b := Vector2(870, 150)
		var p := a.lerp(b, ease(goodnight_u, 0.5)) + Vector2(sin(goodnight_u * 9.0) * 14.0, 0)
		set_glow("goodnight", p, (1.0 - smoothstep(0.85, 1.0, goodnight_u)) * 1.1)
		if goodnight_u >= 1.0:
			star_born = true
	if thanks_u >= 0.0:
		thanks_u = minf(thanks_u + dt / 3.0, 1.0)
		var e := thanks_u * thanks_u * (3.0 - 2.0 * thanks_u)
		var tp := (KAVI_AT + Vector2(10, -190)).lerp(LIA_AT + Vector2(0, -120), e) + Vector2(0, -sin(e * PI) * 160.0)
		set_glow("thanks", tp, (1.0 - smoothstep(0.9, 1.0, thanks_u)) * 0.9)
	# the heart forming in Lia's hands, then crossing the valley
	set_glow("lia_hands", LIA_AT + Vector2(-16, -76), heart_form * 1.2)
	if heart_u >= 0.0:
		heart_u = minf(heart_u + dt / 5.5, 1.0)
		set_glow("heart", heart_pos(), 1.1 if heart_u < 1.0 else 0.0)
		heart_trail.emitting = heart_u < 0.98
		heart_trail.position = to_px(heart_pos(), _heart_depth())
		heart_trail.scale = Vector2.ONE * px_scale(_heart_depth())
		if heart_u >= 1.0 and burst_t < 0.0:
			burst_t = 0.0
	if burst_t >= 0.0:
		burst_t += dt

## The relay lights along the far ridge: 1 lit, 0 dark. In the outage the
## middle goes first, flickering, then outwards.
func relay_k(i: int) -> float:
	if relay_out_t < 0.0:
		return 1.0
	var off := 0.4 + absf(i - 3) * 0.55
	if relay_out_t < off - 0.7:
		return 1.0
	if relay_out_t < off:
		return 1.0 if fmod(relay_out_t * 11.0 + i * 0.37, 1.0) < 0.5 else 0.1
	return 0.0

func _relay_y(i: int) -> float:
	return 652.0 - (i % 2) * 6.0

## The heart's path: up out of Lia's hands, a long arc over the river, down to Kavi.
func heart_pos() -> Vector2:
	var u := clampf(heart_u, 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var a := LIA_AT + Vector2(-16, -80)
	var b := KAVI_AT + Vector2(20, -150)
	var p := a.lerp(b, e)
	p.y -= sin(e * PI) * 240.0
	p.x += sin(e * PI * 3.0) * 18.0
	return p

func _heart_depth() -> float:
	return lerpf(LIA_DEPTH, KAVI_DEPTH, clampf(heart_u, 0.0, 1.0))

# ------------------------------------------------------------------ drawing: houses, the heart, Lia
func _house(ci: Node2D, foot: Vector2, depth: float, w: float, add: bool, chimney := true) -> void:
	var p := to_px(foot, depth)
	var s := px_scale(depth)
	var body := Color(0.035, 0.035, 0.075)
	if not add:
		var ww := w * s
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-ww * 0.5, 0), p + Vector2(-ww * 0.5, -ww * 0.55), p + Vector2(-ww * 0.62, -ww * 0.55),
			p + Vector2(0, -ww * 0.98), p + Vector2(ww * 0.62, -ww * 0.55), p + Vector2(ww * 0.5, -ww * 0.55), p + Vector2(ww * 0.5, 0)]), body)
		if chimney:
			ci.draw_rect(Rect2(p + Vector2(ww * 0.18, -ww * 0.95), Vector2(ww * 0.11, ww * 0.26)), body)
		# moonlight catching the roof edge
		ci.draw_line(p + Vector2(0, -ww * 0.98), p + Vector2(ww * 0.62, -ww * 0.55), Color(0.55, 0.62, 0.95, 0.35), maxf(1.5 * s, 1.0), true)
		# the window: warm, with a cross frame
		var win := Rect2(p + Vector2(-ww * 0.30, -ww * 0.44), Vector2(ww * 0.26, ww * 0.22))
		ci.draw_rect(win, Color(1.0, 0.78, 0.46))
		ci.draw_line(win.position + Vector2(win.size.x * 0.5, 0), win.position + Vector2(win.size.x * 0.5, win.size.y), body, maxf(2.0 * s, 1.0))
		ci.draw_line(win.position + Vector2(0, win.size.y * 0.5), win.position + Vector2(win.size.x, win.size.y * 0.5), body, maxf(2.0 * s, 1.0))

func _draw_props(ci: Node2D, add: bool) -> void:
	_house(ci, Vector2(320, 852), 1.0, 190.0, add)
	_house(ci, Vector2(1650, 800), LIA_DEPTH, 160.0, add, false)
	# Lia's garden: a few flowers by her door
	if not add:
		for i in 7:
			var fp := to_px(Vector2(1560 + i * 22.0, 796.0 - (i % 2) * 6.0), LIA_DEPTH)
			var s := px_scale(LIA_DEPTH)
			ci.draw_circle(fp, 4.5 * s, Color(1.0, 0.55, 0.78) if i % 2 == 0 else Color(1.0, 0.86, 0.55))
	# relay poles on the far ridge (thin, dark; their lights are glows)
	if not add:
		for i in RELAYS.size():
			var top := to_px(Vector2(RELAYS[i], _relay_y(i)), 0.32)
			var s2 := px_scale(0.32)
			ci.draw_line(top, top + Vector2(0, 44.0 * s2), Color(0.06, 0.07, 0.15, 0.9), maxf(2.0 * s2, 1.0))
			if relay_k(i) < 0.2:
				ci.draw_circle(top, 3.0 * s2, Color(0.35, 0.22, 0.2, 0.9))
	# a hundred letters, flying both ways above the river
	if letters_t >= 0.0 and letters_t < 9.0 and not add:
		for j in 26:
			var start := Art.hash01(j, 91) * 6.5
			var u := (letters_t - start) / 2.4
			if u <= 0.0 or u >= 1.0:
				continue
			var to_lia := j % 2 == 0
			var a := (KAVI_AT + Vector2(0, -150)) if to_lia else (LIA_AT + Vector2(0, -110))
			var b := (LIA_AT + Vector2(0, -110)) if to_lia else (KAVI_AT + Vector2(0, -150))
			var p := a.lerp(b, u) + Vector2(0, -sin(u * PI) * (180.0 + Art.hash01(j, 92) * 200.0))
			var pp := to_px(p, 0.9)
			var es := 15.0 * px_scale(0.9)
			var col := Color(1.0, 0.96, 0.88, sin(u * PI))
			var rr := Rect2(pp - Vector2(es, es * 0.66) * 0.5, Vector2(es, es * 0.66))
			ci.draw_rect(rr, col)
			ci.draw_polyline(PackedVector2Array([rr.position, rr.get_center() + Vector2(0, es * 0.06), Vector2(rr.end.x, rr.position.y)]), Color(0.75, 0.45, 0.5, col.a), maxf(1.0, es * 0.06))
	# two hearts rise from both homes and meet above the river
	if meet_t >= 0.0:
		var k2 := clampf(meet_t / 3.0, 0.0, 1.0)
		var meet := Vector2(980, 360)
		var e2 := k2 * k2 * (3.0 - 2.0 * k2)
		if k2 < 1.0 and not add:
			var pa := to_px((KAVI_AT + Vector2(0, -150)).lerp(meet, e2) + Vector2(0, -sin(e2 * PI) * 60.0), 0.75)
			var pb := to_px((LIA_AT + Vector2(0, -110)).lerp(meet, e2) + Vector2(0, -sin(e2 * PI) * 60.0), 0.75)
			KiteView._heart(ci, pa, 12.0 * px_scale(0.75), Color(1.0, 0.62, 0.84))
			KiteView._heart(ci, pb, 12.0 * px_scale(0.75), Color(1.0, 0.62, 0.84))
		elif k2 >= 1.0 and not add:
			var pulse := 1.0 + 0.07 * sin(t * 2.6)
			var grow := minf((meet_t - 3.0) * 2.0 + 0.3, 1.0)
			KiteView._heart(ci, to_px(meet, 0.6), 30.0 * px_scale(0.6) * pulse * grow, Color(1.0, 0.66, 0.86))
		set_glow("meet", meet, (0.0 if k2 < 1.0 else minf((meet_t - 3.0), 1.0)) * 1.2)
	# the goodnight star, once born, stays among the stars
	if star_born and add:
		var sp := to_px(Vector2(870, 150), 0.05)
		var tw := 0.8 + 0.2 * sin(t * 3.0)
		ci.draw_circle(sp, 3.0 * _scale() * tw, Color(0.7, 1.0, 0.95))
	# the heart itself (crisp, on top of its glow)
	if heart_u >= 0.0 and heart_u < 1.0 and not add:
		var hp := to_px(heart_pos(), _heart_depth())
		var hs := 13.0 * px_scale(_heart_depth()) * (1.0 + 0.08 * sin(t * 8.0))
		KiteView._heart(ci, hp, hs, Color(1.0, 0.62, 0.84))
		KiteView._heart(ci, hp + Vector2(-hs * 0.25, -hs * 0.3), hs * 0.35, Color(1.0, 0.9, 0.96, 0.8))
	if heart_form > 0.05 and heart_u < 0.0 and not add:
		var hp2 := to_px(LIA_AT + Vector2(-16, -80), LIA_DEPTH)
		KiteView._heart(ci, hp2, 11.0 * px_scale(LIA_DEPTH) * heart_form, Color(1.0, 0.62, 0.84, heart_form))
	# a soft burst of little hearts when it reaches him
	if burst_t >= 0.0 and burst_t < 1.8 and not add:
		for j in 9:
			var ang := -PI * 0.5 + (j - 4) * 0.32
			var bp := to_px(KAVI_AT + Vector2(20, -150) + Vector2(cos(ang), sin(ang)) * (30.0 + burst_t * 120.0) + Vector2(0, burst_t * burst_t * 30.0), 1.0)
			KiteView._heart(ci, bp, 6.0 * px_scale(1.0) * (1.0 - burst_t / 1.8), Color(1.0, 0.62, 0.84, 1.0 - burst_t / 1.8))

func _draw_lia(ci: Node2D, add: bool) -> void:
	var s := px_scale(LIA_DEPTH)
	Chars.lia(ci, to_px(LIA_AT, LIA_DEPTH), add, t, lia_mood, lia_facing, 1.1 * s)
