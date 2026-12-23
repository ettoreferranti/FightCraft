class_name Match
extends Node3D
## One round: spawns the arena and fighters, applies the rules on the host,
## and shows the results of host events on every computer.

const COUNTDOWN := 3.2

var arena: Arena
var fighters := {} # id -> Fighter
var bots: Array = []
var paths: Paths = null # the map computer fighters find their way with (host only)
var record: Recorder = null
var squads: Array = [] # computer fighters who play together
var beaten := {} # fighter id -> ids of those they defeated
var views: Array = []
var clock := 0.0
var over := false
var _over_t := 0.0
var _winner := -1
var _crown_out := false
var _tick := 0
var _arrows := {} # id -> {node, pos, vel, owner, dmg, t}
var _arrow_id := 0
var _falling: Array = [] # [index, time] of blocks about to collapse
var _last_count := 99
var _drops: Array = [] # platforms coming down: {deck, at, by, hurt}
var flasks := {} # id -> node: healing flasks dropped by the defeated
var _flask_id := 0
var crown: Crown = null # when that is what they fight for
var castle: Castle = null # when they hold one together
var boss: Boss = null # the giant Santa or the dragon, in a boss fight

const FLASK_HEAL := 50.0
const FUSE := 1.5
const BLAST := 4.0 # how far a powder barrel reaches
const OMEN := 1.3 # seconds between the ring on the ground and the lightning
const BOLT := 1.8
const SCORCH := 3.0 # every half second on fire

var fuses := {} # index of a lit powder barrel -> [seconds left, who lit it]
var omens: Array = [] # [place, seconds left] of lightning about to strike
var _next_bolt := 9.0

# Earthquakes in the Japanese garden: first a warning, then the ground shakes.
const RUMBLE := 2.0
const QUAKE := 3.0
var _next_quake := randf_range(15.0, 20.0)
var _quake := -1.0 # seconds since the warning, or -1
var _quake_plan: Array = [] # [when, what to do], in order
var _doomed: Array = [] # platforms that will fall, they creak during the warning
var _tripped := {}
var _step := 0.0
var _tremble := 0.0 # every computer: how long the picture still shakes
var _rings: Array = []


func _ready() -> void:
	arena = Arena.new()
	arena.seed_no = Game.arena_seed
	arena.look = Game.look
	arena.big = Game.big
	arena.castle = Game.castle
	add_child(arena)
	var camps := [] # teams in the order they appear, so that the first two start opposite each other
	var members := {}
	for i in Game.slots.size():
		var s: Dictionary = Game.slots[i]
		var f: Fighter = {"santa": Boss, "dragon": Dragon}.get(s.get("foe", ""), Fighter).new()
		f.setup(s, Game.color_of(s))
		if Game.costume(s):
			f.rig.dress_up(Game.costume(s))
		if Game.twist == "heads":
			f.rig.big_head()
		f.arena = arena
		f.match_ref = self
		add_child(f)
		var p := arena.start_of(i)
		if Game.teams:
			if s.team not in camps:
				camps.append(s.team)
			p = arena.start_of(members.get(s.team, 0), camps.find(s.team))
			members[s.team] = members.get(s.team, 0) + 1
		elif Game.boss_fight:
			p = arena.start_of(0, 1) if s.has("foe") else arena.start_of(i, 0)
		if s.get("foe", "") == "raider":
			p = Castle.way_in(arena.half, i % 4)
		f.place(p, atan2(p.x, p.z))
		fighters[s.id] = f
		if f is Boss:
			boss = f
		elif s.bot and Game.is_host():
			bots.append(Raider.new(f) if s.get("foe", "") == "raider" else Bot.new(f))
		if s.get("foe", "") in ["elf", "raider"]: # until Santa calls, or their wave comes
			f.absent = true
			f.visible = false
			f.die()
	if Game.royal:
		crown = Crown.new()
		crown.game_match = self
		add_child(crown)
	if Game.castle:
		castle = Castle.new()
		castle.game_match = self
		add_child(castle)
	squads = Squad.form(self)
	record = Recorder.of(self)
	for p in arena.props:
		p.crushed.connect(_on_crushed)
	if Game.look == "rain":
		Sfx.ambience("rain")


func _exit_tree() -> void:
	if record:
		record.save()
	Sfx.ambience("")


func set_input(id: int, move: Vector2, yaw: float, pitch: float, held: int, presses: PackedByteArray) -> void:
	if fighters.has(id):
		fighters[id].set_input(move, yaw, pitch, held, presses)


func drop_fighter(id: int) -> void:
	if fighters.has(id):
		if fighters[id].state != Fighter.DEAD:
			fighters[id].felled_by = -1
			fighters[id].felled_how = "left"
		fighters[id].die()


func _physics_process(dt: float) -> void:
	clock += dt
	_move_arrows(dt)
	if not Game.is_host():
		return
	var live := clock > COUNTDOWN
	if bots:
		if not paths:
			paths = Paths.new(arena)
		paths.update(dt)
	if live and not over:
		for s in squads:
			s.update(dt)
	for b in bots:
		if live:
			if castle and not b is Raider:
				if not castle.crew_bot(b, dt):
					b.update(dt, castle.threats() if not over else [])
			elif not castle or b._f.state != Fighter.DEAD:
				b.update(dt, fighters.values() if not (over and (crown or castle)) else [])
	if castle and live and not over:
		castle.update(dt)
	for f: Fighter in fighters.values():
		f.active = live
		f.simulate(dt)
		if f.global_position.y < -8.0 and f.state != Fighter.DEAD:
			f.felled_by = f.pushed_by if f.pushed_age < 4.0 else -1
			f.felled_how = "fell"
			f.die()
			if Game.boss_fight: # so that they can be helped up
				f.place(arena.start_of(0, 0), 0.0)
	for b in _falling.duplicate():
		if clock >= b[1]:
			_falling.erase(b)
			_collapse(b[0])
	_fall_decks()
	_drink_flasks()
	if live and not over: # the winner is safe
		_dangers(dt)
		if boss:
			_help_up(dt)
		if crown:
			if not _crown_out:
				_crown_out = true
				crown.begin()
			crown.update(dt)
	_tell_fallen()
	if record and live and not over:
		record.update(dt)
	var alive := fighters.values().filter(func(f): return f.state != Fighter.DEAD)
	if not over and (crown.winner != 0 if crown else castle.lost if castle else _one_side(alive)):
		over = true
		if record: # the last blow too
			record.update(1.0)
		_over_t = 0.0
		_winner = crown.winner if crown else castle.raiders()[0].id if castle else alive[0].id if alive else -1
		Game.event.rpc("over", [_winner])
	elif over:
		_over_t += dt
		if _over_t > 4.0:
			set_physics_process(false)
			alive = fighters.values().filter(func(f): return f.state != Fighter.DEAD)
			Game.finish_round.call_deferred(_winner if crown or castle else alive[0].id if alive else -1)
			return
	_tick += 1
	if Game.online and _tick % 2 == 0:
		_send_snapshot()


func _one_side(alive: Array) -> bool:
	return alive.is_empty() or alive.all(func(f): return Game.same_side(f.info, alive[0].info))


# --- boss fight (host only) ---------------------------------------------------------

## A teammate next to somebody who fell helps them up again; two are twice as fast.
func _help_up(dt: float) -> void:
	for f: Fighter in fighters.values():
		if not can_be_helped(f):
			continue
		var near := fighters.values().filter(func(x): return x.state in [Fighter.IDLE, Fighter.BLOCK] and helps(x, f)).size()
		f.help = f.help + dt * near / Boss.HELP_TIME if near else maxf(0.0, f.help - dt * 0.25)
		if f.help >= 1.0:
			f.revive(Boss.HELPED_AT)
			Game.event.rpc("boss_help", [f.id])


