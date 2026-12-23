class_name Crown
extends Node3D
## Steal the crown: whoever wears it scores a point each second, and everybody else is after them.
## A hard blow or a shove makes it fall. The fallen come back after a few seconds.
## The host decides everything in update(); every computer shows it from the events.

const LONGEST := 180.0 # seconds, then whoever has most
const BACK := 4.0 # seconds until the fallen are back
const SAFE := 1.5 # and nobody can hurt them at first
const HARD := 24.0 # damage: more than an ordinary blow with a sword
const FLIGHT := 0.5

var game_match: Match
var goal := 30 if Game.sides() <= 4 else 20 # points to win the round; with many it changes heads all the time
var wearer: Fighter = null
var spot := Vector3.ZERO # where it lies, or is about to land
var points := {} # side -> seconds worn
var worn := {} # fighter id -> the same for each of them
var winner := 0 # fighter id once it is decided, -1 if nobody is left
var moves := 0 # how often it changed heads, for the checks
var _t := 0.0 # since it was put on or fell
var _from := Vector3.ZERO
var _last: Fighter = null # who lost it cannot grab it again at once
var _look: Node3D
var _light := OmniLight3D.new()


## The team, or the fighter if everybody is alone.
static func side(s: Dictionary) -> int:
	return s.team if Game.teams else s.id


func _ready() -> void:
	visible = false # until the fight starts
	_look = model()
	add_child(_look)
	_light.light_color = Color("ffd76a")
	_light.light_energy = 1.4
	_light.omni_range = 4.0
	_light.position.y = 0.6
	add_child(_light)


## A golden band with points and stones, wide enough to fit over any hat.
static func model() -> Node3D:
	var n := Node3D.new()
	var gold := Gear.mat(Color("ffc93c"), 0.9)
	gold.emission_enabled = true
	gold.emission = Color("c98a10")
	gold.emission_energy_multiplier = 0.55
	Gear.add(n, Gear.cyl(0.235, 0.22, 0.09, 20), Vector3.ZERO, gold)
	for i in 8:
		var a := i * TAU / 8.0
		var out := Vector3(sin(a), 0, cos(a))
		Gear.add(n, Gear.cyl(0.0, 0.062, 0.15, 5), out * 0.215 + Vector3.UP * 0.11, gold)
		Gear.add(n, Gear.ball(0.024), out * 0.222 + Vector3.UP * 0.19, gold)
		Gear.add(n, Gear.ball(0.026), out * 0.232, Looks.glow([Color("e0304a"), Color("3f8cff")][i % 2]))
	return n


# --- host only -----------------------------------------------------------------------

func begin() -> void:
	Game.event.rpc("crown_off", [middle() + Vector3.UP * 5.0, middle()])


func update(dt: float) -> void:
	_t += dt
	_bring_back(dt)
	if wearer and (wearer.state == Fighter.DEAD or Game.slot(wearer.id).is_empty()):
		_fall_off(Vector3.ZERO)
	if wearer:
		var key := side(wearer.info)
		var before := int(points.get(key, 0.0))
		points[key] = points.get(key, 0.0) + dt
		worn[wearer.id] = worn.get(wearer.id, 0.0) + dt
		if int(points[key]) != before:
			Game.event.rpc("crown_points", [key, int(points[key])])
	else:
		_lie()
	_decide()


func _lie() -> void:
	if _t < FLIGHT:
		return
	var best: Fighter = null
	var least := 1.0
	for f: Fighter in game_match.fighters.values():
		var to := f.global_position - spot
		var d := Vector2(to.x, to.z).length()
		if f.state in [Fighter.DEAD, Fighter.STUN] or d > least or absf(to.y) > 1.3 or f == _last and _t < 1.2:
			continue
		best = f
		least = d
	if best:
		moves += 1
		Game.event.rpc("crown_on", [best.id])
	elif _t > 12.0 or not game_match.arena.zone_at(spot, ["fire", "spikes"], 0.3).is_empty(): # nobody gets there
		if spot.distance_to(middle()) > 1.0:
			Game.event.rpc("crown_off", [spot, middle()])
		_t = FLIGHT
	else: # what it lay on may have broken away
		var under := _floor(spot + Vector3.UP * 0.4)
		if under != Vector3.INF and under.y < spot.y - 0.25:
			Game.event.rpc("crown_off", [spot, under])


## A blow has landed on somebody. Is it hard enough to knock the crown off?
func struck(f: Fighter, by: Fighter, result: String, dealt: float, pushed := false) -> void:
	if f != wearer or _t < 1.0 or result not in ["hit", "guardbreak"]:
		return
	if pushed or result == "guardbreak" or dealt >= HARD or by and by.heavy and by.state == Fighter.ATTACK:
		_fall_off((f.global_position - by.global_position).slide(Vector3.UP).normalized() if by else Vector3.ZERO)


func _fall_off(way: Vector3) -> void:
	var from := wearer.global_position + Vector3.UP * 1.7
	if way == Vector3.ZERO:
		way = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	Game.event.rpc("crown_off", [from, _landing(from, way)])


## Somewhere people can get to: not behind a wall, in a fire or outside.
func _landing(from: Vector3, way: Vector3) -> Vector3:
	var arena := game_match.arena
	for turn in [0.0, 0.5, -0.5, 1.1, -1.1, 1.9, -1.9, PI]:
		for far in [3.4, 2.0]:
			var over: Vector3 = from + way.rotated(Vector3.UP, turn) * far
			if maxf(absf(over.x), absf(over.z)) > arena.half - 1.3 or not wearer._ray(from, over, Fighter.WORLD).is_empty():
				continue
			var at := _floor(over)
			if at != Vector3.INF and arena.zone_at(at, ["fire", "spikes"], 0.7).is_empty():
				return at
	var here := _floor(from)
	return here if here != Vector3.INF and arena.zone_at(here, ["fire", "spikes"], 0.3).is_empty() else middle()


