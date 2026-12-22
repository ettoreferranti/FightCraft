class_name Glory
## The Road to Glory: every round earns glory, and glory unlocks gear and looks.
## Kept on each computer and shared by everybody who plays on it. It never goes down.

const TAKING_PART := 10
const DEFEAT := 15
const WIN := 20
const CHAMPION := 50

# In order: [row on the workbench, choice]. Everything not listed is there from the start.
const ROAD := [
	["hat", 3], ["head", 1], ["hat", 2], ["ranged", 2], ["hat", 6], ["head", 3], ["face", 5], ["extra", 4],
	["hat", 13], ["handle", 2], ["outfit", 3], ["hair_color", 7], ["offhand", 2], ["hat", 10], ["skin", 6], ["head", 4],
	["outfit", 6], ["back", 5], ["hat", 4], ["material", 3], ["outfit", 4], ["color", 4], ["back", 4], ["extra", 2],
	["hair_color", 8], ["hat", 12], ["face", 3], ["hat", 9], ["armor", 3], ["skin", 7], ["hat", 8], ["beard", 4],
	["extra", 3], ["back", 6], ["hat", 17], ["ranged", 3], ["color", 5], ["hat", 14], ["hair_color", 9], ["outfit", 5],
	["hat", 11], ["color", 6], ["back", 2], ["hat", 16], ["face", 6], ["skin", 8], ["hat", 15], ["hair_color", 10],
	["head", 8], ["outfit", 2], ["hat", 5], ["hat", 18], ["back", 3], ["color", 3], ["hat", 7], ["skin", 9],
]

static var path := "user://glory.cfg"
static var total := -1 # -1: not read yet
static var last_gain := 0
static var last_why := ""
static var news: Array = [] # numbers of the steps reached by the last gain


static func now() -> int:
	if total < 0:
		var c := ConfigFile.new()
		c.load(path)
		total = maxi(0, int(c.get_value("glory", "total", 0)))
	return total


## Glory needed for a step: the first ones come quickly.
static func needed(step: int) -> int:
	return roundi((25.0 * (step + 1) + 2.0 * step * (step + 1)) / 5.0) * 5


## How many steps of the road are behind you.
static func reached() -> int:
	var n := 0
	while n < ROAD.size() and needed(n) <= now():
		n += 1
	return n


static func earn(amount: int, why := "") -> void:
	var before := reached()
	total = now() + maxi(0, amount)
	last_gain = amount
	last_why = why
	news = range(before, reached())
	var c := ConfigFile.new()
	c.load(path)
	c.set_value("glory", "total", total)
	c.save(path)


## The step that unlocks this choice, or -1 if it was never locked.
static func step_of(row: String, i: int) -> int:
	return ROAD.find([row, i])


static func is_open(row: String, i: int) -> bool:
	var s := step_of(row, i)
	return s < 0 or needed(s) <= now()


static func item(step: int) -> Dictionary:
	var r: Array = ROAD[step]
	return (Gear.PARTS if r[0] in Gear.SLOTS else Wardrobe.OPTIONS)[r[0]][r[1]]


static func title(step: int) -> String:
	var r: Array = ROAD[step]
	var row: String = Gear.SLOT_NAMES.get(r[0], Wardrobe.ROW_NAMES.get(r[0], ""))
	return "%s: %s" % [row, item(step).name]


## Swaps everything still locked for something everybody has.
static func only_open(loadout: Dictionary) -> Dictionary:
	var l := loadout.duplicate(true)
	for s in Gear.SLOTS:
		if not is_open(s, l[s]):
			l[s] = 0
	l.look = Wardrobe.clean(l.get("look"))
	for r in Wardrobe.ROWS:
		if not is_open(r, l.look[r]):
			l.look[r] = Wardrobe.DEFAULT[r]
	return l


## The first locked thing in this loadout, as a step, or -1.
static func locked_in(l: Dictionary) -> int:
	for s in Gear.SLOTS:
		if not is_open(s, l[s]):
			return step_of(s, l[s])
	for r in Wardrobe.ROWS:
		if not is_open(r, l.look[r]):
			return step_of(r, l.look[r])
	return -1


static func progress_text() -> String:
	var n := reached()
	if n >= ROAD.size():
		return "%d glory. You unlocked everything!" % now()
	return "%d glory   -   next at %d:  %s" % [now(), needed(n), title(n)]
