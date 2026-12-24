class_name Arena
extends Node3D
## The castle courtyard, laid out from a seed (0 = the original one). Built in a
## fixed order, so a block or crate has the same index on every computer.

const DECK_WARNING := 0.4 # seconds between the pole breaking and the platform falling
const GAP := 1.7
const FROZEN := ["snow", "christmas"] # weather with frozen lakes
const STAKES := Vector2(3.6, 0.75) # half the size of a row along a wall
const BARRICADE := Vector2(2.4, 0.75)
const FIRE := Vector2(0.8, 0.8)
const TOPPLE := 0.45 # seconds a lantern takes to fall over
const MELTED := 1.5 # around a fire there is no ice
const BULBS := [Color("ff3b30"), Color("ffd02e"), Color("35d65a"), Color("3fa2ff"), Color("ff6ad5")]

const THICKETS := [Vector2(2.6, 1.6), Vector2(1.7, 1.6)] # the small one where there is less room
# picture layers: 1 for everything, 2 to 9 for hidden fighters, 10 to 13 for bushes a player looks out of
const HIDDEN := 1 << 1
const PARTED := 1 << 9
const GHOST := 1 << 13

var look := "snow"
var seed_no := 0
var big := false # room for eight
var half := 22.0 # from the middle to the outside of the walls
var spawns := [Vector3(-16, 0.1, 0), Vector3(16, 0.1, 0), Vector3(0, 0.1, -11.5), Vector3(0, 0.1, 11.5)]

var blocks: Array = [] # {node, hp, min, above, col}
var castle := false # open ground with a treasure in the middle, see Castle
var pieces: Array = [] # those of the blocks that players have built
var props: Array[Prop] = []
var decks: Array = [] # platforms held up by poles: {node, size, down}
var zones: Array = [] # ground that does something: {kind, frame, half, round, ...}
var covers: Array = [] # bushes to hide in: {zone, solid, ghost}
var trees: Array[Node3D] = []
var lanterns: Array = [] # {node, down}
var _stains: Array = []
var _rng := RandomNumberGenerator.new()
var _frame := Transform3D.IDENTITY # where the piece being built stands
var _taken: Array[Rect2] = []
var _tracking := false # remember where boxes stand, for pieces added later
var _bulb_mats: Array = []
var _mats := {}


func _ready() -> void:
	_rng.seed = seed_no
	if big:
		half = 34.0
	_environment()
	_box(Vector3(0, -0.5, 0), Vector3(half * 2, 1, half * 2), "ground")
	for s in [-1.0, 1.0]:
		var wall: float = s * (half - 0.5)
		_box(Vector3(wall, 3, 0), Vector3(1, 6, half * 2), "stone")
		_box(Vector3(0, 3, wall), Vector3(half * 2, 6, 1), "stone")
		var teeth := int(half / 2.1)
		for i in range(-teeth, teeth + 1):
			_box(Vector3(wall, 6.4, i * 2.1), Vector3(1.1, 0.8, 1.0), "stone")
			_box(Vector3(i * 2.1, 6.4, wall), Vector3(1.0, 0.8, 1.1), "stone")
		_fence(Vector3(wall, 13, 0), Vector3(1, 14, half * 2))
		_fence(Vector3(0, 13, wall), Vector3(half * 2, 14, 1))
		for t in [-1.0, 1.0]:
			_tower(Vector3(s, 0, t) * (half - 2))
			_fence(Vector3(s * (half - 2), 14, t * (half - 2)), Vector3(4, 12, 4))
	if castle:
		_open_ground()
	elif seed_no == 0 and not big:
		_classic()
	else:
		_generate()
	_frame = Transform3D.IDENTITY
	var falling := Looks.weather(look)
	if falling:
		if big: # the same density over more ground
			falling.emission_box_extents.x *= half / 22.0
			falling.emission_box_extents.z *= half / 22.0
			falling.amount = int(falling.amount * 1.8)
		add_child(falling)
	if look == "christmas":
		_festoon()


## Room to build: nothing in the middle, some cover near the walls, four dark gateways for the raiders.
func _open_ground() -> void:
	spawns = []
	for i in 8:
		spawns.append(Vector3(0, 0.1, -3.4).rotated(Vector3.UP, i * TAU / 8.0))
	var most := Castle.reach(half) + 1.0
	_taken.append(Rect2(-most, -most, most * 2.0, most * 2.0))
	var dark := Gear.mat(Color("0c0a0a"))
	for way: Vector3 in Castle.WAYS:
		var at := way * (half - 3.0)
		_taken.append(Rect2(at.x - 4.0, at.z - 4.0, 8.0, 8.0))
		var n := Node3D.new()
		add_child(n)
		n.look_at_from_position(way * (half - 1.02), way * half * 2.0)
		Gear.add(n, Gear.box(4.4, 3.6, 0.1), Vector3(0, 1.8, 0), dark)
		for x in [-2.4, 2.4]:
			Gear.add(n, Gear.box(0.5, 4.2, 0.4), Vector3(x, 2.1, 0), _material("wood"))
		Gear.add(n, Gear.box(5.6, 0.5, 0.5), Vector3(0, 4.0, 0), _material("wood"))
	_box(Vector3(0, 0.35, 0), Vector3(1.3, 0.7, 0.8), "wood").get_child(1).visible = false # the chest is drawn by Castle
	for i in (8 if big else 4):
		_scatter(_bush.bind(Vector3.ZERO), Vector2(1.4, 1.4), 0.2)
	for i in (4 if big else 2):
		_scatter(_crates, Vector2(1.3, 0.7), 0.6)
	for i in (2 if big else 1):
		_scatter(_powder, Vector2(0.5, 0.5), 0.6)


## The standing piece that covers this place on the ground, or -1.
func piece_at(at: Vector3, margin := 0.0) -> int:
	for i in pieces:
		if blocks[i].hp > 0.0 and blocks[i].at.y < 1.0 and Castle.ground_of(blocks[i].piece, blocks[i].at, blocks[i].rot).grow(margin).has_point(Vector2(at.x, at.z)):
			return i
	return -1


