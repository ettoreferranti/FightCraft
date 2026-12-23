class_name Castle
extends Node3D
## Hold the castle: build walls, gates, towers and ballistas around the treasure, then defend it
## against waves of raiders. Between waves there is time to mend and to build more. It ends when
## the treasure is gone. The host decides everything; every computer shows it from the events.

# size: what it covers on the ground and how high it is. toil: how much a raider would rather walk
# (metres) than hack through half a metre of it.
const PIECES := {
	"fence": {"name": "Palisade", "cost": 4, "hp": 110.0, "size": Vector3(2, 2.2, 0.3), "kind": "wood", "toil": 14.0, "about": "Cheap. Raiders can climb over it."},
	"wall": {"name": "Stone wall", "cost": 8, "hp": 420.0, "size": Vector3(2, 3.1, 0.5), "kind": "stone", "toil": 45.0, "about": "Too high to climb. Hammers break it."},
	"gate": {"name": "Gate", "cost": 10, "hp": 300.0, "size": Vector3(2, 2.9, 0.3), "kind": "wood", "toil": 22.0, "about": "Your side walks and strikes through it."},
	"tower": {"name": "Tower", "cost": 22, "hp": 550.0, "size": Vector3(2, 3.5, 2), "kind": "stone", "toil": 60.0, "about": "Climb up to shoot. A ballista fits on top."},
	"ballista": {"name": "Ballista", "cost": 20, "hp": 140.0, "size": Vector3(1.2, 1.0, 1.2), "kind": "wood", "toil": 16.0, "about": "Shove button to man it, attack to shoot."},
}
const ORDER := ["fence", "wall", "gate", "tower", "ballista", "mend"]
const FIRST := 75.0 # seconds to build before the first wave
const PAUSE := 40.0 # and between waves
const GOLD := 100.0
const THEFT := 1.2 # gold a second for each raider at the treasure
const GRAB := 2.1 # how close they have to be
const BACK := 6.0 # seconds until a fallen defender is back
const GONE := 3.0 # and until a fallen raider can be somebody new
const KEEP_FREE := 2.0 # around the treasure
const RELOAD := 2.2
const BOLT := 20 # kind of arrow
const BOLT_SPEED := 44.0
const BOLT_DAMAGE := 75.0
const TOP := 3.5 # of a tower
const WAYS := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]

var game_match: Match
var arena: Arena
var building := true
var wave := 0 # the one that is coming or attacking
var held := 0 # waves survived
var left := FIRST # seconds to build
var supplies := 0
var gold := GOLD
var sides: Array = [] # where they come from, see WAYS
var to_come := 0 # raiders of this wave not here yet
var agreed := {} # fighter id -> does not need more time
var lost := false
var crews := {} # block of a ballista -> fighter id
var loads := {} # block of a ballista -> seconds until it can shoot
var _posts := {} # ballista -> the computer fighter who wants it
var tally := {"shots": 0, "hits": 0, "smashed": 0} # for the checks
var _late := 0.0 # seconds since the last raider of this wave came in
var _next_in := 0.0
var _begun := false
var _pile: Node3D


static var _meshes := {}


static func reach(half: float) -> float:
	return half * 0.6 # how far from the treasure one may build


static func way_in(half: float, side: int) -> Vector3:
	return WAYS[side] * (half - 3.0) + Vector3.UP * 0.05


func _ready() -> void:
	arena = game_match.arena
	_pile = treasure()
	add_child(_pile)


# --- what the pieces look like ------------------------------------------------------------

