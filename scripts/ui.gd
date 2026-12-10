extends Control
## Menus built in code: title, garage, settings, pause, results, junction,
## recovery skip, finale, ad placeholder. Rounded glassy buttons.

const Art = preload("res://scripts/art.gd")

var main
var font: Font
var font_body: Font
var _box: Control
var _theme: Theme
var _primary: Dictionary = {}
var _focus_text := ""
const Looks = preload("res://scripts/looks.gd")
const Bindings = preload("res://scripts/bindings.gd")
const Access = preload("res://scripts/access.gd")
const SaveData = preload("res://scripts/save.gd")
const Letters = preload("res://scripts/letters.gd")
const CREAM := Color(1, 0.97, 0.92)
const INK := Color(0.13, 0.07, 0.12)

static func _sb(bg: Color, border: Color, bw: int, radius: int, shadow := 0, sh_col := Color(0, 0, 0, 0.3)) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(bw)
	b.set_corner_radius_all(radius)
	b.corner_detail = 10
	b.anti_aliasing = true
	b.content_margin_left = 40
	b.content_margin_right = 40
	b.content_margin_top = 14
	b.content_margin_bottom = 16
	if shadow > 0:
		b.shadow_size = shadow
		b.shadow_color = sh_col
		b.shadow_offset = Vector2(0, shadow * 0.5)
	return b

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_menu_keys()
	main.updates.changed.connect(_update_about_status)
	_theme = Theme.new()
	_theme.default_font = font
	_theme.default_font_size = 38   # (text size: _apply_access)
	# secondary buttons: frosted glass with a soft shadow; hover lifts and glows
	var n := _sb(Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.24), 2, 30, 6, Color(0, 0, 0, 0.22))
	var h := _sb(Color(1, 1, 1, 0.18), Color(1.0, 0.86, 0.55, 0.95), 3, 30, 10, Color(0, 0, 0, 0.28))
	var pr := _sb(Color(1, 1, 1, 0.26), Color(1.0, 0.86, 0.55, 1.0), 3, 30, 2, Color(0, 0, 0, 0.2))
	pr.content_margin_top = 17
	pr.content_margin_bottom = 13
	_theme.set_stylebox("normal", "Button", n)
	_theme.set_stylebox("focus", "Button", _sb(Color(0, 0, 0, 0), Color(1.0, 0.86, 0.55, 0.9), 3, 30))
	_theme.set_stylebox("hover", "Button", h)
	_theme.set_stylebox("pressed", "Button", pr)
	_theme.set_color("font_color", "Button", CREAM)
	_theme.set_color("font_hover_color", "Button", Color(1, 1, 1))
	_theme.set_color("font_pressed_color", "Button", Color(1, 0.92, 0.75))
	_theme.set_color("font_focus_color", "Button", Color(1, 1, 1))
	_theme.set_color("font_color", "Label", CREAM)
	_theme.set_constant("outline_size", "Label", 8)
	_theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.45))
	theme = _theme
	_apply_access()
	# primary call-to-action: warm sunset orange with a cream rim and deep shadow
	_primary = {
		"normal": _sb(Color(1.0, 0.60, 0.32), Color(1.0, 0.85, 0.55), 3, 34, 10, Color(0.35, 0.08, 0.05, 0.45)),
		"hover": _sb(Color(1.0, 0.68, 0.38), Color(1.0, 0.95, 0.75), 3, 34, 14, Color(0.35, 0.08, 0.05, 0.5)),
		"pressed": _sb(Color(0.93, 0.50, 0.26), Color(1.0, 0.85, 0.55), 3, 34, 3, Color(0.35, 0.08, 0.05, 0.4)),
		"focus": _sb(Color(0, 0, 0, 0), Color(1, 1, 1, 0.95), 4, 34),
	}

func _make_primary(b: Button) -> void:
	for k in _primary:
		b.add_theme_stylebox_override(k, _primary[k])
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, INK)

func _clear() -> void:
	title_key = ""
	if _box:
		# (on the handheld _box is a scaled wrapper inside the page: free the page)
		var top: Node = _box
		while top.get_parent() != null and top.get_parent() != self:
			top = top.get_parent()
		top.queue_free()
		_box = null

func _panel(anchor_y := 0.5, width := 760.0, backdrop := true) -> VBoxContainer:
	_clear()
	var c = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var holder: Control = c
	if backdrop:
		var pc = PanelContainer.new()
		var sb := _sb(Color(0.05, 0.06, 0.14, 0.74), Color(1, 1, 1, 0.13), 2, 44, 28, Color(0, 0, 0, 0.35))
		sb.set_content_margin_all(44)
		pc.add_theme_stylebox_override("panel", sb)
		c.add_child(pc)
		holder = pc
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(width, 0)
	if backdrop:
		holder.add_child(v)
	else:
		c.add_child(v)
		holder = v
	holder.anchor_left = 0.5
	holder.anchor_right = 0.5
	holder.anchor_top = anchor_y
	holder.anchor_bottom = anchor_y
	holder.offset_left = -width * 0.5 - (40 if backdrop else 0)
	holder.offset_right = width * 0.5 + (40 if backdrop else 0)
	holder.grow_vertical = Control.GROW_DIRECTION_BOTH
	_box = c
	_appear(c)
	return v

## Soft entrance for every screen: fade in while settling from 97% scale.
func _appear(c: Control) -> void:
	c.modulate.a = 0.0
	c.pivot_offset = get_viewport_rect().size * 0.5
	c.scale = Vector2(0.97, 0.97)
	var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.28)
	tw.tween_property(c, "scale", Vector2.ONE, 0.32)

func _btn(v: Container, text: String, cb: Callable, size := 38) -> Button:
	var b = Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", _ts(size))
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_ALL
	v.add_child(b)
	_juice(b)
	return b

## Hover/focus lifts the button a little; pressing squashes it.
func _juice(b: Button) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	var to := func(sc: float, d: float):
		var tw := b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(sc, sc), d)
	b.mouse_entered.connect(to.bind(1.04, 0.18))
	b.focus_entered.connect(to.bind(1.04, 0.18))
	b.mouse_exited.connect(func(): if not b.has_focus(): to.call(1.0, 0.18))
	b.focus_exited.connect(to.bind(1.0, 0.18))
	b.button_down.connect(to.bind(0.96, 0.08))
	b.button_up.connect(to.bind(1.04, 0.14))

func _label(v: Container, text: String, size := 36, col := Color(1, 0.98, 0.94)) -> Label:
	var l = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", _readable(size))
	l.add_theme_color_override("font_color", col)
	if size < 44 and font_body != null:
		l.add_theme_font_override("font", font_body)
	v.add_child(l)
	return l

# ------------------------------------------------------------------ keyboard (0.8.13)
## Menus work with WASD as well as arrows; Enter, Space and E select.
func _add_menu_keys() -> void:
	var extra := {"ui_up": [KEY_W], "ui_down": [KEY_S], "ui_left": [KEY_A], "ui_right": [KEY_D], "ui_accept": [KEY_E]}
	for act in extra:
		for kc in extra[act]:
			var ev := InputEventKey.new()
			ev.physical_keycode = kc
			if not InputMap.action_has_event(act, ev):
				InputMap.action_add_event(act, ev)

## If a menu is open but nothing has focus (the mouse was used last), the first
## menu key focuses the first item instead of doing nothing.
func _input(event: InputEvent) -> void:
	if _listen != "" and _page == "keys":   # rebinding: the next key or button is the new one
		var st: Dictionary = main.save.data.settings
		if event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if int(event.keycode) == KEY_ESCAPE:
				_listen_done()
			elif Bindings.set_key(st, _listen, int(event.keycode)):
				_listen_done()
			return
		if event is InputEventJoypadButton and event.pressed:
			get_viewport().set_input_as_handled()
			if Bindings.set_pad(st, _listen, int(event.button_index)):
				_listen_done()
			return
	if main.loading or not is_instance_valid(_box) or not _box.is_visible_in_tree():
		return
	if not (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_accept")):
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and _box.is_ancestor_of(f):
		return
	var first := _first_focusable(_box)
	if first != null:
		first.grab_focus()
		get_viewport().set_input_as_handled()

func _first_focusable(n: Node) -> Control:
	for ch in n.get_children():
		if ch is BaseButton and ch.is_visible_in_tree() and not ch.disabled and ch.focus_mode != Control.FOCUS_NONE:
			return ch
		var deeper := _first_focusable(ch)
		if deeper != null:
			return deeper
	return null

var _opened_ms := 0

func _shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0.01, 0.03, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 6)

## Predictable keyboard focus (0.8.14): every screen's buttons are grouped into
## rows (a horizontal box is one row, anything else is a row of its own).
## Up/Down step between rows and wrap; Left/Right step along a row and wrap,
## and do nothing on single-item rows.
func _auto_wire() -> void:
	if not is_instance_valid(_box):
		return
	var rows: Array = []
	var row_of := {}
	_collect_rows(_box, rows, row_of)
	var R := rows.size()
	if R == 0:
		return
	for r in R:
		var row: Array = rows[r]
		var n := row.size()
		for i in n:
			var b: Control = row[i]
			var left: Control = row[(i - 1 + n) % n]
			var right: Control = row[(i + 1) % n]
			var up_row: Array = rows[(r - 1 + R) % R]
			var dn_row: Array = rows[(r + 1) % R]
			var up: Control = up_row[mini(i, up_row.size() - 1)] if up_row.size() > 1 and n > 1 else up_row[0]
			var dn: Control = dn_row[mini(i, dn_row.size() - 1)] if dn_row.size() > 1 and n > 1 else dn_row[0]
			b.focus_neighbor_left = b.get_path_to(left)
			b.focus_neighbor_right = b.get_path_to(right)
			b.focus_neighbor_top = b.get_path_to(up)
			b.focus_neighbor_bottom = b.get_path_to(dn)
			b.focus_previous = b.get_path_to(left if n > 1 else up)
			b.focus_next = b.get_path_to(right if n > 1 else dn)

func _collect_rows(n: Node, rows: Array, row_of: Dictionary) -> void:
	for ch in n.get_children():
		if ch is BaseButton and ch.visible and ch.focus_mode != Control.FOCUS_NONE:
			var par := ch.get_parent()
			if par is HBoxContainer:
				var key := par.get_instance_id()
				if row_of.has(key):
					rows[row_of[key]].append(ch)
				else:
					row_of[key] = rows.size()
					rows.append([ch])
			else:
				rows.append([ch])
		elif ch is Control or ch is Node:
			_collect_rows(ch, rows, row_of)

# ------------------------------------------------------------------ screens
func show_none() -> void:
	_clear()

## Scenic View picker (0.8.35): country, look and sounds, then Start.
func show_scenic_picker() -> void:
	_open_page("scenic")

func _page_scenic(animate := true) -> void:
	var v := _column(0.16, animate)
	_heading(v, "Scenic View")
	_small(v, "No obstacles, just Kavi running through Europe.", 26, Color(1.0, 0.92, 0.78))
	_gap(v, 8)
	_cycle_row(v, "Country", "scenic_country", [-1, 0, 1, 2, 3], ["The whole journey", "Greece", "Bulgaria", "The Danube", "Romania"])
	_cycle_row(v, "Look", "scenic_look", ["settings", "classic", "day", "evening"], ["Like Settings", "Classic", "Day", "Evening"])
	_cycle_row(v, "Sounds", "scenic_sound", ["all", "world", "quiet"], ["Music + world", "World only", "Quiet"])
	_help_area(v)
	_gap(v, 6)
	var go := _item(v, "Start", main.start_scenic, 40)
	_item(v, "Back", func(): main.menu_dim = false; show_title(), 34)
	if _focus_text == "":
		go.grab_focus.call_deferred()
	else:
		_refocus_or_first(v)

## Scenic View: a small Back button, plus a strip of countries at the bottom
## (0.8.45): tap one to go there at once, or "Tour" to travel through all four.
## Left/Right switch too. The strip fades out when you leave the controls alone.
const SCENIC_PICKS := [[-1, "Tour"], [0, "Greece"], [1, "Bulgaria"], [2, "The Danube"], [3, "Romania"]]
var _scenic_strip: HBoxContainer
var _scenic_band: Control
var _scenic_idle := 0.0

func show_scenic() -> void:
	_corner_button("Back  (Esc)", main.go_title, 28)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 8)
	strip.anchor_left = 0.5
	strip.anchor_right = 0.5
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_top = -120
	strip.offset_bottom = -50
	strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# a soft dark band behind the labels so plants never run through the text
	var band := PanelContainer.new()
	var sb := _sb(Color(0.02, 0.03, 0.07, 0.62), Color(1, 1, 1, 0.10), 1, 34, 18, Color(0, 0, 0, 0.0))
	sb.content_margin_left = 22
	sb.content_margin_right = 34
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	band.add_theme_stylebox_override("panel", sb)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.anchor_left = 0.5
	band.anchor_right = 0.5
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.offset_top = -126
	band.offset_bottom = -44
	band.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.add_child(band)
	strip.anchor_left = 0.0
	strip.anchor_right = 0.0
	strip.anchor_top = 0.0
	strip.anchor_bottom = 0.0
	strip.offset_top = 0
	strip.offset_bottom = 0
	band.add_child(strip)
	_scenic_strip = strip
	_scenic_band = band
	_scenic_idle = 0.0
	refresh_scenic_strip()

func refresh_scenic_strip() -> void:
	if not is_instance_valid(_scenic_strip):
		return
	for ch in _scenic_strip.get_children():
		ch.queue_free()
	var cur: int = int(main.save.data.settings.get("scenic_country", -1))
	for pk in SCENIC_PICKS:
		var b := _item(_scenic_strip, pk[1], main.scenic_pick.bind(pk[0]), 28)
		b.selected = pk[0] == cur
		if b.selected:
			b.fill = Color(1.0, 0.86, 0.55)   # the active country is clearly marked
		b.focus_mode = Control.FOCUS_NONE

## Called every frame in Scenic View: the strip fades after 4 s untouched.
func tick_scenic(dt: float) -> void:
	if not is_instance_valid(_scenic_strip):
		return
	_scenic_idle += dt
	var want := 1.0 if _scenic_idle < 4.0 else 0.0
	_scenic_band.modulate.a = move_toward(_scenic_band.modulate.a, want, dt * 2.5)

