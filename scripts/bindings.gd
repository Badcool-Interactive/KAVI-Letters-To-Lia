extends RefCounted
## Remappable controls (Settings > Controls > Keys). The player's own keys live
## in settings.keys as {action: {"keys": [keycode...], "pad": button}}; an
## action with no entry uses the defaults below, which are exactly the keys
## and buttons the game always had. Esc/Backspace (back) can't be rebound.

const ACTIONS := ["hop", "scoot", "gust", "letter", "pause"]
const DEFAULT_KEYS := {
	"hop": [KEY_W, KEY_UP, KEY_SPACE], "scoot": [KEY_S, KEY_DOWN], "gust": [KEY_X, KEY_J],
	"letter": [KEY_C, KEY_K], "pause": [KEY_P],
}
## -1 = no controller button
const DEFAULT_PAD := {
	"hop": JOY_BUTTON_A, "scoot": JOY_BUTTON_B, "gust": JOY_BUTTON_X, "letter": JOY_BUTTON_Y, "pause": -1,
}
## What the in-run key bar shows while the keys are the defaults
const HINT_FULL := {"hop": "W / Up / Space", "scoot": "S / Down", "gust": "X", "letter": "C", "pause": "P / Esc"}
const HINT_SHORT := {"hop": "W / Up", "scoot": "S / Down", "gust": "X", "letter": "C", "pause": "P"}
const RESERVED := [KEY_ESCAPE, KEY_BACKSPACE, KEY_ENTER, KEY_KP_ENTER, KEY_F11]
const PAD_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 6: "Start", 7: "Left stick", 8: "Right stick",
	9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down", 13: "D-pad left", 14: "D-pad right"}

static func valid_key(kc: int) -> bool:
	return kc > 0 and kc < (1 << 23) and not (kc in RESERVED)

static func _entry(st: Dictionary, a: String) -> Dictionary:
	var all = st.get("keys", null)
	if all is Dictionary and all.get(a) is Dictionary:
		return all[a]
	return {}

## True if the player has chosen their own keys for this action.
static func custom(st: Dictionary, a: String) -> bool:
	var e := _entry(st, a)
	return e.has("keys") or e.has("pad")

static func keys_for(st: Dictionary, a: String) -> Array:
	var ks = _entry(st, a).get("keys")
	if ks is Array:
		var out := []
		for k in ks:
			if (k is float or k is int) and valid_key(int(k)):
				out.append(int(k))
		if out.size() > 0:
			return out
	return DEFAULT_KEYS[a].duplicate()

static func pad_for(st: Dictionary, a: String) -> int:
	var p = _entry(st, a).get("pad")
	if (p is float or p is int) and int(p) >= -1 and int(p) < 32:
		return int(p)
	return DEFAULT_PAD[a]

static func _put(st: Dictionary, a: String, field: String, value) -> void:
	if not (st.get("keys") is Dictionary):
		st["keys"] = {}
	if not (st["keys"].get(a) is Dictionary):
		st["keys"][a] = {}
	st["keys"][a][field] = value

## Gives one key to an action. A key another action already uses is taken
## from it (that action gets this one's old keys, so nothing is left unbound).
static func set_key(st: Dictionary, a: String, kc: int) -> bool:
	if not (a in ACTIONS) or not valid_key(kc):
		return false
	var old := keys_for(st, a)
	for o in ACTIONS:
		if o == a:
			continue
		var ks := keys_for(st, o)
		if kc in ks:
			ks.erase(kc)
			_put(st, o, "keys", ks if ks.size() > 0 else old)
	_put(st, a, "keys", [kc])
	return true

static func set_pad(st: Dictionary, a: String, btn: int) -> bool:
	if not (a in ACTIONS) or btn < 0 or btn >= 32:
		return false
	var old := pad_for(st, a)
	for o in ACTIONS:
		if o != a and pad_for(st, o) == btn:
			_put(st, o, "pad", old)
	_put(st, a, "pad", btn)
	return true

static func reset(st: Dictionary) -> void:
	st["keys"] = {}

static func held(st: Dictionary, a: String) -> bool:
	for k in keys_for(st, a):
		if Input.is_key_pressed(k as Key):
			return true
	var p := pad_for(st, a)
	return p >= 0 and Input.is_joy_button_pressed(0, p as JoyButton)

## A fresh press of the action's key or controller button.
static func pressed(st: Dictionary, a: String, event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		return int(event.keycode) in keys_for(st, a)
	if event is InputEventJoypadButton and event.pressed:
		return int(event.button_index) == pad_for(st, a)
	return false

static func key_name(kc: int) -> String:
	return OS.get_keycode_string(kc as Key)

static func pad_name(b: int) -> String:
	return PAD_NAMES.get(b, "Pad %d" % b)

## Short text for the Keys page: "W / Up / Space  ·  A"
static func describe(st: Dictionary, a: String) -> String:
	var names := []
	for k in keys_for(st, a):
		names.append(key_name(k))
	var s := " / ".join(names.slice(0, 3))
	var p := pad_for(st, a)
	if p >= 0:
		s += "  ·  " + pad_name(p)
	return s

## The in-run key bar's label: the defaults read as they always did; the
## player's own keys show as they set them.
static func hint(st: Dictionary, a: String, short: bool) -> String:
	if not _entry(st, a).has("keys"):
		return HINT_SHORT[a] if short else HINT_FULL[a]
	var names := []
	for k in keys_for(st, a):
		names.append(key_name(k))
	if short:
		return str(names[0])
	if a == "pause":
		names.append("Esc")
	return " / ".join(names.slice(0, 3))
