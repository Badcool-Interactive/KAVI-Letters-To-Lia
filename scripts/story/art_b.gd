extends CanvasLayer
## ART EXPERIMENT, Concept B (0.8.45): "Living miniature world". A small 3D
## diorama built entirely in code: noise terrain on a wooden base, a winding
## river, snowy mountains, ~350 pines, two cottages with warm lit windows
## (real lights), a chain of relay beacons, fireflies and a night sky shader.
## Kavi and Lia are their real 2D drawings (rendered live into small
## viewports and stood up in the world). The camera orbits with tilt-shift
## depth of field; Lia's heart crosses the river as a glowing light.

const KiteView = preload("res://scripts/kite_view.gd")
const Chars = preload("res://scripts/chars.gd")
const Looks = preload("res://scripts/looks.gd")
const Painter = preload("res://scripts/painter.gd")
const Art = preload("res://scripts/art.gd")

const W := 12.0      # half width of the board (x)
const D := 8.0       # half depth (z)
const K := Vector2(-6.2, 3.2)     # Kavi's home (x, z)
const L := Vector2(6.0, -1.8)     # Lia's home

var main
var on_done: Callable
var active := false
var t := 0.0
var shots: Array = []
var _shot_i := 0
var _fired := {}
var noise := FastNoiseLite.new()

var vp: SubViewport
var root3: Node3D
var cam: Camera3D
var attrs: CameraAttributesPractical
var kavi_vp: SubViewport
var kavi: Node2D
var lia_vp: SubViewport
var lia_p: Node2D
var lia_mood := "normal"
var heart: Node3D
var heart_light: OmniLight3D
var heart_trail: CPUParticles3D
var goodnight: Node3D
var heart_u := -1.0
var gn_u := -1.0
var caption: Label
var post: ColorRect
var kavi_spr: Sprite3D

const KEYS := [
	[0.0, Vector3(-3.0, 13.5, 19.5), Vector3(0, 0.0, 0)],
	[4.0, Vector3(2.5, 12.5, 19.0), Vector3(0, 0.2, 0)],
	[7.5, Vector3(-7.9, 2.9, 7.4), Vector3(-5.6, 1.7, 3.3)],
	[11.0, Vector3(-7.4, 3.6, 7.0), Vector3(-5.5, 2.6, 3.0)],
	[14.0, Vector3(6.9, 3.0, 2.6), Vector3(5.3, 1.9, -1.6)],
	[17.5, Vector3(7.0, 2.9, 2.4), Vector3(5.3, 1.8, -1.6)],
	[21.0, Vector3(0.0, 7.0, 11.0), Vector3(0.0, 2.2, 0.6)],
	[24.0, Vector3(-7.9, 2.9, 7.4), Vector3(-5.6, 1.7, 3.3)],
	[28.0, Vector3(-2.5, 12.5, 18.5), Vector3(0, 0.3, 0)],
	[32.0, Vector3(-2.5, 12.5, 18.5), Vector3(0, 0.3, 0)],
]
const LINES := [[7.6, 11.0, "“Goodnight, everyone. Sweet dreams!”"], [11.4, 14.2, "It began with a simple goodnight."],
	[15.4, 20.0, "Lia sent him a little heart."], [24.6, 27.6, "Kavi sent one little thank you."], [28.2, 31.8, "And neither thought much of it."]]

func _ready() -> void:
	layer = 23
	visible = false

# ------------------------------------------------------------------ the land
func height(x: float, z: float) -> float:
	var h := 0.55 + noise.get_noise_2d(x * 9.0, z * 9.0) * 0.35 + noise.get_noise_2d(x * 30.0, z * 30.0) * 0.08
	if z < -2.5:
		h += pow(-z - 2.5, 1.35) * 0.75 * (0.65 + 0.5 * noise.get_noise_2d(x * 14.0 + 40.0, z * 14.0))
	var xr := sin(z * 0.38) * 1.6 + 0.4
	var dr := absf(x - xr)
	h -= 0.95 * exp(-pow(dr / 1.25, 2.0))
	h += 0.85 * exp(-pow(Vector2(x, z).distance_to(K) / 2.7, 2.0))
	h += 0.95 * exp(-pow(Vector2(x, z).distance_to(L) / 2.5, 2.0))
	return maxf(h, -0.15)