func can_be_helped(f: Fighter) -> bool:
	return boss != null and f.state == Fighter.DEAD and f.state_t > 1.0 and not f.info.has("foe") and not Game.slot(f.id).is_empty()


func helps(x: Fighter, f: Fighter) -> bool:
	var to := x.global_position - f.global_position
	return x != f and x.state != Fighter.DEAD and x.is_friend(f) and Vector2(to.x, to.z).length() < 1.7 and absf(to.y) < 1.5


func call_elves(by: Boss) -> void:
	var places := []
	for f: Fighter in fighters.values():
		if f.absent and f.state == Fighter.DEAD:
			for i in 12: # next to him, with some room
				var at := by.global_position * Vector3(1, 0, 1) + Vector3.FORWARD.rotated(Vector3.UP, (places.size() * 5 + i) * TAU / 12.0) * 2.8
				if absf(at.x) < arena.half - 2.0 and absf(at.z) < arena.half - 2.0 and not by._ray(at + Vector3.UP * 2.0, at + Vector3.UP * 0.2, Fighter.WORLD):
					f.revive(f.max_hp, at + Vector3.UP * 0.05)
					places.append(at)
					break
	Game.event.rpc("boss_elves", [places])


const HOW := {"SCORCHED!": "dragon fire", "FIREBALL!": "fireball", "TAIL!": "tail", "DROPPED!": "dropped", "SPIKED!": "spikes", "BURNT!": "fire", "BOOM!": "powder", "SKEWERED!": "ballista", "CRUSHED!": "crushed", "LIGHTNING!": "lightning",
	"STOMPED!": "stomp", "MERRY CHRISTMAS!": "present"}
var feed: Array = [] # [when, who fell, who did it or null, how], newest last
var _fallen := {}


## Tells everybody who defeated whom. Looks for the fallen, so that no way to fall is forgotten.
func _tell_fallen() -> void:
	for f: Fighter in fighters.values():
		if f.state != Fighter.DEAD:
			_fallen.erase(f.id)
		elif not _fallen.has(f.id) and not f.absent:
			_fallen[f.id] = true
			if f.info.get("foe", "") == "raider": # too many for the list
				continue
			if f.info.get("foe", "") != "elf" or boss and boss.state != Fighter.DEAD: # they only give up with Santa
				Game.event.rpc("fell", [f.id, f.felled_by, f.felled_how])


# --- rules (host only) ------------------------------------------------------------

## Can a weapon driven straight down reach this fighter?
func below(a: Fighter, f: Fighter) -> bool:
	var to := f.spot(a.global_position) - a.global_position
	return Vector2(to.x, to.z).length() < 1.0 + a.st.reach * 0.25 + f.girth and to.y < 1.0 and to.y > -(a.st.tip + 1.1 + f.extra)


func melee(a: Fighter, done: Array, first: bool) -> void:
	var fwd := a.forward()
	var mods := a.strike_mods()
	for f: Fighter in fighters.values():
		if a.is_friend(f) or f in done or f.state == Fighter.DEAD:
			continue
		var to := f.spot(a.global_position) - a.global_position
		var flat := Vector3(to.x, 0, to.z)
		if a.dir == Fighter.PLUNGE:
			if not below(a, f):
				continue
		elif flat.length() - f.girth > a.st.reach - (Gear.CHAIN_LENGTH if a.st.whirl else 0.0) + mods[2] + 0.45 or to.y > 1.9 or to.y < -2.6 - f.extra:
			continue
		if a.dir != Fighter.PLUNGE and flat.length() > 0.5 and rad_to_deg(fwd.angle_to(flat)) > a.st.arc * mods[1] * 0.5 + 10.0:
			continue
		if a._ray(a.center(), f.aim_point(a.global_position), Fighter.WORLD):
			continue
		done.append(f)
		strike(a, f, a.damage_out(), a.global_position, a.st.knock * mods[3] * (1.5 if a.heavy else 1.0), _pierce(a, f), a.st.guard + mods[4])
	if not first:
		return
	# walls and crates, once per swing
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.55
	q.shape = ball
	q.collision_mask = Fighter.WORLD | Fighter.PROPS
	q.exclude = [a.get_rid()]
	var seen := {}
	for d in [0.6, a.st.reach * 0.6, a.st.reach]:
		var at: Vector3 = a.center() + fwd * d
		if a.dir == Fighter.PLUNGE:
			at = a.center() + fwd * 0.5 + Vector3.DOWN * minf(d, 1.2)
		q.transform = Transform3D(Basis(), at)
		for hit in get_world_3d().direct_space_state.intersect_shape(q, 12):
			seen[hit.collider] = true
	var clinked := false
	for body in seen:
		if _hit_thing(a, body, 1.0) and not clinked:
			clinked = true
			Game.event.rpc("clink", [a.center() + fwd * minf(a.st.reach, 1.0)])


## Returns true if it was something breakable that shrugged the blow off.
func _hit_thing(a: Fighter, body: Node3D, power: float) -> bool:
	if body in a.get_collision_exceptions(): # through the bars of your own gate
		return false
	if body is Prop:
		var up := 0.9 if a.dir == Fighter.RISE else 0.25
		body.shove(a.id, (a.forward() + Vector3.UP * up) * body.mass * 2.5 * a.st.knock * power)
		light(body, a.id)
		Game.event.rpc("thud", [body.global_position])
	elif body.has_meta("block"):
		return not _damage_block(body.get_meta("block"), a.st.structure * power * (1.75 if a.heavy else 1.0), a.id)
	return false


## The head of a chain weapon going round: whoever is inside its circle is hit and pushed out, about twice a second.
func whirl(a: Fighter) -> void:
	for f: Fighter in fighters.values():
		var to := f.spot(a.global_position) - a.global_position
		if a.is_friend(f) or f.state == Fighter.DEAD or clock - a.whirled.get(f.id, -9.0) < 0.55:
			continue
		if Vector2(to.x, to.z).length() - f.girth > a.whirl_reach() + 0.3 or to.y > 1.9 or to.y < -1.6 - f.extra or a._ray(a.center(), f.aim_point(a.global_position), Fighter.WORLD):
			continue
		f.swept = true
		if strike(a, f, a.damage_out(), a.global_position, a.st.knock * a.strike_mods()[3], _pierce(a, f)) != "miss":
			a.whirled[f.id] = clock
		f.swept = false
		if a.state != Fighter.ATTACK: # parried
			return


## Let go: straight ahead, at the first one in the way.
func lash(a: Fighter, done: Array, first: bool) -> void:
	var fwd := a.forward()
	var best: Fighter = null
	var least: float = a.st.reach + 0.45
	for f: Fighter in fighters.values():
		var to := f.spot(a.global_position) - a.global_position
		var ahead := fwd.dot(to.slide(Vector3.UP))
		if a.is_friend(f) or f.state == Fighter.DEAD or ahead < 0.0 or ahead - f.girth > least or to.y > 1.9 or to.y < -2.0 - f.extra:
			continue
		if (to.slide(Vector3.UP) - fwd * ahead).length() > 0.65 + f.girth or a._ray(a.center(), f.aim_point(a.global_position), Fighter.WORLD):
			continue
		best = f
		least = ahead - f.girth
	if done.is_empty() and best:
		done.append(best)
		var mods := a.strike_mods()
		strike(a, best, a.damage_out(), a.global_position, a.st.knock * mods[3] * (1.0 + a.charge * 0.5), _pierce(a, best), a.st.guard + mods[4])
	if not first or best:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	q.shape = ball
	q.collision_mask = Fighter.WORLD | Fighter.PROPS
	q.exclude = [a.get_rid()]
	for i in range(1, ceili(a.st.reach / 0.7) + 1): # the first thing it meets
		var at: Vector3 = a.center() + fwd * minf(i * 0.7, a.st.reach)
		q.transform = Transform3D(Basis(), at)
		var hits := get_world_3d().direct_space_state.intersect_shape(q, 8).filter(func(h): return h.collider is Prop or h.collider.has_meta("block"))
		for h in hits:
			if _hit_thing(a, h.collider, 1.0 + a.charge * 0.5):
				Game.event.rpc("clink", [at])
		if hits:
			return