## [mesh, place, material] of every part. Materials by name, so that they fit the weather.
static func _parts(kind: String) -> Array:
	var out := []
	var put := func(mesh: Mesh, at: Vector3, m: String, rot := Vector3.ZERO) -> void:
		out.append([mesh, Transform3D(Basis.from_euler(rot * PI / 180.0), at), m])
	match kind:
		"fence":
			for i in 6:
				var x := -0.835 + i * 0.334
				var h: float = [2.0, 1.9, 2.05, 1.95, 2.02, 1.88][i]
				put.call(Gear.cyl(0.16, 0.17, h, 7), Vector3(x, h * 0.5, 0), "wood")
				put.call(Gear.cyl(0.0, 0.16, 0.26, 7), Vector3(x, h + 0.13, 0), "wood")
			for y in [0.6, 1.5]:
				put.call(Gear.box(2.0, 0.12, 0.08), Vector3(0, y, 0.18), "dark")
		"wall":
			put.call(Gear.box(2.0, 2.7, 0.5), Vector3(0, 1.35, 0), "stone")
			put.call(Gear.box(2.0, 0.3, 0.62), Vector3(0, 0.15, 0), "stone")
			for x in [-0.72, 0.0, 0.72]:
				put.call(Gear.box(0.44, 0.4, 0.5), Vector3(x, 2.9, 0), "stone")
		"gate":
			for x in [-0.88, 0.88]:
				put.call(Gear.box(0.26, 2.9, 0.5), Vector3(x, 1.45, 0), "stone")
			put.call(Gear.box(2.0, 0.35, 0.55), Vector3(0, 2.75, 0), "wood")
		"bars": # the part of the gate that goes up
			for i in 5:
				put.call(Gear.box(0.1, 2.5, 0.1), Vector3(-0.6 + i * 0.3, 1.3, 0), "dark")
			for y in [0.5, 1.25, 2.0]:
				put.call(Gear.box(1.5, 0.1, 0.13), Vector3(0, y, 0), "dark")
		"tower":
			put.call(Gear.box(2.0, 3.2, 2.0), Vector3(0, 1.6, 0), "stone")
			put.call(Gear.box(2.2, 0.35, 2.2), Vector3(0, 0.17, 0), "stone")
			put.call(Gear.box(3.0, 0.3, 3.0), Vector3(0, 3.35, 0), "wood")
			for x in [-1.2, 1.2]:
				for z in [-1.2, 1.2]:
					put.call(Gear.box(0.14, 0.8, 0.14), Vector3(x * 0.93, 2.85, z * 0.93), "dark", Vector3(z * 22, 0, -x * 22))
			for r in [Vector3(0, 0, -1.42), Vector3(-1.42, 0, 0), Vector3(1.42, 0, 0)]:
				for k in [-1.0, 0.0, 1.0]:
					var along := Vector3(k, 0, 0) if r.x == 0.0 else Vector3(0, 0, k)
					put.call(Gear.box(0.55 if r.x == 0.0 else 0.16, 0.55, 0.16 if r.x == 0.0 else 0.55), r + along + Vector3.UP * 3.77, "wood")
		"ballista":
			put.call(Gear.box(1.1, 0.14, 0.2), Vector3(0, 0.07, 0), "dark")
			put.call(Gear.box(0.2, 0.14, 1.1), Vector3(0, 0.07, 0), "dark")
			put.call(Gear.box(0.2, 0.8, 0.2), Vector3(0, 0.45, 0), "wood")
		"bow": # the part of the ballista that turns, pointing at -Z
			put.call(Gear.box(0.18, 0.14, 1.7), Vector3(0, 0, 0.05), "wood")
			for s in [-1.0, 1.0]:
				put.call(Gear.box(0.75, 0.1, 0.12), Vector3(s * 0.42, 0.06, -0.52), "dark", Vector3(0, -s * 22, 0))
				put.call(Gear.box(0.02, 0.02, 0.95), Vector3(s * 0.38, 0.1, 0.06), "stone", Vector3(0, s * 53, 0))
			put.call(Gear.cyl(0.03, 0.03, 1.3, 6), Vector3(0, 0.12, -0.2), "wood", Vector3(90, 0, 0))
			put.call(Gear.cyl(0.0, 0.07, 0.2, 5), Vector3(0, 0.12, -0.95), "stone", Vector3(-90, 0, 0))
	return out