func scenic_wake() -> void:
	_scenic_idle = 0.0

# ------------------------------------------------------------------ in-world menu
## A text menu item with no box: hover/focus brightens it, shows a small glowing
## diamond (Kavi's antenna) and draws a hairline under the text.
class MenuItem extends Button:
	var accent := Color(1.0, 0.82, 0.55)
	var status := ""
	var status_col := Color(1, 1, 1, 0.6)
	var fill := Color(1.0, 0.96, 0.90)
	var selected := false
	var hot := 0.0
	var on_focus: Callable
	## High contrast (set by ui.gd): a thick, solid outline around the words
	static var high_contrast := false

	func _ready() -> void:
		flat = true
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		focus_mode = Control.FOCUS_ALL
		var e := StyleBoxEmpty.new()
		e.content_margin_left = 46
		e.content_margin_right = 12
		e.content_margin_top = 4
		e.content_margin_bottom = 8
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, e)
		# the text is drawn by _draw (with a soft drop shadow), so the
		# button's own text is invisible but still sizes the item
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(k, Color(0, 0, 0, 0))
		add_theme_constant_override("outline_size", 0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(grab_focus)
		focus_entered.connect(func():
			if on_focus.is_valid():
				on_focus.call())

	func _process(dt: float) -> void:
		var target := 1.0 if has_focus() else (0.7 if selected else 0.0)   # selected items keep their diamond
		if absf(hot - target) > 0.001:
			hot = move_toward(hot, target, dt * 7.0)
			queue_redraw()
		self_modulate.a = 0.82 + 0.18 * maxf(hot, 1.0 if selected else 0.0)
		# the focused item swells a little from its left edge (eased)
		var e := hot * hot * (3.0 - 2.0 * hot)
		pivot_offset = Vector2(0, size.y * 0.5)
		scale = Vector2.ONE * (1.0 + 0.06 * e)

	func _draw() -> void:
		var y := size.y * 0.5 - 2.0
		var f := get_theme_font("font")
		var fs0 := get_theme_font_size("font_size")
		var fs := fs0
		var tw := f.get_string_size(atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# 0.8.46 languages: a long translation shrinks to fit beside its status
		# (down to 70%) instead of running into it
		var avail := size.x / maxf(scale.x, 0.01) - 54.0
		if status != "":
			avail -= get_theme_font("font").get_string_size(atr(status), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs0 * 0.62)).x + 22.0
		if tw > avail and avail > 60.0:
			fs = maxi(int(fs0 * avail / tw), int(fs0 * 0.7))
			tw = f.get_string_size(atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# text: soft two-step drop shadow, a thin ink outline, then the fill
		var ch := size.y - 12.0
		var base := Vector2(46.0, 4.0 + (ch - (f.get_ascent(fs) + f.get_descent(fs))) * 0.5 + f.get_ascent(fs))
		var sh := maxf(2.0, fs * 0.06)
		draw_string_outline(f, base + Vector2(sh * 0.6, sh * 1.6), atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.22), Color(0, 0, 0, 0.16))
		draw_string(f, base + Vector2(sh * 0.6, sh * 1.2), atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.0, 0.01, 0.03, 0.55))
		# daytime (0.8.31): bright skies need a firmer outline and a deeper accent
		var dayk := 1.0 if Art.day else 0.0
		if high_contrast:
			draw_string_outline(f, base, atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(6, int(fs * 0.3)), Color(0, 0, 0, 1))
		else:
			draw_string_outline(f, base, atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(4, int(fs * (0.14 + 0.06 * dayk))), Color(0.02, 0.04, 0.10, 0.55 + 0.35 * dayk))
		draw_string(f, base, atr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fill)
		# (0.8.46) the old 4 px dot under a selected option's diamond drew as a
		# blurry square on scaled windows; selected options keep the diamond
		# itself (hot 0.7), now with smooth edges
		if hot > 0.01:
			var d := 9.0 * hot
			var m := Vector2(22 + 4.0 * hot, y)
			var acc := Color(1.0, 0.55, 0.12) if Art.day else accent
			if Art.day:
				_diamond(m, d, Color(0.02, 0.04, 0.10, 0.8 * hot), 2.5)
				draw_line(Vector2(46, size.y - 6), Vector2(46 + tw * hot, size.y - 6), Color(0.02, 0.04, 0.10, 0.7 * hot), 6.0, true)
			_diamond(m, d, Color(acc, hot), 0.0)
			# a tiny highlight on the upper-left facet makes it read as a gem, not a flat shape
			draw_line(m + Vector2(-d * 0.38, -d * 0.12), m + Vector2(0, -d * 0.62), Color(1, 1, 1, 0.55 * hot), maxf(1.0, d * 0.14), true)
			draw_line(Vector2(46, size.y - 6), Vector2(46 + tw * hot, size.y - 6), Color(acc, (0.95 if Art.day else 0.55) * hot), 3.0 if Art.day else 2.0, true)
		if status != "":
			var sf := get_theme_font("font")
			var ss := int(fs0 * 0.62)
			var sw := sf.get_string_size(atr(status), HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
			# the hot item grows from its left edge: keep the status on the
			# unscaled right edge so a scroll list doesn't clip it ("Wearin")
			if high_contrast:
				draw_string_outline(sf, Vector2(size.x / maxf(scale.x, 0.01) - sw - 8, y + ss * 0.35), atr(status), HORIZONTAL_ALIGNMENT_LEFT, -1, ss, maxi(5, int(ss * 0.3)), Color(0, 0, 0, 1))
			draw_string(sf, Vector2(size.x / maxf(scale.x, 0.01) - sw - 8, y + ss * 0.35), atr(status), HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(status_col, 1.0) if high_contrast else status_col)

	## A diamond (Kavi's antenna) with anti-aliased edges: a filled polygon has
	## hard pixel edges, so a thin smooth outline in the same colour is drawn
	## around it. grow > 0 makes it bigger (used for the dark rim and the glow).
	func _diamond(c: Vector2, d: float, col: Color, grow: float) -> void:
		var h := d + grow
		var w := d * 0.7 + grow
		var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(w, 0), c + Vector2(0, h), c + Vector2(-w, 0)])
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, col, 1.0, true)

func _item(v: Container, text: String, cb: Callable, size := 40) -> MenuItem:
	var b := MenuItem.new()
	b.text = text
	b.add_theme_font_size_override("font_size", _readable(size))
	b.pressed.connect(func():
		main.synth.play("ui")
		cb.call())
	b.focus_entered.connect(func():
		if Time.get_ticks_msec() - _opened_ms > 300:
			main.synth.play("ui", 1.9, -16.0))
	v.add_child(b)
	return b

## Right-hand column used by the title and Garage screens.
func _column(top := 0.24, animate := true) -> VBoxContainer:
	_clear()
	_opened_ms = Time.get_ticks_msec()
	_auto_wire.call_deferred()
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _hc():   # high contrast: a dark panel behind the menu
		var hp := ColorRect.new()
		hp.color = Color(0.0, 0.01, 0.04, 0.8)
		hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(hp)
		hp.anchor_left = 0.57
		hp.anchor_right = 1.0
		hp.anchor_top = 0.0
		hp.anchor_bottom = 1.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.anchor_left = 0.60
	v.anchor_right = 0.93
	v.anchor_top = top
	v.anchor_bottom = 0.92
	v.clip_contents = false
	c.add_child(v)
	# 0.8.46 (owner: console mode looked unfinished, menus were tiny): on the
	# portrait handheld the whole page is laid out in a smaller virtual
	# screen and scaled up, and the column uses the empty sky above the road
	var k: float = main.ui_scale() if main != null else 1.0
	if k > 1.0 and not _title_building:
		# (a wrapper inside c: c itself is animated by _appear)
		var vp := get_viewport_rect().size
		var w := Control.new()
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(w)
		w.position = Vector2.ZERO
		w.size = vp / k
		w.scale = Vector2(k, k)
		# a soft dark fade from the top keeps the words readable over a bright sky
		var fade := _SkyFade.new()
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade.position = Vector2.ZERO
		fade.size = Vector2(vp.x / k, vp.y / k * 0.62)
		w.add_child(fade)
		v.reparent(w, false)
		_box = w
		v.anchor_left = 0.08
		v.anchor_right = 0.92
		v.anchor_top = 0.05 + top * 0.45
		v.anchor_bottom = 0.74
	if _box == null or not is_instance_valid(_box) or _box.get_parent() != c:
		_box = c
	if animate:
		_appear(c)
	_fit_height(v)
	return v

## The title menu remembers the layout it was built for (handheld or not,
## tall or not); main rebuilds it when that changes (phone turned).
var title_key := ""

func layout_key() -> String:
	var vp := get_viewport_rect().size
	var key := str(main.get_meta("deck_active", false)) + str(is_tall())
	if is_tall():
		# the tall menu's size depends on the screen's shape: rebuild when the
		# window is resized (snapped, so it doesn't rebuild every pixel)
		key += str(Vector2i(vp / 96.0))
	return key

## The right-hand shade for side menus (0.8.46): clear over the left half of
## the screen, deepening towards the right edge, like late light falling off.
class _SideShade extends Control:
	var strength := 1.0

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c := Color(0.02, 0.03, 0.08, minf(0.72 * strength, 0.9))
		var c0 := Color(c, 0.0)
		var cm := Color(c, minf(0.45 * strength, 0.7))
		draw_polygon(PackedVector2Array([Vector2(w * 0.40, 0), Vector2(w * 0.62, 0), Vector2(w * 0.62, h), Vector2(w * 0.40, h)]),
			PackedColorArray([c0, cm, cm, c0]))
		draw_polygon(PackedVector2Array([Vector2(w * 0.62, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.62, h)]),
			PackedColorArray([cm, c, c, cm]))

## A vertical fade from dark (top) to clear, behind handheld menu pages.
class _SkyFade extends Control:
	func _draw() -> void:
		var h := size.y
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]),
			PackedColorArray([Color(0.01, 0.02, 0.06, 0.55), Color(0.01, 0.02, 0.06, 0.55), Color(0.01, 0.02, 0.06, 0.0), Color(0.01, 0.02, 0.06, 0.0)]))

## Set while the title menu is built: it has its own tall layout (_tall_menu).
var _title_building := false

## True when the game screen is much taller than 16:9 (the portrait handheld).
func is_tall() -> bool:
	var vp := get_viewport_rect().size
	return vp.y > vp.x * 0.8

## 0.8.41 (owner: too much space between Kavi and the menu, make it bigger):
## on tall screens the title menu is drawn larger, wider and lower, closer to
## Kavi. The column moves into a scaled wrapper (the open animation still
## runs on the outer container).
func _tall_menu(v: VBoxContainer) -> void:
	if not is_tall():
		return
	var vp := get_viewport_rect().size
	var k := clampf(1.0 + (vp.y / vp.x - 0.8) * 0.6, 1.0, 1.4)
	k = maxf(k, main.ui_scale() * 1.08)   # 0.8.46: as big as the other handheld pages, a touch bigger
	var outer := v.get_parent() as Control
	var w := Control.new()
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(w)
	w.position = Vector2.ZERO
	w.size = vp / k
	w.scale = Vector2(k, k)
	v.reparent(w, false)
	v.anchor_left = 0.44
	v.anchor_right = 0.97
	v.anchor_top = 0.42
	v.anchor_bottom = 0.95
	v.offset_left = 0
	v.offset_right = 0
	v.offset_top = 0
	v.offset_bottom = 0

## 0.8.47: the player's text size (Settings > Accessibility): 1.0 / 1.2 / 1.4
func _ts(size: int) -> int:
	return Access.scaled(size, main.save.data.settings) if main != null else size

func _hc() -> bool:
	return main != null and Access.contrast(main.save.data.settings)

## Applies text size and high contrast to everything the theme draws.
func _apply_access() -> void:
	if _theme == null:
		return
	var hc := _hc()
	_theme.default_font_size = _ts(38)
	_theme.set_constant("outline_size", "Label", 14 if hc else 8)
	_theme.set_color("font_outline_color", "Label", Color(0, 0, 0, 1.0) if hc else Color(0, 0, 0, 0.45))
	MenuItem.high_contrast = hc

## 0.8.40: small text stays readable in small windows (CrazyGames tests at
## 907x510 and 800x450): never below ~13 real pixels, capped at 34.
func _readable(size: int) -> int:
	size = _ts(size)
	if size >= 34:
		return size
	var vp := get_viewport()
	if vp == null:
		return size
	var ratio: float = float(get_window().size.y) / maxf(vp.get_visible_rect().size.y, 1.0)
	return clampi(int(ceil(13.0 / maxf(ratio, 0.05))), size, 34)

func _small(v: Container, text: String, size := 24, col := Color(1, 1, 1, 0.55)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", _readable(size))
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 14 if _hc() else 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1.0) if _hc() else Color(0.01, 0.02, 0.05, 0.75))
	_shadow(l)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	if font_body != null:
		l.add_theme_font_override("font", font_body)
	v.add_child(l)
	return l

