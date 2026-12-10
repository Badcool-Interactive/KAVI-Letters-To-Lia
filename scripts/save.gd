extends RefCounted
## Local save data (user://). Tests run with an isolated user-data dir.

const PATH := "user://kavi_save.json"
## Save protection (0.8.46). A save is first written to TMP and read back; only
## a good copy replaces the real file, and the previous good file is kept as
## BAK. If the real file is ever damaged (a crash or a dead battery mid-write),
## loading falls back to TMP or BAK, and the damaged file is kept aside as
## kavi_save.corrupt-<time>.json, never deleted.
const TMP := "user://kavi_save.tmp"
const BAK := "user://kavi_save.bak"
## Save format version. 1 = every save before 0.8.46 (no "save_version" key).
const SAVE_VERSION := 2
## Where the last load came from: "" (normal or new game), "tmp" or "bak"
## (recovered), "defaults" (nothing readable was found, progress reset).
var recovered := ""
## The save_version found in the file that was loaded (1 for older saves).
var loaded_version := SAVE_VERSION
## Older builds were called VOLT/RUN: their save lived in user://volt_run_save.json
## inside the "VOLT-RUN" folder. On first launch the old save is copied to
## kavi_save.json (0.8.33). Since 0.8.34 the old file is then MOVED into the
## KAVI folder as old_volt_run_save.json (owner: "the remaining files are also
## moved into that correct folder"); the original is removed only after the
## moved copy is verified byte for byte. Other files in the old folder
## (volt_settings.cfg, caches) belong to the legacy VOLT/RUN project and are
## never touched.
const LEGACY_IN_USER := "user://volt_run_save.json"
const LEGACY_DESKTOP_DIR := "godot/app_userdata/VOLT-RUN/volt_run_save.json"
const LEGACY_BACKUP := "user://old_volt_run_save.json"

func _migrate_legacy() -> void:
	var candidates := [LEGACY_IN_USER, OS.get_data_dir().path_join(LEGACY_DESKTOP_DIR)]
	for src in candidates:
		if not FileAccess.file_exists(src):
			continue
		var txt := FileAccess.get_file_as_string(src)
		if txt == "":
			continue
		if not FileAccess.file_exists(PATH):
			_write(PATH, txt)
		if not FileAccess.file_exists(LEGACY_BACKUP):
			_write(LEGACY_BACKUP, txt)
		if FileAccess.get_file_as_string(LEGACY_BACKUP) == txt and FileAccess.get_file_as_string(PATH) != "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(src) if src.begins_with("user://") else src)