## One mesh for the whole piece: castles have many of them.
static func mesh_of(kind: String) -> Array:
	if not _meshes.has(kind):
		var tools := {}
		for p in _parts(kind):
			if not tools.has(p[2]):
				tools[p[2]] = SurfaceTool.new()
				tools[p[2]].begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[p[2]].append_from(p[0], 0, p[1])
		var mesh := ArrayMesh.new()
		for m in tools:
			tools[m].commit(mesh)
		_meshes[kind] = [mesh, tools.keys()]
	return _meshes[kind]


## With the arena's materials, or all in one (for the ghost of a piece not built yet).
static func model(kind: String, materials: Callable) -> MeshInstance3D:
	var made := mesh_of(kind)
	var n := MeshInstance3D.new()
	n.mesh = made[0]
	for i in made[1].size():
		n.set_surface_override_material(i, materials.call(made[1][i]))
	if kind == "gate":
		var bars := model("bars", materials)
		bars.name = "Bars"
		n.add_child(bars)
	elif kind == "ballista":
		var bow := model("bow", materials)
		bow.name = "Bow"
		bow.position.y = 0.95
		n.add_child(bow)
	return n


static func treasure() -> Node3D:
	var n := Node3D.new()
	var wood := Gear.mat(Color("6b4022"))
	var gold_mat := Gear.mat(Color("ffc93c"), 0.9, 0.3)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("c98a10")
	gold_mat.emission_energy_multiplier = 0.5
	Gear.add(n, Gear.box(1.3, 0.6, 0.8), Vector3(0, 0.3, 0), wood)
	Gear.add(n, Gear.box(1.3, 0.12, 0.8), Vector3(0, 0.92, -0.38), wood, Vector3(-65, 0, 0))
	for x in [-0.5, 0.5]:
		Gear.add(n, Gear.box(0.1, 0.63, 0.84), Vector3(x, 0.31, 0), gold_mat)
	var heap := Node3D.new()
	heap.name = "Heap"
	n.add_child(heap)
	Gear.add(heap, Gear.ball(0.5), Vector3(0, 0.55, 0), gold_mat).scale = Vector3(1.1, 0.5, 0.7)
	for i in 14:
		var a := i * 2.4
		Gear.add(heap, Gear.cyl(0.09, 0.09, 0.03, 10), Vector3(cos(a) * (0.75 + i % 3 * 0.14), 0.03, sin(a) * (0.6 + i % 4 * 0.13)), gold_mat, Vector3(i * 7 % 20, 0, i * 11 % 24))
	var light := OmniLight3D.new()
	light.light_color = Color("ffd76a")
	light.omni_range = 5.0
	light.position.y = 1.6
	n.add_child(light)
	return n


# --- where things may stand -----------------------------------------------------------------

static func frame_of(at: Vector3, rot: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, (rot % 4) * PI / 2.0), at)


static func ground_of(kind: String, at: Vector3, rot: int) -> Rect2:
	var size: Vector3 = PIECES[kind].size
	var h := Vector2(size.x, size.z) * 0.5
	if rot % 2:
		h = Vector2(h.y, h.x)
	return Rect2(Vector2(at.x, at.z) - h, h * 2.0)


## A ballista goes on top of a tower if one is there.
func settle(kind: String, at: Vector3) -> Vector3:
	at = Vector3(roundf(at.x), 0.0, roundf(at.z))
	if kind == "ballista":
		for i in arena.pieces:
			var b: Dictionary = arena.blocks[i]
			if b.hp > 0.0 and b.piece == "tower" and Vector2(b.at.x - at.x, b.at.z - at.z).length() < 1.6:
				return Vector3(b.at.x, TOP, b.at.z)
	return at