func _gap(v: Container, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	v.add_child(g)

func show_title() -> void:
	main.garage_open = false
	main.menu_dim = false
	main.apply_look()
	_title_building = true
	var v := _column(0.30)
	_title_building = false
	title_key = layout_key()
	_tall_menu(v)
	var deck: bool = main.get_meta("deck_active", false)
	var ch := int(main.save.data.story_chapter)
	var cont: bool = ch > 0 and not main.save.data.story_done
	var first := _item(v, ("Continue the journey" if cont else "Play story"), main.menu_story, 62)
	var sub := _small(v, ("Chapter %d  ·  %s" % [ch + 1, Art.biome(ch).name]) if cont else ("Carry the letters all the way to %s" % main.FRIEND), 24, Color(1.0, 0.86, 0.62, 0.75))
	sub.add_theme_constant_override("line_spacing", 0)
	_gap(v, 14)
	var rows: Array = [first]
	rows.append(_item(v, "Endless Road", main.menu_endless, 40))
	rows.append(_item(v, "Daily Relay", main.menu_daily, 40))
	rows.append(_item(v, "Scenic View", main.menu_scenic, 40))
	# 0.8.45: Missions in the main list (in the small row it pushed Quit off a 16:9 screen)
	var mtxt := "Missions"
	if main.missions != null:
		mtxt = "Missions  ·  %d / %d stamps" % [main.missions.stamps_total(), Missions.PAGE * Missions.PAGES]
	rows.append(_item(v, mtxt, show_missions, 40))
	if main.STORY_ON:
		rows.append(_item(v, "Letters  ·  %d / %d" % [Letters.count_found(main.save.data), Letters.LETTER_LIST.size()], show_letters.bind(show_title), 40))
	# rows only as wide as their words, so the sky and sea behind stay clickable
	for r in rows:
		r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gap(v, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	v.add_child(row)
	var row_items := [["Garage", show_garage.bind("scarf")], ["Settings", show_settings], ["Tutorial", confirm_tutorial]]
	# 0.8.41: on the handheld the power button is how you quit
	if main.can_quit() and not deck:
		row_items.append(["Quit", confirm_quit])
	for it in row_items:
		var b := _item(row, it[0], it[1], 30)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_fit_width(row)
	# Portal builds (CrazyGames etc.) must not show their own ad prompts.
	if main.ads.can_show() and not OS.has_feature("portal"):
		_item(v, "Watch a short ad: +1 Spark (%d left today)" % main.ads.remaining_today(), main.watch_ad_for_spark, 24).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_gap(v, 18)
	if deck:
		# the handheld shows Stamps, Sparks and the best score on its own
		# arcade-style display instead (shell.gd)
		first.grab_focus.call_deferred()
		_glide_and_stagger(v)
		return
	# wallet + best score: bigger, outlined, so it reads over the bright ground
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 34)
	v.add_child(stats)
	for it in [["%d Stamps" % int(main.save.data.stamps), Color(1.0, 0.86, 0.55)], ["%d Sparks" % int(main.save.data.sparks), Color(0.65, 0.95, 1.0)]]:
		var l := Label.new()
		l.text = it[0]
		l.add_theme_font_size_override("font_size", _ts(30))
		l.add_theme_color_override("font_color", it[1])
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.05, 0.85))
		_shadow(l)
		stats.add_child(l)
	# best score per mode (owner 0.8.46: "the high scores are different per
	# mode but the menu shows one"): Story, Endless and Daily side by side
	var bests := HBoxContainer.new()
	bests.add_theme_constant_override("separation", 26)
	v.add_child(bests)
	var sd: Dictionary = main.save.data
	for it in [["Best", -1], ["Story", int(sd.get("best_story", 0))], ["Endless", int(sd.get("best_endless", 0))], ["Daily", int(sd.get("best_daily", 0))]]:
		var bl := Label.new()
		bl.text = tr(str(it[0])) if int(it[1]) < 0 else "%s  %d" % [tr(str(it[0])), int(it[1])]
		bl.add_theme_font_size_override("font_size", _ts(24))
		var top_mode: bool = int(it[1]) > 0 and int(it[1]) == main.best_any()
		bl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55) if top_mode else (Color(1, 0.97, 0.9, 0.6) if int(it[1]) < 0 else Color(1, 0.97, 0.9, 0.9)))
		bl.add_theme_constant_override("outline_size", 8)
		bl.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.05, 0.85))
		_shadow(bl)
		bests.add_child(bl)
	if Dev.on():
		# never mistake the developer build for a release (screenshots, playtests)
		_small(v, "DEVELOPER BUILD  ·  Labs in Settings  ·  free Garage  ·  not for players", 22, Color(0.55, 1.0, 0.85, 0.8))
	first.grab_focus.call_deferred()
	_glide_and_stagger(v)

## Title polish (0.8.10): a soft light band that glides to whichever item has
## focus, and the menu rows sliding in one after another.
class Glide extends Control:
	var col: VBoxContainer
	var r := Rect2()
	var vel := Vector2.ZERO
	var a := 0.0

	func _process(dt: float) -> void:
		var f := get_viewport().gui_get_focus_owner()
		var target_a := 0.0
		if f != null and col.is_ancestor_of(f) and f is Button:
			var fr: Rect2 = f.get_global_rect()
			# fit the band to the words, not the whole row
			var b: Button = f
			var tw: float = b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			fr.size.x = minf(fr.size.x, (tw + 90.0) * b.scale.x * b.get_global_transform().get_scale().x)
			# 0.8.41: convert through the full transform, so the glow sits on the
			# words even when the menu is scaled (the bigger handheld menu)
			var inv := get_global_transform().affine_inverse()
			var p0: Vector2 = inv * fr.position
			var p1: Vector2 = inv * fr.end
			var local := Rect2(p0, p1 - p0)
			if r.size == Vector2.ZERO:
				r = local
			# critically damped spring toward the focused row
			var k := 1.0 - exp(-dt * 16.0)
			r.position = r.position.lerp(local.position, k)
			r.size = r.size.lerp(local.size, k)
			target_a = 1.0
		a = move_toward(a, target_a, dt * 4.0)
		queue_redraw()

	func _draw() -> void:
		if a <= 0.01 or r.size == Vector2.ZERO:
			return
		var warm := Color(1.0, 0.78, 0.45)
		var x0 := r.position.x - 30.0
		var x1 := r.position.x + r.size.x * 0.95
		var y0 := r.position.y + 2.0
		var y1 := r.end.y - 2.0
		var xm := lerpf(x0, x1, 0.22)
		var t := Time.get_ticks_msec() * 0.001
		var pulse := 0.85 + 0.15 * sin(t * 3.0)
		# soft glow: fades in from the left, out to the right, and out at the top
		# and bottom (a 2x3 grid of gradient quads, so there are no hard edges)
		var xs := [x0, xm, x1]
		var ax := [0.0, 1.0, 0.0]
		var hgt := y1 - y0
		var ys := [y0 - 8.0, y0 + hgt * 0.35, y1 - hgt * 0.35, y1 + 8.0]
		var ay := [0.0, 1.0, 1.0, 0.0]
		var pk := 0.24 * a * pulse
		for cx in 2:
			for cy in 3:
				draw_polygon(PackedVector2Array([Vector2(xs[cx], ys[cy]), Vector2(xs[cx + 1], ys[cy]), Vector2(xs[cx + 1], ys[cy + 1]), Vector2(xs[cx], ys[cy + 1])]),
					PackedColorArray([Color(warm, pk * ax[cx] * ay[cy]), Color(warm, pk * ax[cx + 1] * ay[cy]), Color(warm, pk * ax[cx + 1] * ay[cy + 1]), Color(warm, pk * ax[cx] * ay[cy + 1])]))
		# bright edge on the left, like light catching a page
		draw_line(Vector2(x0 + 18.0, y0 + 6.0), Vector2(x0 + 18.0, y1 - 6.0), Color(1.0, 0.92, 0.75, 0.75 * a), 3.0, true)
		# a little glint travelling along the row
		var gx := lerpf(xm, x1, fmod(t * 0.45, 1.0))
		draw_circle(Vector2(gx, y1 - 1.0), 2.5, Color(1, 0.95, 0.85, 0.6 * a))

func _glide_and_stagger(v: VBoxContainer) -> void:
	var g := Glide.new()
	g.col = v
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := v.get_parent()
	holder.add_child(g)
	holder.move_child(g, 0)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if bool(main.save.data.settings.get("reduced_motion", false)):
		return
	var rows: Array = v.get_children()
	for n in rows:
		if n is CanvasItem:
			n.modulate.a = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	var i := 0
	for n in rows:
		if not is_instance_valid(n) or not (n is Control):
			continue
		var c: Control = n
		var base := c.position.x
		c.position.x = base + 70.0
		var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.45).set_delay(0.15 + i * 0.06)
		tw.tween_property(c, "position:x", base, 0.6).set_delay(0.15 + i * 0.06)
		i += 1

## Garage: Kavi in close-up on the left; categories and items on the right.
## Hovering an item tries it on; pressing buys (if affordable) or wears it.
## Switching tabs or buying rebuilds the list in place (no fade = no lag).
## Garage (0.8.15): moving along the category tabs (arrows, A/D, or the mouse)
## switches the list below straight away, no Enter needed. Only the item list
## is rebuilt (with a quick staggered slide-in); tabs, wallet and focus stay.
var _g_cat := "scarf"
var _g_list: VBoxContainer
var _g_scroll: ScrollContainer
var _g_tabs: Dictionary = {}
var _g_wallet: Array = []

func show_garage(cat := "scarf", animate := true) -> void:
	main.garage_open = true
	main.menu_dim = true
	main.apply_look()
	_g_cat = cat
	var v := _column(0.08, animate)
	# 0.8.46 polish: the same soft shade from the right edge as results and
	# pause, so the item list reads over the bright horizon and the foreground
	if not is_tall() and _box != null:
		var ss := _SideShade.new()
		ss.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ss.strength = 1.2
		_box.add_child(ss)
		_box.move_child(ss, 0)
		ss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heading(v, "Garage", 64)
	# wallet + exchange
	var wallet := HBoxContainer.new()
	wallet.add_theme_constant_override("separation", 28)
	v.add_child(wallet)
	_g_wallet.clear()
	for w in [Color(1.0, 0.86, 0.55), Color(0.65, 0.95, 1.0)]:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", _ts(34))
		l.add_theme_color_override("font_color", w)
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.05, 0.85))
		_shadow(l)
		wallet.add_child(l)
		_g_wallet.append(l)
	_garage_wallet()
	var ex := HBoxContainer.new()
	ex.add_theme_constant_override("separation", 0)
	v.add_child(ex)
	var e1 := _item(ex, "Swap %d Stamps for 1 Spark" % Looks.STAMPS_PER_SPARK, _exchange.bind(true), 24)
	e1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var e2 := _item(ex, "1 Spark for %d Stamps" % Looks.STAMPS_FOR_SPARK, _exchange.bind(false), 24)
	e2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 0.8.46 languages: long swap labels shrink inside their half of the row
	# instead of widening the whole Garage past the screen edge
	e1.clip_text = true
	e2.clip_text = true
	if Looks.free_items():
		_small(v, "Developer build: everything is free here. Release builds charge Stamps and Sparks.", 24, Color(0.6, 1.0, 0.85, 0.85))
	_gap(v, 4)
	_g_tabs.clear()
	const TABS_PER_ROW := 5
	var tabs: HBoxContainer
	for i in Looks.CATS.size():
		if i % TABS_PER_ROW == 0:
			tabs = HBoxContainer.new()
			tabs.add_theme_constant_override("separation", 0)
			v.add_child(tabs)
		var category: String = Looks.CATS[i]
		var tab := _item(tabs, Looks.CAT_NAMES[category], _garage_tab.bind(category), 24)
		tab.selected = category == cat
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# 0.8.46 languages: a long tab name shrinks inside its tab instead of
		# widening the whole Garage past the screen edge
		tab.clip_text = true
		tab.get_theme_stylebox("normal").content_margin_left = 34
		tab.get_theme_stylebox("normal").content_margin_right = 2
		tab.on_focus = _garage_tab.bind(category)
		_g_tabs[category] = tab
	_gap(v, 4)
	_g_help = _small(v, Looks.CAT_HELP.get(cat, ""), 22, Color(0.75, 0.95, 1.0, 0.85))
	_g_scroll = ScrollContainer.new()
	_g_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_g_scroll.follow_focus = true
	_g_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_g_scroll.custom_minimum_size.y = 180
	v.add_child(_g_scroll)
	_g_list = VBoxContainer.new()
	_g_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_g_list.add_theme_constant_override("separation", 6)
	_g_scroll.add_child(_g_list)
	_gap(v, 8)
	var back := _item(v, "Back", main.go_title, 34)
	back.on_focus = main.apply_look
	_garage_fill(_focus_text, false)
	_focus_text = ""
	var fb: Control = _g_tabs[cat]
	fb.grab_focus.call_deferred()

func _garage_wallet() -> void:
	if _g_wallet.size() == 2:
		_g_wallet[0].text = "%d Stamps" % int(main.save.data.stamps)
		_g_wallet[1].text = "%d Sparks" % int(main.save.data.sparks)

## Focusing a tab shows its items at once.
var _g_help: Label

func _garage_tab(c: String) -> void:
	if c == _g_cat or not is_instance_valid(_g_list):
		return
	_g_cat = c
	if is_instance_valid(_g_help):
		_g_help.text = Looks.CAT_HELP.get(c, "")
	_g_scroll.scroll_vertical = 0
	for k in _g_tabs:
		_g_tabs[k].selected = k == c
		_g_tabs[k].queue_redraw()
	main.apply_look()
	_garage_fill("", true)

func _garage_fill(focus_name := "", animate := true) -> void:
	var data: Dictionary = main.save.data
	var cat := _g_cat
	for ch in _g_list.get_children():
		_g_list.remove_child(ch)
		ch.queue_free()
	var list: Array = Looks.ITEMS[cat]
	var rows: Array = []
	var focus_btn: Control = null
	for i in list.size():
		var it: Dictionary = list[i]
		var b := _item(_g_list, it.name, _garage_pick.bind(cat, i), 36)
		var wearing := int(data.wear[cat]) == i
		if wearing:
			b.status = "Wearing"
			b.status_col = Color(0.55, 1.0, 0.85, 0.95)
			b.selected = true
		elif Looks.owns(data, cat, i):
			b.status = "Free" if Looks.free_items() and int(it.cost) > 0 else "Owned"
			b.status_col = Color(1, 1, 1, 0.65)
		else:
			b.status = Looks.price_text(it)
			var have := int(data[Looks.wallet_key(it)])
			b.status_col = (Color(1.0, 0.86, 0.5) if Looks.wallet_key(it) == "stamps" else Color(0.65, 0.95, 1.0)) if have >= int(it.cost) else Color(1, 1, 1, 0.4)
		b.on_focus = main.apply_look.bind(cat, i)
		if cat == "letter":
			b.on_focus = func():
				main.apply_look(cat, i)
				main.letter_preview(it.get("letter", Color.WHITE))
		if focus_name == it.name:
			focus_btn = b
		rows.append(b)
	_garage_wire.call_deferred()
	if focus_btn != null:
		focus_btn.grab_focus.call_deferred()
		_g_scroll.ensure_control_visible.call_deferred(focus_btn)
	if animate and not bool(main.save.data.settings.get("reduced_motion", false)):
		_stagger_in(rows, 0.025, 36.0)

