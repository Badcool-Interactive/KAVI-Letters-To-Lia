extends RefCounted
## Letters & Memories: Lia's hidden letters (data in story/story_data.gd LETTERS).
## Helpers for the save list, the album counts and where an envelope may lie.
## Everything here is only used when the story is on (main.STORY_ON) or in the
## developer build (dev.gd); release behaviour is unchanged.

const StoryData = preload("res://scripts/story/story_data.gd")
const Track = preload("res://scripts/track.gd")

const LETTER_LIST: Array = StoryData.LETTERS
const COUNTRIES := ["Greece", "Bulgaria", "The Danube", "Romania"]
## How high an envelope hangs (world y, up is negative): reached with a normal hop
const ENV_Y := -118.0
## Keep-clear distance from any obstacle (px), more than a hop's landing run
const CLEAR := 300.0

## The ids found so far, always a clean Array of known letter ids.
static func found_ids(save_data: Dictionary) -> Array:
	var out: Array = []
	var st = save_data.get("story", {})
	var raw = st.get("letters", []) if st is Dictionary else []
	if raw is Array:
		for v in raw:
			if v is String and not out.has(v) and index_of(v) >= 0:
				out.append(v)
	return out

static func index_of(id: String) -> int:
	for i in StoryData.LETTERS.size():
		if StoryData.LETTERS[i].id == id:
			return i
	return -1

static func of_country(c: int) -> Array:
	return StoryData.LETTERS.filter(func(l): return int(l.country) == c)

static func count_found(save_data: Dictionary) -> int:
	return found_ids(save_data).size()

## The letters of country c the player has not found yet.
static func missing_for(c: int, save_data: Dictionary) -> Array:
	var have := found_ids(save_data)
	return of_country(c).filter(func(l): return not have.has(l.id))

## Marks a letter found (once). Returns true if it was new.
static func add_found(save_data: Dictionary, id: String) -> bool:
	if index_of(id) < 0 or found_ids(save_data).has(id):
		return false
	if not (save_data.get("story") is Dictionary):
		save_data["story"] = {"seen": {}, "letters": []}
	if not (save_data.story.get("letters") is Array):
		save_data.story["letters"] = []
	save_data.story.letters.append(id)
	return true

## Safe x positions for n envelopes inside [x0, seg_end] (at most n: fewer if
## the stretch has no calm spot). An envelope is never within CLEAR px of any
## obstacle's extent (the danger zone and its landing), nor near the ends.
static func spots(obs: Array, x0: float, seg_end: float, sp: float, n: int) -> Array:
	var out: Array = []
	if n <= 0:
		return out
	var lo := x0 + sp * 1.5
	var hi := seg_end - sp * 1.5
	if hi <= lo:
		return out
	for k in n:
		var want := lo + (hi - lo) * (float(k) + 1.0) / (float(n) + 1.0)
		var best := -1.0
		var d := 0.0
		while d <= (hi - lo):
			for sgn in [1.0, -1.0]:
				var x: float = want + d * sgn
				if x < lo or x > hi:
					continue
				if _clear(obs, x) and _clear_of(out, x, sp * 1.2):
					best = x
					break
			if best >= 0.0:
				break
			d += 40.0
		if best >= 0.0:
			out.append(best)
	return out

static func _clear(obs: Array, x: float) -> bool:
	for o in obs:
		if x > o.x - CLEAR and x < o.x + Track.obstacle_extent(o) + CLEAR:
			return false
	return true

static func _clear_of(xs: Array, x: float, r: float) -> bool:
	for v in xs:
		if absf(v - x) < r:
			return false
	return true

## A small heart (two lobes and a point) centred at c, radius r.
static func draw_heart(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-r * 0.5, -r * 0.35), r * 0.55, col)
	ci.draw_circle(c + Vector2(r * 0.5, -r * 0.35), r * 0.55, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.98, -r * 0.1), c + Vector2(r * 0.98, -r * 0.1), c + Vector2(0, r * 0.95)]), col)