static func _write(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()

const DEFAULT_WORLD_VOLUME := 0.45

var data := {
	"save_version": SAVE_VERSION,
	"best_endless": 0,
	"best_daily": 0,
	"best_story": 0,
	"daily_date": "",
	"stamps": 0,
	"sparks": 0,
	"story_done": false,
	"tutorial_done": false,
	"seen_version": "",       # 0.8.44.2: "What's new" shows once per update
	"story_chapter": 0,
	"runs": 0,
	"runs_since_rescue": 0,
	"wear": {},
	"owned": {},
	"seen_hints": [],
	"photos": 0,
	"missions": {},           # 0.8.45: active missions and the Stamp Book (missions.gd)
	"story": {"seen": {}, "letters": []},    # 0.8.45: story sequences already shown; letters: found letter ids (letters.gd)
	"ads_date": "",
	"ads_today": 0,
	"settings": {
		"kind_mode": false,
		"assist_hover": false,
		"slow_speed": false,
		"play_reminder": 0,       # 0.8.44.2: minutes (0 = off), like a phone's app timer
		"reduced_motion": false,
		"shake": true,
		"pointer": "kavi",
		"sound_style": "modern",
		"vibration": true,
		"maint_stations": true,   # 0.8.44.2: relays and towers are part of Story & Endless
		"maint_rest": "button",
		"maint_rest_s": 6.0,
		"maint_level": 1,
		"maint_heal": true,
		"maint_lab_country": 0,
		"deck_hidden": false,
		"scenic_country": -1,
		"scenic_look": "settings",
		"scenic_sound": "all",
		"music": 0.8,
		"sfx": 0.9,
		"left_handed": false,
		"controls_scale": 1.0,
		"graphics": "auto",
		"master": 1.0,
		"world": DEFAULT_WORLD_VOLUME,
		"world_mix_revision": 1,
		"custom": false,
		"gx_detail": 2,
		"gx_glow": true,
		"gx_rays": true,
		"gx_lights": false,
		"time_of_day": "day" if OS.has_feature("portal") else "classic",   # 0.8.47: portals open bright
		"gx_effects": 1,
		"gx_res": 0,
		"gx_fps": 60,
		"show_fps": 0,
		"kavi_limbs2": "jointed",
		"keys": {},               # 0.8.47: the player's own keys (bindings.gd); {} = defaults
		"text_size": 1.0,         # 0.8.47: 1.0 / 1.2 / 1.4 (access.gd)
		"high_contrast": false,   # 0.8.47
	},
}
## A pristine copy of the defaults (a restored save code starts from these).
var _defaults: Dictionary = data.duplicate(true)

## Device tests (benchmarks run on a real phone) set this: the player's save
## is never read or written, so a test can't touch real progress (studio rule 2).
var isolated := false

func load_data() -> void:
	if isolated:
		return
	_migrate_legacy()
	recovered = ""
	var main_exists := FileAccess.file_exists(PATH)
	var parsed = _read_valid(PATH)
	if parsed == null:
		if main_exists:
			_keep_corrupt()
		# a save interrupted between its two renames leaves a complete TMP
		for alt in [[TMP, "tmp"], [BAK, "bak"]]:
			parsed = _read_valid(alt[0])
			if parsed != null:
				recovered = alt[1]
				break
		if parsed == null:
			if main_exists or FileAccess.file_exists(BAK):
				recovered = "defaults"
				push_warning("Save: no readable save or backup; starting fresh (damaged files kept)")
			return
		push_warning("Save: the main save was missing or damaged; restored from %s" % recovered)
	_adopt(parsed)
	if recovered != "":
		save()   # put a good main file back right away

## A newer save from the CrazyGames cloud (another device): checked like a
## file, then taken in and written locally. Returns false if it isn't a save.
func adopt_cloud(txt: String) -> bool:
	var parsed = parse_text(txt)
	if not (parsed is Dictionary):
		return false
	_adopt(parsed)
	save()
	return true

## When a save was last written (seconds), to pick the newer copy.
static func saved_time(d: Dictionary) -> float:
	var v = d.get("saved_at", 0.0)
	return float(v) if (v is float or v is int) else 0.0

## Takes a parsed save into data: version upgrades, then merged over the defaults.
func _adopt(parsed: Dictionary) -> void:
	loaded_version = int(parsed.get("save_version", 1)) if (parsed.get("save_version", 1) is float or parsed.get("save_version", 1) is int) else 1
	_migrate(parsed)
	_merge(data, parsed)
	data.save_version = SAVE_VERSION

## Version upgrades of the raw file, oldest first. Saves from a newer game
## (a higher version) are loaded as they are.
func _migrate(parsed: Dictionary) -> void:
	if loaded_version < 2:
		var old_settings = parsed.get("settings")
		if old_settings is Dictionary and not old_settings.has("world_mix_revision"):
			# Older saves did not distinguish the default 70% from a manual 70%.
			var old_world = old_settings.get("world")
			if old_world is float and is_equal_approx(old_world, 0.7):
				old_settings["world"] = DEFAULT_WORLD_VOLUME

## The parsed save at path, or null if it is missing, empty, not JSON, not an
## object, or has none of the keys a KAVI save has.
static func _read_valid(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return parse_text(FileAccess.get_file_as_string(path))

## The same checks for a file's text and for a pasted save code.
static func parse_text(txt: String) -> Variant:
	if txt.strip_edges() == "":
		return null
	var j := JSON.new()   # (instance parse: no error spam in the log for a damaged file)
	if j.parse(txt) != OK:
		return null
	var parsed = j.data
	if not (parsed is Dictionary):
		return null
	for k in ["settings", "best_endless", "stamps", "runs", "tutorial_done"]:
		if (parsed as Dictionary).has(k):
			return parsed
	return null

func _keep_corrupt() -> void:
	var dst := "user://kavi_save.corrupt-%d.json" % int(Time.get_unix_time_from_system())
	var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(dst))
	if err != OK:
		push_warning("Save: could not keep the damaged save aside (%d)" % err)

## Merges a loaded save into the defaults. A value of the wrong kind (damage
## or a hand edit: a number where a list belongs, text for a score) keeps the
## default instead, so a bad value can't crash the game later. Keys the
## defaults don't know (added by later code at run time) are kept as they are.
func _merge(into: Dictionary, src: Dictionary) -> void:
	for k in src:
		if not into.has(k):
			into[k] = src[k]
			continue
		var d = into[k]
		var v = src[k]
		if d is Dictionary:
			if v is Dictionary:
				_merge(d, v)
		elif d is Array:
			if v is Array:
				into[k] = v
		elif d is String:
			if v is String:
				into[k] = v
		elif d is int or d is float or d is bool:
			if v is int or v is float or v is bool:
				into[k] = v
		else:
			into[k] = v

## Writes the save safely: TMP first (read back and checked), then the old
## file becomes BAK and TMP becomes the save. Returns false if it failed; the
## previous save is then still intact.
## CrazyGames portal build (0.8.46): every save also goes to their Data
## Module, so progress follows the player (main.gd sets this once the cloud
## copy has been compared). Empty everywhere else.
var cloud_push: Callable

func save() -> bool:
	if isolated:
		return true
	data.save_version = SAVE_VERSION
	data.saved_at = Time.get_unix_time_from_system()
	var txt := JSON.stringify(data, "\t")
	if cloud_push.is_valid():
		cloud_push.call(txt)
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		push_warning("Save: can't write %s (%d)" % [TMP, FileAccess.get_open_error()])
		return false
	f.store_string(txt)
	f.flush()
	var werr := f.get_error()
	f.close()
	if werr != OK or FileAccess.get_file_as_string(TMP) != txt:
		push_warning("Save: the new save didn't write back correctly; the old one is kept")
		return false
	var main := ProjectSettings.globalize_path(PATH)
	var bak := ProjectSettings.globalize_path(BAK)
	if FileAccess.file_exists(PATH):
		if _read_valid(PATH) != null:
			if FileAccess.file_exists(BAK):
				DirAccess.remove_absolute(bak)
			DirAccess.rename_absolute(main, bak)
		else:
			_keep_corrupt()
			DirAccess.remove_absolute(main)
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(TMP), main)
	if err != OK:
		# rename refused (rare): write the file directly; TMP stays as a copy
		var g := FileAccess.open(PATH, FileAccess.WRITE)
		if g == null:
			return false
		g.store_string(txt)
		g.close()
	return true