## After the generic row wiring: Up from the first item returns to the
## selected tab. Down from the second row enters the list.
func _garage_wire() -> void:
	_auto_wire()
	if not is_instance_valid(_box) or not is_instance_valid(_g_list) or not _box.is_ancestor_of(_g_list) or _g_list.get_child_count() == 0:
		return
	var first: Control = _g_list.get_child(0)
	var tab: Control = _g_tabs.get(_g_cat)
	if tab != null:
		first.focus_neighbor_top = first.get_path_to(tab)
	# 0.8.31 (owner: Down from Suits landed on Antenna): all tabs behave as ONE
	# row. Left/Right walk through every tab in order (and wrap), Down from
	# any tab goes straight into that tab's items, Up goes to the exchange.
	var order: Array = []
	for c in Looks.CATS:
		order.append(_g_tabs[c])
	var above: Control = null
	for n in _box.find_children("*", "Button", true, false):
		if n.text.begins_with("Swap "):
			above = n
	for i in order.size():
		var tb: Control = order[i]
		tb.focus_neighbor_left = tb.get_path_to(order[(i - 1 + order.size()) % order.size()])
		tb.focus_neighbor_right = tb.get_path_to(order[(i + 1) % order.size()])
		tb.focus_neighbor_bottom = tb.get_path_to(first)
		tb.focus_previous = tb.focus_neighbor_left
		tb.focus_next = tb.focus_neighbor_right
		if above != null:
			tb.focus_neighbor_top = tb.get_path_to(above)

func _stagger_in(rows: Array, step: float, dx: float) -> void:
	for n in rows:
		n.modulate.a = 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	var i := 0
	for n in rows:
		if not is_instance_valid(n):
			continue
		var c: Control = n
		var base := c.position.x
		c.position.x = base + dx
		var tw := c.create_tween().set_parallel().set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "modulate:a", 1.0, 0.28).set_delay(i * step)
		tw.tween_property(c, "position:x", base, 0.36).set_delay(i * step)
		i += 1

func _exchange(buy_spark: bool) -> void:
	var data: Dictionary = main.save.data
	if buy_spark and int(data.stamps) >= Looks.STAMPS_PER_SPARK:
		data.stamps = int(data.stamps) - Looks.STAMPS_PER_SPARK
		data.sparks = int(data.sparks) + 1
	elif not buy_spark and int(data.sparks) >= 1:
		data.sparks = int(data.sparks) - 1
		data.stamps = int(data.stamps) + Looks.STAMPS_FOR_SPARK
	else:
		main._toast("Not enough yet", get_viewport_rect().size * Vector2(0.76, 0.92), Color(1.0, 0.85, 0.4), 34)
		return
	main.save.save()
	main.synth.play("mote", 1.2)
	_garage_wallet()
	_garage_fill("", false)

func _garage_pick(cat: String, i: int) -> void:
	var data: Dictionary = main.save.data
	var it := Looks.item(cat, i)
	var key := Looks.wallet_key(it)
	if Looks.owns(data, cat, i):
		data.wear[cat] = i
	elif int(data[key]) >= int(it.cost):
		data[key] = int(data[key]) - int(it.cost)
		data.owned[cat].append(i)
		data.wear[cat] = i
		main.fx_unlock()
	else:
		main._toast(("Need %d more Sparks" if key == "sparks" else "Need %d more Stamps") % (int(it.cost) - int(data[key])), get_viewport_rect().size * Vector2(0.76, 0.92), Color(1.0, 0.85, 0.4), 34)
		return
	main.save.save()
	main.apply_look()
	main.kite_pop()
	_garage_wallet()
	_garage_fill(it.name, false)

## Settings live in the right-hand column like the Garage (Kavi stays in view).
## Settings (0.8.25, owner): a tidy main page with sections, each item has a
## "?" that explains it, volumes are real sliders, and graphics has presets
## (Low / Medium / High / Extreme) plus a Custom mode, a live preview (the
## world stays visible beside the menu), performance stats and a benchmark.
var _page := "main"
var _help: Label

const Maint = preload("res://scripts/maint.gd")
const Dev = preload("res://scripts/dev.gd")
const I18n = preload("res://scripts/i18n.gd")
const HELP := {
	"Maintenance Lab": "Dev only: try the new relay and tower repairs without a long run.",
	"Stations in Story & Endless": "Relays and towers in real runs, the Daily Relay too (on by default).",
	"Fullscreen": "Fill the whole screen. F11 or Alt+Enter switch it at any time.",
	"Language": "The game's language. Auto follows your device.",
	"Play-time reminder": "Like a phone's app timer: a gentle note after this much play, at the next calm moment.",
	"After a repair": "Wait for Continue, or carry on by itself after a few seconds.",
	"Panel size": "How many switches, cables and number drums each repair has.",
	"Repairs give a heart": "A repaired relay gives back one lost heart, like a checkpoint.",
	"Lab country": "Which country the Lab road runs through.",
	"Sound": "Volumes for the whole game, the music, sound effects and the sounds of the world.",
	"Graphics": "How detailed and smooth the game looks. Auto picks what suits this device.",
	"Controls": "Button size and which hand the touch buttons are for.",
	"Accessibility": "Options that make the game gentler, calmer or easier to read.",
	"Keys": "Choose your own keys or controller buttons for Hop, Scoot, Gust, Letter and Pause.",
	"Reset to default": "Puts every key and controller button back the way the game came.",
	"Text size": "Makes the words in the menus and during a run bigger.",
	"High contrast": "Thicker outlines and solid dark backgrounds behind the words.",
	"Your save": "Copy your progress as a save code, or restore it from one.",
	"Copy save code": "Puts your whole save on the clipboard as one line of text. Nothing is sent anywhere.",
	"Paste save code": "Restores a save from a code on the clipboard. You are asked first, and your current save is kept aside.",
	"About KAVI": "Version, where to get updates, and who made the game.",
	"Master volume": "Everything at once, including the studio intro.",
	"Music": "The soundtrack of each country.",
	"Sound effects": "Hops, perfects, menus and the little world toys.",
	"World sounds": "Waves, birds, wind and the river around Kavi.",
	"Vibration": "A tiny buzz when you press the handheld's buttons, and a bump when Kavi trips (phones only).",
	"Sound style": "Modern: each country's full song, which grows as your Tailwind climbs, plus little live world moments (gulls, bells...). OG: the original short music loops, without the live world moments.",
	"Button size": "How big the touch buttons are on phones and tablets.",
	"Left-handed controls": "Swaps the touch buttons left and right.",
	"Country": "The whole journey goes through all four countries; or stay in one.",
	"Look": "Like Settings uses your Time of day setting; or pick one just for Scenic View.",
	"Sounds": "Music with the world's sounds, only the world (wind, birds, water), or quiet.",
	"Mouse pointer": "KAVI is a soft, cute pointer in the game's colours. Normal uses your computer's own pointer.",
	"Kind Mode": "Obstacles never end a run; Kavi just bonks and keeps going.",
	"Hover assist over gaps": "Kavi hovers a little on his own over gaps.",
	"Relaxed speed (82%)": "The whole game runs a bit slower.",
	"Reduced motion": "Less shaking, swaying and flashing.",
	"Camera shake": "The screen shakes a little on bumps and landings.",
	"Auto": "Starts on High and steps down only if this device is slow. Remembers what works.",
	"Low": "Lightest. Fewer details, no glow. For older phones.",
	"Medium": "Good balance. Most details, glow on. Phones draw at 1080p.",
	"High": "Everything on, full sharpness.",
	"Extreme": "High plus smoothed edges (FXAA) and more effects. Can heat up phones.",
	"Custom": "Choose each graphics option yourself.",
	"Scenery detail": "How many trees, houses, stars and little details fill the world.",
	"Glow": "Soft glow around lights, the sun and Kavi's face.",
	"Light rays": "Sunbeams and moonbeams through the sky.",
	"Floating lights": "Soft out-of-focus lights drifting in front of the camera.",
	"Effects": "How many sparks, puffs and confetti appear.",
	"Resolution": "Phones: draw at the screen's full sharpness, or at 1080p for speed.",
	"Frame-rate cap": "Smooth: the highest rate your screen shows evenly (like 72 or 48 on a 144 Hz monitor). Or a fixed limit; higher uses more battery.",
	"Time of day": "Classic: the original colourful sunsets. Auto follows your clock (day 7 am to 7 pm). Or always Day or Evening.",
	"Performance overlay": "Shows frames per second while you play. Detailed adds 1% lows and timings.",
	"Performance stats": "How smoothly the game ran since it started.",
	"Run benchmark": "Measures 10 seconds of Scenic View at High, then picks an Auto level.",
}

## A row with a "?" button: the explanation appears under the list.
func _row(v: Container, text: String, cb: Callable, size := 32) -> MenuItem:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	v.add_child(h)
	var b := _item(h, text, cb, size)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if HELP.has(text):
		var q := _item(h, "?", func(): _show_help(text), size - 4)
		q.custom_minimum_size.x = 70
		q.get_theme_stylebox("normal").content_margin_left = 22
		q.fill = Color(1.0, 0.85, 0.55)
		q.focus_entered.connect(func(): _show_help(text))
	return b

func _show_help(key: String) -> void:
	if is_instance_valid(_help):
		_help.text = HELP.get(key, key)
		_help.modulate.a = 0.0
		_help.create_tween().tween_property(_help, "modulate:a", 1.0, 0.2)

func _help_area(v: Container) -> void:
	_gap(v, 6)
	_help = _small(v, "Tap ? to learn what an option does.", 24, Color(1.0, 0.92, 0.80, 0.85))

## Slider row: drag, click, or left/right on the keyboard.
class SliderItem extends MenuItem:
	var value := 0.5
	var on_change: Callable
	func _gui_input(e: InputEvent) -> void:
		var step := 0.0
		if e.is_action_pressed("ui_left"):
			step = -0.05
		elif e.is_action_pressed("ui_right"):
			step = 0.05
		if step != 0.0:
			_set_v(value + step)
			accept_event()
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_set_from_x(e.position.x)
			accept_event()
		elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_set_from_x(e.position.x)
			accept_event()
		elif e is InputEventScreenDrag:
			_set_from_x(e.position.x)
			accept_event()
	func _bar() -> Rect2:
		return Rect2(size.x * 0.50, size.y * 0.5 - 4.0, size.x * 0.32, 8.0)
	func _set_from_x(x: float) -> void:
		var r := _bar()
		if x >= r.position.x - 20.0:
			_set_v((x - r.position.x) / r.size.x)
	func _set_v(nv: float) -> void:
		nv = clampf(snappedf(nv, 0.05), 0.0, 1.0)
		if absf(nv - value) > 0.001:
			value = nv
			status = "%d%%" % int(round(value * 100.0))
			queue_redraw()
			if on_change.is_valid():
				on_change.call(value)
	func _draw() -> void:
		super._draw()
		var r := _bar()
		draw_rect(Rect2(r.position.x, r.position.y + 2.0, r.size.x, 4.0), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(r.position.x, r.position.y + 2.0, r.size.x * value, 4.0), Color(accent, 0.9))
		draw_circle(Vector2(r.position.x + r.size.x * value, r.get_center().y), 9.0 + 3.0 * hot, Color(1.0, 0.96, 0.90))

func _slider(v: Container, text: String, key: String) -> SliderItem:
	var st: Dictionary = main.save.data.settings
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	v.add_child(h)
	var b := SliderItem.new()
	b.text = text
	b.add_theme_font_size_override("font_size", _ts(32))
	b.value = float(st.get(key, 0.8))
	b.status = "%d%%" % int(round(b.value * 100.0))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.on_change = func(val: float):
		st[key] = val
		main._apply_audio_settings()
		if key != "music":
			main.synth.play("ui", 1.4, -6.0)
	b.focus_exited.connect(func(): main.save.save())
	h.add_child(b)
	if HELP.has(text):
		var q := _item(h, "?", func(): _show_help(text), 28)
		q.custom_minimum_size.x = 70
		q.get_theme_stylebox("normal").content_margin_left = 22
		q.fill = Color(1.0, 0.85, 0.55)
		q.focus_entered.connect(func(): _show_help(text))
	return b

func show_settings(animate := true) -> void:
	main.garage_open = false
	main.menu_dim = true
	_page = "main"
	var v := _column(0.16, animate)
	_heading(v, "Settings")
	var first := _row(v, "Sound", func(): _open_page("sound"))
	_row(v, "Graphics", func(): _open_page("graphics"))
	_row(v, "Controls", func(): _open_page("controls"))
	_row(v, "Accessibility", func(): _open_page("access"))
	_cycle_row(v, "Language", "lang", I18n.CHOICES, I18n.NAMES)
	_row(v, "Your save", func(): _open_page("save"))
	_row(v, "About KAVI", show_about)
	if Maint.lab_visible():
		_row(v, "Maintenance Lab", func(): _open_page("maint"))
		# 0.8.46: the dev build always has the Story Lab, so the owner can watch
		# the Director's Cut; release builds never show it (STORY_ON stays off)
		_row(v, "Story Lab", func(): _open_page("story"))
	_help_area(v)
	_gap(v, 6)
	_item(v, "Back", main.go_title, 34)
	if _focus_text == "":
		first.grab_focus.call_deferred()
	else:
		_refocus(v)

func _open_page(pg: String, animate := true) -> void:
	_page = pg
	match pg:
		"sound": _page_sound(animate)
		"graphics": _page_graphics(animate)
		"controls": _page_controls(animate)
		"access": _page_access(animate)
		"keys": _page_keys(animate)
		"save": _page_save(animate)
		"perf": _page_perf(animate)
		"scenic": _page_scenic(animate)
		"maint": _page_maint(animate)
		"story": _page_story(animate)