## The original hand-made courtyard.
func _classic() -> void:
	_tracking = true
	for p in spawns:
		_taken.append(Rect2(p.x - 1.5, p.z - 1.5, 3, 3))
	_keep()
	for q in [2, 0]:
		_frame = _turned(Vector3.ZERO, q)
		_balcony()
		_frame = _turned(Vector3(-1, 0, 8.2) * (1.0 if q == 0 else -1.0), q)
		_scaffold()
	_frame = Transform3D.IDENTITY
	for s in [-1.0, 1.0]:
		_wall(Vector3(s * 10.5, 0, 0), true, 3, 2, "brick")
		_wall(Vector3(s * 7, 0, -9 * s), false, 3, 2, "brick")
		_wall(Vector3(s * 13, 0, 8 * s), true, 4, 1, "wood")
		_wall(Vector3(s * 9, 0, 9 * s), false, 3, 1, "wood")
		_box(Vector3(s * 14, 0.5, -7 * s), Vector3(3, 1, 1.2), "stone") # fallen slabs to climb
		_box(Vector3(s * 15.5, 1.0, -8.2 * s), Vector3(1.4, 2, 1.4), "stone")
		for p in [Vector3(s * 12, 0, 4.5 * s), Vector3(s * 5.5, 0, 12.5 * s), Vector3(s * 18.5, 0, 6 * s), Vector3(s * 17.5, 0, -12 * s)]:
			_bush(p)
		for p in [Vector3(s * 13, 0.6, -3.5), Vector3(s * 13, 1.7, -3.5), Vector3(s * 14.2, 0.6, -3.5), Vector3(s * 6.5, 0.6, 4 * s)]:
			_prop(p, false)
		_prop(Vector3(s * 9, 0.7, -5 * s), true)
		_prop(Vector3(s * 16, 0.7, 10 * s), true)
	_tracking = false
	_theme()
	for q in [0, 2]:
		var s := 1.0 if q == 0 else -1.0
		_frame = _turned(Vector3(half - 1.0 - STAKES.y, 0, 11) * s, q + 1)
		_stakes()
		_frame = _turned(Vector3(7.6, 0, -1.2) * s, q)
		_fire()
		_frame = _turned(Vector3(-5, 0, 12) * s, q)
		_powder()
		if look in FROZEN:
			_ice(Vector3(9.5, 0, -11.5) * s, 8.0, [0.4, 2.0], q)


# --- generated arenas ---------------------------------------------------------------
# Everything is placed twice, the second time turned by 180 degrees, so no side has
# an advantage. Pieces keep at least GAP metres between them, so there is always a
# way around and nobody can be walled in.

func _generate() -> void:
	for x in [2.0 - half, half - 2.0]:
		for z in [2.0 - half, half - 2.0]:
			_taken.append(Rect2(x - 2, z - 2, 4, 4))
	var out := 25.0 if big else 13.5
	var side := Vector3(out, 0.1, _rng.randi_range(-12, 12) * 0.5)
	if _rng.randi() % 2:
		side = Vector3(side.z, 0.1, out)
	spawns = [-side, side, Vector3(-side.z, 0.1, side.x), Vector3(side.z, 0.1, -side.x)]
	if big: # four more, between the others
		var lean := _rng.randi_range(-4, 4)
		var more := Vector3(16 + lean, 0.1, 16 - lean)
		if spawns.any(func(p): return p.distance_to(more) < 13.0 or p.distance_to(Vector3(-more.z, 0.1, more.x)) < 13.0): # too close: halfway
			more = (side.rotated(Vector3.UP, PI / 4.0) * 0.9).snapped(Vector3.ONE * 0.5)
		spawns.append_array([-more, more, Vector3(-more.z, 0.1, more.x), Vector3(more.z, 0.1, -more.x)])
	for i in spawns.size():
		spawns[i].y = 0.1
		var room := 2.3 if big and i < 4 else 1.5 # the first four have space for a team
		_taken.append(Rect2(spawns[i].x - room, spawns[i].z - room, room * 2, room * 2))

	var middles: Array = [[_keep.bind(0.35), 4.9], [_lodge, 4.8], [_pyramid, 3.0], [_crossing, 5.4]]
	var middle: Array = middles[_rng.randi() % 4]
	if look == "garden":
		middle = [_tree_hill, 3.0]
	_frame = _turned(Vector3.ZERO, _rng.randi() % 2)
	_taken.append(Rect2(-middle[1], -middle[1], middle[1] * 2, middle[1] * 2))
	middle[0].call()

	var walkways := _rng.randi() % 3 # on two walls, the other two, or all four
	# opposite walls alike, because every piece is only tested on one side of its mirror image
	var along := [_rng.randi_range(-12, 8), _rng.randi_range(-12, 8)] if big else [0, 0]
	for q in 4:
		if walkways == 2 or q % 2 == walkways:
			_frame = _turned(Vector3.ZERO, q)
			if big:
				_frame = _frame.translated_local(Vector3(along[q % 2], 0, half - 22))
			_taken.append(_footprint(_frame, Vector2(14.3, 2.6), Vector3(2.1, 0, 18.5)))
			_balcony()

	_theme()
	if big: # two more of the large buildings
		var extra: Array = middles.filter(func(m): return m[0] != middle[0])
		for i in 2:
			var m: Array = extra.pop_at(_rng.randi() % extra.size())
			_scatter(m[0], Vector2(m[1], m[1]), GAP)
	var kinds := [[_scaffold, 1.9, 1.9], [_bridge, 4.0, 0.9], [_lookout, 1.6, 2.0], [_steps, 2.3, 1.4], [_corner.bind("brick"), 2.4, 2.4], [_corner.bind("wood"), 2.4, 2.4]]
	for cols in [2, 3, 4]:
		kinds.append([_wall.bind(Vector3.ZERO, false, cols, 2, "brick"), float(cols), 0.4])
		kinds.append([_wall.bind(Vector3.ZERO, false, cols, 1, "wood"), float(cols), 0.4])
	var plan: Array = [kinds[0], kinds[_rng.randi_range(1, 2)]] # always something to bring down and to climb
	for i in (15 if big else 6):
		plan.append(kinds[_rng.randi() % kinds.size()])
	plan.sort_custom(func(a, b): return a[1] * a[2] > b[1] * b[2] if a[1] * a[2] != b[1] * b[2] else a[1] > b[1])
	for piece in plan:
		_scatter(piece[0], Vector2(piece[1], piece[2]), GAP)
	for i in _rng.randi_range(2, 3) * (2 if big else 1):
		_scatter(_crates, Vector2(1.3, 0.7), 1.0)
	for i in (3 if big else 1):
		_scatter(_barrel, Vector2(0.5, 0.5), 1.0)
	for i in (10 if big else 4):
		_scatter(_bush.bind(Vector3.ZERO), Vector2(1.4, 1.4), 0.2)
	# last, so that a number still gives the arena it always gave
	for i in (4 if big else 2):
		if not _along_wall() and not _scatter(_barricade, BARRICADE, 0.9):
			_scatter(_barricade, BARRICADE, 0.3)
	for i in (2 if big else 1):
		for d in [[_fire, FIRE], [_powder, Vector2(0.5, 0.5)], [_fire, FIRE]]:
			if not _scatter(d[0], d[1], 1.0):
				_scatter(d[0], d[1], 0.4)
	for i in (3 if big else 1):
		for t in [[0, 0.8], [0, 0.2], [1, 0.5], [1, 0.1], [1, 0.0]]:
			if _scatter(_thicket.bind(THICKETS[t[0]]), THICKETS[t[0]], t[1]):
				break
	if look in FROZEN:
		_freeze()


