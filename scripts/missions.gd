extends RefCounted
## Missions and the Stamp Book (0.8.45, review: "no missions or meta goals").
##
## Three missions are active at a time. Each run the game reports what
## happens (note()); a mission that reaches its goal pays Stamps, sticks a
## stamp into the Stamp Book on the page of the country it was finished in,
## and is replaced by a new one, a little harder each round. A full page (6
## stamps) pays a Sparks bonus. Everything lives in save.data.missions.
##
## Mission kinds marked "run" count within one run (they restart at each run);
## the others add up across runs.

const KINDS := {
	# kind: [text with %d, goals by level, per_run]
	"perfect_run": ["Make %d perfect moves in one run", [8, 15, 25, 40, 60], true],
	"perfect": ["Make %d perfect moves", [30, 60, 120, 200, 300], false],
	"tier": ["Reach Tailwind x%d", [2, 3, 4, 4, 4], true],
	"bell": ["Ring %d bells with letters", [3, 6, 10, 15, 25], false],
	"gate": ["Gust open %d gates", [3, 6, 10, 15, 25], false],
	"shoo": ["Shoo %d flocks of pigeons", [2, 4, 6, 10, 15], false],
	"swoop": ["Swoop %d times", [3, 6, 10, 15, 25], false],
	"bloom": ["Bounce off %d blooms", [3, 6, 10, 15, 25], false],
	"distance": ["Run %d m in one run", [400, 800, 1500, 2500, 4000], true],
	"score": ["Score %d in one run", [2000, 5000, 10000, 20000, 35000], true],
	"station": ["Restore %d relays or towers", [1, 2, 4, 6, 10], false],
	"flawless": ["Finish %d stretches without a bump", [1, 2, 3, 5, 8], false],
	"chapter": ["Finish %d story chapters", [1, 2, 3, 4, 6], false],
}
## The first three missions a new player gets (gentle, all different).
const STARTERS := ["perfect_run", "bell", "distance"]
const SLOTS := 3
const PAGE := 6                     # stamps per country page
const PAGES := 4
const PAGE_SPARKS := 5

var save                            # save.gd instance (save.data.missions)
var _run := {}                      # per-run counters
var completed_now: Array = []       # missions finished since the last take_completed()

func _init(s) -> void:
	save = s
	_ensure()

func data() -> Dictionary:
	return save.data.missions

func _ensure() -> void:
	if not save.data.has("missions") or not (save.data.missions is Dictionary):
		save.data.missions = {}
	var d: Dictionary = save.data.missions
	if not d.has("done"):
		d.done = 0
	if not d.has("book"):
		d.book = []
	while d.book.size() < PAGE * PAGES:
		d.book.append(0)
	if not d.has("active") or not (d.active is Array):
		d.active = []
	if d.active.is_empty():
		for k in STARTERS:
			d.active.append(_make(k, 0))
	while d.active.size() < SLOTS:
		d.active.append(_next_mission())

func _make(kind: String, lvl: int) -> Dictionary:
	var goals: Array = KINDS[kind][1]
	return {"k": kind, "n": int(goals[mini(lvl, goals.size() - 1)]), "p": 0, "lvl": lvl}

## A new mission: a kind not already active, one level above how many rounds
## of missions the player has finished.
func _next_mission() -> Dictionary:
	var d: Dictionary = data()
	var lvl: int = mini(int(d.done) / SLOTS, 4)
	var taken := []
	for m in d.active:
		taken.append(m.k)
	var pool := []
	for k in KINDS:
		if not taken.has(k):
			pool.append(k)
	var pick: String = pool[(int(d.done) * 7 + taken.size() * 3) % pool.size()]
	return _make(pick, lvl)

static func text(m: Dictionary) -> String:
	return KINDS[m.k][0] % int(m.n)

static func per_run(m: Dictionary) -> bool:
	return bool(KINDS[m.k][2])

static func reward(m: Dictionary) -> int:
	return 50 + 50 * int(m.lvl)

## Called at the start of every run: per-run missions start again from zero.
func start_run() -> void:
	_run = {}
	for m in data().active:
		if per_run(m):
			m.p = 0

## Something happened. kind matches KINDS; for "tier", "distance" and "score"
## amount is the current value (the mission keeps the best); for the others it
## is added. country: 0..3, the page a finished mission's stamp goes to.
func note(kind: String, amount: int = 1, country: int = 0) -> void:
	var d: Dictionary = data()
	for m in d.active.duplicate():
		var hit: bool = m.k == kind or (kind == "perfect" and m.k == "perfect_run")
		if not hit:
			continue
		if m.k in ["tier", "distance", "score"]:
			m.p = maxi(int(m.p), amount)
		else:
			m.p = int(m.p) + amount
		if int(m.p) >= int(m.n):
			_complete(m, country)

func _complete(m: Dictionary, country: int) -> void:
	var d: Dictionary = data()
	var i: int = d.active.find(m)
	if i < 0:
		return
	d.done = int(d.done) + 1
	save.data.stamps = int(save.data.stamps) + reward(m)
	var slot := _stick(country)
	var page_full := slot >= 0 and _page_count(slot / PAGE) == PAGE
	if page_full:
		save.data.sparks = int(save.data.sparks) + PAGE_SPARKS
	completed_now.append({"text": text(m), "stamps": reward(m), "slot": slot, "page_full": page_full})
	d.active[i] = _next_mission()

## Sticks the next stamp on the country's page (or the first page with room).
func _stick(country: int) -> int:
	var b: Array = data().book
	for pg in [country % PAGES, 0, 1, 2, 3]:
		for j in PAGE:
			var s: int = pg * PAGE + j
			if int(b[s]) == 0:
				b[s] = 1
				return s
	return -1

func _page_count(pg: int) -> int:
	var n := 0
	for j in PAGE:
		n += int(data().book[pg * PAGE + j])
	return n

func page_count(pg: int) -> int:
	return _page_count(pg)

func stamps_total() -> int:
	var n := 0
	for v in data().book:
		n += int(v)
	return n

func take_completed() -> Array:
	var out := completed_now
	completed_now = []
	return out