## Story Lab (0.8.45, dev only; hidden with the Maintenance Lab): play the
## whole opening or any single panel; nothing is marked as seen.
func _page_story(animate := true) -> void:
	var v := _column(0.06, animate)
	_heading(v, "Story Lab", 56)
	_small(v, "Every line is provisional. Tap or Space goes on, Esc skips.", 22, Color(1, 1, 1, 0.6))
	var back_here := func(): main.go_title(); show_settings(); _open_page("story")
	var first := _row(v, "THE OPENING · Graphic novel", func(): main.novel.play(main, back_here), 32)
	# story milestone 2: the four tower conversations
	for i in 4:
		_row(v, ["Tower I · The first light", "Tower II · A painted sunrise", "Tower III · The storks came back", "Tower IV · Goodnight, properly"][i],
			func(): main.novel.play(main, back_here, "towers", i), 28)
	_row(v, "THE ENDING · Graphic novel", func(): main.novel.play(main, back_here, "ending"), 30)
	# 0.8.46 (owner locked in the graphic novel): the older art experiments and
	# the per-panel list left the Lab, so Back fits on every screen
	_row(v, "Letters album", show_letters.bind(func(): main.go_title(); show_settings(); _open_page("story")), 28)
	_row(v, "Find all letters (dev)", func():
		for l in Letters.LETTER_LIST:
			Letters.add_found(main.save.data, l.id)
		main.save.save()
		main._toast("All letters found", get_viewport().get_visible_rect().size * Vector2(0.5, 0.2), Color(1, 1, 1), 34), 26)
	_row(v, "Reset letters (dev)", func():
		main.save.data.story.letters = []
		main.save.save()
		main._toast("Letters reset", get_viewport().get_visible_rect().size * Vector2(0.5, 0.2), Color(1, 1, 1), 34), 26)
	_row(v, "Reset: show the opening again", func():
		main.save.data.story.seen = {}
		main.save.save()
		main._toast("The opening will play again", get_viewport().get_visible_rect().size * Vector2(0.5, 0.2), Color(1, 1, 1), 34), 26)
	_gap(v, 4)
	_item(v, "Back", show_settings, 32)
	if _focus_text == "":
		first.grab_focus.call_deferred()
	else:
		_refocus_or_first(v)

## Maintenance Lab (0.8.44, dev only; shown only in the developer build).
func _page_maint(animate := true) -> void:
	var v := _column(0.10, animate)
	_heading(v, "Maintenance Lab", 56)
	var first := _row(v, "Try a small relay", func(): main.start_lab("relay"), 30)
	_row(v, "Try a major tower", func(): main.start_lab("tower"), 30)
	_row(v, "Power panel only", func(): main.start_lab("relay", "power"), 30)
	_row(v, "Cables only", func(): main.start_lab("relay", "cables"), 30)
	_row(v, "Address only", func(): main.start_lab("relay", "address"), 30)
	_cycle_row(v, "Panel size", "maint_level", [0, 1, 2], ["Small", "Normal", "Big"], 30)
	_cycle_row(v, "After a repair", "maint_rest", ["button", "auto"], ["Continue", "Auto"], 30)
	_cycle_row(v, "Lab country", "maint_lab_country", [0, 1, 2, 3], [Art.biome(0).name, Art.biome(1).name, Art.biome(2).name, Art.biome(3).name], 30)
	_toggle_row(v, "Repairs give a heart", "maint_heal", 30)
	_toggle_row(v, "Stations in Story & Endless", "maint_stations", 30)
	_help_area(v)
	_gap(v, 4)
	_item(v, "Back", show_settings, 32)
	if _focus_text == "":
		first.grab_focus.call_deferred()
	else:
		_refocus_or_first(v)

## After a repair: one big, thumb-friendly Continue at the bottom (0.8.44).
func show_maint_continue() -> void:
	_clear()
	var vs := get_viewport().get_visible_rect().size
	var ax := 0.5 if vs.x / vs.y < 1.35 else 0.78   # right side, clear of Kavi
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 0.8.44.2 (owner: nothing told you to press it): the scene dims a little
	# and the button glows and breathes, with a line saying what to do
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.01, 0.04, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	create_tween().tween_property(dim, "color:a", 0.42, 0.6)
	var say := Label.new()
	say.text = ("Tap Continue to keep running" if main.input_mode == "touch"
		else "Space, Enter or A to keep running")
	say.add_theme_font_size_override("font_size", _ts(30))
	say.add_theme_color_override("font_color", Color(1, 0.96, 0.88, 0.9))
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	say.anchor_left = ax
	say.anchor_right = ax
	say.anchor_top = 1.0
	say.anchor_bottom = 1.0
	say.offset_left = -330
	say.offset_right = 330
	say.offset_top = -310
	say.offset_bottom = -264
	c.add_child(say)
	_shadow(say)
	var glow := Panel.new()
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(0.45, 1.0, 0.82, 0.0)
	gs.set_corner_radius_all(48)
	gs.shadow_color = Color(0.45, 1.0, 0.82, 0.55)
	gs.shadow_size = 28
	glow.add_theme_stylebox_override("panel", gs)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.anchor_left = ax
	glow.anchor_right = ax
	glow.anchor_top = 1.0
	glow.anchor_bottom = 1.0
	glow.offset_left = -186
	glow.offset_right = 186
	glow.offset_top = -246
	glow.offset_bottom = -164
	c.add_child(glow)
	var gt := glow.create_tween().set_loops()
	gt.tween_property(glow, "modulate:a", 0.35, 0.7).set_trans(Tween.TRANS_SINE)
	gt.tween_property(glow, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	var b := Button.new()
	b.text = "Continue  >"
	b.add_theme_font_size_override("font_size", _ts(40))
	b.anchor_left = ax
	b.anchor_right = ax
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = -190
	b.offset_right = 190
	b.offset_top = -250
	b.offset_bottom = -160
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(main.maint.leave)
	c.add_child(b)
	b.pivot_offset = Vector2(190, 45)
	var bt := b.create_tween().set_loops()
	bt.tween_property(b, "scale", Vector2(1.06, 1.06), 0.7).set_trans(Tween.TRANS_SINE)
	bt.tween_property(b, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)
	_box = c
	_appear(c)

func _page_sound(animate := true) -> void:
	var v := _column(0.16, animate)
	_heading(v, "Sound")
	var first := _slider(v, "Master volume", "master")
	_slider(v, "Music", "music")
	_slider(v, "Sound effects", "sfx")
	_slider(v, "World sounds", "world")
	if not OS.has_feature("portal"):   # the portal build leaves the OG files out (50 MB limit)
		_cycle_row(v, "Sound style", "sound_style", ["modern", "og"], ["Modern", "OG"])
	_help_area(v)
	_gap(v, 6)
	_item(v, "Back", func(): main.save.save(); show_settings(), 34)
	first.grab_focus.call_deferred()

func _page_controls(animate := true) -> void:
	var v := _column(0.16, animate)
	_heading(v, "Controls")
	_row(v, "Keys", func(): _open_page("keys"))
	_cycle_row(v, "Button size", "controls_scale", [0.8, 1.0, 1.2, 1.4])
	if OS.has_feature("mobile") or OS.has_feature("web"):
		_cycle_row(v, "Vibration", "vibration", [true, false], ["On", "Off"])
	_toggle_row(v, "Left-handed controls", "left_handed")
	if not OS.has_feature("mobile"):
		_cycle_row(v, "Mouse pointer", "pointer", ["kavi", "system"], ["KAVI", "Normal"])
	_help_area(v)
	_gap(v, 6)
	_item(v, "Back", show_settings, 34)
	_refocus_or_first(v)

## Keys (0.8.47): press a row, then the new key or controller button.
var _listen := ""   # the action being rebound, "" = none

func _key_row(v: Container, label: String, action: String) -> MenuItem:
	var st: Dictionary = main.save.data.settings
	var b := _row(v, label, func():
		_listen = action
		_focus_text = label
		_open_page("keys", false))
	b.status = "Press a key or button" if _listen == action else Bindings.describe(st, action)
	b.status_col = Color(1.0, 0.86, 0.55, 1.0) if _listen == action else Color(1, 1, 1, 0.7)
	return b

func _page_keys(animate := true) -> void:
	var v := _column(0.12, animate)
	_heading(v, "Keys")
	var st: Dictionary = main.save.data.settings
	_key_row(v, "Hop", "hop")
	_key_row(v, "Scoot", "scoot")
	_key_row(v, "Gust", "gust")
	_key_row(v, "Letter", "letter")
	_key_row(v, "Pause", "pause")
	_row(v, "Reset to default", func():
		_listen = ""
		Bindings.reset(st)
		_settings_changed())
	_gap(v, 6)
	_help = _small(v, "Pick an action, then press a key or a controller button. Esc cancels. Esc, Enter and Backspace can't be used.", 22, Color(1.0, 0.92, 0.80, 0.85))
	_gap(v, 6)
	_item(v, "Back", func():
		_listen = ""
		_open_page("controls"), 34)
	_refocus_or_first(v)

func _listen_done() -> void:
	_listen = ""
	main.save.save()
	_open_page("keys", false)

## Your save (0.8.47): a save code moves progress to another device by hand.
var _save_msg := ""
var _save_edit: LineEdit

func _page_save(animate := true) -> void:
	var v := _column(0.14, animate)
	_heading(v, "Your save")
	_small(v, "Your progress is kept on this device. To move it to another one, copy the save code here and paste it there.", 24, Color(1, 1, 1, 0.75))
	_gap(v, 6)
	_row(v, "Copy save code", func():
		DisplayServer.clipboard_set(main.save.export_code())
		_save_msg = "Save code copied. Keep it private, it is your whole save."
		_focus_text = "Copy save code"
		_open_page("save", false))
	_row(v, "Paste save code", _paste_save)
	_save_edit = null
	if OS.has_feature("web"):   # a browser may not let the game read the clipboard: type or paste here
		_save_edit = LineEdit.new()
		_save_edit.placeholder_text = "or paste the code here"
		_save_edit.custom_minimum_size = Vector2(0, 52)
		v.add_child(_save_edit)
	if _save_msg != "":
		_small(v, _save_msg, 24, Color(0.65, 1.0, 0.85))
	_help_area(v)
	_gap(v, 6)
	_item(v, "Back", func():
		_save_msg = ""
		show_settings(), 34)
	_refocus_or_first(v)

func _paste_save() -> void:
	var code := DisplayServer.clipboard_get()
	if is_instance_valid(_save_edit) and _save_edit.text.strip_edges() != "":
		code = _save_edit.text
	var r: Dictionary = SaveData.read_code(code)
	if not r.ok:
		_save_msg = r.error
		_focus_text = "Paste save code"
		_open_page("save", false)
		return
	_confirm_restore(code, r.data)

func _confirm_restore(code: String, d: Dictionary) -> void:
	var v := _column(0.26)
	_heading(v, "Restore this save?", 52)
	_small(v, "The code holds:", 26, Color(1, 1, 1, 0.75))
	_small(v, SaveData.summary(d), 30, Color(1.0, 0.86, 0.5))
	_small(v, "It replaces the progress on this device. Your current save is kept aside as a backup first.", 24, Color(1, 1, 1, 0.75))
	_gap(v, 16)
	_item(v, "Yes, restore", func():
		var err: String = main.save.import_code(code)
		if err == "":
			main.after_save_restored()
			_save_msg = "Save restored."
		else:
			_save_msg = err
		_open_page("save"), 40)
	var no := _item(v, "No, keep mine", func(): _open_page("save"), 40)
	no.grab_focus.call_deferred()

func _page_access(animate := true) -> void:
	var v := _column(0.16, animate)
	_heading(v, "Accessibility")
	_toggle_row(v, "Kind Mode", "kind_mode")
	_toggle_row(v, "Hover assist over gaps", "assist_hover")
	_toggle_row(v, "Relaxed speed (82%)", "slow_speed")
	_toggle_row(v, "Reduced motion", "reduced_motion")
	_toggle_row(v, "Camera shake", "shake")
	_cycle_row(v, "Text size", "text_size", Access.TEXT_VALUES, ["Normal", "Large", "Larger"])
	_toggle_row(v, "High contrast", "high_contrast")
	_cycle_row(v, "Play-time reminder", "play_reminder", [0, 15, 20, 30, 45, 60], ["Off", "15 min", "20 min", "30 min", "45 min", "60 min"])
	_help_area(v)
	_gap(v, 6)
	_item(v, "Back", show_settings, 34)
	_refocus_or_first(v)

const PRESETS := ["auto", "low", "medium", "high", "extreme"]

func _page_graphics(animate := true) -> void:
	var v := _column(0.06, animate)
	_heading(v, "Graphics", 56)
	var st: Dictionary = main.save.data.settings
	var cur: String = st.get("graphics", "auto")
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 0)
	v.add_child(preset_row)
	for p in PRESETS:
		var b := _item(preset_row, p.capitalize(), func():
			st.graphics = p
			st.custom = false
			_after_graphics_change(), 28)
		b.selected = p == cur and not st.get("custom", false)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.get_theme_stylebox("normal").content_margin_left = 30
		b.focus_entered.connect(func(): _show_help(p.capitalize()); _preview_pic(p))
	_preset_panel()
	_toggle_row(v, "Custom", "custom", 28)
	if st.get("custom", false):
		_cycle_row(v, "Scenery detail", "gx_detail", [0, 1, 2], ["Low", "Medium", "High"], 26)
		_toggle_row(v, "Glow", "gx_glow", 26)
		_toggle_row(v, "Light rays", "gx_rays", 26)
		_toggle_row(v, "Floating lights", "gx_lights", 26)
		_cycle_row(v, "Effects", "gx_effects", [0, 1, 2], ["Few", "Normal", "Lots"], 26)
		if OS.has_feature("mobile"):
			_cycle_row(v, "Resolution", "gx_res", [0, 1], ["Full", "1080p"], 26)
		_cycle_row(v, "Frame-rate cap", "gx_fps", [-1, 30, 60, 90, 120, 0], ["Smooth", "30", "60", "90", "120", "None"], 26)
	if not OS.has_feature("mobile"):
		var fs_on: bool = main.is_fullscreen()
		var fb := _row(v, "Fullscreen", func():
			main.set_fullscreen(not main.is_fullscreen())
			_settings_changed(), 26)
		fb.status = "On" if fs_on else "Off"
		fb.status_col = Color(0.55, 1.0, 0.85, 0.95) if fs_on else Color(1, 1, 1, 0.5)
	_cycle_row(v, "Time of day", "time_of_day", ["classic", "auto", "day", "evening"], ["Classic", "Auto", "Day", "Evening"], 26)
	_cycle_row(v, "Performance overlay", "show_fps", [0, 1, 2], ["Off", "Simple", "Detailed"], 26)
	_row(v, "Performance stats", func(): _open_page("perf"), 26)
	_row(v, "Run benchmark", main.start_quick_benchmark, 26)
	_help_area(v)
	_item(v, "Back", show_settings, 30)
	_preview_pic(cur)
	_refocus_or_first(v)