## Pieces that belong to a special look.
func _theme() -> void:
	if look == "garden":
		_scatter(_cherry, Vector2(1.0, 1.0), 1.5)
		_scatter(_torii, Vector2(2.2, 0.5), 1.2)
		_scatter(_pond, Vector2(2.1, 2.1), 0.4)
		for i in 3:
			_scatter(_lantern, Vector2(0.4, 0.4), 1.2)
	elif look == "christmas":
		_scatter(_christmas_tree, Vector2(1.2, 1.2), 1.4)
		for i in 2:
			_scatter(_reindeer.bind(i == 0), Vector2(0.5, 1.0), 1.2)
			_scatter(_snowman, Vector2(0.6, 0.6), 1.2)


# --- dangers and ice --------------------------------------------------------------------

func _zone(kind: String, size: Vector2, circle := false) -> void:
	zones.append({"kind": kind, "frame": _frame, "half": size, "round": circle})


func _model() -> Node3D:
	var n := Node3D.new()
	n.transform = _frame
	add_child(n)
	return n


## Sharpened stakes leaning out of the castle wall (which is at +Z).
func _stakes() -> void:
	Looks.stakes(_model(), STAKES)
	_zone("spikes", STAKES)
	zones[-1].back = STAKES.y


## A log with stakes through it, in the open. You cannot walk through, only jump over.
func _barricade() -> void:
	_hidden_box(Vector3(0, 0.4, 0), Vector3(BARRICADE.x * 2.0, 0.8, 0.3))
	Looks.barricade(_model(), BARRICADE)
	_zone("spikes", BARRICADE)


## A row of stakes and its twin where the outer wall is free. Returns false if it is not.
func _along_wall() -> bool:
	var reach := int(half - 4.5 - STAKES.x) * 2
	for attempt in 40:
		var q := _rng.randi() % 4
		var at := Vector3(_rng.randi_range(-reach, reach) * 0.5, 0, half - 1.0 - STAKES.y)
		var one := _turned(Vector3.ZERO, q).translated_local(at)
		var a := _footprint(one, STAKES)
		if _taken.any(func(t): return t.intersects(a.grow(0.6))):
			continue
		for f in [one, _turned(Vector3.ZERO, q + 2).translated_local(at)]:
			_frame = f
			_taken.append(_footprint(f, STAKES))
			_stakes()
		return true
	return false