## Chain weapons hit where the swinging head really is, harder the faster it flies.
func chain_sweep(a: Fighter, from: Vector3, to: Vector3, dt: float, done: Array) -> void:
	var speed := from.distance_to(to) / dt
	if speed < 4.0:
		return
	var power := clampf(speed / 17.0, 0.5, 1.2)
	var mods := a.strike_mods()
	for f: Fighter in fighters.values():
		if a.is_friend(f) or f in done or f.state == Fighter.DEAD:
			continue
		var feet := f.spot(a.global_position) + Vector3.UP * 0.3
		var near := Geometry3D.get_closest_points_between_segments(from, to, feet, feet + Vector3.UP * (1.4 + f.extra))
		if near[0].distance_to(near[1]) > 0.8 + f.girth or a._ray(a.center(), f.aim_point(a.global_position), Fighter.WORLD):
			continue
		done.append(f)
		strike(a, f, a.damage_out() * power, a.global_position, a.st.knock * mods[3] * power, _pierce(a, f), a.st.guard + mods[4])
		a.rig.bounce_ball()
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.25
	q.shape = ball
	q.collision_mask = Fighter.WORLD | Fighter.PROPS
	q.transform = Transform3D(Basis(), to)
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var body: Node3D = hit.collider
		if body in done or not (body is Prop or body.has_meta("block")):
			continue
		done.append(body)
		if _hit_thing(a, body, power):
			Game.event.rpc("clink", [to])
		a.rig.bounce_ball()


## Armour against this weapon: thin blades (the katana) cut badly through metal.
func _pierce(a: Fighter, f: Fighter) -> float:
	return a.st.pierce - f.st.def * (a.st.armor_weak - 1.0)


## Returns what happened, like Fighter.take_hit.
func strike(a: Fighter, f: Fighter, dmg: float, from: Vector3, knock: float, pierce := 0.0, guard := 0.0, with := "") -> String:
	if a and not with:
		with = String(Gear.part(a.info.loadout, "head").name).to_lower()
	if a and a.info.bot:
		dmg *= Bot.LEVELS[a.info.get("level", Game.bot_level)].damage
	var note := ""
	var plain := dmg
	var surprise := a != null and a.surprises()
	if f is Dragon:
		if f.at_head(from):
			dmg *= 1.5
			note = "HEAD!"
	elif f.state != Fighter.BLOCK and not (a and a.whirling()) and f.forward().dot((f.global_position - from).slide(Vector3.UP).normalized()) > 0.5:
		dmg *= 1.6
		note = "BACKSTAB!"
	if a and a.st.ranged <= 0.0 and a.is_falling_attack():
		dmg *= 2.2 if Game.twist == "heads" else 1.5
		note = "BONK!" if Game.twist == "heads" else "DEATH FROM ABOVE!"
	elif Game.twist == "heads" and a and a.st.ranged <= 0.0 and a.dir == Fighter.CHOP:
		dmg *= 1.35
		note = "BONK!"
	if surprise: # instead of the other bonuses, not on top
		dmg = maxf(dmg, plain * 1.8)
		note = "SURPRISE!"
	var r := _hurt(f, dmg, from, knock, pierce, guard, note, true, a if a and a.st.ranged <= 0.0 else null)
	if surprise and r == "hit" and not f is Boss:
		f.startled()
	if a and r == "kill":
		_credit(a.id, f)
		f.felled_by = a.id
		f.felled_how = with
	elif a and r in ["hit", "guardbreak"]:
		_pushed(f, a)
	return r


## Whoever stands in a bush can look out of it; for everybody else it stays solid.
func _part_bushes() -> void:
	var inside := {} # bush -> its layer
	for k in views.size():
		var i := arena.cover_at(views[k].subject.global_position) if is_instance_valid(views[k].subject) else -1
		if i >= 0 and not inside.has(i):
			inside[i] = Arena.PARTED << (k % 4)
		views[k].look_from(i >= 0, inside.get(i, 0))
	for i in arena.covers.size():
		var layer: int = inside.get(i, 1)
		if arena.covers[i].solid[0].layers == layer:
			continue
		for n in arena.covers[i].solid:
			n.layers = layer
		for n in arena.covers[i].ghost:
			n.visible = layer != 1


## Whoever sends somebody into a danger gets the credit for what it does.
func _pushed(f: Fighter, by: Fighter) -> void:
	f.pushed_by = by.id
	f.pushed_age = 0.0


func _credit(by: int, f: Fighter) -> void:
	var a: Fighter = fighters.get(by)
	if a and not a.is_friend(f):
		if not (crown or castle) or f.id not in beaten.get(a.id, []): # they come back: each counts once
			beaten.get_or_add(a.id, []).append(f.id)
		f.felled_by = a.id
		a.stamina = 100.0 # the winner of a fight gets a second wind, so a third player cannot just pick them off


func _hurt(f: Fighter, dmg: float, from: Vector3, knock: float, pierce: float, guard: float, note: String, blockable := true, a: Fighter = null) -> String:
	var before := f.hp
	var r := f.take_hit(dmg, from, knock, pierce, guard, blockable)
	if r == "miss":
		return r
	if r == "kill":
		_drop_flask(f)
		f.felled_how = HOW.get(note, "")
		f.felled_by = a.id if a else (boss.id if boss and note in ["", "STOMPED!", "MERRY CHRISTMAS!", "SCORCHED!", "FIREBALL!", "TAIL!", "DROPPED!", "GRABBED!"] else -1)
	if r == "parry":
		note = "PARRY!"
		if a:
			a.parried()
	elif r == "guardbreak":
		note = "GUARD BROKEN!"
	elif r == "block" and a and a.st.tangle and not a.whirling() and f.tangle():
		note = "TANGLED!"
	elif r == "hit" and f.held_on and note == "":
		note = "UNSTOPPABLE!"
	if a:
		if a.dir == Fighter.RISE and r == "hit": # upward cuts lift people off their feet
			f.velocity.y = 5.5
			f.grounded = false
	Game.event.rpc("hit", [f.id, before - f.hp, r, note, a.id if a else -1])
	if crown:
		crown.struck(f, a, r, before - f.hp)
	return r