func _land_col(h: float, slope: float) -> Color:
	if h < 0.12:
		return Color(0.42, 0.40, 0.34)
	if h > 3.0:
		return Color(0.92, 0.94, 0.98)
	if h > 2.0 or slope > 0.9:
		return Color(0.38, 0.40, 0.46).lerp(Color(0.85, 0.88, 0.94), clampf((h - 2.4) / 0.6, 0.0, 1.0))
	return Color(0.18, 0.33, 0.24).lerp(Color(0.26, 0.40, 0.25), noise.get_noise_2d(h * 50.0, slope * 30.0) * 0.5 + 0.5)

func _terrain() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 120
	var nz := 80
	var pts := []
	for j in nz + 1:
		var row := []
		for i in nx + 1:
			var x := -W + 2.0 * W * i / nx
			var z := -D + 2.0 * D * j / nz
			row.append(Vector3(x, height(x, z), z))
		pts.append(row)
	for j in nz:
		for i in nx:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var c: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][i + 1]
			for tri in [[a, c, b], [b, c, d]]:
				var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
				var slope := 1.0 - absf(n.y)
				for v in tri:
					st.set_color(_land_col(v.y, slope * 3.0))
					st.add_vertex(v)
	# the side walls: earth, down to the wooden base
	var edges := []
	for i in nx:
		edges.append([pts[0][i], pts[0][i + 1]])
		edges.append([pts[nz][i + 1], pts[nz][i]])
	for j in nz:
		edges.append([pts[j + 1][0], pts[j][0]])
		edges.append([pts[j][nx], pts[j + 1][nx]])
	for e in edges:
		var a2: Vector3 = e[0]
		var b2: Vector3 = e[1]
		var a3 := Vector3(a2.x, -1.2, a2.z)
		var b3 := Vector3(b2.x, -1.2, b2.z)
		for v in [a2, b2, a3, b2, b3, a3]:
			st.set_color(Color(0.20, 0.14, 0.11) if v.y < -0.5 else Color(0.28, 0.20, 0.15))
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	mi.material_override = m
	return mi

func _pines() -> MultiMeshInstance3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.24
	cone.height = 0.75
	cone.radial_segments = 7
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.22, 0.16)
	m.roughness = 0.9
	cone.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	var xs: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tries := 0
	while xs.size() < 170 and tries < 8000:
		tries += 1
		var x := rng.randf_range(-W + 0.5, W - 0.5)
		var z := rng.randf_range(-D + 0.5, D - 0.5)
		var h := height(x, z)
		if h < 0.35 or h > 2.3:
			continue
		if Vector2(x, z).distance_to(K) < 2.8 or Vector2(x, z).distance_to(L) < 2.8:
			continue
		if absf(x - (sin(z * 0.38) * 1.6 + 0.4)) < 1.9:
			continue
		if rng.randf() < 0.35 and z > -2.0:
			continue
		var s := rng.randf_range(0.6, 1.25)
		xs.append(Transform3D(Basis().scaled(Vector3(s, s * rng.randf_range(0.9, 1.4), s)), Vector3(x, h + 0.3 * s, z)))
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

func _cottage(at: Vector2, roof: Color, lia: bool) -> Node3D:
	var n := Node3D.new()
	var y := height(at.x, at.y)
	n.position = Vector3(at.x, y, at.y)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.6, 0.7)
	var mb := StandardMaterial3D.new()
	mb.albedo_color = Color(0.64, 0.60, 0.56)
	bm.material = mb
	body.mesh = bm
	body.position = Vector3(0, 0.3, 0)
	n.add_child(body)
	var rf := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(1.05, 0.45, 0.8)
	var mr := StandardMaterial3D.new()
	mr.albedo_color = roof
	pm.material = mr
	rf.mesh = pm
	rf.position = Vector3(0, 0.82, 0)
	n.add_child(rf)
	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.22, 0.18, 0.02)
	var me := StandardMaterial3D.new()
	me.emission_enabled = true
	me.emission = Color(1.0, 0.72, 0.38)
	me.emission_energy_multiplier = 4.0
	me.albedo_color = Color(1.0, 0.8, 0.5)
	wm.material = me
	win.mesh = wm
	win.position = Vector3(-0.15, 0.34, 0.36)
	n.add_child(win)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.70, 0.40)
	ol.light_energy = 1.1
	ol.omni_range = 2.2
	ol.position = Vector3(-0.15, 0.3, 1.25)
	n.add_child(ol)
	if lia:
		for i in 8:
			var f := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.05
			sm.height = 0.1
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color(1.0, 0.55, 0.78) if i % 2 == 0 else Color(1.0, 0.85, 0.5)
			fm.emission_enabled = true
			fm.emission = fm.albedo_color
			fm.emission_energy_multiplier = 0.4
			sm.material = fm
			f.mesh = sm
			f.position = Vector3(-0.5 + i * 0.14, 0.05, 0.55)
			n.add_child(f)
	return n