## Rain puts it out, and then it is harmless.
func _fire() -> void:
	Looks.fire_pit(_model(), FIRE.x, look != "rain")
	if look == "ice": # it has melted the ice around it
		Gear.add(_model(), Gear.cyl(MELTED, MELTED, 0.02, 24), Vector3.UP * 0.012, Gear.mat(Color("8d9aa0"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if look != "rain":
		_zone("fire", FIRE, true)


func _powder() -> void:
	_prop(Vector3(0, 0.61, 0), true)
	props[-1].fill_with_powder()


## A frozen lake with a wavy shore. Everything else stands on it or freezes into it.
func _ice(at: Vector3, r: float, waves: Array, quarter := 0) -> void:
	_frame = _turned(at, quarter)
	_zone("ice", Vector2(r, r), true)
	zones[-1].waves = waves
	var shore := PackedVector2Array()
	for i in 72:
		var a := i * TAU / 72.0
		shore.append(Vector2(cos(a), sin(a)) * _shore(zones[-1], a))
	Looks.ice(_model(), shore)
	for z in zones: # a fire melts the ice around it
		if z.kind == "fire" and not zone_at(z.frame.origin, ["ice"]).is_empty():
			var bank := Gear.add(self, Gear.cyl(MELTED, MELTED, 0.02, 24), z.frame.origin + Vector3.UP * 0.02, _material("ground"))
			bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How far the shore of a lake is from its middle in this direction.
static func _shore(z: Dictionary, a: float) -> float:
	return z.half.x * (1.0 + 0.13 * sin(2.0 * a + z.waves[0]) + 0.07 * sin((4.0 if z.half.x > 11.0 else 3.0) * a + z.waves[1]))


## Either one great lake in the middle or two on opposite sides.
func _freeze() -> void:
	var waves := [_rng.randf() * TAU, _rng.randf() * TAU]
	if _rng.randi() % 2:
		_ice(Vector3.ZERO, 18.0 if big else 12.5, waves) # its waves look the same from both sides
		return
	var r := 11.0 if big else 8.0
	var a := _rng.randf() * TAU
	var at := Vector3(cos(a), 0, sin(a)) * (half * 0.52)
	_ice(at, r, waves)
	_ice(-at, r, waves, 2)


## The zone of one of these kinds at this spot on the ground, or {}.
func zone_at(at: Vector3, kinds: Array, margin := 0.0) -> Dictionary:
	if at.y > 0.6:
		return {}
	for z in zones:
		if z.kind not in kinds:
			continue
		var to: Vector3 = z.frame.affine_inverse() * at
		if z.kind == "ice":
			if Vector2(to.x, to.z).length() < _shore(z, atan2(to.z, to.x)) + margin:
				return z
		elif Vector2(to.x, to.z).length() < z.half.x + margin if z.round else (absf(to.x) < z.half.x + margin and absf(to.z) < z.half.y + margin):
			return z
	return {}


## `height`: how far the middle of a crate may be above it.
func on_ice(at: Vector3, height := 0.0) -> bool:
	at.y -= height
	if not zone_at(at, ["wet"]).is_empty(): # the dragon melted it
		return false
	if look == "ice": # all of it, high and low, except around the fires
		return zone_at(at, ["fire"], MELTED - FIRE.x).is_empty()
	return not zone_at(at, ["ice"]).is_empty() and zone_at(at, ["fire"], MELTED - FIRE.x).is_empty()


## The spot in a danger that somebody standing at `at` should be pushed away from.
func heart(z: Dictionary, at: Vector3) -> Vector3:
	if z.round:
		return z.frame.origin
	var to: Vector3 = z.frame.affine_inverse() * at
	return z.frame * Vector3(to.x, 0, z.get("back", 0.0))


func in_water(at: Vector3) -> bool:
	return not zone_at(at, ["water"]).is_empty()


func _tree_hill() -> void:
	_box(Vector3(0, 0.4, 0), Vector3(6, 0.8, 6), "stone")
	for s in [-1.0, 1.0]:
		_box(Vector3(0, 0.2, s * 3.4), Vector3(2, 0.4, 0.8), "stone")
		_prop(Vector3(s * 2.2, 1.4, -s * 2.0), false)
	_tree(0.8)


func _cherry() -> void:
	_tree(0.0)


func _hidden_box(pos: Vector3, size: Vector3, kind := "wood") -> StaticBody3D:
	var b := _box(pos, size, kind)
	b.get_child(1).visible = false
	return b


func _tree(y: float) -> void:
	var b := _hidden_box(Vector3(0, y + 1.5, 0), Vector3(0.6, 3.0, 0.6))
	Looks.cherry_tree(b, _rng)
	trees.append(b)
	Looks.fallen_petals(b, -1.5)


func _torii() -> void:
	for x in [-1.8, 1.8]:
		_box(Vector3(x, 1.7, 0), Vector3(0.34, 3.4, 0.34), "dark")
	var top := _box(Vector3(0, 3.55, 0), Vector3(5.0, 0.3, 0.5), "dark")
	Gear.add(top, Gear.box(5.4, 0.14, 0.62), Vector3(0, 0.22, 0), Gear.mat(Color("2b2524")))
	Gear.add(top, Gear.box(4.0, 0.2, 0.25), Vector3(0, -0.6, 0), _material("dark"))


func _pond() -> void:
	var n := Node3D.new()
	n.transform = _frame
	add_child(n)
	Looks.pond(n)
	_zone("water", Vector2(1.85, 1.85), true)


func _lantern() -> void:
	var b := _hidden_box(Vector3(0, 0.75, 0), Vector3(0.6, 1.5, 0.6))
	Looks.lantern(b)
	lanterns.append({"node": b, "down": false})


## Where the light of a lantern ends up when it falls this way.
func lantern_falls(index: int, way: Vector3) -> Vector3:
	return lanterns[index].node.position * Vector3(1, 0, 1) + way * 1.1


## Runs everywhere: it tips over, and what burned inside burns on the ground, unless that is the pond.
func topple_lantern(index: int, way: Vector3) -> void:
	var l: Dictionary = lanterns[index]
	l.down = true
	var n: Node3D = l.node
	n.collision_layer = 0
	var foot := n.position * Vector3(1, 0, 1)
	var upright := n.basis
	var at := lantern_falls(index, way)
	var tw := n.create_tween()
	tw.tween_method(func(k: float):
		n.transform = Transform3D(Basis(Vector3.UP.cross(way).normalized(), k * 1.5), foot) * Transform3D(upright, Vector3.UP * 0.75),
		0.0, 1.0, TOPPLE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		burst(at + Vector3.UP * 0.2, _material("stone"), 10, 0.1, 3.0)
		if in_water(at):
			return
		_frame = Transform3D(Basis.IDENTITY, at)
		Looks.campfire(_model(), 0.6)
		_zone("fire", Vector2(0.6, 0.6), true))


## Runs everywhere: brick cracks. It takes half as much to bring down, and any weapon will do.
func crack_walls() -> void:
	var dark := Gear.mat(Color("1b1716"))
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		if b.kind != "brick" or b.hp <= 0.0 or b.has("cracked"):
			continue
		b.cracked = true
		b.hp *= 0.5
		b.min = 4.0
		var size: Vector3 = b.node.get_child(0).shape.size
		var along_z := size.z > size.x
		var from := Vector2(-0.35 + i % 3 * 0.3, 0.5)
		for k in 5: # one jagged line from top to bottom
			var to := Vector2(from.x + (0.13 if (k + i) % 2 else -0.11), from.y - 0.2)
			var a := from * Vector2(2.0, size.y)
			var c := to * Vector2(2.0, size.y)
			var mid := (a + c) * 0.5
			var tilt := atan2(c.y - a.y, c.x - a.x)
			var long := a.distance_to(c) + 0.03
			var deep := minf(size.x, size.z) + 0.05
			if along_z:
				Gear.add(b.node, Gear.box(deep, 0.06, long), Vector3(0, mid.y, mid.x), dark, Vector3(-rad_to_deg(tilt), 0, 0))
			else:
				Gear.add(b.node, Gear.box(long, 0.06, deep), Vector3(mid.x, mid.y, 0), dark, Vector3(0, 0, rad_to_deg(tilt)))
			from = to
		burst(b.node.global_position + Vector3.UP * size.y * 0.5, _material("brick"), 5, 0.08, 2.0)


func _reindeer(red_nose: bool) -> void:
	var b := _hidden_box(Vector3(0, 0.85, 0), Vector3(0.6, 1.7, 1.5))
	var d := Looks.reindeer(red_nose)
	d.position.y = -0.85
	b.add_child(d)
	Looks.graze(d, 1.3 if red_nose else 1.8)


## Falls apart at the lightest blow.
func _snowman() -> void:
	var b := _hidden_box(Vector3(0, 0.95, 0), Vector3(0.9, 1.9, 0.9), "snowman")
	Looks.snowman(b)
	b.set_meta("block", blocks.size())
	blocks.append({"node": b, "hp": 8.0, "min": 1.0, "above": -1, "kind": "snowman"})


func _christmas_tree() -> void:
	var b := _hidden_box(Vector3(0, 1.5, 0), Vector3(1.5, 3.0, 1.5))
	var green := Gear.mat(Color("1f5a33"))
	Gear.add(b, Gear.cyl(0.2, 0.24, 0.8), Vector3(0, -1.2, 0), Gear.mat(Color("4a3222")))
	for i in 4:
		Gear.add(b, Gear.cyl(0.1, 1.45 - i * 0.3, 1.5, 14), Vector3(0, -0.2 + i * 0.85, 0), green)
	Gear.add(b, Gear.ball(0.2), Vector3(0, 3.2, 0), Looks.glow(Color("ffe45c")))
	var spots := []
	for i in 60:
		var k := i / 60.0
		var r := 1.45 * (1.0 - k) + 0.12
		spots.append(Vector3(cos(i * 0.75) * r, -0.75 + k * 3.6, sin(i * 0.75) * r))
	_lights(b, spots, 0.07)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc070")
	lamp.light_energy = 2.5
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, 1.5, 0)
	b.add_child(lamp)


## Fairy lights and mistletoe on everything, and somebody in the sky.
func _festoon() -> void:
	for d in decks:
		var n: Node3D = d.node
		var s: Vector3 = d.size * 0.5
		var spots := []
		for z in [-s.z - 0.05, s.z + 0.05]:
			for i in int(s.x / 0.2):
				spots.append(Vector3(-s.x + 0.2 + i * 0.4, -0.12 - absf(sin(i * 0.5)) * 0.22, z))
		_lights(n, spots, 0.05)
		Looks.mistletoe(n, Vector3(minf(1.2, s.x * 0.5), -s.y, 0))
	for q in 4:
		_frame = _turned(Vector3.ZERO, q)
		var spots := []
		for i in int((half - 2.2) / 0.22):
			spots.append(_frame * Vector3(2.2 - half + i * 0.445, 5.3 - absf(sin(i * 0.22)) * 0.8, half - 1.1))
		_lights(self, spots, 0.09)
	_frame = Transform3D.IDENTITY
	var santa := Looks.sleigh()
	add_child(santa)
	Looks.turn_forever(santa, 38.0)


## Coloured bulbs; every second one blinks in turn.
func _lights(parent: Node3D, spots: Array, size: float) -> void:
	if _bulb_mats.is_empty():
		for i in 2:
			var m := Looks.glow(Color.WHITE)
			m.vertex_color_use_as_albedo = true
			m.disable_fog = true
			_bulb_mats.append(m)
			var tw := create_tween().set_loops()
			for dim in [i, 1 - i]:
				tw.tween_property(m, "albedo_color", Color(0.3, 0.3, 0.3) if dim else Color.WHITE, 0.25)
				tw.tween_interval(0.6)
	for half in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Gear.ball(size)
		mm.mesh.radial_segments = 6
		mm.mesh.rings = 4
		mm.instance_count = (spots.size() + 1 - half) / 2
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i * 2 + half]))
			mm.set_instance_color(i, BULBS[(i * 2 + half) % BULBS.size()])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _bulb_mats[half]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)