## 0.8.34 (owner: the preview was too small): a big panel on the left, where
## Kavi usually stands, with the focused preset by day and in the evening, so
## glow, light and particles are easy to compare.
func _preset_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "PresetPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.04
	panel.anchor_right = 0.55
	panel.anchor_top = 0.07
	panel.anchor_bottom = 0.93
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.09, 0.88)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	panel.add_theme_stylebox_override("panel", sb)
	_box.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title := _small(col, "", 30, Color(1.0, 0.92, 0.78))
	title.name = "PresetTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 0.8.46: on the portrait handheld the panel sits under the settings, with
	# day and evening side by side
	var tall: bool = main.ui_scale() > 1.0
	var row: Container = col
	if tall:
		panel.anchor_left = 0.04
		panel.anchor_right = 0.96
		panel.anchor_top = 0.75
		panel.anchor_bottom = 0.995
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(row)
	for tod in ["day", "evening"]:
		var cell: Container = row
		if tall:
			cell = VBoxContainer.new()
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(cell)
		var lab := _small(cell, "By day" if tod == "day" else "In the evening", 22, Color(1, 1, 1, 0.7))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var pic := TextureRect.new()
		pic.name = "Pic_" + tod
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(pic)

func _preview_pic(p: String) -> void:
	if not is_instance_valid(_box):
		return
	var q := "high" if p == "auto" else p
	var title: Label = _box.find_child("PresetTitle", true, false)
	if title != null:
		title.text = "Auto (picks for your device)" if p == "auto" else p.capitalize()
	for tod in ["day", "evening"]:
		var pic: TextureRect = _box.find_child("Pic_" + tod, true, false)
		if pic == null:
			continue
		var path := "res://assets/ui/preset_%s_%s.jpg" % [q, tod]
		if not ResourceLoader.exists(path):
			path = "res://assets/ui/preset_%s.jpg" % q
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if pic.texture != tex:
			pic.texture = tex
			# a quick fade so switching presets feels smooth
			pic.modulate.a = 0.3
			create_tween().tween_property(pic, "modulate:a", 1.0, 0.18)

func _after_graphics_change() -> void:
	var f := get_viewport().gui_get_focus_owner()
	_focus_text = f.text if f is Button else ""
	main.save.save()
	main._apply_settings()
	_page_graphics(false)

func _page_perf(animate := true) -> void:
	var v := _column(0.10, animate)
	_heading(v, "Performance", 56)
	var r: Dictionary = main.perf_summary()
	_small(v, "Since the game started (%s):" % r.time, 26, Color(1.0, 0.92, 0.78))
	_small(v, "Average  %s fps     1%% low  %s fps     0.1%% low  %s fps" % [r.avg, r.low1, r.low01], 30, Color(1, 1, 1, 0.95))
	_small(v, "Last 10 s:  %s fps average,  %s fps 1%% low" % [r.recent_avg, r.recent_low1], 26, Color(1, 1, 1, 0.8))
	var details := _item(v, "More details", func(): _perf_more = not _perf_more; _page_perf(false), 26)
	details.status = "Shown" if _perf_more else ""
	if _perf_more:
		for line in r.details:
			_small(v, line, 22, Color(0.85, 0.9, 1.0, 0.8))
	_gap(v, 8)
	_item(v, "Back", func(): _open_page("graphics"), 30)
	_refocus_or_first(v)

var _perf_more := false

func _refocus_or_first(v: Container) -> void:
	if _focus_text != "":
		for n in v.find_children("*", "Button", true, false):
			if n.text == _focus_text:
				n.grab_focus.call_deferred()
				_focus_text = ""
				return
	var bs := v.find_children("*", "Button", true, false)
	if bs.size() > 0:
		bs[0].grab_focus.call_deferred()
	_focus_text = ""

func _toggle_row(v: Container, text: String, key: String, size := 32) -> void:
	var st: Dictionary = main.save.data.settings
	var b := _row(v, text, func():
		st[key] = not st.get(key, false)
		_settings_changed(), size)
	var on: bool = st.get(key, false)
	b.status = "On" if on else "Off"
	b.status_col = Color(0.55, 1.0, 0.85, 0.95) if on else Color(1, 1, 1, 0.5)

static func _same(a, b) -> bool:
	if a is String or b is String:
		return str(a) == str(b)
	return absf(float(a) - float(b)) < 0.01

func _cycle_row(v: Container, text: String, key: String, vals: Array, names: Array = [], size := 32) -> void:
	var st: Dictionary = main.save.data.settings
	var b := _row(v, text, func():
		var i := 0
		for k in vals.size():
			if _same(vals[k], st.get(key, vals[0])):
				i = k
		st[key] = vals[(i + 1) % vals.size()]
		_settings_changed(), size)
	var cur_i := 0
	for k in vals.size():
		if _same(vals[k], st.get(key, vals[0])):
			cur_i = k
	b.status = str(names[cur_i]) if names.size() > 0 else "%d%%" % int(float(vals[cur_i]) * 100.0)

func _settings_changed() -> void:
	var f := get_viewport().gui_get_focus_owner()
	_focus_text = f.text if f is Button else ""
	main.save.save()
	main._apply_settings()
	_apply_access()
	if _page == "main":
		show_settings(false)
	else:
		_open_page(_page, false)

## F11 / Alt+Enter while that settings page is open: show the new state.
func refresh_settings_page(page: String) -> void:
	if _page == page and is_instance_valid(_help) and _help.is_inside_tree():
		_open_page(page, false)

## After an in-place rebuild, put focus back on the item that was pressed.
func _refocus(v: Container) -> void:
	for c in v.get_children():
		if c is Button and c.text == _focus_text:
			c.grab_focus.call_deferred()
			return

func _toggle(v: Container, text: String, key: String) -> void:
	var st: Dictionary = main.save.data.settings
	var b := _item(v, text, func():
		st[key] = not st[key]
		_settings_changed(), 32)
	b.status = "On" if st[key] else "Off"
	b.status_col = Color(0.55, 1.0, 0.85, 0.95) if st[key] else Color(1, 1, 1, 0.5)

func _cycle(v: Container, text: String, key: String, vals: Array) -> void:
	var st: Dictionary = main.save.data.settings
	var b := _item(v, text, func():
		var i = 0
		for k in vals.size():
			if absf(vals[k] - st[key]) < 0.01:
				i = k
		st[key] = vals[(i + 1) % vals.size()]
		_settings_changed(), 32)
	b.status = "%d%%" % int(st[key] * 100.0)