func _beacon(at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(at.x, height(at.x, at.y), at.y)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.05
	cm.height = 1.1
	var mp := StandardMaterial3D.new()
	mp.albedo_color = Color(0.8, 0.82, 0.88)
	cm.material = mp
	pole.mesh = cm
	pole.position = Vector3(0, 0.55, 0)
	n.add_child(pole)
	var top := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	var me := StandardMaterial3D.new()
	me.emission_enabled = true
	me.emission = Color(0.45, 1.0, 0.92)
	me.emission_energy_multiplier = 5.0
	sm.material = me
	top.mesh = sm
	top.position = Vector3(0, 1.14, 0)
	n.add_child(top)
	return n

func _char_sprite(draw_fn: Callable, px: Vector2i, world_h: float) -> Array:
	var sv := SubViewport.new()
	sv.size = px
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var spr := Sprite3D.new()
	spr.texture = sv.get_texture()
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.pixel_size = world_h / float(px.y)
	spr.offset = Vector2(0, px.y * 0.5)
	spr.modulate = Color(0.86, 0.90, 1.0)
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	return [sv, spr]

# ------------------------------------------------------------------ build and play
func play(m, done: Callable) -> void:
	main = m
	on_done = done
	for c in get_children():
		c.queue_free()
	noise.seed = 11
	noise.frequency = 0.01
	var cont := SubViewportContainer.new()
	cont.stretch = true
	add_child(cont)
	cont.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	cont.add_child(vp)
	root3 = Node3D.new()
	vp.add_child(root3)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/story/diorama_sky.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.34, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.22, 0.42)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	root3.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.70, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-38, 150, 0)
	root3.add_child(moon)
	root3.add_child(_terrain())
	var base := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(W * 2.0 + 0.6, 0.4, D * 2.0 + 0.6)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.30, 0.19, 0.12)
	bm.roughness = 0.6
	bb.material = bm
	base.mesh = bb
	base.position = Vector3(0, -1.4, 0)
	root3.add_child(base)
	var water := MeshInstance3D.new()
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(W * 2.0, D * 2.0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.05, 0.08, 0.19, 0.93)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.metallic = 0.0
	wmat.metallic_specular = 0.22
	wmat.roughness = 0.16
	pmesh.material = wmat
	water.mesh = pmesh
	water.position = Vector3(0, 0.02, 0)
	root3.add_child(water)
	root3.add_child(_pines())
	root3.add_child(_cottage(K, Color(0.30, 0.40, 0.62), false))
	root3.add_child(_cottage(L, Color(0.72, 0.34, 0.40), true))
	for i in 6:
		var u := (i + 1) / 7.0
		var bp := K.lerp(L, u) + Vector2(0, sin(u * PI) * -2.2)
		root3.add_child(_beacon(bp))
	# fireflies over the meadows
	var ff := CPUParticles3D.new()
	ff.amount = 70
	ff.lifetime = 6.0
	ff.preprocess = 6.0
	ff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff.emission_box_extents = Vector3(W * 0.8, 0.35, D * 0.7)
	ff.gravity = Vector3.ZERO
	ff.direction = Vector3(0, 1, 0)
	ff.spread = 180.0
	ff.initial_velocity_min = 0.05
	ff.initial_velocity_max = 0.2
	var fq := QuadMesh.new()
	fq.size = Vector2(0.06, 0.06)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.albedo_color = Color(1.0, 0.86, 0.45)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.86, 0.45)
	fm.emission_energy_multiplier = 3.0
	fq.material = fm
	ff.mesh = fq
	ff.position = Vector3(0, 1.0, 0)
	root3.add_child(ff)
	# the characters: their real drawings, stood up in the world
	var kp := _char_sprite(Callable(), Vector2i(220, 300), 1.0)
	kavi_vp = kp[0]
	kavi = KiteView.new()
	kavi_vp.add_child(kavi)
	kavi.position = Vector2(110, 290)
	kavi.scale = Vector2(1.45, 1.45)
	kavi.trail_on = false
	kavi.speed = 0.0
	kavi.pose = "idle"
	kavi.expr = "calm"
	if main != null:
		kavi.set_look(Looks.compose(main.save.data.wear, "", -1))
	kavi_spr = kp[1]
	kavi_spr.position = Vector3(K.x + 0.9, height(K.x + 0.9, K.y + 0.2), K.y + 0.2)
	root3.add_child(kavi_spr)
	var lp := _char_sprite(Callable(), Vector2i(220, 300), 0.95)
	lia_vp = lp[0]
	lia_p = Painter.new()
	lia_p.fn = func(ci): Chars.lia(ci, Vector2(110, 290), false, t, lia_mood, -1.0, 1.75)
	lia_vp.add_child(lia_p)
	var lspr: Sprite3D = lp[1]
	lspr.position = Vector3(L.x - 0.95, height(L.x - 0.95, L.y + 0.3), L.y + 0.3)
	root3.add_child(lspr)
	# the heart: a glowing pink light with a sparkle trail
	heart = Node3D.new()
	var hm := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.09
	hs.height = 0.18
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Color(1.0, 0.6, 0.82)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.45, 0.72)
	hmat.emission_energy_multiplier = 6.0
	hs.material = hmat
	hm.mesh = hs
	heart.add_child(hm)
	heart_light = OmniLight3D.new()
	heart_light.light_color = Color(1.0, 0.5, 0.75)
	heart_light.light_energy = 2.5
	heart_light.omni_range = 3.0
	heart.add_child(heart_light)
	heart.visible = false
	root3.add_child(heart)
	heart_trail = CPUParticles3D.new()
	heart_trail.amount = 80
	heart_trail.lifetime = 1.6
	heart_trail.local_coords = false
	heart_trail.emitting = false
	heart_trail.gravity = Vector3(0, -0.4, 0)
	heart_trail.spread = 180.0
	heart_trail.initial_velocity_min = 0.05
	heart_trail.initial_velocity_max = 0.25
	var tq := QuadMesh.new()
	tq.size = Vector2(0.035, 0.035)
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	tm.albedo_color = Color(1.0, 0.75, 0.9)
	tm.emission_enabled = true
	tm.emission = Color(1.0, 0.6, 0.85)
	tm.emission_energy_multiplier = 4.0
	tq.material = tm
	heart_trail.mesh = tq
	heart.add_child(heart_trail)
	goodnight = heart.duplicate()
	var gmat := hmat.duplicate()
	gmat.emission = Color(0.4, 1.0, 0.92)
	gmat.albedo_color = Color(0.6, 1.0, 0.95)
	(goodnight.get_child(0) as MeshInstance3D).mesh = hs.duplicate()
	(goodnight.get_child(0) as MeshInstance3D).mesh.material = gmat
	(goodnight.get_child(1) as OmniLight3D).light_color = Color(0.45, 1.0, 0.92)
	goodnight.visible = false
	root3.add_child(goodnight)
	cam = Camera3D.new()
	cam.fov = 34.0
	attrs = CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_amount = 0.12
	cam.attributes = attrs
	root3.add_child(cam)
	cam.current = true
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm2 := ShaderMaterial.new()
	pm2.shader = load("res://shaders/story/post.gdshader")
	pm2.set_shader_parameter("bloom_k", 0.25)
	pm2.set_shader_parameter("letterbox", 0.0)
	post.material = pm2
	add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_color_override("font_color", Color(1.0, 0.95, 0.88))
	caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	caption.add_theme_constant_override("shadow_outline_size", 10)
	if main != null:
		caption.add_theme_font_override("font", main.font_body)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	t = 0.0
	_shot_i = 0
	_fired = {}
	heart_u = -1.0
	gn_u = -1.0
	active = true
	visible = true
	if main != null:
		main.story_on = true
		main.kite.visible = false
		main.ui.show_none()