func _floor(from: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 20.0, Fighter.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit and hit.position.y > -1.0 else Vector3.INF


## The free place on the ground closest to the centre.
func middle() -> Vector3:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.7
	q.shape = ball
	q.collision_mask = Fighter.WORLD
	for i in 90:
		var at := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * sqrt(i) * 0.9
		q.transform.origin = at + Vector3.UP * 0.95
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() and game_match.arena.zone_at(at, ["fire", "spikes"], 1.0).is_empty():
			return at + Vector3.UP * 0.02
	return Vector3.UP * 0.02


func _bring_back(dt: float) -> void:
	for f: Fighter in game_match.fighters.values():
		f.safe = 0.0 if f.state == Fighter.ATTACK else f.safe - dt
		if f.state != Fighter.DEAD or f.state_t < BACK or Game.slot(f.id).is_empty():
			continue
		var at := _way_in(f)
		f.rotation.y = atan2(at.x, at.z)
		f.revive(f.max_hp, at)
		f.ammo = int(f.main_st.get("ammo", 0))
		f.safe = SAFE
		Game.event.rpc("crown_back", [f.id, at, f.rotation.y])


## The starting place furthest from everybody who would be waiting there.
func _way_in(f: Fighter) -> Vector3:
	var best := -INF
	var at := Vector3.ZERO
	for p: Vector3 in game_match.arena.spawns:
		var room := 18.0
		for o: Fighter in game_match.fighters.values():
			if o != f and o.state != Fighter.DEAD:
				var d := o.global_position.distance_to(p)
				room = minf(room, d if not o.is_friend(f) else d * 4.0)
		room += randf() * 2.0
		if room > best:
			best = room
			at = p
	return at


func _decide() -> void:
	var here := game_match.fighters.values().filter(func(f): return not Game.slot(f.id).is_empty())
	if here.is_empty():
		winner = -1
	elif here.all(func(f): return f.is_friend(here[0])): # the others have left
		winner = here[0].id
	var most := 0.0
	var first := -1
	for key in points:
		if points[key] > most:
			most = points[key]
			first = key
	if winner == 0 and (most >= goal or most > 0.0 and game_match.clock > Match.COUNTDOWN + LONGEST):
		var side_of := here.filter(func(f): return side(f.info) == first)
		if side_of:
			winner = wearer.id if wearer in side_of else side_of[0].id


# --- every computer --------------------------------------------------------------------

func on_event(kind: String, d: Array) -> void:
	match kind:
		"crown_on":
			wearer = game_match.fighters.get(d[0])
			if not wearer:
				return
			_t = 0.0
			wearer.crowned = true
			_look.reparent(wearer.rig._head, false)
			_look.transform = Transform3D(Basis.from_euler(Vector3(-0.08, 0, 0.06)), Vector3(0, 0.28, 0))
			_light.visible = false
			Sfx.play("crown", -4.0)
			wearer.rig.flash(Color("ffe08a"))
			game_match.feed.append([Time.get_ticks_msec(), wearer, null, "crown"])
			for v in game_match.views:
				if v.fighter == wearer:
					v.crowned_t = 2.0
		"crown_off":
			if wearer:
				_last = wearer
				wearer.crowned = false
				Sfx.play("clink", 0.0)
				game_match.arena.burst(d[0], Gear.mat(Color("ffd27a")), 14, 0.05, 5.0)
			wearer = null
			visible = true
			_t = 0.0
			_from = d[0]
			spot = d[1]
			_look.reparent(self, false)
			_light.visible = true
			_show()
		"crown_points":
			points[d[0]] = maxf(points.get(d[0], 0.0), d[1])
			var left: int = goal - d[1]
			if left > 0 and left <= 5:
				Sfx.play("tick", -4.0)
			if left == 5:
				var s := {}
				for x in Game.slots:
					if side(x) == d[0]:
						s = x
						break
				if s:
					game_match._tell_all("%s: 5 SECONDS!" % Game.side_name(s).to_upper(), 1.6)
		"crown_back":
			var f: Fighter = game_match.fighters.get(d[0])
			if not f:
				return
			f.place(d[1], d[2])
			f.rig.flash(Color("bfe8ff"))
			Sfx.play("go", -14.0)
			for v in game_match.views:
				if v.fighter == f:
					v.come_back(d[1], d[2])


func _process(dt: float) -> void:
	if not Game.is_host():
		_t += dt
	_show()


func _show() -> void:
	if wearer:
		return
	var k := clampf(_t / FLIGHT, 0.0, 1.0)
	global_position = _from.lerp(spot, k) + Vector3.UP * (sin(k * PI) * 1.3 + k * 0.45)
	_look.transform = Transform3D(Basis.from_euler(Vector3((1.0 - k) * 9.0 + 0.15, Time.get_ticks_msec() * 0.0015, 0)).scaled(Vector3.ONE * 1.5), Vector3.UP * k * sin(Time.get_ticks_msec() * 0.003) * 0.07)


## Where to look for it.
func shown_at() -> Vector3:
	return wearer.shown_position() + Vector3.UP * (2.5 if Game.twist != "heads" else 3.0) if wearer else global_position + Vector3.UP * 0.6
