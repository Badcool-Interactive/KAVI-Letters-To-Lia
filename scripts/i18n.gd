extends Translation
## Languages (0.8.46, owner): English is the source text; Greek, Bulgarian
## and Romanian come from scripts/i18n_data.gd (built by tools/i18n/build.py
## from tools/i18n/<lang>.tsv).
##
## One instance per language is registered with the TranslationServer, so
## every Label, Button and tr() call goes through _get_message:
##  1. an exact line ("Settings");
##  2. a line with numbers or names filled in ("1200 m", "Chapter 2 · Greece"),
##     matched against the English patterns ("%d m") and rebuilt from the
##     translated pattern; filled-in names are translated too.
## Results are cached; English skips all of this.

const Data = preload("res://scripts/i18n_data.gd")

const CODES := ["en", "el", "bg", "ro"]
const CHOICES := ["auto", "en", "el", "bg", "ro"]
## Each language's own name (never translated).
const NAMES := ["Auto", "English", "Ελληνικά", "Български", "Română"]

var table: Dictionary = {}
var _patterns: Array = []      # {re, key, types, hint}
var _cache: Dictionary = {}

## Register every language and switch to the player's choice ("auto" follows
## the device). Returns the language code in use.
static var _installed: Array = []

static func install(choice: String) -> String:
	if _installed.is_empty():
		for code in Data.TABLES:
			var t = new()
			t.locale = code
			t.table = Data.TABLES[code]
			t._build_patterns()
			TranslationServer.add_translation(t)
			_installed.append(t)
	return use(choice)

## On quit: hand the translations back before the scripts are freed (a
## script-backed Translation left in the server crashes the engine at exit).
static func uninstall() -> void:
	for t in _installed:
		TranslationServer.remove_translation(t)
	_installed.clear()
	TranslationServer.set_locale("en")

static func use(choice: String) -> String:
	var code := choice
	if code == "auto" or code == "":
		code = OS.get_locale_language()
	if not (code in CODES):
		code = "en"
	TranslationServer.set_locale(code)
	return code

func _build_patterns() -> void:
	var fmt := RegEx.new()
	fmt.compile("%%|%[-+0 ]*\\d*(?:\\.\\d+)?[sdfx]")
	for key in table:
		if not "%" in key:
			continue
		var lit := fmt.sub(key, " ", true).strip_edges()
		var letters := 0
		for ch in lit:
			if ch.to_lower() != ch.to_upper():
				letters += 1
		# "%s · %s" would match anything; "%d m" is fine (numbers only)
		if letters < (2 if "%s" in key else 1):
			continue
		var src := "^"
		var types := ""
		var pos := 0
		var hint := ""
		for m in fmt.search_all(key):
			var chunk: String = key.substr(pos, m.get_start() - pos)
			if chunk.length() > hint.length():
				hint = chunk
			src += _escape(chunk)
			var tok: String = m.get_string()
			if tok == "%%":
				src += "%"
			elif tok.ends_with("d") or tok.ends_with("x"):
				src += "(-?\\d+)"
				types += "d"
			elif tok.ends_with("f"):
				src += "(-?[\\d.]+)"
				types += "f"
			else:
				src += "(.+?)"
				types += "s"
			pos = m.get_end()
		var tail: String = key.substr(pos)
		if tail.length() > hint.length():
			hint = tail
		src += _escape(tail) + "$"
		var re := RegEx.new()
		if re.compile(src) == OK:
			_patterns.append({"re": re, "key": key, "types": types, "hint": hint})
	# the most specific pattern wins
	_patterns.sort_custom(func(a, b): return a.hint.length() > b.hint.length())

static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		if ch in "\\^$.|?*+()[]{}":
			out += "\\"
		out += ch
	return out

func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.is_empty():
		return &""
	if table.has(s):
		return StringName(table[s])
	if _cache.has(s):
		return _cache[s]
	var out := _fill(s)
	if _cache.size() > 3000:
		_cache.clear()
	_cache[s] = out
	return out

## A line with numbers or names in it: find its pattern and rebuild it.
func _fill(s: String) -> StringName:
	var has_letter := false
	for ch in s:
		if ch.to_lower() != ch.to_upper():
			has_letter = true
			break
	if not has_letter:
		return &""
	for p in _patterns:
		if not s.contains(p.hint):
			continue
		var m: RegExMatch = p.re.search(s)
		if m == null:
			continue
		var args: Array = []
		for i in p.types.length():
			var g := m.get_string(i + 1)
			match p.types[i]:
				"d": args.append(int(g))
				"f": args.append(float(g))
				_: args.append(String(table.get(g, g)))
		var pat: String = table[p.key]
		return StringName(pat % args)
	return &""

## Capitals for headers: Greek capitals drop their accents (ΡΕΛΕ, not ΡΕΛΈ).
static func upper(s: String) -> String:
	var u := s.to_upper()
	if u.contains("Ά") or u.contains("Έ") or u.contains("Ή") or u.contains("Ί") or u.contains("Ό") or u.contains("Ύ") or u.contains("Ώ") or u.contains("ΐ") or u.contains("ΰ"):
		for pair in [["Ά", "Α"], ["Έ", "Ε"], ["Ή", "Η"], ["Ί", "Ι"], ["Ό", "Ο"], ["Ύ", "Υ"], ["Ώ", "Ω"], ["ΐ", "Ϊ"], ["ΰ", "Ϋ"]]:
			u = u.replace(pair[0], pair[1])
	return u