func _finish() -> void:
	if not active:
		return
	active = false
	visible = false
	for c in get_children():
		c.queue_free()
	if main != null:
		main.story_on = false
		main.kite.visible = true
		main.note_capture_event("art_done")
	if on_done.is_valid():
		on_done.call()

func _input(e: InputEvent) -> void:
	if active and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()

func _once(key: String, at: float) -> bool:
	if t >= at and not _fired.has(key):
		_fired[key] = true
		return true
	return false

func _hpos(u: float) -> Vector3:
	var a := Vector3(L.x - 0.95, height(L.x - 0.95, L.y + 0.3) + 0.55, L.y + 0.3)
	var b := Vector3(K.x + 0.9, height(K.x + 0.9, K.y + 0.2) + 0.6, K.y + 0.2)
	var c := (a + b) * 0.5 + Vector3(0, 2.6, 0.8)
	var e := u * u * (3.0 - 2.0 * u)
	return a.lerp(c, e).lerp(c.lerp(b, e), e)

func _process(dt: float) -> void:
	if not active:
		return
	t += dt
	kavi.tick(dt)
	lia_p.queue_redraw()
	# camera between keys
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if t >= a[0] and t <= b[0]:
			var u := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.01)
			u = u * u * (3.0 - 2.0 * u)
			var pos: Vector3 = (a[1] as Vector3).lerp(b[1], u)
			var look: Vector3 = (a[2] as Vector3).lerp(b[2], u)
			if heart_u >= 0.0 and heart_u < 1.0 and t > 18.0 and t < 23.0:
				look = look.lerp(_hpos(heart_u), 0.6)
			cam.position = pos
			cam.look_at(look)
			var fd := pos.distance_to(look)
			attrs.dof_blur_far_distance = fd + 1.5
			attrs.dof_blur_far_transition = 4.0
			attrs.dof_blur_near_distance = maxf(fd - 1.8, 0.5)
			attrs.dof_blur_near_transition = 1.5
	if _once("wave", 7.4):
		kavi.pose = "wave"
		kavi.expr = "happy"
	if _once("gn", 8.6):
		gn_u = 0.0
		goodnight.visible = true
		kavi.pose = "idle"
	if gn_u >= 0.0:
		gn_u = minf(gn_u + dt / 3.0, 1.0)
		var s := Vector3(K.x + 0.9, height(K.x + 0.9, K.y + 0.2) + 0.7, K.y + 0.2)
		goodnight.position = s + Vector3(sin(gn_u * 8.0) * 0.2, gn_u * 5.0, -gn_u * 1.5)
		goodnight.scale = Vector3.ONE * (1.0 - gn_u * 0.6)
		goodnight.visible = gn_u < 1.0
	if _once("read", 14.4):
		lia_mood = "happy"
	if _once("heart", 16.0):
		lia_mood = "heart"
	if _once("send", 18.0):
		heart_u = 0.0
		heart.visible = true
		heart_trail.emitting = true
		if main != null:
			main.synth.play("bell", 1.5, -10.0)
	if heart_u >= 0.0:
		heart_u = minf(heart_u + dt / 5.0, 1.0)
		heart.position = _hpos(heart_u)
		heart_light.light_energy = 2.5 + 0.6 * sin(t * 8.0)
		if heart_u >= 1.0:
			heart.visible = false
			heart_trail.emitting = false
	if _once("got", 23.2):
		kavi.expr = "heart"
		if main != null:
			main.synth.play("bell", 1.8, -8.0)
	if _once("calm", 28.2):
		kavi.expr = "calm"
		lia_mood = "normal"
	var vs := get_viewport().get_visible_rect().size
	var sc := minf(vs.x / 1920.0, vs.y / 1080.0)
	caption.add_theme_font_size_override("font_size", maxi(int(36 * sc), 15))
	caption.offset_top = -140.0 * sc
	caption.offset_bottom = -80.0 * sc
	var txt := ""
	var al := 0.0
	for l in LINES:
		if t >= float(l[0]) and t <= float(l[1]):
			txt = l[2]
			al = minf(minf((t - float(l[0])) / 0.6, (float(l[1]) - t) / 0.6), 1.0)
	caption.text = txt
	caption.modulate.a = al
	if t > 31.5:
		_finish()
	if _shot_i < shots.size() and t >= float(shots[_shot_i]) and main != null:
		_shot_i += 1
		main._take_shot("b%02d" % _shot_i)