## Where fighter `i` starts. `camp`: which team's corner (-1: everybody on their own).
func start_of(i: int, camp := -1) -> Vector3:
	if camp < 0:
		return spawns[i % spawns.size()]
	var at: Vector3 = spawns[camp % spawns.size()]
	var ahead := -at.slide(Vector3.UP).normalized()
	return at + ahead.cross(Vector3.UP) * [0.0, 1.25, -1.25][i % 3] - ahead * (1.2 * (i / 3) - (0.6 if big else 0.0))


## Finds a free spot for a piece and its mirror image. Returns false if there is none.
func _scatter(build: Callable, half: Vector2, gap: float) -> bool:
	var reach := int(self.half - 3) * 2 # `half` alone is the piece's size here
	for attempt in 60:
		var at := Vector3(_rng.randi_range(-reach, reach) * 0.5, 0, _rng.randi_range(-reach, reach) * 0.5)
		var q := _rng.randi() % 4
		var one := _turned(at, q)
		var two := _turned(-at, q + 2)
		var a := _footprint(one, half)
		var b := _footprint(two, half)
		var room := Rect2(1 - self.half, 1 - self.half, self.half * 2 - 2, self.half * 2 - 2).grow(-gap)
		if not room.encloses(a) or a.grow(gap).intersects(b) or _taken.any(func(r): return r.intersects(a.grow(gap))):
			continue
		_taken.append(a)
		_taken.append(b)
		for f in [one, two]:
			_frame = f
			build.call()
		return true
	return false


func _turned(at: Vector3, quarter: int) -> Transform3D:
	# exact numbers, so that every computer gets exactly the same arena
	var c: float = [1.0, 0.0, -1.0, 0.0][quarter % 4]
	var s: float = [0.0, 1.0, 0.0, -1.0][quarter % 4]
	return Transform3D(Basis(Vector3(c, 0, -s), Vector3.UP, Vector3(s, 0, c)), at)


func _footprint(frame: Transform3D, half: Vector2, middle := Vector3.ZERO) -> Rect2:
	var at := frame * middle
	var h := (frame.basis * Vector3(half.x, 0, half.y)).abs()
	return Rect2(at.x - h.x, at.z - h.z, h.x * 2, h.z * 2)


## Timber hall: four platforms, each on its own poles.
func _lodge() -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var deck := _deck(Vector3(x * 2.1, 2.25, z * 2.1), Vector3(4.2, 0.3, 4.2))
			_pole(Vector3(x * 3.7, 1.05, z * 3.7), 2.1, deck)
			_pole(Vector3(x * 1.0, 1.05, z * 1.0), 2.1, deck)
			_prop(Vector3(x * 3.2, 3.0, z * 1.6), false)
	for s in [-1.0, 1.0]:
		_ladder(Vector3(s * 2.1, 1.2, s * 4.3), Vector3(1.2, 2.4, 0.2))


## Stone steps to fight over.
func _pyramid() -> void:
	_box(Vector3(0, 0.5, 0), Vector3(6, 1, 6), "stone")
	_box(Vector3(0, 1.6, 0), Vector3(3, 1.2, 3), "stone")
	for s in [-1.0, 1.0]:
		_prop(Vector3(s * 2.3, 1.6, s * 2.3), false)
		_prop(Vector3(s * 0.8, 2.8, -s * 0.8), _rng.randi() % 2 == 0)


## Four walls that meet in the middle, with a gap to slip through.
func _crossing() -> void:
	for s in [-1.0, 1.0]:
		_wall(Vector3(s * 3.3, 0, 0), false, 2, 2, "brick")
		_wall(Vector3(0, 0, s * 3.3), true, 2, 2, "brick")
		_prop(Vector3(s * 3.0, 0.6, -s * 1.2), false)


## Two stone blocks with a wooden bridge between them.
func _bridge() -> void:
	for s in [-1.0, 1.0]:
		_box(Vector3(s * 3.2, 1.2, 0), Vector3(1.6, 2.4, 1.8), "stone")
	var deck := _deck(Vector3(0, 2.25, 0), Vector3(4.8, 0.3, 1.8))
	_pole(Vector3(0, 1.05, 0), 2.1, deck)
	_prop(Vector3(1.2, 3.0, 0), false)


