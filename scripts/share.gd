extends RefCounted
## "Save picture" on the results screen: a small picture card of the run,
## saved as a PNG in the player's Pictures folder (or downloaded in a web
## browser). Nothing is sent anywhere: no network, no accounts.

const SIZE := Vector2i(1080, 1080)

static func mode_name(mode: String) -> String:
	match mode:
		"daily": return "Daily Relay"
		"story": return "Story"
	return "Endless"

## kavi-score-20261208-153045.png (the Daily Relay's date is also in its card)
static func file_name(t: Dictionary) -> String:
	return "kavi-score-%04d%02d%02d-%02d%02d%02d.png" % [t.year, t.month, t.day, t.hour, t.minute, t.second]

## The card's lines: {"title", "score", "mode", "date", "best"} (date only for Daily).
static func card_lines(r: Dictionary, mode: String, date: String) -> Dictionary:
	return {
		"title": "KAVI: Letters to Lia",
		"score": str(int(r.get("score", 0))),
		"mode": mode_name(mode),
		"date": date if mode == "daily" else "",
		"dist": "%d m" % int(r.get("dist", 0)),
		"best": "Best  %d" % int(r.get("best", 0)),
		"new_best": bool(r.get("new_best", false)),
	}

## Builds the card as a SubViewport (add it to the tree, wait two frames, read
## its texture). Plain labels on a dark card with Kavi's antenna diamond.
static func build_card(font: Font, lines: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = false
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.09, 0.2)
	bg.size = Vector2(SIZE)
	vp.add_child(bg)
	var band := ColorRect.new()
	band.color = Color(1.0, 0.6, 0.32)
	band.size = Vector2(SIZE.x, 18)
	band.position = Vector2(0, SIZE.y - 18)
	vp.add_child(band)
	var gem := Polygon2D.new()
	gem.color = Color(1.0, 0.82, 0.55)
	gem.polygon = PackedVector2Array([Vector2(540, 120), Vector2(590, 200), Vector2(540, 280), Vector2(490, 200)])
	vp.add_child(gem)
	var y := 300.0
	var rows := [
		[lines.title, 54, Color(1.0, 0.93, 0.8)],
		[lines.mode, 44, Color(0.65, 0.95, 1.0)],
	]
	if lines.date != "":
		rows.append([lines.date, 40, Color(1, 1, 1, 0.8)])
	rows.append(["NEW BEST!" if lines.new_best else "Score", 56, Color(1.0, 0.85, 0.45) if lines.new_best else Color(1, 1, 1, 0.8)])
	rows.append([lines.score, 220, Color(1, 0.97, 0.9)])
	rows.append([lines.dist, 52, Color(0.65, 1.0, 0.85)])
	rows.append([lines.best, 44, Color(1.0, 0.85, 0.45)])
	for r in rows:
		var l := Label.new()
		l.text = str(r[0])   # (a Label translates its own text)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", int(r[1]))
		l.add_theme_color_override("font_color", r[2])
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
		l.position = Vector2(0, y)
		l.size = Vector2(SIZE.x, int(r[1]) * 1.3)
		vp.add_child(l)
		y += int(r[1]) * 1.25 + 10.0
	return vp

## Saves PNG bytes into dir (made if needed). Returns the file's path, or "" on failure.
static func save_png(dir: String, name: String, png: PackedByteArray) -> String:
	if dir == "" or png.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(png)
	f.close()
	return path

## The folder pictures go to: Pictures/KAVI, or KAVI's own user folder when
## the device has no Pictures folder.
static func pictures_dir() -> String:
	var p := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if p == "":
		return ProjectSettings.globalize_path("user://pictures")
	return p.path_join("KAVI")