func _heading(v: Container, text: String, size := 64, col := Color(1, 0.96, 0.9)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", _ts(size))
	l.add_theme_color_override("font_color", col)
	_shadow(l)
	v.add_child(l)
	return l

## Centred in-world column over a soft dim (pause, results, story screens).
## side (0.8.46, owner: match the premium menus): results, pause and the
## end-of-chapter cards sit in the right-hand column like the title and the
## settings, over a soft shade from the right edge, with Kavi in view on the
## left. Tall (handheld) screens keep the centred layout.
func _center(width := 640.0, dim := 0.55, side := false) -> VBoxContainer:
	_clear()
	_opened_ms = Time.get_ticks_msec()
	_auto_wire.call_deferred()
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side = side and not is_tall()
	var bg := ColorRect.new()
	# centred menus (missions, messages): the whole screen evenly darker, no
	# shape behind the text (owner 0.8.46: "just darken the whole screen")
	bg.color = Color(0.01, 0.02, 0.05, (dim * 0.4 if side else maxf(dim, 0.5) * 1.15) + (0.3 if _hc() else 0.0))
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	c.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 0.8.45 (review): never straight on the busy scene. 0.8.46 (owner: "this
	# card doesn't match the rest of the premium menus"): no boxed card any
	# more; a soft, feathered shade with no edge, so results, missions and
	# pause float over the world like the title and settings do
	var pc := PanelContainer.new()
	var sb := StyleBoxEmpty.new()
	sb.set_content_margin_all(40)
	pc.add_theme_stylebox_override("panel", sb)
	if side:
		var ss := _SideShade.new()
		ss.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ss)
		ss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.anchor_left = 0.765 if side else 0.5
	pc.anchor_right = 0.765 if side else 0.5
	pc.anchor_top = 0.5
	pc.anchor_bottom = 0.5
	pc.offset_left = -width * 0.5 - 40
	pc.offset_right = width * 0.5 + 40
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size = Vector2(width, 0)
	pc.add_child(v)
	_box = c
	_appear(c)
	_fit_height(v)
	return v

func show_pause() -> void:
	var v := _center(560, 0.8, true)
	_heading(v, "Paused", 80)
	_gap(v, 10)
	var r := _item(v, "Resume", main.resume, 46)
	_item(v, "Restart", main.menu_retry, 40)
	_item(v, "Main menu", main.go_title, 40)
	r.grab_focus.call_deferred()

func show_results(r: Dictionary) -> void:
	var v := _center(720, 0.55, true)
	_heading(v, "NEW BEST!" if r.new_best else "Run complete", 80, Color(1.0, 0.85, 0.45) if r.new_best else Color(1, 0.96, 0.9))
	var sc_l := _heading(v, "Score  0", 54)
	_count_up(sc_l, int(r.score), bool(r.new_best))
	# 0.8.45 (review "a flat results screen"): the run's numbers as a row of
	# tiles (big number, small label) instead of one long line
	_stat_tiles(v, [[str(int(r.dist)) + " m", "distance", Color(1, 0.97, 0.9)],
		[str(int(r.perfects)), "perfect moves", Color(0.65, 1.0, 0.85)],
		["x%d" % int(r.tier), "best Tailwind", Color(0.65, 0.95, 1.0)],
		[str(int(r.best)), "best score", Color(1.0, 0.85, 0.45) if r.new_best else Color(1, 1, 1, 0.85)]])
	_gap(v, 6)
	_small(v, "Collected:  +%d Stamps    +%d Sparks" % [r.get("banked", r.stamps), r.sparks], 30, Color(1.0, 0.86, 0.5))
	_small(v, "Spend them in the Garage. Sparks come from Tailwind x4 and every 10 perfect moves.", 22, Color(1, 1, 1, 0.55))
	if not r.new_best and int(r.best) > 0 and int(r.score) >= int(r.best) * 0.8:
		_small(v, "So close! Only %d points from your best." % (int(r.best) - int(r.score)), 28, Color(0.65, 1.0, 0.85))
	# 0.8.45: where the missions stand after this run
	if main.missions != null:
		for m in main.missions.data().active:
			_small(v, "◆  %s   %d / %d" % [tr(Missions.text(m)), mini(int(m.p), int(m.n)), int(m.n)], 22, Color(1, 1, 1, 0.7))
	_gap(v, 14)
	var b := _item(v, "Run again", main.menu_retry, 48)
	# 0.8.44.2: the one ad slot, between runs and only if the player wants it.
	# "Run again" keeps the focus, so a quick restart never meets an ad.
	if main.ads.can_show() and not OS.has_feature("portal") and int(r.stamps) > 0 and not r.get("doubled", false):
		_item(v, "Double my Stamps (+%d) with a short ad" % int(r.stamps), main.watch_ad_double, 28)
	var pic_ref := []
	pic_ref.append(_item(v, "Save picture", func(): _save_picture(v, pic_ref[0]), 34))
	_pic_note = _small(v, "", 20, Color(0.65, 1.0, 0.85))
	_pic_note.visible = false
	_item(v, "Main menu", main.go_title, 40)
	b.grab_focus.call_deferred()

## Results > Save picture (0.8.47): the picture goes to the Pictures folder
## (or downloads in a browser). It never leaves this device.
var _pic_note: Label
var _pic_busy := false

func _save_picture(v: Container, b: MenuItem) -> void:
	if _pic_busy:
		return
	_pic_busy = true
	b.status = "Saving..."
	b.queue_redraw()
	var where: String = await main.save_picture()
	_pic_busy = false
	if not is_instance_valid(b):
		return
	b.status = "Saved" if where != "" else "Could not save"
	b.status_col = Color(0.55, 1.0, 0.85, 0.95) if where != "" else Color(1.0, 0.75, 0.55, 0.95)
	b.queue_redraw()
	if is_instance_valid(_pic_note):
		_pic_note.visible = where != ""
		if where != "":
			_pic_note.text = ("Downloaded: %s" if OS.has_feature("web") else "Saved to: %s") % where

func _stat_tiles(v: Container, tiles: Array) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	v.add_child(row)
	for t in tiles:
		var tile := VBoxContainer.new()
		tile.add_theme_constant_override("separation", -4)
		row.add_child(tile)
		var n := _small(tile, t[0], 42, t[2])
		var l := _small(tile, t[1], 20, Color(1, 1, 1, 0.6))
		for x in [n, l]:
			x.custom_minimum_size.x = 0
			x.autowrap_mode = TextServer.AUTOWRAP_OFF
			x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fit_width(row)

## 0.8.46 languages: a row of items that would run past the right edge of
## the screen (a long translation) shrinks to fit, from its left edge.
## 0.8.47: with a bigger text size a long page could run off the bottom of the
## screen; it shrinks (from its top edge) just enough to fit.
func _fit_height(c: Control) -> void:
	if main == null or Access.text_k(main.save.data.settings) <= 1.0:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var gs: float = c.get_global_transform().get_scale().y
	var need: float = c.get_combined_minimum_size().y * gs
	var room: float = get_viewport_rect().size.y * 0.97 - c.global_position.y
	if need > room and room > 200.0:
		c.pivot_offset = Vector2.ZERO
		c.scale = Vector2.ONE * maxf(room / need, 0.6)

func _fit_width(c: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var gs: float = c.get_global_transform().get_scale().x
	var w: float = c.get_combined_minimum_size().x * gs
	var room: float = get_viewport_rect().size.x - c.global_position.x - 30.0
	if w > room and room > 80.0:
		c.scale = Vector2.ONE * (room / w)

func show_story_over(ch: int) -> void:
	var v := _center(720, 0.55, true)
	_heading(v, "Out of hearts", 76, Color(1.0, 0.65, 0.75))
	_small(v, "Kavi needs a rest. Your progress is saved: next time you start at chapter %d." % (ch + 1), 30, Color(1, 1, 1, 0.85))
	_gap(v, 14)
	var b := _item(v, "Back to home", main.go_title, 46)
	b.grab_focus.call_deferred()

func show_tutorial_done() -> void:
	var v := _center(720, 0.45, true)
	_heading(v, "Nice moves, courier!", 70, Color(0.75, 1.0, 0.95))
	_small(v, "Perfect timing builds TAILWIND (x2, x3, x4): more points and a brighter trail. A mistake only drops one tier.", 28, Color(1, 1, 1, 0.85))
	_gap(v, 14)
	var b := _item(v, "Start the story", main.menu_story, 48)
	_item(v, "Main menu", main.go_title, 40)
	b.grab_focus.call_deferred()

## The tutorial from the menu asks first instead of jumping straight in.
func confirm_tutorial() -> void:
	main.menu_dim = true
	var v := _column(0.34)
	_heading(v, "Replay the tutorial?", 56)
	_small(v, "A short practice run (about a minute) that shows every move again. Your story progress and Garage stay as they are.", 26, Color(1, 1, 1, 0.75))
	_gap(v, 16)
	var yes := _item(v, "Yes, start the tutorial", main.menu_tutorial, 40)
	var no := _item(v, "No, back to the menu", show_title, 40)
	no.grab_focus.call_deferred()

## 0.8.44.2: shown once after an update (main._maybe_whats_new).
func show_whats_new() -> void:
	main.menu_dim = true
	var v := _column(0.22)
	_heading(v, "New in KAVI %s" % main.version_public(), 54)
	for line in [
		"Relays and towers: Kavi stops to fix the signal network. Restore power, plug in cables, set the address. No timer, no rush.",
		"Endless: every tower you fix opens a new Zone with a bigger Signal score bonus.",
		"Endless gets harder sooner, and adapts: play flawless and the wind picks up.",
		"Play-time reminder: Settings › Accessibility can nudge you after 15, 30 or 60 minutes.",
	]:
		_small(v, "•  " + line, 26, Color(1, 1, 1, 0.8))
	_gap(v, 14)
	var go := _item(v, "Got it, let's run", show_title, 40)
	_item(v, "Try the new tutorial", main.menu_tutorial, 32)
	go.grab_focus.call_deferred()

func confirm_quit() -> void:
	main.menu_dim = true
	var v := _column(0.38)
	_heading(v, "Leave the game?", 56)
	_small(v, "Your stamps, sparks and story progress are saved.", 26, Color(1, 1, 1, 0.75))
	_gap(v, 16)
	_item(v, "Yes, quit", main.quit_game, 40)
	var no := _item(v, "No, keep playing", show_title, 40)
	no.grab_focus.call_deferred()

func show_tutorial_skip() -> void:
	_corner_button("Skip tutorial  >", main.skip_tutorial, 28)

func _corner_button(text: String, cb: Callable, size: int) -> void:
	_clear()
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", _ts(size))
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = -420
	b.offset_right = -120
	b.offset_top = 130
	b.offset_bottom = 196
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	c.add_child(b)
	_box = c

func show_skip() -> void:
	_clear()
	var c = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var b = Button.new()
	b.text = "Skip  >"
	b.add_theme_font_size_override("font_size", _ts(30))
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0
	b.offset_left = -360
	b.offset_right = -190
	b.offset_top = 130
	b.offset_bottom = 200
	b.pressed.connect(main.skip_recovery)
	c.add_child(b)
	_box = c

## Route choice after a breather (0.8.12): a visible countdown that gets more
## intense (orange, then red, pulsing ticks, shaking bar). In the last seconds
## the gentle route turns into a big "EASY ROUTE: tap anywhere" option.
var junction_wild: MenuItem
var junction_scenic: MenuItem
var junction_scenic_sub: Label

class JunctionTimer extends Control:
	var main: Node

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var total: float = main.JUNCTION_TIME
		var rem: float = clampf(total - main.junction_t, 0.0, total)
		var k: float = rem / total
		var urgent: float = clampf((3.5 - rem) / 3.5, 0.0, 1.0)
		var col: Color = Color(1.0, 0.97, 0.9).lerp(Color(1.0, 0.62, 0.25), clampf(urgent * 2.0, 0.0, 1.0)).lerp(Color(1.0, 0.25, 0.22), clampf(urgent * 2.0 - 1.0, 0.0, 1.0))
		var frac: float = fmod(rem, 1.0)
		var pop: float = exp(-(1.0 - frac) * 7.0) * urgent
		var t: float = Time.get_ticks_msec() * 0.001
		var shake := Vector2(sin(t * 47.0), cos(t * 41.0)) * 4.0 * urgent * urgent
		var w := size.x
		var cx := w * 0.5
		# big seconds number
		var f := get_theme_default_font()
		if main.font != null:
			f = main.font
		# fixed font size, popped by scaling (no new glyph sizes mid-run)
		var fs := 84
		var sc := 1.0 + 0.35 * pop
		var num := str(int(ceil(rem)))
		var nw := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(Vector2(cx, 74.0 - fs * 0.3) + shake, 0.0, Vector2(sc, sc))
		var np := Vector2(-nw * 0.5, fs * 0.42)
		draw_string_outline(f, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.01, 0.02, 0.05, 0.8))
		draw_string(f, np, num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# draining bar
		var bw := w * 0.8
		var by := 104.0
		var r := Rect2(Vector2(cx - bw * 0.5, by) + shake, Vector2(bw, 14))
		draw_rect(r, Color(0.01, 0.02, 0.05, 0.65))
		var fr := Rect2(r.position + Vector2(2, 2), Vector2((bw - 4) * k, 10))
		draw_rect(fr, col)
		if urgent > 0.0:
			draw_rect(fr.grow(3.0 + 6.0 * pop), Color(col, 0.25 * urgent), false, 3.0)

func show_junction(story: bool) -> void:
	var v := _center(900, 0.5)
	# sit right of Kavi so the words never cover him
	v.anchor_left = 0.64
	v.anchor_right = 0.64
	_heading(v, "A fork in the road", 60)
	var tm := JunctionTimer.new()
	tm.main = main
	tm.custom_minimum_size = Vector2(0, 130)
	tm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tm)
	_gap(v, 6)
	junction_wild = _item(v, "Wild route  (Up)", main.choose_route.bind("wild"), 46)
	junction_wild.accent = Color(1.0, 0.6, 0.4)
	junction_wild.fill = Color(1.0, 0.78, 0.62)
	_small(v, "shorter and faster to Lia, but much harder" if story else "harder, faster, score x1.5", 26, Color(1.0, 0.75, 0.6, 0.8))
	_gap(v, 12)
	junction_scenic = _item(v, "Scenic route  (Down)", main.choose_route.bind("scenic"), 46)
	junction_scenic.accent = Color(0.5, 1.0, 0.8)
	junction_scenic.fill = Color(0.72, 1.0, 0.86)
	junction_scenic_sub = _small(v, "longer and gentler, with more kind strangers" if story else "calmer stretch, steady score", 26, Color(0.6, 1.0, 0.8, 0.8))
	if main.junction_easy:
		junction_go_easy(false)

## Last seconds: the gentle route becomes the easy, glowing default.
func junction_go_easy(animate := true) -> void:
	if not is_instance_valid(junction_scenic):
		return
	junction_scenic.text = "EASY ROUTE: tap anywhere!"
	junction_scenic.selected = true
	junction_scenic.add_theme_font_size_override("font_size", _ts(56))
	junction_scenic_sub.text = "no rush, the calm road is fine too"
	junction_scenic.grab_focus()
	if is_instance_valid(junction_wild):
		junction_wild.modulate.a = 0.45
	if animate:
		junction_scenic.pivot_offset = Vector2(0, 30)
		var tw := junction_scenic.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		junction_scenic.modulate = Color(1.6, 1.6, 1.6)
		tw.tween_property(junction_scenic, "modulate", Color.WHITE, 0.5)
	var glow := junction_scenic.create_tween().set_loops()
	glow.tween_property(junction_scenic_sub, "modulate:a", 0.45, 0.35)
	glow.tween_property(junction_scenic_sub, "modulate:a", 1.0, 0.35)

func show_finale_end() -> void:
	var v := _center(760, 0.25)
	_gap(v, 300)
	_heading(v, "Kavi found Lia.", 56, Color(1, 0.9, 0.95))
	_small(v, "The Endless Road is waiting.", 28, Color(1, 1, 1, 0.8))
	_gap(v, 10)
	var b := _item(v, "Endless Road", main.menu_endless, 44)
	_item(v, "Main menu", main.go_title, 38)
	b.grab_focus.call_deferred()

func show_ad_placeholder() -> void:
	var v := _center(800)
	_heading(v, "Ad placeholder", 56)
	_small(v, "No ad network is connected yet (pending the legal and Families Policy review). The reward is granted for testing.", 26, Color(1, 1, 1, 0.75))


## About (0.8.24, owner): version, where to get updates, and who made it.
const LINK_PLAY := "https://badcool-interactive.github.io/KAVI-Letters-To-Lia/"
const LINK_DOWNLOADS := "https://github.com/Badcool-Interactive/KAVI-Letters-To-Lia/releases/latest"
const LINK_SOURCE := "https://github.com/Badcool-Interactive/KAVI-Letters-To-Lia"

var _about_update_status: Label
var _about_update_action: MenuItem

func _update_about_status() -> void:
	if not is_instance_valid(_about_update_status) or not is_instance_valid(_box) or not _box.is_ancestor_of(_about_update_status):
		return
	var updates = main.updates
	_about_update_status.text = updates.message
	_about_update_status.visible = updates.message != ""
	_about_update_status.modulate = Color(1.0, 0.75, 0.86) if updates.phase == "current" else Color.WHITE
	var action: String = updates.action_text()
	if _about_update_action.visible != (action != ""):
		_about_update_action.visible = action != ""
		_auto_wire.call_deferred()
	_about_update_action.text = action

## About (0.8.31 redesign, owner): a small credits card. The game, the studio
## and the maker stand out; version and engine on one quiet line; then links.
func show_about() -> void:
	main.garage_open = false
	main.menu_dim = true
	var v := _column(0.08)
	_heading(v, "About", 56)
	_heading(v, "KAVI: Letters to Lia", 44, Color(1.0, 0.93, 0.80))
	_small(v, "A little courier robot carrying letters across Europe to his friend Lia.", 24, Color(1, 1, 1, 0.75))
	_gap(v, 10)
	_small(v, "CREATED BY", 20, Color(1.0, 0.82, 0.55, 0.85))
	_heading(v, "Singh Baljeet", 52, Color(1.0, 0.98, 0.94))
	_small(v, "BADCOOL INTERACTIVE", 24, Color(0.80, 0.83, 0.90))
	_gap(v, 10)
	var godot_v: String = Engine.get_version_info().string.get_slice("-", 0)
	_small(v, "Version %s   ·   Made with Godot Engine %s" % [str(ProjectSettings.get_setting("application/config/version", "?")), godot_v], 22, Color(1, 1, 1, 0.6))
	_gap(v, 8)
	# 0.8.40: game portals (CrazyGames) forbid outside links and updates are
	# theirs to handle; on our own website "Play online" is where you are.
	var portal := OS.has_feature("portal") or OS.has_feature("store")   # store builds: the store updates the game
	var first: Control = null
	if not portal:
		first = _item(v, "Check for updates", main.updates.check, 30)
		_about_update_status = _small(v, "", 24, Color(1, 1, 1, 0.88))
		_about_update_action = _item(v, "", main.updates.apply, 30)
		_update_about_status()
		var links := HBoxContainer.new()
		links.add_theme_constant_override("separation", 12)
		v.add_child(links)
		if not OS.has_feature("web"):
			_item(links, "Play online", func(): OS.shell_open(LINK_PLAY), 26)
		_item(links, "Downloads", func(): OS.shell_open(LINK_DOWNLOADS), 26)
		_item(links, "Source code", func(): OS.shell_open(LINK_SOURCE), 26)
		_gap(v, 8)
	var back := _item(v, "Back", show_settings, 32)
	(first if first != null else back).grab_focus.call_deferred()

# ------------------------------------------------------------------ missions + stamp book (0.8.45)
const Missions = preload("res://scripts/missions.gd")

## A thin progress bar.
class Bar extends Control:
	var k := 0.0
	var col := Color(1.0, 0.85, 0.45)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(1, 1, 1, 0.14))
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), col)

