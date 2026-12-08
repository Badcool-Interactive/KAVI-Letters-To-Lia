extends RefCounted
## Text size and high contrast (Settings > Accessibility). Only the settings
## are read here; the menus (ui.gd) and the HUD (main._text) do the drawing.

const TEXT_VALUES := [1.0, 1.2, 1.4]

## 1.0, 1.2 or 1.4; anything else (a damaged save) is 1.0.
static func text_k(st: Dictionary) -> float:
	var v = st.get("text_size", 1.0)
	if v is float or v is int:
		for t in TEXT_VALUES:
			if absf(float(v) - t) < 0.01:
				return t
	return 1.0

## A font size at the player's text size. Big display text (56 and up) grows
## by half as much, so titles and countdowns still fit their screens.
static func scaled(size: int, st: Dictionary) -> int:
	var k := text_k(st)
	if size >= 56:
		k = 1.0 + (k - 1.0) * 0.5
	return int(round(size * k))

static func contrast(st: Dictionary) -> bool:
	return bool(st.get("high_contrast", false))