## Empty if it may stand there, else why not.
func trouble(kind: String, at: Vector3, rot: int) -> String:
	if supplies < PIECES[kind].cost:
		return "Not enough supplies"
	var ground := ground_of(kind, at, rot)
	var most := reach(arena.half)
	if maxf(absf(at.x), absf(at.z)) > most:
		return "Too far from the treasure"
	if ground.intersects(Rect2(-KEEP_FREE, -KEEP_FREE, KEEP_FREE * 2.0, KEEP_FREE * 2.0)):
		return "Too close to the treasure"
	for i in arena.pieces:
		var b: Dictionary = arena.blocks[i]
		if b.hp <= 0.0 or at.y > 1.0 and b.piece == "tower":
			continue
		var both := ground.intersection(ground_of(b.piece, b.at, b.rot))
		if both.get_area() > 0.27: # corners and crossings may share a little
			return "Something stands there"
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ground.size.x - 0.1, 1.2, ground.size.y - 0.1)
	q.shape = box
	q.transform.origin = Vector3(at.x, at.y + 0.9, at.z)
	q.collision_mask = Fighter.WORLD | Fighter.PROPS | Fighter.FIGHTERS
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 16):
		if hit.collider is Fighter:
			return "Somebody stands there"
		if not hit.collider.has_meta("block"):
			return "Something stands there"
	return ""