## The Stamp Book: one row per country, six stamps each, drawn like real
## postage stamps (serrated edge, the country's colours, a small picture).
class StampBook extends Control:
	var book: Array = []
	var font: Font
	const NAMES := ["Greece", "Bulgaria", "The Danube", "Romania"]
	func _draw() -> void:
		var sw := 92.0
		var sh := 70.0
		var gap := 18.0
		var x0 := 190.0
		for pg in 4:
			var b: Dictionary = Art.biome(pg)
			var y := pg * (sh + 22.0) + 6.0
			if font:
				draw_string(font, Vector2(0, y + sh * 0.62), tr(NAMES[pg]), HORIZONTAL_ALIGNMENT_LEFT, 180, 26, Color(1, 0.96, 0.9, 0.9))
			for j in 6:
				var r := Rect2(x0 + j * (sw + gap), y, sw, sh)
				var have: bool = int(book[pg * 6 + j]) == 1 if pg * 6 + j < book.size() else false
				if not have:
					# an empty spot: a faint dashed outline
					for e in 12:
						var u := float(e) / 12.0
						draw_line(r.position + Vector2(r.size.x * u, 0), r.position + Vector2(r.size.x * (u + 0.04), 0), Color(1, 1, 1, 0.25), 2.0)
						draw_line(r.position + Vector2(r.size.x * u, r.size.y), r.position + Vector2(r.size.x * (u + 0.04), r.size.y), Color(1, 1, 1, 0.25), 2.0)
					draw_line(r.position, r.position + Vector2(0, r.size.y), Color(1, 1, 1, 0.18), 2.0)
					draw_line(r.end - Vector2(0, r.size.y), r.end, Color(1, 1, 1, 0.18), 2.0)
					continue
				_stamp(r, b, pg * 6 + j)
	func _stamp(r: Rect2, b: Dictionary, idx: int) -> void:
		var paper := Color(1.0, 0.97, 0.90)
		draw_rect(r, paper)
		# the serrated edge: notches punched along every side
		var bg := Color(0.06, 0.07, 0.11)
		for e in 9:
			var u := (float(e) + 0.5) / 9.0
			draw_circle(r.position + Vector2(r.size.x * u, 0), 3.4, bg)
			draw_circle(r.position + Vector2(r.size.x * u, r.size.y), 3.4, bg)
		for e in 7:
			var u := (float(e) + 0.5) / 7.0
			draw_circle(r.position + Vector2(0, r.size.y * u), 3.4, bg)
			draw_circle(r.position + Vector2(r.size.x, r.size.y * u), 3.4, bg)
		var inner := r.grow(-8.0)
		var sky: Array = b.sky
		draw_rect(inner, sky[1])
		draw_rect(Rect2(inner.position + Vector2(0, inner.size.y * 0.55), Vector2(inner.size.x, inner.size.y * 0.45)), b.layers[1])
		var c := inner.get_center()
		var acc: Color = b.accent
		var sun: Color = b.sun
		match idx % 6:
			0: draw_circle(c + Vector2(0, -4), 12.0, sun)                                           # sun
			1: draw_colored_polygon(PackedVector2Array([c + Vector2(-22, 14), c + Vector2(0, -16), c + Vector2(22, 14)]), b.layers[0].lightened(0.2))   # mountain
			2:                                                                                         # waves
				for w in 3:
					draw_arc(c + Vector2(-14 + w * 14, 4), 7.0, PI, TAU, 8, acc, 2.5)
			3:                                                                                         # tree
				draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 10), c + Vector2(0, -16), c + Vector2(12, 10)]), b.layers[2].lightened(0.25))
				draw_rect(Rect2(c + Vector2(-2, 10), Vector2(4, 6)), b.layers[2])
			4:                                                                                         # a letter
				var env := Rect2(c + Vector2(-16, -10), Vector2(32, 20))
				draw_rect(env, paper)
				draw_polyline(PackedVector2Array([env.position, c + Vector2(0, 2), env.position + Vector2(env.size.x, 0)]), Color(0.8, 0.3, 0.4), 2.0)
			5:                                                                                         # a star
				var pts := PackedVector2Array()
				for q in 10:
					var a := -PI / 2 + q * PI / 5
					pts.append(c + Vector2(cos(a), sin(a)) * (14.0 if q % 2 == 0 else 6.0))
				draw_colored_polygon(pts, sun)
		# a postmark across one corner
		draw_arc(r.position + Vector2(r.size.x * 0.82, r.size.y * 0.26), 13.0, 0.0, TAU, 20, Color(0.2, 0.2, 0.3, 0.45), 1.5)

func show_missions() -> void:
	main.garage_open = false
	main.menu_dim = true
	var ms = main.missions
	var v := _center(1080)
	_heading(v, "Missions", 56)
	_small(v, "Finish a mission to earn Stamps and a stamp for your book. A new one takes its place.", 22, Color(1, 1, 1, 0.65))
	_gap(v, 6)
	for m in ms.data().active:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		v.add_child(row)
		var l := _small(row, Missions.text(m), 28, Color(1, 0.97, 0.92))
		l.custom_minimum_size.x = 600
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		var pr := _small(row, "%d / %d" % [mini(int(m.p), int(m.n)), int(m.n)], 26, Color(0.65, 1.0, 0.85))
		pr.custom_minimum_size.x = 150
		pr.autowrap_mode = TextServer.AUTOWRAP_OFF
		var rw := _small(row, "+%d Stamps" % Missions.reward(m), 24, Color(1.0, 0.85, 0.45))
		rw.autowrap_mode = TextServer.AUTOWRAP_OFF
		var bar := Bar.new()
		bar.k = float(m.p) / maxf(float(m.n), 1.0)
		bar.custom_minimum_size = Vector2(980, 6)
		v.add_child(bar)
		# a per-run mission says so, unless its name already does
		if Missions.per_run(m) and not ("one run" in Missions.text(m)):
			_small(v, "in one run", 18, Color(1, 1, 1, 0.45))
		_gap(v, 4)
	_gap(v, 10)
	_heading(v, "Stamp Book   %d / %d" % [ms.stamps_total(), Missions.PAGE * Missions.PAGES], 40, Color(1.0, 0.93, 0.80))
	_small(v, "Each finished mission sticks a stamp on the page of the country you were in. A full page: +%d Sparks." % Missions.PAGE_SPARKS, 20, Color(1, 1, 1, 0.6))
	var bk := StampBook.new()
	bk.book = ms.data().book
	bk.font = font_body
	bk.custom_minimum_size = Vector2(980, 4 * 92 + 10)
	v.add_child(bk)
	_gap(v, 8)
	var back := _item(v, "Back", show_title, 36)
	back.grab_focus.call_deferred()

## Results score counts up with soft ticks, then lands with a chime (0.8.29).
func _count_up(l: Label, target: int, best: bool) -> void:
	var dur := clampf(0.4 + target / 8000.0, 0.6, 1.4)
	var t0 := Time.get_ticks_msec()
	var last_tick := -1
	while is_instance_valid(l):
		var k := clampf((Time.get_ticks_msec() - t0) / 1000.0 / dur, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		l.text = "Score  %d" % int(target * e)
		var tick := int(k * 14.0)
		if tick != last_tick and k < 1.0:
			last_tick = tick
			main.synth.play("ui", 1.6 + k * 0.6, -14.0)
		if k >= 1.0:
			main.synth.fanfare(best)
			if best:
				l.pivot_offset = l.size * 0.5
				var tw := l.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				l.scale = Vector2(1.25, 1.25)
				tw.tween_property(l, "scale", Vector2.ONE, 0.4)
			return
		await get_tree().process_frame

# ------------------------------------------------------------------ Letters & Memories
var _letter_sel := 0

## The album: 8 envelopes in a 4 x 2 grid, one column per country. A found
## letter shows its title (press to read it); a missing one is sealed and says
## where it hides. `back` is where Back returns to.
func show_letters(back: Callable) -> void:
	main.garage_open = false
	main.menu_dim = true
	var v := _center(1240)
	_heading(v, "Letters  ·  %d / %d" % [Letters.count_found(main.save.data), Letters.LETTER_LIST.size()], 56)
	_small(v, "Lia's letters and memories, hidden along the road in Story mode.", 24, Color(1, 1, 1, 0.65))
	_gap(v, 6)
	var names := HBoxContainer.new()
	names.add_theme_constant_override("separation", 14)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(names)
	for c in 4:
		var l := _small(names, Letters.COUNTRIES[c], 30, Color(1.0, 0.9, 0.7))
		l.custom_minimum_size.x = 290
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var have: Array = Letters.found_ids(main.save.data)
	var btns: Array = []
	for r in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		for c in 4:
			var lt: Dictionary = Letters.of_country(c)[r]
			var idx := Letters.index_of(lt.id)
			var b := EnvButton.new()
			b.found = have.has(lt.id)
			b.title = lt.title
			b.hint = tr(["Hidden somewhere in Greece", "Hidden somewhere in Bulgaria", "Hidden somewhere along the Danube", "Hidden somewhere in Romania"][c])
			b.font_body = font_body
			b.fs = _readable(24)
			b.custom_minimum_size = Vector2(290, 188)
			b.pressed.connect(func():
				main.synth.play("ui")
				if b.found:
					_letter_sel = idx
					show_letter(idx, back)
				else:
					main.synth.play("ui", 0.7, -8.0))
			b.focus_entered.connect(func():
				if Time.get_ticks_msec() - _opened_ms > 300:
					main.synth.play("ui", 1.9, -16.0))
			row.add_child(b)
			btns.append(b)
	_gap(v, 8)
	var bk := _item(v, "Back", back, 36)
	bk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER   # centred under the grid, clear of Kavi
	var pick: Control = btns[clampi(_letter_sel, 0, 7)] if (_letter_sel >= 0 and _letter_sel < Letters.LETTER_LIST.size() and have.has(Letters.LETTER_LIST[_letter_sel].id)) else bk
	if have.is_empty():
		pick = bk
	pick.grab_focus.call_deferred()

## One letter, on cream paper. Back returns to the album.
func show_letter(idx: int, back: Callable) -> void:
	var lt: Dictionary = Letters.LETTER_LIST[idx]
	var v := _center(1000)
	var p := LetterPaper.new()
	p.title = lt.title
	p.body = lt.text
	p.sign = tr("— Lia")
	p.font_title = font
	p.font_body = font_body
	p.fs = _ts(32)
	p.custom_minimum_size = Vector2(960, 440)
	v.add_child(p)
	_gap(v, 8)
	var bk := _item(v, "Back", show_letters.bind(back), 36)
	bk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bk.grab_focus.call_deferred()

## An envelope in the album: cream with a red heart seal when found, a sealed
## grey one with a "?" when not.
class EnvButton extends Button:
	var found := false
	var title := ""
	var hint := ""
	var font_body: Font
	var fs := 24
	var hot := 0.0
	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_ALL
		var e := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(st, e)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(grab_focus)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func _process(dt: float) -> void:
		var target := 1.0 if has_focus() else 0.0
		if absf(hot - target) > 0.001:
			hot = move_toward(hot, target, dt * 7.0)
			queue_redraw()
	func _draw() -> void:
		var f: Font = font_body if font_body != null else get_theme_default_font()
		var c := Vector2(size.x * 0.5, 72.0 - 4.0 * hot)
		var w := 150.0 + 10.0 * hot
		var h := 96.0 + 6.0 * hot
		var r := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
		if hot > 0.01:
			draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(1.0, 0.88, 0.6, 0.10 * hot))
			draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(1.0, 0.82, 0.5, 0.75 * hot), false, 2.5)
		draw_rect(Rect2(r.position + Vector2(3, 6), r.size), Color(0, 0, 0, 0.25))
		var paper := Color(1.0, 0.96, 0.86) if found else Color(0.50, 0.53, 0.60)
		var edge := Color(0.78, 0.62, 0.45) if found else Color(0.34, 0.36, 0.43)
		draw_rect(r, paper)
		draw_rect(r, edge, false, 2.0)
		var tip := c + Vector2(0, 6)
		draw_line(r.position, tip, edge, 2.5, true)
		draw_line(r.position + Vector2(r.size.x, 0), tip, edge, 2.5, true)
		draw_line(r.position + Vector2(0, r.size.y), c + Vector2(-w * 0.12, 6), Color(edge, 0.5), 2.0, true)
		draw_line(r.end, c + Vector2(w * 0.12, 6), Color(edge, 0.5), 2.0, true)
		var seal := tip + Vector2(0, 2)
		if found:
			Letters.draw_heart(self, seal, 13.0 + hot, Color(0.86, 0.17, 0.27))
			draw_multiline_string_outline(f, Vector2(8, 130.0 + fs * 0.9), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, fs, 2, 6, Color(0.02, 0.04, 0.10, 0.6))
			draw_multiline_string(f, Vector2(8, 130.0 + fs * 0.9), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, fs, 2, Color(1.0, 0.96, 0.88))
		else:
			draw_circle(seal, 15.0, Color(0.36, 0.38, 0.46))
			draw_circle(seal, 15.0, Color(0.7, 0.72, 0.78, 0.5), false, 1.5)
			draw_string(f, seal + Vector2(-20, fs * 0.38), "?", HORIZONTAL_ALIGNMENT_CENTER, 40.0, int(fs * 1.15), Color(0.92, 0.93, 0.97))
			var hs := int(fs * 0.82)
			draw_multiline_string_outline(f, Vector2(8, 130.0 + hs * 0.9), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, hs, 2, 6, Color(0.02, 0.04, 0.10, 0.6))
			draw_multiline_string(f, Vector2(8, 130.0 + hs * 0.9), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16.0, hs, 2, Color(0.82, 0.85, 0.92, 0.85))

## A letter on cream paper: title, the text in the body font, a heart, "— Lia".
class LetterPaper extends Control:
	var title := ""
	var body := ""
	var sign := ""
	var font_title: Font
	var font_body: Font
	var fs := 32
	func _draw() -> void:
		var ft: Font = font_title if font_title != null else get_theme_default_font()
		var fb: Font = font_body if font_body != null else ft
		var r := Rect2(Vector2(10, 4), size - Vector2(20, 18))
		draw_rect(Rect2(r.position + Vector2(5, 9), r.size), Color(0, 0, 0, 0.3))
		draw_rect(r, Color(1.0, 0.965, 0.87))
		draw_rect(r.grow(-10.0), Color(0.80, 0.62, 0.45, 0.45), false, 1.5)
		var ink := Color(0.28, 0.17, 0.15)
		var pad := 64.0
		var w := r.size.x - pad * 2.0
		var y := r.position.y + 78.0
		draw_string(ft, Vector2(r.position.x + pad, y), title, HORIZONTAL_ALIGNMENT_CENTER, w, int(fs * 1.35), Color(0.62, 0.13, 0.22))
		draw_line(Vector2(r.position.x + size.x * 0.38, y + 18), Vector2(r.end.x - size.x * 0.38, y + 18), Color(0.80, 0.62, 0.45, 0.8), 2.0, true)
		var lh := fb.get_height(fs) + 8.0
		var by := y + 70.0
		var lines := int(ceil(fb.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y / maxf(fb.get_height(fs), 1.0)))
		for k in lines:
			var ly := by + k * lh + 12.0
			draw_line(Vector2(r.position.x + pad, ly), Vector2(r.end.x - pad, ly), Color(0.80, 0.62, 0.45, 0.25), 1.0)
		draw_multiline_string(fb, Vector2(r.position.x + pad, by), body, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, ink)
		var fy := r.end.y - 44.0
		var sw := fb.get_string_size(sign, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 1.1)).x
		draw_string(fb, Vector2(r.end.x - pad - sw, fy), sign, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 1.1), ink)
		Letters.draw_heart(self, Vector2(r.end.x - pad - sw - 28.0, fy - fs * 0.3), 13.0, Color(0.86, 0.17, 0.27))