# ------------------------------------------------------------------ save code (0.8.47)
## "Copy save code" / "Paste save code" (Settings > Your save): the whole save as
## one line of text, to move progress to another device by hand. Nothing is
## sent anywhere. Format: KAVI1:<size>:<check>:<base64 of the compressed JSON>.
const CODE_PREFIX := "KAVI1:"
const CODE_MAX := 600000
const BEFORE_IMPORT := "user://kavi_save.before-import.json"

func export_code() -> String:
	data.save_version = SAVE_VERSION
	var raw := JSON.stringify(data).to_utf8_buffer()
	var b64 := Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	return "%s%d:%s:%s" % [CODE_PREFIX, raw.size(), b64.sha256_text().substr(0, 8), b64]

## Checks a code the way loading checks a file. Returns {"ok", "error", "data"}.
static func read_code(code: String) -> Dictionary:
	var c := code.strip_edges()
	for ws in [" ", "\n", "\r", "\t"]:
		c = c.replace(ws, "")
	if c.length() > CODE_MAX or not c.begins_with(CODE_PREFIX):
		return {"ok": false, "error": "That is not a KAVI save code."}
	var parts := c.trim_prefix(CODE_PREFIX).split(":")
	if parts.size() != 3 or not parts[0].is_valid_int() or int(parts[0]) < 2 or int(parts[0]) > 4000000:
		return {"ok": false, "error": "That is not a KAVI save code."}
	if parts[2].sha256_text().substr(0, 8) != parts[1]:
		return {"ok": false, "error": "The code is damaged or cut short. Copy it again."}
	var raw := Marshalls.base64_to_raw(parts[2]).decompress(int(parts[0]), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(parts[0]):
		return {"ok": false, "error": "The code is damaged or cut short. Copy it again."}
	var parsed = parse_text(raw.get_string_from_utf8())
	if parsed == null:
		return {"ok": false, "error": "That code does not hold a KAVI save."}
	return {"ok": true, "error": "", "data": parsed}

## "5 Stamps  ·  20 Sparks  ·  best 4000" for the confirm page.
static func summary(d: Dictionary) -> String:
	return "%d Stamps  ·  %d Sparks  ·  best %d" % [int(d.get("stamps", 0)), int(d.get("sparks", 0)), maxi(int(d.get("best_endless", 0)), maxi(int(d.get("best_daily", 0)), int(d.get("best_story", 0))))]

## Keeps what is saved now aside, then replaces it with the code's save. The
## game's own save() also keeps the previous file as the .bak.
func import_code(code: String) -> String:
	var r := read_code(code)
	if not r.ok:
		return r.error
	if not isolated:
		save()
		_write(BEFORE_IMPORT, JSON.stringify(data, "\t"))
	data.clear()
	data.merge(_defaults.duplicate(true))
	_adopt((r.data as Dictionary).duplicate(true))
	save()
	return ""