## The piece somebody looks at, or -1.
func looked_at(from: Vector3, way: Vector3) -> int:
	var q := PhysicsRayQueryParameters3D.create(from, from + way * 10.0, Fighter.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_meta("block"):
		var i: int = hit.collider.get_meta("block")
		if arena.blocks[i].has("piece"):
			return i
	return -1


static func mend_cost(b: Dictionary) -> int:
	return ceili(PIECES[b.piece].cost * (1.0 - b.hp / b.max) * 0.6)


# --- host only ---------------------------------------------------------------------------------

func defenders() -> Array:
	return game_match.fighters.values().filter(func(f): return not f.info.has("foe") and not Game.slot(f.id).is_empty())


func raiders() -> Array:
	return game_match.fighters.values().filter(func(f): return f.info.has("foe"))


func update(dt: float) -> void:
	if not _begun:
		_begun = true
		supplies = 90 + 20 * mini(defenders().size(), 5)
		_build_time(FIRST)
	if lost:
		return
	_crew(dt)
	_bring_back()
	if building:
		left -= dt
		var people := defenders().filter(func(f): return not f.info.bot)
		if left <= 0.0 or people and people.all(func(f): return agreed.has(f.id)):
			_attack()
		return
	_next_in -= dt
	_late = _late + dt if to_come <= 0 else 0.0
	if to_come > 0 and _next_in <= 0.0:
		for f: Fighter in raiders():
			if f.state == Fighter.DEAD and (f.absent or f.state_t > GONE):
				_send(f)
				break
	var here := raiders().filter(func(f): return f.state != Fighter.DEAD)
	for f: Fighter in here:
		if f.state in [Fighter.IDLE, Fighter.ATTACK, Fighter.BLOCK] and Vector2(f.global_position.x, f.global_position.z).length() < GRAB and f.global_position.y < 1.2:
			var before := ceili(gold)
			gold = maxf(0.0, gold - THEFT * dt)
			if ceili(gold) != before:
				Game.event.rpc("castle_gold", [gold])
	if gold <= 0.0:
		lost = true
	elif to_come <= 0 and here.is_empty():
		held = wave
		supplies += 30 + 8 * wave + 10 * mini(defenders().size(), 5)
		for f: Fighter in defenders():
			if f.state != Fighter.DEAD:
				f.hp = f.max_hp
				f.ammo = int(f.main_st.get("ammo", 0))
		_build_time(PAUSE)


func _build_time(time: float) -> void:
	wave += 1
	var from := [0, 1, 2, 3]
	from.shuffle()
	sides = from.slice(0, clampi(1 + (wave - 1) / 2, 1, 4))
	left = time
	_tell(true)


## The other computers know from the first event.
func _begun_here() -> bool:
	return wave > 0


func _tell(peace: bool) -> void:
	Game.event.rpc("castle_phase", [peace, wave, left, supplies, sides, gold, held])


## How many raiders a wave has, and how tough they are.
static func strength(number: int, people: int) -> Dictionary:
	return {"count": roundi((2.0 + number * 1.2) * (0.6 + 0.4 * people)), "hp": minf(45.0 + number * 9.0, 140.0), "level": clampi((number - 1) / 2, 0, 3)}


func _attack() -> void:
	to_come = strength(wave, defenders().size()).count
	_next_in = 0.5
	_tell(false)


func _send(f: Fighter) -> void:
	var s := strength(wave, defenders().size())
	to_come -= 1
	_next_in = randf_range(0.5, 1.6)
	var side: int = sides.pick_random()
	var at: Vector3 = way_in(arena.half, side) + WAYS[(side + 1) % 4] * randf_range(-2.0, 2.0)
	f.info.level = s.level
	f.rotation.y = atan2(at.x, at.z)
	Game.event.rpc("castle_in", [f.id, at, f.rotation.y, s.hp])
	f.revive(s.hp, at)


func _bring_back() -> void:
	for f: Fighter in defenders():
		if f.state == Fighter.DEAD and f.state_t > (BACK if not building else 1.0):
			var at := home_of(f)
			f.revive(f.max_hp, at)
			f.ammo = int(f.main_st.get("ammo", 0))
			Game.event.rpc("castle_back", [f.id, at, atan2(-at.x, -at.z)])


## Everybody has a place next to the treasure.
func home_of(f: Fighter) -> Vector3:
	return arena.spawns[f.id % arena.spawns.size()]


## Whom the computer fighters on our side go for: only raiders close to the castle.
func threats() -> Array:
	var walls := arena.pieces.filter(func(i): return arena.blocks[i].hp > 0.0 and arena.blocks[i].piece in ["fence", "wall", "gate"])
	var far := reach(arena.half) + 3.0
	if _late > 25.0 and raiders().filter(func(f): return f.state != Fighter.DEAD).size() < 4: # go and look for the rest
		far = 99.0
	elif walls.size() >= 8: # stay behind them
		far = 2.2
		for i in walls:
			far = maxf(far, Vector2(arena.blocks[i].at.x, arena.blocks[i].at.z).length() + 1.2)
	return raiders().filter(func(f): return f.state != Fighter.DEAD and f.global_position.length() < far)


## Somebody wants to build, mend or take something away.
func ask(f: Fighter, what: String, d: Array) -> void:
	if not _begun or lost or f.state == Fighter.DEAD or f.info.has("foe"):
		return
	if what == "ready":
		if building and not agreed.has(f.id):
			Game.event.rpc("castle_ready", [f.id])
		return
	if not building:
		return
	if what == "build" and d.size() == 3 and d[0] is String and PIECES.has(d[0]) and d[1] is Vector3 and d[1].is_finite() and d[2] is int:
		var at := settle(d[0], d[1])
		if at.distance_to(f.global_position) < 14.0 and trouble(d[0], at, posmod(d[2], 4)) == "":
			supplies -= PIECES[d[0]].cost
			Game.event.rpc("castle_built", [d[0], at, posmod(d[2], 4), supplies])
	elif what in ["mend", "remove"] and d.size() == 1 and d[0] is int and d[0] in arena.pieces:
		var b: Dictionary = arena.blocks[d[0]]
		if b.hp <= 0.0:
			return
		if what == "remove":
			for i in _on_top(d[0]) + [d[0]]:
				var x: Dictionary = arena.blocks[i]
				supplies += int(PIECES[x.piece].cost * x.hp / x.max)
				Game.event.rpc("castle_gone", [i, supplies])
		elif b.hp < b.max and supplies >= mend_cost(b):
			supplies -= mend_cost(b)
			Game.event.rpc("castle_mend", [d[0], supplies])


func _on_top(index: int) -> Array:
	var b: Dictionary = arena.blocks[index]
	return arena.pieces.filter(func(i): return b.piece == "tower" and arena.blocks[i].hp > 0.0 and arena.blocks[i].piece == "ballista" and arena.blocks[i].at.y > 1.0 and Vector2(arena.blocks[i].at.x - b.at.x, arena.blocks[i].at.z - b.at.z).length() < 0.5)


## Ballistas: the shove button takes hold of one and lets go, attack shoots.
func _crew(dt: float) -> void:
	for i in loads:
		loads[i] -= dt
	for i in crews.keys():
		var f: Fighter = game_match.fighters.get(crews[i])
		if not f or f.state in [Fighter.DEAD, Fighter.STUN] or arena.blocks[i].hp <= 0.0 or f._queued in [Dev.SHOVE, Dev.JUMP, Dev.DODGE]:
			if f:
				f._queued = -1
			Game.event.rpc("castle_crew", [i, -1])
		elif f._queued == Dev.LIGHT:
			f._queued = -1
			if loads.get(i, 0.0) <= 0.0:
				loads[i] = RELOAD
				_shoot(i, f)
	for f: Fighter in defenders():
		if f._queued == Dev.SHOVE and f.manning < 0 and f.state == Fighter.IDLE:
			var i := ballista_near(f)
			if i >= 0:
				f._queued = -1
				Game.event.rpc("castle_crew", [i, f.id])


## People may take a ballista over from a computer fighter.
func _bot_at(i: int) -> bool:
	var who: Fighter = game_match.fighters.get(crews.get(i, -1))
	return who != null and who.info.bot


## A computer fighter on our side at a ballista, or on the way to one. False: it fights as usual.
func crew_bot(b: Bot, dt: float) -> bool:
	var f := b._f
	if lost or f.state == Fighter.DEAD or building and left > 12.0:
		return false
	var near := threats().filter(func(r): return r.global_position.distance_to(f.global_position) < 3.0)
	if near: # hand to hand now
		if f.manning >= 0:
			Game.event.rpc("castle_crew", [f.manning, -1])
		return false
	if f.manning >= 0:
		_aim_bot(b, f)
		return true
	for i in _posts.keys():
		var who: Fighter = game_match.fighters.get(_posts[i])
		if arena.blocks[i].hp <= 0.0 or not who or who.state == Fighter.DEAD or who == f:
			_posts.erase(i)
	for i in arena.pieces:
		var x: Dictionary = arena.blocks[i]
		if x.piece != "ballista" or x.hp <= 0.0 or crews.has(i) or _posts.has(i):
			continue
		_posts[i] = f.id
		if f.global_position.distance_to(x.at) < 1.7 and f.grounded:
			b._press(Dev.SHOVE)
			f.set_input(Vector2.ZERO, f.in_yaw, 0.0, 0, b._presses)
		else:
			b.walk_to(x.at + frame_of(Vector3.ZERO, x.rot).basis.z * 1.05, dt)
		return true
	return false


func _aim_bot(b: Bot, f: Fighter) -> void:
	var best: Fighter = null
	var from := f.global_position + Vector3.UP * PlayerView.seat_of().y
	for r: Fighter in raiders():
		if r.state == Fighter.DEAD or best and r.global_position.distance_to(from) > best.global_position.distance_to(from):
			continue
		var q := PhysicsRayQueryParameters3D.create(from, r.center(), Fighter.WORLD, _own(f.manning))
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			best = r
	if not best:
		f.set_input(Vector2.ZERO, f.in_yaw, f.in_pitch, 0, b._presses)
		return
	var goal: Vector3 = best.center() + best.velocity * (from.distance_to(best.center()) / BOLT_SPEED) * (0.4 + 0.2 * f.info.level)
	var to: Vector3 = goal - from - Basis(Vector3.UP, f.in_yaw).x * PlayerView.seat_of().x
	var yaw := atan2(-to.x, -to.z)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	if loads.get(f.manning, 0.0) <= 0.0 and absf(angle_difference(yaw, f.in_yaw)) < 0.05:
		b._press(Dev.LIGHT)
	f.set_input(Vector2.ZERO, rotate_toward(f.in_yaw, yaw, 0.06), move_toward(f.in_pitch, pitch, 0.06), 0, b._presses)


func ballista_near(f: Fighter) -> int:
	for i in arena.pieces:
		var b: Dictionary = arena.blocks[i]
		if b.piece == "ballista" and b.hp > 0.0 and (not crews.has(i) or not f.info.bot and _bot_at(i)) and f.global_position.distance_to(b.at) < 1.9:
			return i
	return -1


## What its bolts fly past: the ballista, and the tower it stands on.
func _own(index: int) -> Array[RID]:
	var out: Array[RID] = [arena.blocks[index].node.get_rid()]
	for i in arena.pieces:
		if arena.blocks[i].piece == "tower" and _on_top(i).has(index):
			out.append(arena.blocks[i].node.get_rid())
	return out


func _shoot(index: int, f: Fighter) -> void:
	var look := Basis.from_euler(Vector3(f.in_pitch, f.in_yaw, 0))
	var from: Vector3 = arena.blocks[index].at + Vector3.UP * 1.1 - look.z * 1.0
	var seat := PlayerView.seat_of()
	var pivot := f.global_position + seat.y * Vector3.UP + look.x * seat.x
	var goal := pivot - look.z * 45.0
	var q := PhysicsRayQueryParameters3D.create(pivot - look.z * 1.5, goal, 7, _own(index) + [f.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.position.distance_to(pivot) > 3.0:
		goal = hit.position
	var time := from.distance_to(goal) / BOLT_SPEED
	tally.shots += 1
	game_match._arrow_id += 1
	Game.event.rpc("arrow", [game_match._arrow_id, f.id, from, (goal - from).normalized() * BOLT_SPEED + Vector3.UP * 3.5 * Twists.gravity() * time, BOLT_DAMAGE, BOLT])
	game_match._arrows[game_match._arrow_id].hit = _own(index)


# --- every computer ----------------------------------------------------------------------------

func on_event(kind: String, d: Array) -> void:
	match kind:
		"castle_phase":
			var over_now: bool = d[0] and d[1] > 1
			building = d[0]
			wave = d[1]
			left = d[2]
			supplies = d[3]
			sides = d[4]
			gold = d[5]
			held = d[6]
			agreed.clear()
			if over_now:
				Sfx.play("win", -4.0)
				game_match._tell_all("WAVE %d BEATEN!" % held, 2.0)
			elif not building:
				Sfx.play("roar", -8.0)
				game_match._tell_all("WAVE %d!" % wave, 1.6)
		"castle_ready":
			agreed[d[0]] = true
			Sfx.play("clink", -6.0)
		"castle_built":
			_put_up(d[0], d[1], d[2])
			supplies = d[3]
			Sfx.play("thud", -4.0)
			arena.burst(d[1] + Vector3.UP * 0.4, arena._material(PIECES[d[0]].kind), 12, 0.12, 3.0)
		"castle_gone":
			supplies = d[1]
			arena.blocks[d[0]].hp = 0.0
			arena.blocks[d[0]].node.visible = false
			arena.blocks[d[0]].node.collision_layer = 0
			broken(d[0])
			Sfx.play("creak", -6.0)
		"castle_mend":
			arena.blocks[d[0]].hp = arena.blocks[d[0]].max
			supplies = d[1]
			Sfx.play("clang", -8.0)
			arena.burst(arena.blocks[d[0]].at + Vector3.UP * 1.2, Gear.mat(Color("ffd27a")), 14, 0.05, 3.0)
		"castle_in":
			var f: Fighter = game_match.fighters.get(d[0])
			if f:
				f.absent = false
				f.visible = true
				f.max_hp = d[3]
				f.hp = d[3]
				f.place(d[1], d[2])
		"castle_back":
			var f: Fighter = game_match.fighters.get(d[0])
			if f:
				f.place(d[1], d[2])
				f.rig.flash(Color("bfe8ff"))
				for v in game_match.views:
					if v.fighter == f:
						v.come_back(d[1], d[2])
		"castle_gold":
			gold = d[0]
			Sfx.play("clink", -9.0)
		"castle_crew":
			var was: Fighter = game_match.fighters.get(crews.get(d[0], -1))
			if was:
				was.manning = -1
			crews.erase(d[0])
			var f: Fighter = game_match.fighters.get(d[1])
			if f:
				crews[d[0]] = d[1]
				f.manning = d[0]
			Sfx.play("creak", -10.0)


func _put_up(kind: String, at: Vector3, rot: int) -> void:
	var p: Dictionary = PIECES[kind]
	var b := StaticBody3D.new()
	b.collision_layer = Fighter.WORLD
	b.collision_mask = 0
	b.transform = frame_of(at, rot)
	var boxes := [[p.size, Vector3.UP * p.size.y * 0.5]]
	if kind == "tower":
		boxes = [[Vector3(2, 3.2, 2), Vector3(0, 1.6, 0)], [Vector3(3, 0.3, 3), Vector3(0, 3.35, 0)], [Vector3(3, 0.5, 0.16), Vector3(0, 3.75, -1.42)],
			[Vector3(0.16, 0.5, 3), Vector3(-1.42, 3.75, 0)], [Vector3(0.16, 0.5, 3), Vector3(1.42, 3.75, 0)]]
	for x in boxes:
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = x[0]
		cs.position = x[1]
		b.add_child(cs)
	var look := model(kind, arena._material)
	look.name = "Look"
	b.add_child(look)
	var index := arena.blocks.size()
	b.set_meta("block", index)
	arena.add_child(b)
	var block := {"node": b, "hp": p.hp, "max": p.hp, "min": 0.0, "above": -1, "kind": p.kind, "piece": kind, "at": at, "rot": rot, "ladder": null}
	arena.blocks.append(block)
	arena.pieces.append(index)
	if kind == "tower":
		arena._frame = b.transform
		arena._ladder(Vector3(0, 1.75, 1.61), Vector3(1.1, 3.5, 0.2))
		arena._frame = Transform3D.IDENTITY
		block.ladder = arena.get_child(-1)
	elif kind == "ballista" and at.y > 1.0: # falls with the tower
		for i in arena.pieces:
			if arena.blocks[i].piece == "tower" and arena.blocks[i].hp > 0.0 and Vector2(arena.blocks[i].at.x - at.x, arena.blocks[i].at.z - at.z).length() < 0.5:
				arena.blocks[i].above = index
	elif kind == "gate":
		for f: Fighter in game_match.fighters.values():
			if not f.info.has("foe"):
				f.add_collision_exception_with(b)
	_changed(block)


func _changed(b: Dictionary) -> void:
	if game_match.paths:
		game_match.paths.touch(b.at, maxf(PIECES[b.piece].size.x, 3.4 if b.piece == "tower" else 0.0) * 0.5 + 0.8, 0.05)


## A piece is gone, by force or taken away.
func broken(index: int) -> void:
	var b: Dictionary = arena.blocks[index]
	if b.ladder:
		b.ladder.queue_free()
		b.ladder = null
	if crews.has(index):
		on_event("castle_crew", [index, -1])
	_changed(b)


func _process(dt: float) -> void:
	if not Game.is_host():
		left -= dt
		for i in loads:
			loads[i] -= dt
	_pile.get_node("Heap").scale = Vector3.ONE * lerpf(0.05, 1.0, gold / GOLD)
	for f: Fighter in game_match.fighters.values(): # the fallen raiders make room for new ones
		if f.info.has("foe") and f.state == Fighter.DEAD and f.state_t > GONE - 0.5:
			f.visible = false
	for i in arena.pieces:
		var b: Dictionary = arena.blocks[i]
		if b.hp <= 0.0:
			continue
		if b.piece == "gate":
			var near := game_match.fighters.values().any(func(f): return not f.info.has("foe") and f.state != Fighter.DEAD and f.shown_position().distance_to(b.at) < 1.9)
			var bars: Node3D = b.node.get_node("Look/Bars")
			bars.position.y = move_toward(bars.position.y, 1.9 if near else 0.0, dt * 9.0)
		elif b.piece == "ballista":
			var f: Fighter = game_match.fighters.get(crews.get(i, -1))
			var bow: Node3D = b.node.get_node("Look/Bow")
			if f:
				bow.global_basis = bow.global_basis.orthonormalized().slerp(Basis.from_euler(Vector3(f.in_pitch, f.in_yaw, 0)), 1.0 - exp(-dt * 18.0))