## The defeated drop a healing flask on the ground for whoever gets there first.
func _drop_flask(f: Fighter, beside := Vector3.ZERO) -> void:
	if Game.boss_fight and not f.info.has("foe"): # they can be helped up instead
		return
	if (crown or castle) and flasks.size() >= 3 or castle and randf() < 0.5: # people fall all the time
		return
	var q := PhysicsRayQueryParameters3D.create(f.center() + beside, f.center() + beside + Vector3.DOWN * 14.0, Fighter.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit:
		return
	_flask_id += 1
	Game.event.rpc("flask", [_flask_id, hit.position])


func _drink_flasks() -> void:
	for id in flasks.keys():
		var at: Vector3 = flasks[id].global_position
		for f: Fighter in fighters.values():
			var to := f.global_position - at
			if f.state != Fighter.DEAD and f.hp < f.max_hp and not f.info.has("foe") and Vector2(to.x, to.z).length() < 0.9 and absf(to.y) < 1.2:
				var before := f.hp
				f.hp = minf(f.max_hp, f.hp + FLASK_HEAL)
				Game.event.rpc("drink", [id, f.id, f.hp - before])
				break


func shove(a: Fighter) -> void:
	var fwd := a.forward()
	for f: Fighter in fighters.values():
		var to := f.spot(a.global_position) - a.global_position
		if not a.is_friend(f) and f.state != Fighter.DEAD and to.length() < 1.9 + f.girth and fwd.dot(to.normalized()) > 0.4:
			var r := f.take_hit(3.0, a.global_position, 2.6, 0.0, 0.0, false)
			if r != "miss":
				_pushed(f, a)
				if r == "kill":
					_drop_flask(f)
					_credit(a.id, f)
					f.felled_how = "shove"
				Game.event.rpc("hit", [f.id, 3.0, r, "", a.id])
				if crown:
					crown.struck(f, a, r, 3.0, true)
	for p in arena.props:
		var to := p.global_position - a.center()
		if to.length() < 2.0 and fwd.dot(to.slide(Vector3.UP).normalized()) > 0.3:
			p.shove(a.id, (fwd + Vector3.UP * 0.2) * p.mass * 5.0)
			light(p, a.id)
			Game.event.rpc("thud", [p.global_position])


func _on_crushed(f: Fighter, p: Prop, speed: float) -> void:
	if f is Boss and p.shover < 0: # crates falling on him are nothing
		return
	if fighters.has(p.shover) and f.is_friend(fighters[p.shover]):
		return
	if _hurt(f, speed * 4.5, p.global_position, 1.6, 0.2, 0.0, "CRUSHED!", false) == "kill" and fighters.has(p.shover) and p.shover != f.id:
		f.felled_by = p.shover


# --- dangers of the arena ---------------------------------------------------------

func _dangers(dt: float) -> void:
	for f: Fighter in fighters.values():
		if f.state == Fighter.DEAD or f is Boss: # he does not even notice
			continue
		var by := f.pushed_by if f.pushed_age < 1.5 else -1
		var z := arena.zone_at(f.global_position, ["spikes", "fire"], 0.1)
		if z and z.kind == "fire":
			if f.state != Fighter.DODGE: # you can roll through
				if f.burning <= 0.0:
					f.burnt_by = by
					Game.event.rpc("sizzle", [f.id, "ON FIRE!"])
				f.burning = maxf(f.burning, 4.0 if by >= 0 else 2.5)
		elif z and f.spike_wait <= 0.0:
			# wading in hurts, being sent there hurts a lot
			var r := _hurt(f, 30.0 if by >= 0 else 8.0, arena.heart(z, f.global_position), 1.3, 0.2, 0.0, "SPIKED!", false)
			if r != "miss":
				f.spike_wait = 0.9
				f.pushed_age = 9.0 # one shove, one big wound
			if r == "kill":
				_credit(by, f)
		_burn(f, dt)
	for i in fuses.keys():
		if fuses.has(i): # one explosion can set off the next
			fuses[i][0] -= dt
			if fuses[i][0] <= 0.0:
				_explode(i)
	for p in arena.props:
		if p.powder and not p.gone:
			if arena.zone_at(p.global_position + Vector3.DOWN * 0.6, ["fire"], 0.4):
				light(p, p.shover, 0.3)
			for f: Fighter in fighters.values():
				if f.burning > 0.0 and f.global_position.distance_to(p.global_position) < 1.5:
					light(p, f.burnt_by)
	if Game.look == "rain":
		_storm(dt)
	elif Game.look == "garden":
		_earth(dt)


func shaking() -> bool:
	return _quake >= 0.0


func _earth(dt: float) -> void:
	if _quake < 0.0:
		_next_quake -= dt
		if _next_quake > 0.0:
			return
		_quake = 0.0
		_step = 0.0
		_tripped.clear()
		_plan_quake()
		Game.event.rpc("rumble", [_doomed])
	_quake += dt
	while _quake_plan and _quake >= _quake_plan[0][0]:
		_quake_plan.pop_front()[1].call()
	_step -= dt
	if _step <= 0.0:
		_step = 0.2
		_rattle()
	if _quake > RUMBLE + QUAKE:
		_quake = -1.0
		_doomed = []
		_next_quake = randf_range(30.0, 40.0)


## What comes down this time: a few platforms and two lanterns.
func _plan_quake() -> void:
	var poles := {} # platform -> its poles
	for i in arena.blocks.size():
		var b: Dictionary = arena.blocks[i]
		if b.has("deck") and b.hp > 0.0 and not arena.decks[b.deck].down:
			poles.get_or_add(b.deck, []).append(i)
	_doomed = poles.keys()
	_doomed.shuffle()
	_doomed.resize(mini(_doomed.size(), randi_range(1, 2) + (1 if Game.big else 0)))
	_quake_plan = [[RUMBLE, func(): Game.event.rpc("quake", [])]]
	for i in _doomed.size():
		var pole: int = poles[_doomed[i]].pick_random()
		_quake_plan.append([RUMBLE + 0.4 + i * 0.8, func(): _damage_block(pole, 999.0)])
	var standing := range(arena.lanterns.size()).filter(func(i): return not arena.lanterns[i].down)
	standing.shuffle()
	for i in mini(2, standing.size()):
		_quake_plan.append([RUMBLE + 0.8 + i * 0.7, _topple.bind(standing[i])])
	_quake_plan.sort_custom(func(a, b): return a[0] < b[0])


## Crates dance, and whoever runs or fights may lose their footing. Sneaking keeps you steady.
func _rattle() -> void:
	var strong := _quake > RUMBLE
	for p in arena.props:
		if not p.gone:
			var a := randf() * TAU
			p.apply_central_impulse((Vector3(cos(a), 0, sin(a)) * (2.6 if strong else 0.2) + Vector3.UP * (1.4 if strong else 0.5)) * p.mass)
	if not strong:
		return
	for f: Fighter in fighters.values():
		if not f.grounded or f.sneaking or _tripped.has(f.id):
			continue
		if (f.state == Fighter.ATTACK or f.state == Fighter.IDLE and f.shown_speed > 3.0) and randf() < 0.13:
			_tripped[f.id] = true
			f.stumble()
			Game.event.rpc("stumble", [f.id])


## A lantern falls to a side with room, and hurts whoever stands there.
func _topple(index: int) -> void:
	var n: Node3D = arena.lanterns[index].node
	var ways := []
	for i in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
		var q := PhysicsRayQueryParameters3D.create(n.global_position, n.global_position + way * 1.9, Fighter.WORLD, [n.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			ways.append(way)
	if ways.is_empty():
		return
	var way: Vector3 = ways.pick_random()
	Game.event.rpc("topple", [index, way])
	_quake_plan.append([_quake + Arena.TOPPLE, _lantern_lands.bind(n.global_position, arena.lantern_falls(index, way))])
	_quake_plan.sort_custom(func(a, b): return a[0] < b[0])


func _lantern_lands(from: Vector3, at: Vector3) -> void:
	for f: Fighter in fighters.values():
		var to := f.global_position - at
		if f.state != Fighter.DEAD and Vector2(to.x, to.z).length() < 0.9 and absf(to.y) < 1.2:
			_hurt(f, 12.0, from, 0.8, 0.1, 0.0, "CRUSHED!", false)


## Rolling smothers the flames, water puts them out.
func _burn(f: Fighter, dt: float) -> void:
	if f.burning <= 0.0 or f.state == Fighter.DEAD:
		return
	f.burning -= dt * (7.0 if f.state == Fighter.DODGE else 1.0)
	if arena.in_water(f.global_position):
		f.burning = 0.0
	if f.burning <= 0.0:
		f.burning = 0.0
		return
	f._scorch_t += dt
	if f._scorch_t >= 0.5:
		f._scorch_t = 0.0
		f.hp -= SCORCH
		if f.hp <= 0.0:
			f.die()
			_drop_flask(f)
			f.felled_by = -1
			f.felled_how = "fire"
			_credit(f.burnt_by, f)
			Game.event.rpc("hit", [f.id, SCORCH, "kill", "BURNT!", -1])
		else:
			Game.event.rpc("sizzle", [f.id, str(roundi(SCORCH))])


## Lights a powder barrel. Does nothing to other crates.
func light(p: Prop, by: int, time := FUSE) -> void:
	if not p.powder or p.gone:
		return
	var i := arena.props.find(p)
	if fuses.has(i):
		fuses[i][0] = minf(fuses[i][0], time)
		return
	fuses[i] = [time, by]
	Game.event.rpc("fuse", [i])


func _explode(index: int) -> void:
	var by: int = fuses[index][1]
	fuses.erase(index)
	var pos := arena.props[index].global_position
	Game.event.rpc("boom", [index, pos])
	var a: Fighter = fighters.get(by)
	for f: Fighter in fighters.values():
		var d := f.center().distance_to(pos)
		if f is Dragon: # it is long: what counts is the nearest part
			d = maxf(0.0, f.aim_point(pos).distance_to(pos) - f.girth)
		if f.state == Fighter.DEAD or d > BLAST or a and a != f and a.is_friend(f):
			continue
		if f._ray(f.center(), pos + Vector3.UP * 0.3, Fighter.WORLD): # behind a wall
			continue
		var r := _hurt(f, lerpf(46.0, 14.0, d / BLAST), pos, 2.6, 0.1, 0.0, "BOOM!", false)
		if r == "kill":
			_credit(by, f)
		elif r != "miss" and a and a != f:
			_pushed(f, a)
	for i in arena.blocks.size():
		var d: float = arena.blocks[i].node.global_position.distance_to(pos)
		if arena.blocks[i].hp > 0.0 and d < 3.0:
			_damage_block(i, 100.0 * minf(1.0, 1.5 - d / 3.0), by)
	for p in arena.props:
		var to := p.global_position - pos
		if p.gone or to.length() > BLAST:
			continue
		p.shove(by, (to.normalized() + Vector3.UP * 0.6) * p.mass * lerpf(8.0, 3.0, to.length() / BLAST))
		light(p, by, 0.25)


## Lightning goes for somebody, more often for those in metal, but it can be dodged.
func _storm(dt: float) -> void:
	_next_bolt -= dt
	if _next_bolt <= 0.0:
		_next_bolt = randf_range(7.0, 12.0)
		var likely := []
		for f: Fighter in fighters.values():
			if f.state != Fighter.DEAD:
				for i in (2 if f.info.loadout.armor >= 2 else 1):
					likely.append(f)
		var at: Vector3 = likely.pick_random().global_position
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 14.0, at + Vector3.DOWN * 3.0, Fighter.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q) # a roof keeps you safe
		if hit:
			omens.append([hit.position, OMEN])
			Game.event.rpc("omen", [hit.position])
	for o in omens.duplicate():
		o[1] -= dt
		if o[1] > 0.0:
			continue
		omens.erase(o)
		Game.event.rpc("bolt", [o[0]])
		for f: Fighter in fighters.values():
			var to: Vector3 = f.global_position - o[0]
			if f.state != Fighter.DEAD and Vector2(to.x, to.z).length() < BOLT and absf(to.y) < 1.8:
				_hurt(f, 28.0, o[0], 1.5, 0.3, 0.0, "LIGHTNING!", false)
		for p in arena.props:
			if p.global_position.distance_to(o[0]) < BOLT + 0.5:
				light(p, -1, 0.2)


## Something at this spot is about to go off: where it comes from, or INF.
func threat(at: Vector3) -> Vector3:
	if boss and boss.threat(at) != Vector3.INF:
		return boss.threat(at)
	for i in fuses:
		if arena.props[i].global_position.distance_to(at) < BLAST + 0.6:
			return arena.props[i].global_position
	for o in omens:
		if o[0].distance_to(at) < BOLT + 0.6:
			return o[0]
	for i in _doomed: # it creaks: do not stay on it or under it
		if not arena.decks[i].down and (arena.on_deck(i, at, false, 0.6) or arena.on_deck(i, at, true, 0.6)):
			return arena.decks[i].node.global_position
	return Vector3.INF


func _damage_block(index: int, power: float, by := -1) -> bool:
	if arena.blocks[index].has("piece") and fighters.has(by) and not fighters[by].info.has("foe"): # not your own castle
		return false
	if not arena.hit_block(index, power):
		return false
	var b: Dictionary = arena.blocks[index]
	if b.hp <= 0.0:
		_collapse(index)
		if b.has("deck") and not arena.decks[b.deck].down:
			_drops.append({"deck": b.deck, "at": clock + Arena.DECK_WARNING, "by": by, "loose": false})
			Game.event.rpc("drop", [b.deck])
	else:
		Game.event.rpc("chip", [index, b.hp])
	return true


func _collapse(index: int) -> void:
	var b: Dictionary = arena.blocks[index]
	if b.node.collision_layer == 0:
		return
	var pos: Vector3 = b.node.global_position
	Game.event.rpc("break", [index])
	if pos.y > 1.6 and pos.y < 3.0: # falling masonry hurts whoever is below
		for f: Fighter in fighters.values():
			var to := f.global_position - pos
			if Vector2(to.x, to.z).length() < 1.5 and to.y < 0.0 and not f is Boss:
				_hurt(f, 18.0, pos, 1.0, 0.0, 0.0, "CRUSHED!", false)
	if b.above >= 0:
		_falling.append([b.above, clock + 0.25])


## A platform whose pole was smashed lands on whoever is below, and so do its crates.
func _fall_decks() -> void:
	for d in _drops.duplicate():
		if not d.loose and clock >= d.at:
			d.loose = true
			arena.decks[d.deck].node.collision_layer = 0
			for p in arena.props:
				if arena.on_deck(d.deck, p.global_position):
					p.shove(d.by, Vector3.DOWN * p.mass * 3.0)
		elif d.loose and clock >= d.at + 0.18:
			_drops.erase(d)
			var top: Vector3 = arena.decks[d.deck].node.get_meta("home").origin
			for f: Fighter in fighters.values():
				# the swing pulls you towards the pole, so the edge is safe for whoever broke it
				var margin := -0.9 if f.id == d.by else 0.2
				if f.id != d.by and fighters.has(d.by) and f.is_friend(fighters[d.by]):
					continue
				if f.state != Fighter.DEAD and not f is Boss and arena.on_deck(d.deck, f.global_position, true, margin):
					_hurt(f, 24.0, Vector3(top.x, 0, top.z), 0.8, 0.1, 0.0, "CRUSHED!", false)


func shoot(a: Fighter) -> void:
	# Aim where the player's crosshair points, not where the body stands.
	var look := Basis.from_euler(Vector3(a.in_pitch, a.in_yaw, 0))
	var pivot := a.global_position + PlayerView.seat_of().y * Vector3.UP + look.x * PlayerView.seat_of().x
	var from := a.global_position + Vector3.UP * 1.4 - look.z * 0.6
	var goal := pivot - look.z * 40.0
	if not a.info.bot:
		var q := PhysicsRayQueryParameters3D.create(pivot, goal, 7 | Dragon.PARTS, [a.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.position.distance_to(pivot) > 2.0:
			goal = hit.position
	else:
		goal = from - look.z * 40.0
	var speed: float = a.st.ranged * (1.25 if a.heavy else 1.0) * lerpf(0.4, 1.0, a.draw_power)
	_arrow_id += 1
	if a.aiming:
		a.ammo = maxi(0, a.ammo - 1)
	var kind: int = Gear.part(a.info.loadout, "ranged").head
	Game.event.rpc("arrow", [_arrow_id, a.id, from, (goal - from).normalized() * speed + Vector3.UP * 0.6, a.damage_out() * lerpf(0.25, 1.0, a.draw_power), kind])


func _move_arrows(dt: float) -> void:
	for id in _arrows.keys():
		var w: Dictionary = _arrows[id]
		w.t += dt
		if w.t > 8.0 and not w.stuck:
			w.node.queue_free()
			_arrows.erase(id)
			continue
		if w.vel == Vector3.ZERO:
			if w.stuck and Game.is_host():
				_pick_up(id, w)
			continue
		if w.kind == 9:
			w.node.get_child(0).rotate_x(-dt * 25.0) # knives tumble
		elif w.kind == 10:
			w.node.get_child(0).rotate_y(dt * 40.0) # stars spin
		w.vel.y -= 7.0 * Twists.gravity() * dt
		var next: Vector3 = w.node.global_position + w.vel * dt
		if Game.is_host():
			var skip: Array[RID] = []
			skip.append_array(w.hit)
			if fighters.has(w.owner):
				skip.append(fighters[w.owner].get_rid())
				for gate in fighters[w.owner].get_collision_exceptions():
					skip.append(gate.get_rid())
				for f: Fighter in fighters.values(): # shots fly past your own team
					if f.is_friend(fighters[w.owner]):
						skip.append(f.get_rid())
			var q := PhysicsRayQueryParameters3D.create(w.node.global_position, next, 7 | Dragon.PARTS, skip)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit:
				var body: Object = hit.collider
				if body.has_meta("whole"):
					body = body.get_meta("whole")
				if body is Dragon:
					body.struck_at = hit.position
				if body is Fighter and w.kind == Castle.BOLT: # right through
					w.hit.append(body.get_rid())
					castle.tally.hits += 1
					if _hurt(body, w.dmg, body.global_position - w.vel.normalized(), 1.8, 0.6, 0.5, "SKEWERED!", false) == "kill":
						_credit(w.owner, body)
					w.node.global_position = hit.position
					continue
				if body is Fighter:
					var a: Fighter = fighters.get(w.owner)
					if strike(a, body, w.dmg, body.global_position - w.vel.normalized(), 0.7, 0.0, 0.0, String(Gear.part(a.info.loadout, "ranged").name).to_lower() if a else "") == "parry" and a:
						_send_back(w, hit.position, body, a)
				elif body is Prop:
					body.shove(w.owner, w.vel.normalized() * 60.0)
					light(body, w.owner, 0.05)
				elif body.has_meta("block"):
					_damage_block(body.get_meta("block"), w.dmg * 0.3, w.owner)
				if body is Dragon:
					body.struck_at = Vector3.INF
				Game.event.rpc("arrow_end", [id, hit.position, body is Fighter or body is Prop])
				continue
		w.node.look_at_from_position(next, next + w.vel)


## A parried shot flies back to whoever sent it, who can parry it again.
func _send_back(w: Dictionary, at: Vector3, by: Fighter, to: Fighter) -> void:
	var speed: float = w.vel.length()
	var way := to.center() - at
	var time := way.length() / speed
	_arrow_id += 1
	Game.event.rpc("arrow", [_arrow_id, by.id, at, way.normalized() * speed + Vector3.UP * 3.5 * Twists.gravity() * time, w.dmg, w.kind])


## Walk over your own arrows (or knives) to get them back.
func _pick_up(id: int, w: Dictionary) -> void:
	var f: Fighter = fighters.get(w.owner)
	if not f or f.state == Fighter.DEAD or w.kind == Castle.BOLT or f.ammo >= f.main_st.ammo or w.kind != Gear.part(f.info.loadout, "ranged").head:
		return
	var to: Vector3 = f.global_position - w.node.global_position
	if Vector2(to.x, to.z).length() < 1.0 and absf(to.y) < 1.6:
		f.ammo += 1
		Game.event.rpc("arrow_gone", [id])


# --- network ---------------------------------------------------------------------------

const PACKET := 1150 # bytes; bigger ones are cut up on the way and get lost more easily


func _send_snapshot() -> void:
	for part in snapshot_parts():
		Game.snapshot.rpc(Game.round_no, part)


## Where everybody and everything is, in as many packets as it takes.
func snapshot_parts() -> Array:
	var parts := []
	var fs := []
	var room := PACKET
	for f: Fighter in fighters.values():
		if castle and f.absent:
			continue
		var d := f.pack()
		var size := var_to_bytes(d).size()
		if size > room and fs:
			parts.append([clock, fs, PackedFloat32Array()])
			fs = []
			room = PACKET
		fs.append(d)
		room -= size
	var ps := PackedFloat32Array()
	for i in arena.props.size():
		# moving props every time, resting ones now and then in case a packet was lost
		var p := arena.props[i]
		if not p.sleeping and p.linear_velocity.length() > 0.02 or (_tick / 2) % arena.props.size() == i:
			var o := p.global_position
			var q := p.quaternion
			ps.append_array([i, o.x, o.y, o.z, q.x, q.y, q.z, q.w])
	var most := maxi(0, room / 32) * 8 # 32 bytes for each
	parts.append([clock, fs, ps.slice(0, most)])
	for i in range(most, ps.size(), 8 * 30):
		parts.append([clock, [], ps.slice(i, i + 8 * 30)])
	return parts


func apply_snapshot(d: Array) -> void:
	clock = d[0]
	for s in d[1]:
		if fighters.has(s[0]):
			fighters[s[0]].unpack(s)
	var ps: PackedFloat32Array = d[2]
	for k in range(0, ps.size(), 8):
		arena.props[int(ps[k])].receive(Vector3(ps[k + 1], ps[k + 2], ps[k + 3]), Quaternion(ps[k + 4], ps[k + 5], ps[k + 6], ps[k + 7]))


# --- showing what happened (every computer) -------------------------------------------------

func _process(dt: float) -> void:
	_part_bushes()
	if _tremble > 0.0:
		_tremble -= dt
		for v in views:
			v.shake(0.1 if _tremble < QUAKE else 0.04)
	var n := ceili(COUNTDOWN - clock)
	if n != _last_count:
		if n > 0 and n <= 3:
			Sfx.play("tick")
		elif n == 0:
			Sfx.play("go")
			var santa := Game.slots.any(func(s): return Game.costume(s) == "santa")
			_tell_all("HO HO HO!" if santa else "FIGHT!", 1.2 if santa else 0.9)
		_last_count = n


func _tell_all(text: String, time: float) -> void:
	for v in views:
		v.message(text, time)


func on_event(kind: String, d: Array) -> void:
	if boss and kind.begins_with("boss_"):
		boss.on_event(kind, d)
		return
	if crown and kind.begins_with("crown_"):
		crown.on_event(kind, d)
		return
	if castle and kind.begins_with("castle_"):
		castle.on_event(kind, d)
		return
	match kind:
		"swing":
			Sfx.play("swing", -12.0)
		"clink":
			Sfx.play("clink", -8.0)
			arena.burst(d[0], Gear.mat(Color("ffd27a")), 6, 0.04, 4.0)
		"thud":
			Sfx.play("thud", -6.0)
		"chip":
			var b: Dictionary = arena.blocks[d[0]]
			b.hp = d[1]
			Sfx.play("thud", -2.0)
			arena.burst(b.node.global_position + Vector3.UP * (1.2 if b.has("piece") else 0.0), arena._material(b.kind), 8, 0.12, 4.0)
		"break":
			arena.break_block(d[0])
			if castle and arena.blocks[d[0]].has("piece"):
				castle.broken(d[0])
			elif paths:
				paths.touch(arena.blocks[d[0]].node.global_position, 1.8)
			Sfx.play("smash", 0.0)
			for v in views:
				v.shake(0.25)
		"drop":
			if paths:
				var deck: Dictionary = arena.decks[d[0]]
				paths.touch(deck.node.global_position, maxf(deck.size.x, deck.size.z) * 0.5 + 1.0, Arena.DECK_WARNING + 0.6)
			arena.drop_deck(d[0])
			Sfx.play("creak", 0.0)
			var tw := create_tween()
			tw.tween_interval(Arena.DECK_WARNING + 0.3)
			tw.tween_callback(func():
				Sfx.play("smash", 2.0)
				for v in views:
					v.shake(0.4))
		"arrow":
			var n := Node3D.new()
			var look := Node3D.new()
			n.add_child(look)
			var shot: int = d[5]
			if shot == 9: # knife
				var knife := Gear.build_weapon({"handle": 0, "head": 9, "material": 2, "extra": 0, "offhand": 0, "armor": 0, "ranged": 0})
				knife.rotation_degrees.x = -90
				knife.position.z = 0.15
				look.add_child(knife)
			elif shot == 10 and fighters.has(d[1]) and Game.costume(fighters[d[1]].info) == "schmutzli":
				Rig.add_nut(look, d[0])
			elif shot == 10: # star, flying flat
				var star := Gear.build_weapon({"handle": 0, "head": 10, "material": 3, "extra": 0, "offhand": 0, "armor": 0, "ranged": 0})
				star.rotation_degrees.z = 90
				look.add_child(star)
			elif shot == Castle.BOLT:
				Gear.add(look, Gear.cyl(0.045, 0.045, 1.5, 6), Vector3.ZERO, Gear.mat(Color("8a6a45")), Vector3(90, 0, 0))
				Gear.add(look, Gear.cyl(0.0, 0.09, 0.25, 5), Vector3(0, 0, -0.85), Gear.mat(Color("81868f"), 0.8), Vector3(-90, 0, 0))
				Gear.add(look, Gear.box(0.22, 0.02, 0.25), Vector3(0, 0, 0.6), Gear.mat(Color("c8342b")))
				if castle:
					for k in castle.crews:
						if castle.crews[k] == d[1]:
							castle.loads[k] = Castle.RELOAD
				Sfx.play("creak", -2.0)
			else:
				var long := 0.8 if shot == 6 else 0.5
				Gear.add(look, Gear.cyl(0.015, 0.015, long, 6) if shot == 6 else Gear.cyl(0.025, 0.025, long, 6), Vector3.ZERO, Gear.mat(Color("8a6a45")), Vector3(90, 0, 0))
				Gear.add(look, Gear.box(0.1, 0.1, 0.16) if shot == 6 else Gear.box(0.08, 0.02, 0.1), Vector3(0, 0, long * 0.42), Gear.mat(Color.WHITE))
				Gear.add(look, Gear.cyl(0.0, 0.03, 0.08, 4), Vector3(0, 0, -long * 0.5), Gear.mat(Color("81868f"), 0.8), Vector3(-90, 0, 0))
			add_child(n)
			n.look_at_from_position(d[2], d[2] + d[3])
			_arrows[d[0]] = {"node": n, "vel": d[3], "owner": d[1], "dmg": d[4], "t": 0.0, "kind": shot, "stuck": false, "hit": []}
			Sfx.play("arrow", -4.0)
		"arrow_end":
			if _arrows.has(d[0]):
				var w: Dictionary = _arrows[d[0]]
				w.node.global_position = d[1]
				w.vel = Vector3.ZERO
				if d[2]:
					w.t = 99.0
				else:
					w.stuck = true # stays where it landed, for its owner to pick up
			Sfx.play("clink", -14.0)
		"hit":
			_show_hit(d)
		"rustle":
			var f: Fighter = fighters.get(d[1])
			if f and d[0] >= 0:
				arena.rustle(d[0])
				var near := 99.0
				for v in views:
					near = minf(near, v.subject.global_position.distance_to(f.global_position))
				if near < 25.0:
					Sfx.play("rustle", -5.0 - near * 0.6)
				if Game.is_host():
					for b in bots:
						b.hear(f)
		"boing":
			Sfx.play("boing", -4.0)
		"sizzle":
			var f: Fighter = fighters.get(d[0])
			if f:
				Sfx.play("sizzle", -8.0)
				f.rig.flash(Color("ff8a1f"))
				_float_text(f, d[1], Color("ffa040"))
		"fuse":
			Sfx.play("hiss", -8.0)
			var spark := CPUParticles3D.new()
			spark.amount = 24
			spark.lifetime = 0.3
			spark.position.y = 0.85
			spark.spread = 70
			spark.direction = Vector3.UP
			spark.initial_velocity_min = 1.5
			spark.initial_velocity_max = 3.0
			spark.mesh = Gear.box(0.05, 0.05, 0.05)
			spark.mesh.material = Looks.glow(Color("ffd34d"))
			var p := arena.props[d[0]]
			p.add_child(spark)
			var red := Gear.add(p, Gear.cyl(0.49, 0.49, 1.22, 16), Vector3.ZERO, Looks.glow(Color("ff5a30")))
			var tw := red.create_tween().set_loops()
			tw.tween_property(red, "visible", false, 0.0).set_delay(0.12)
			tw.tween_property(red, "visible", true, 0.0).set_delay(0.12)
		"boom":
			arena.props[d[0]].vanish()
			Sfx.play("boom", 4.0)
			for c in [["ffd86b", 40, 0.1, 12.0], ["ff7a1f", 40, 0.14, 9.0], ["3a3532", 30, 0.16, 6.0]]:
				arena.burst(d[1], Looks.glow(Color(c[0])), c[1], c[2], c[3])
			_flash_light(d[1] + Vector3.UP, Color("ffb050"), 0.35)
			_fireball(d[1])
			for v in views:
				v.shake(clampf(1.1 - v.subject.global_position.distance_to(d[1]) * 0.05, 0.2, 0.9))
		"rumble":
			Sfx.play("rumble", 3.0)
			_tremble = RUMBLE + QUAKE
			_tell_all("EARTHQUAKE!", 1.6)
			for t in arena.trees:
				var petals := Looks.petal_shower(RUMBLE + QUAKE)
				petals.position.y = 1.9
				t.add_child(petals)
			for i in d[0]: # the platforms that will not hold
				var deck: Dictionary = arena.decks[i]
				Sfx.play("creak", -3.0)
				var tw := create_tween()
				for k in 4:
					tw.tween_callback(func():
						var side := Vector3(randf_range(-0.4, 0.4) * deck.size.x, -0.2, randf_range(-0.4, 0.4) * deck.size.z)
						arena.burst(deck.node.global_transform * side, arena._material("wood"), 14, 0.09, 1.5, Vector3.DOWN))
					tw.tween_interval(0.5)
		"quake":
			arena.crack_walls()
			Sfx.play("smash", -2.0)
			for v in views:
				v.shake(0.55)
		"stumble":
			var f: Fighter = fighters.get(d[0])
			if f:
				f.rig.jolt(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), [-1.0, 1.0].pick_random(), 0.8)
				_float_text(f, "WHOA!", Color.WHITE)
		"topple":
			arena.topple_lantern(d[0], d[1])
			Sfx.play("creak", -6.0)
		"omen":
			var ring := Looks.omen(BOLT)
			ring.position = d[0] + Vector3.UP * 0.05
			add_child(ring)
			_rings.append(ring)
			Sfx.play("tick", -4.0)
		"bolt":
			if _rings:
				_rings.pop_front().queue_free()
			var flash := Looks.lightning()
			flash.position = d[0]
			add_child(flash)
			var tw := flash.create_tween()
			tw.tween_interval(0.18)
			tw.tween_callback(flash.queue_free)
			arena.burst(d[0], Looks.glow(Color("dcebff")), 20, 0.08, 7.0)
			Sfx.play("thunder", 2.0)
			for v in views:
				v.shake(0.35)
		"arrow_gone":
			if _arrows.has(d[0]):
				_arrows[d[0]].node.queue_free()
				_arrows.erase(d[0])
				Sfx.play("clink", -10.0)
		"flask":
			var n := _flask_model()
			n.position = d[1]
			add_child(n)
			flasks[d[0]] = n
		"drink":
			if flasks.has(d[0]):
				var n: Node3D = flasks[d[0]]
				flasks.erase(d[0])
				arena.burst(n.global_position + Vector3.UP * 0.3, Gear.mat(Color("7dff9a")), 10, 0.05, 3.0)
				n.queue_free()
			var f: Fighter = fighters.get(d[1])
			if f:
				Sfx.play("go", -6.0)
				f.rig.flash(Color("7dff9a"))
				_float_text(f, "+%d" % roundi(d[2]), Color("7dff9a"))
		"fell":
			if fighters.has(d[0]):
				feed.append([Time.get_ticks_msec(), fighters[d[0]], fighters.get(d[1]), d[2]])
		"over":
			over = true
			var s := Game.slot(d[0])
			var champion: bool = not s.is_empty() and s.wins + 1 >= Game.WINS_NEEDED
			var tw := create_tween() # after the sound of the last defeat
			tw.tween_interval(0.7)
			tw.tween_callback(Sfx.play.bind("champion" if champion else "win", -3.0))
			for v in views:
				if v.fighter:
					v.message(("CHAMPION!" if champion else "VICTORY!") if not s.is_empty() and Game.same_side(v.fighter.info, s) else "DEFEATED", 4.0)
				else:
					v.message("ROUND OVER", 4.0)


func _show_hit(d: Array) -> void:
	var f: Fighter = fighters.get(d[0])
	if not f:
		return
	var by: Fighter = fighters.get(d[4])
	if d[2] == "parry":
		_show_parry(f, by, d[3])
		return
	var blocked: bool = d[2] == "block"
	Sfx.play("clang" if blocked else "hit", -6.0 if blocked else 0.0)
	if d[2] == "kill":
		Sfx.play("defeat", -2.0)
	if Game.twist == "bouncy" and not blocked:
		Sfx.play("boing", -4.0)
	f.rig.hold(0.025) # a split-second freeze gives the blow weight
	var push := (f.global_position - by.global_position).slide(Vector3.UP).normalized() if by else f.forward() * -1.0
	var side := -1.0 if by and by.dir == Fighter.FROM_LEFT else 1.0
	f.rig.jolt(f.global_basis.inverse() * push, side, clampf(0.35 + d[1] * 0.035, 0.4, 1.4) * (0.5 if blocked else 1.0))
	if by:
		by.rig.hold(0.045)
		for v in views:
			if v.fighter == by:
				v.shake(0.1)
	f.rig.flash(Color("ffe9a0") if blocked else Color("ff3020"))
	if f is Dragon:
		f.body.flash()
		arena.burst(f.aim_point(by.global_position) if by else f.center(), Looks.glow(Color("ffb04a")), 14, 0.07, 5.0)
	elif f is Boss: # snow and sparks, no blood
		arena.burst((by.center() if by else f.center()) + push * 0.9, Gear.mat(Color.WHITE), 12, 0.09, 4.0)
	elif Game.blood and not blocked and d[1] >= 1.0:
		var away := (f.global_position - by.global_position).slide(Vector3.UP).normalized() if by else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		arena.bleed(f.center(), away, d[1])
		if d[2] == "kill":
			arena.pool(f.global_position + Vector3.UP * 0.3)
	else:
		arena.burst(f.center(), Gear.mat(Color("ffd27a") if blocked else Color("e8e0d0")), 10, 0.06, 4.0)
	var text := str(roundi(d[1])) if d[1] >= 1.0 else ""
	if d[3] != "":
		text = d[3] + "\n" + text
	_float_text(f, text, Color("ffe08a") if blocked or d[3] != "" else Color.WHITE)
	for v in views:
		if v.fighter == f:
			v.shake(0.12 + d[1] * 0.008)


## A bright ring of steel, sparks, and both stand still for a blink.
func _show_parry(f: Fighter, by: Fighter, text: String) -> void:
	Sfx.play("parry", 0.0)
	f.rig.hold(0.08)
	f.rig.flash(Color("fff6c8"))
	arena.burst(f.center() + f.forward() * 0.7, Looks.glow(Color("fff0a0")), 26, 0.06, 7.0)
	_flash_light(f.center() + f.forward() * 0.8, Color("fff0b0"), 0.2)
	if by:
		by.rig.hold(0.1)
		by.rig.jolt(by.global_basis.inverse() * (by.global_position - f.global_position).slide(Vector3.UP).normalized(), 1.0, 1.4)
	_float_text(f, text, Color("fff3a0"))
	for v in views:
		if v.fighter in [f, by]:
			v.shake(0.2)


func _fireball(at: Vector3) -> void:
	for c in [["ffe9a8", 1.5, 0.95], ["ff8a24", 2.3, 0.6]]:
		var m := Looks.glow(Color(c[0], c[2]))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var b := Gear.add(self, Gear.ball(c[1]), at, m)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.scale = Vector3.ONE * 0.2
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(m, "albedo_color:a", 0.0, 0.25)
		tw.tween_callback(b.queue_free)


func _flash_light(at: Vector3, col: Color, time: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 6.0
	l.omni_range = 9.0
	l.position = at
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time)
	tw.tween_callback(l.queue_free)


func _float_text(f: Fighter, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 16
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.position = f.global_position + Vector3(randf_range(-0.3, 0.3), 2.1 + f.extra * 0.6, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", l.position.y + 1.0, 0.9)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


## A round green bottle with a cork that glows, bobs and turns so it is easy to spot.
func _flask_model() -> Node3D:
	var root := Node3D.new()
	var spin := Node3D.new()
	root.add_child(spin)
	var glass := Gear.mat(Color("49e07a"))
	glass.emission_enabled = true
	glass.emission = Color("2fd060")
	glass.emission_energy_multiplier = 1.4
	Gear.add(spin, Gear.ball(0.13), Vector3(0, 0.2, 0), glass)
	Gear.add(spin, Gear.cyl(0.045, 0.05, 0.12), Vector3(0, 0.36, 0), glass)
	Gear.add(spin, Gear.cyl(0.04, 0.035, 0.06), Vector3(0, 0.44, 0), Gear.mat(Color("8a5a33")))
	var light := OmniLight3D.new()
	light.light_color = Color("7dff9a")
	light.light_energy = 0.8
	light.omni_range = 2.0
	light.position = Vector3(0, 0.4, 0)
	root.add_child(light)
	var tw := spin.create_tween().set_loops()
	tw.tween_property(spin, "position:y", 0.12, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(spin, "position:y", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	var turn := spin.create_tween().set_loops()
	turn.tween_property(spin, "rotation:y", TAU, 2.5).from(0.0)
	return root