func _lookout() -> void:
	_box(Vector3(0, 1.4, -0.3), Vector3(3.2, 2.8, 3.2), "stone")
	_ladder(Vector3(0, 1.4, 1.45), Vector3(1.2, 2.8, 0.2))
	_prop(Vector3(-0.9, 3.4, -1.2), false)
	_prop(Vector3(0.9, 3.4, -1.2), false)


func _steps() -> void:
	_box(Vector3(-0.7, 0.5, 0.6), Vector3(3, 1, 1.4), "stone")
	_box(Vector3(0.8, 1.0, -0.6), Vector3(1.5, 2, 1.5), "stone")


func _corner(kind: String) -> void:
	_wall(Vector3(0, 0, -2), false, 2, 2 if kind == "brick" else 1, kind)
	_wall(Vector3(-2, 0, 0.25), true, 2, 1, kind)


func _crates() -> void:
	_prop(Vector3(-0.6, 0.56, 0), false)
	_prop(Vector3(0.6, 0.56, 0), false)
	_prop(Vector3(-0.5, 1.67, 0), false)


func _barrel() -> void:
	_prop(Vector3(0, 0.61, 0), true)


func _environment() -> void:
	var l: Array = Looks.LIGHT[look]
	var sun := DirectionalLight3D.new()
	sun.shadow_caster_mask = 0xFFFFF & ~(HIDDEN * 0xFF) # no shadow gives a hidden fighter away
	sun.rotation_degrees = Vector3(l[2], 35, 0)
	sun.light_color = Color(l[0])
	sun.light_energy = l[1]
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(l[3])
	sky_mat.sky_horizon_color = Color(l[4])
	sky_mat.ground_horizon_color = Color(l[5])
	sky_mat.ground_bottom_color = Color("4d4a50")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = l[9]
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(l[5])
	env.fog_density = l[6]
	env.fog_sky_affect = 1.0 if look == "fog" else 0.15
	if look == "christmas": # a night that is still bright enough to fight in
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("7483c4")
		env.glow_enabled = true
		env.glow_intensity = 0.5
	if RenderingServer.get_current_rendering_method() == "gl_compatibility": # old Macs: the same light comes out much brighter
		sun.light_energy *= 0.6
		env.ambient_light_energy *= 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _material(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var base: Array = {
		"ground": [Color.WHITE, Color.WHITE, 0.06], "snowman": [Color("e6edf7"), Color.WHITE, 0.5], "stone": [Color("6b6a70"), Color("96939a"), 0.25],
		"brick": [Color("7d7672"), Color("a59c94"), 0.5], "wood": [Color("6a4527"), Color("94663c"), 0.4],
		"dark": [Color("3d2a1b"), Color("57402c"), 0.4], "bush": [Color("24452c"), Color("4d7a4d"), 0.9],
	}[kind]
	var tint := Looks.tint(look, kind)
	if tint:
		base[0] = Color(tint[0])
		base[1] = Color(tint[1])
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.seed = kind.hash() % 1000
	var ramp := Gradient.new()
	ramp.set_color(0, base[0])
	ramp.set_color(1, base[1])
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = ramp
	if look == "ice" and kind not in ["bush", "snowman"]:
		var frozen := Looks.glaze(tex, base[2], kind in ["ground", "stone"])
		frozen.set_shader_parameter("ground", 1.0 if kind == "ground" else 0.0)
		_mats[kind] = frozen
		return frozen
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = kind in ["ground", "stone"]
	m.uv1_scale = Vector3.ONE * base[2]
	m.roughness = 0.95
	if look == "rain":
		m.roughness = 0.25 if kind == "ground" else 0.5
	_mats[kind] = m
	return m


func _box(pos: Vector3, size: Vector3, kind: String, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Fighter.WORLD
	b.collision_mask = 0
	b.transform = _frame * Transform3D(Basis.from_euler(rot), pos)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	Gear.add(b, Gear.box(size.x, size.y, size.z), Vector3.ZERO, _material(kind))
	add_child(b)
	if _tracking:
		_taken.append(_footprint(b.transform, Vector2(size.x, size.z) * 0.5))
	return b


## Nobody gets onto the outer walls. Only fighters bump into this, arrows and cameras do not.
func _fence(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = Fighter.FENCE
	b.collision_mask = 0
	b.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	add_child(b)


func _tower(pos: Vector3) -> void:
	_box(pos + Vector3.UP * 4, Vector3(4, 8, 4), "stone")
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			_box(pos + Vector3(x, 8.4, z), Vector3(1, 0.8, 1), "stone")


## Walkway along a wall (+Z, turn the frame for the others): ramp at one end, ladder at the other.
## Every pole holds up its own piece, so smashing one drops that piece.
func _balcony() -> void:
	var z := 18.2
	for part in [[-11.0, -7.0, -9.0], [-7.0, -2.5, -5.0], [-2.5, 2.5, 0.0], [2.5, 7.0, 5.0], [7.0, 11.0, 9.0]]:
		var deck := _deck(Vector3((part[0] + part[1]) * 0.5, 2.25, z), Vector3(part[1] - part[0], 0.4, 4))
		_pole(Vector3(part[2], 1.0, 16.5), 2.1, deck)
	var run := 5.0
	_box(Vector3(11 + run * 0.5 - 0.1, 1.13, 18.8), Vector3(sqrt(run * run + 2.45 * 2.45), 0.3, 2.6), "wood", Vector3(0, 0, -atan2(2.45, run)))
	_ladder(Vector3(-11.1, 1.25, z), Vector3(0.2, 2.5, 1.2))
	for x in [-9.0, -5.0, 0.0, 5.0, 9.0]:
		_prop(Vector3(x, 3.05, 16.9), false)


## Platform in the open, with crates on top and room to walk underneath.
func _scaffold() -> void:
	var deck := _deck(Vector3.UP * 2.25, Vector3(3.6, 0.3, 3.6))
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			_pole(Vector3(x, 1.05, z), 2.1, deck)
	_prop(Vector3(-0.8, 3.0, 0.4), false)
	_prop(Vector3(0.8, 3.0, -0.4), false)


func _deck(pos: Vector3, size: Vector3) -> int:
	var b := _box(pos, size, "wood")
	for i in int(size.x / 0.5):
		Gear.add(b, Gear.box(0.03, size.y + 0.02, size.z), Vector3(-size.x * 0.5 + 0.25 + i * 0.5, 0, 0), Gear.mat(Color("2e1f14")))
	if look == "ice":
		Looks.icicles(b, size)
	decks.append({"node": b, "size": size, "down": false})
	return decks.size() - 1


## Rope around the middle marks the poles that can be smashed.
func _pole(pos: Vector3, height: float, deck: int) -> void:
	var b := _box(pos, Vector3(0.4, height, 0.4), "dark")
	for y in [-0.12, 0.0, 0.12]:
		Gear.add(b, Gear.box(0.46, 0.07, 0.46), Vector3(0, y, 0), Gear.mat(Color("d8b87a")))
	b.set_meta("block", blocks.size())
	blocks.append({"node": b, "hp": 30.0, "min": 4.0, "above": -1, "kind": "dark", "deck": deck})


## Who or what is on top of (or below) a platform.
func on_deck(index: int, at: Vector3, below := false, margin := 0.2) -> bool:
	var d: Dictionary = decks[index]
	var home: Transform3D = d.node.get_meta("home", d.node.transform)
	var to: Vector3 = home.affine_inverse() * at
	if absf(to.x) > d.size.x * 0.5 + margin or absf(to.z) > d.size.z * 0.5 + margin:
		return false
	return to.y < -0.8 if below else to.y > 0.0 and to.y < 3.0


## Runs everywhere: the platform creaks and tilts, then comes down.
func drop_deck(index: int) -> void:
	var n: Node3D = decks[index].node
	decks[index].down = true
	n.set_meta("home", n.transform)
	var yaw := n.rotation.y
	var tw := n.create_tween()
	tw.tween_property(n, "rotation", Vector3(0.05, yaw, 0.05), DECK_WARNING)
	tw.tween_property(n, "position:y", 0.25, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n, "rotation", Vector3(0.12, yaw, -0.1), 0.32)
	tw.tween_callback(_shatter_deck.bind(index))


func _shatter_deck(index: int) -> void:
	var n: Node3D = decks[index].node
	var size: Vector3 = decks[index].size
	n.visible = false
	n.collision_layer = 0
	for i in 4:
		var at := n.transform * Vector3(randf_range(-0.4, 0.4) * size.x, 0.2, randf_range(-0.4, 0.4) * size.z)
		burst(at, _material("wood"), 14, 0.3, 5.0)
		Gear.add(self, Gear.box(0.3, 0.06, randf_range(1.0, 2.2)), Vector3(at.x, 0.04 + i * 0.01, at.z), _material("wood"), Vector3(0, randf() * 180, 0))


func _ladder(pos: Vector3, size: Vector3) -> void:
	var b := _box(pos, size, "dark")
	b.add_to_group("climbable")
	b.get_child(1).visible = false
	var along_x := size.x > size.z
	var width := maxf(size.x, size.z)
	for e in [-0.45, 0.45]:
		var p := Vector3(e * width, 0, 0) if along_x else Vector3(0, 0, e * width)
		Gear.add(b, Gear.box(0.1, size.y, 0.1), p, _material("dark"))
	for i in int(size.y / 0.35):
		var r := Vector3(width, 0.06, 0.08) if along_x else Vector3(0.08, 0.06, width)
		Gear.add(b, Gear.box(r.x, r.y, r.z), Vector3(0, -size.y * 0.5 + 0.2 + i * 0.35, 0), _material("wood"))


## Two-storey ruin in the middle: breakable walls below, crates to push off above.
## `gone` is how likely each wall is to be missing already.
func _keep(gone := 0.0) -> void:
	for x in [-3.6, 3.6]:
		for z in [-3.6, 3.6]:
			_box(Vector3(x, 1.5, z), Vector3(0.9, 3, 0.9), "stone")
	_box(Vector3(0, 3.2, 0), Vector3(8.4, 0.4, 8.4), "stone")
	for s in [-1.0, 1.0]:
		if _rng.randf() >= gone:
			_wall(Vector3(s * 3.6, 0, 0), true, 3, 2, "brick")
		for x in [-2.1, 2.1]:
			if _rng.randf() >= gone:
				_wall(Vector3(x, 0, s * 3.6), false, 1, 2, "brick")
		_ladder(Vector3(s * 2.1, 1.7, s * 4.3), Vector3(1.2, 3.4, 0.2))
		_wall(Vector3(0, 3.4, s * 3.9), false, 2, 1, "wood", 0.8)
		_prop(Vector3(s * 3.6, 4.0, 1.8), false)
		_prop(Vector3(s * 3.6, 4.0, -1.8), false)
	_box(Vector3(0, 4.0, 0), Vector3(1.2, 1.2, 1.2), "stone")


func _wall(pos: Vector3, along_z: bool, cols: int, rows: int, kind: String, h := 1.5) -> void:
	var w := 2.0
	for c in cols:
		for r in rows:
			var off := (c - (cols - 1) * 0.5) * w
			var p := pos + (Vector3(0, 0, off) if along_z else Vector3(off, 0, 0)) + Vector3.UP * (r * h + h * 0.5)
			var size := Vector3(0.45, h, w) if along_z else Vector3(w, h, 0.45)
			if kind == "wood":
				size = Vector3(0.2, h, w) if along_z else Vector3(w, h, 0.2)
			var b := _box(p, size, kind)
			b.set_meta("block", blocks.size())
			_wall_detail(b, size, kind, along_z)
			var above := blocks.size() + 1 if r < rows - 1 else -1
			blocks.append({"node": b, "hp": 80.0 if kind == "brick" else 35.0,
				"min": 14.0 if kind == "brick" else 4.0, "above": above, "kind": kind})


## Mortar lines on stone, gaps between planks on wood, so you can tell them apart.
func _wall_detail(b: Node3D, size: Vector3, kind: String, along_z: bool) -> void:
	var w := maxf(size.x, size.z)
	var d := minf(size.x, size.z) + 0.02
	var m := Gear.mat(Color("4b4643") if kind == "brick" else Color("2e1f14"))
	var pieces := [] # centre along the wall, height, width, height size
	if kind == "brick":
		for i in 4:
			var y := -size.y * 0.5 + (i + 0.02) * size.y / 4.0
			pieces.append([0.0, y, w, 0.035])
			for k in 2:
				pieces.append([-w * 0.25 + k * w * 0.5 + (w * 0.2 if i % 2 else 0.0), y + size.y / 8.0, 0.035, size.y / 4.0])
	else:
		for i in 5:
			pieces.append([-w * 0.5 + i * w / 4.0, 0.0, 0.04, size.y])
	for p in pieces:
		var pos := Vector3(0, p[1], p[0]) if along_z else Vector3(p[0], p[1], 0)
		var sz := Vector3(d, p[3], p[2]) if along_z else Vector3(p[2], p[3], d)
		Gear.add(b, Gear.box(sz.x, sz.y, sz.z), pos, m)


func _bush(pos: Vector3) -> void:
	var at := _frame
	_frame = _frame.translated_local(pos)
	_foliage([Vector3(0, 0.7, 0), Vector3(0.8, 0.6, 0.3), Vector3(-0.7, 0.6, -0.4), Vector3(0.2, 0.6, -0.9), Vector3(-0.3, 0.65, 0.8), Vector3(0.1, 1.3, 0.1)], 0.85)
	_zone("bush", Vector2(1.35, 1.35), true)
	covers[-1].zone = zones[-1]
	_frame = at


## Tall and wide enough to creep around in.
func _thicket(size: Vector2) -> void:
	var balls := []
	var wide := 5 if size.x > 2.0 else 3
	for x in wide:
		for z in 3:
			var odd := (x * 7 + z * 5) % 4 * 0.12
			balls.append(Vector3((x - (wide - 1) * 0.5) * 0.95, 0.65 + odd, (z - 1) * 0.95 + (0.2 if x % 2 else -0.1)))
	for x in wide - 1:
		balls.append(Vector3((x - (wide - 2) * 0.5) * 1.05, 1.55 + (x * 3 % 4) * 0.12, 0.3 if x % 2 else -0.3))
	_foliage(balls, 0.9)
	_zone("bush", size - Vector2(0.15, 0.15))
	covers[-1].zone = zones[-1]


## Leaves twice: solid, and see-through for whoever is inside (see Match._part_bushes).
func _foliage(balls: Array, size: float) -> void:
	var c := {"solid": [], "ghost": []}
	if not _mats.has("ghost"):
		var m: StandardMaterial3D = _material("bush").duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.13
		_mats.ghost = m
	for b in balls:
		c.solid.append(Gear.add(self, Gear.ball(size), _frame * b, _material("bush")))
		var g := Gear.add(self, Gear.ball(size), _frame * b, _mats.ghost)
		g.layers = GHOST
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = false
		c.ghost.append(g)
	covers.append(c)


## Leaves shake and a few fall: somebody is in there.
func rustle(i: int) -> void:
	var c: Dictionary = covers[i]
	for n: Node3D in c.solid + c.ghost:
		var home: Vector3 = n.get_meta("home", n.position)
		n.set_meta("home", home)
		var tw := n.create_tween()
		for k in 4:
			tw.tween_property(n, "position", home + Vector3(randf_range(-0.09, 0.09), randf_range(-0.03, 0.06), randf_range(-0.09, 0.09)), 0.07)
		tw.tween_property(n, "position", home, 0.1)
	burst(c.zone.frame.origin + Vector3.UP * 1.9, _material("bush"), 14, 0.11, 3.0)


## The bush somebody stands in: its number, or -1.
func cover_at(at: Vector3) -> int:
	var z := zone_at(at, ["bush"])
	if z:
		for i in covers.size():
			if is_same(covers[i].zone, z):
				return i
	return -1


func _prop(pos: Vector3, barrel: bool) -> void:
	var p := Prop.new()
	if look == "christmas" and not barrel: # presents!
		var k := props.size()
		p.setup(barrel, Gear.mat([Color("b3242a"), Color("1f7a45"), Color("2c5fb3"), Color("e9e4d8")][k % 4]), Gear.mat(Color("f2c84b") if k % 4 < 3 else Color("c62828"), 0.3))
	else:
		p.setup(barrel, _material("wood"), _material("dark"))
	p.transform = _frame * Transform3D(Basis.IDENTITY, pos)
	p.arena = self
	add_child(p)
	props.append(p)
	if _tracking:
		_taken.append(_footprint(p.transform, Vector2(0.55, 0.55)))


## Host only. Returns true if the hit was strong enough to count.
func hit_block(index: int, power: float) -> bool:
	var b: Dictionary = blocks[index]
	if b.hp <= 0.0 or power < b.min:
		return false
	if b.has("piece") and b.kind == "stone" and power < 14.0: # blades only scratch it
		power *= 0.4
	b.hp -= power
	return true


## Runs everywhere.
func break_block(index: int) -> void:
	var b: Dictionary = blocks[index]
	b.hp = 0.0
	b.node.visible = false
	b.node.collision_layer = 0
	burst(b.node.global_position, _material(b.kind), 26, 0.28, 5.0)


## Drops flying away from the blow, and stains where they land.
func bleed(pos: Vector3, away: Vector3, amount: float) -> void:
	var red := _blood_material()
	burst(pos, red, int(clampf(8 + amount, 8, 45)), 0.05, 3.0 + amount * 0.06, away + Vector3.UP * 0.5, 35)
	for i in clampi(int(amount / 6.0) + 1, 1, 6):
		var off := away * randf_range(0.2, 1.8) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		_stain(pos + off, randf_range(0.08, 0.16) + amount * 0.004)


func pool(pos: Vector3) -> void:
	var s := _stain(pos, 0.75)
	if s:
		var full := s.scale
		s.scale = full * 0.1
		s.create_tween().tween_property(s, "scale", full, 2.5).set_ease(Tween.EASE_OUT)


func _blood_material() -> StandardMaterial3D:
	if not _mats.has("blood"):
		_mats.blood = Gear.mat(Color("7d0f0c"), 0.0, 0.3)
	return _mats.blood


func _stain(pos: Vector3, radius: float) -> MeshInstance3D:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.2, pos + Vector3.DOWN * 6.0, Fighter.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit or hit.normal.y < 0.5:
		return null
	# child of what it landed on, so it goes away together with a platform
	var s := Gear.add(hit.collider, Gear.cyl(radius, radius, 0.01, 10), Vector3.ZERO, _blood_material())
	var side: Vector3 = hit.normal.cross(Vector3.FORWARD).normalized()
	s.global_transform = Transform3D(Basis(side, hit.normal, side.cross(hit.normal)), hit.position + hit.normal * randf_range(0.004, 0.012))
	if on_ice(hit.position):
		s.position.y += 0.02
	s.scale = Vector3(randf_range(0.7, 1.3), 1, randf_range(0.7, 1.3))
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stains.append(s)
	if _stains.size() > 150:
		_stains.pop_front().queue_free()
	return s


func clean_blood() -> void:
	for s in _stains:
		s.queue_free()
	_stains.clear()


func burst(pos: Vector3, m: Material, count: int, size: float, speed: float, way := Vector3.UP, spread := 120.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 2.0
	p.direction = way
	p.spread = spread
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.3
	p.mesh = Gear.box(size, size, size)
	p.mesh.material = m
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
