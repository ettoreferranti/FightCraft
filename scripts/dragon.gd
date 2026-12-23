class_name Dragon
extends Boss
## The second boss. It circles out of reach, swoops and spits fire until its wings are tired or
## shot to pieces, then it has to fight on the ground for a while. The host decides, as with Santa.
## Boss.WALK is its pause on the ground, Boss.SWING its bite, so that everything else understands them.

enum { FLY = 10, SWOOP, SPIT, SNATCH, CARRY, FALL, TAIL, BREATH, RISE_UP }

const PARTS := 16 # collision layer: only shots notice head, neck and wings
const HIGH := 8.5
const LOW := 4.0 # above the walls, level with whoever stands on a platform
const SPEED := 16.0
const WIDE := 1.7 # half the width of the strip of fire
const WINDS := {SWING: 0.85, TAIL: 0.8, BREATH: 0.95, SWOOP: 1.35, SPIT: 0.9, SNATCH: 1.2, RISE_UP: 0.7}
const SWEEP := 0.55 # seconds the tail takes
const JET := 1.6 # seconds of fire
const FAR := 10.5 # how far it reaches
const FREE := 12.0 # presses to struggle loose
const PATCH := 1.1

var body := DragonBody.new()
var wings := 1.0 # 1: fresh, 0: it falls
var prey := -1 # id of whoever it carries
var struck_at := Vector3.INF # where the latest shot hit
var _torn := 0.0
var _air_t := 0.0
var _ground_t := 0.0
var _speed := 0.0
var _way := Vector3.FORWARD
var _long := 0.0
var _s := 0.0 # metres flown along the way
var _next_patch := 0.0
var _aim_s := 0.0
var _shot := false # brought down, not landing by itself
var _side := 1.0
var _saved := 0.0 # damage by friends of the prey
var _touched := {} # fighter id -> when the fire last hurt them
var _dropped: Array = []
var _embers: Array = [] # burning platforms: [deck, seconds left]
var _tails := 0
var _parts: Array = [] # [body, node, offset]
var _roll := 0.0
var _last_yaw := 0.0
var _flap_t := 0.0
var _strip: Node3D # on the ground: where the fire will fall


static func life(players: int) -> float:
	return 430.0 if players == 1 else 200.0 + 440.0 * players


func setup(slot: Dictionary, color: Color) -> void:
	super(slot, color)
	_big.visible = false
	_glide.add_child(body)
	girth = 1.3
	extra = 1.0
	collision_mask = 0
	_shape.shape.radius = 1.05
	_shape.shape.height = 4.4
	_shape.rotation.x = PI * 0.5
	_shape.position.y = 1.35
	st.reach = 6.3 - girth
	act = FLY
	_wait = 2.5
	for p in [[Vector3(1.0, 0.9, 2.0), Vector3(0, 0, -0.4), "head"], [Vector3(0.9, 0.9, 2.4), Vector3(0, 0.2, 1.2), "neck"],
			[Vector3(4.6, 0.5, 2.4), Vector3(3.0, 1.9, 0.2), "wing"], [Vector3(4.6, 0.5, 2.4), Vector3(-3.0, 1.9, 0.2), "wing"]]:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = PARTS
		b.collision_mask = 0
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = p[0]
		c.shape = box
		b.add_child(c)
		b.set_meta("whole", self)
		add_child(b)
		_parts.append([b, p[1], p[2]])


func place(pos: Vector3, yaw: float) -> void:
	super(pos * Vector3(0.8, 0, 0.8) + Vector3.UP * HIGH, yaw)


func high() -> bool:
	return act in [FLY, SWOOP, SPIT, SNATCH, CARRY, FALL]


func center() -> Vector3:
	return global_position + Vector3.UP * 1.4


func _pace() -> float:
	return 1.35 if angry else 1.0


func _wind(a: int) -> float:
	return WINDS.get(a, 0.0) / _pace()


func aim_point(from: Vector3) -> Vector3:
	return spot(from) + Vector3.UP * 1.1


## Which part somebody at `from` can reach, as if all of it were as thick as the body.
func spot(from: Vector3) -> Vector3:
	var best := global_position
	var least := INF
	for p in _spots():
		var to: Vector3 = p[0] - from
		var gap := to.slide(Vector3.UP).length() - float(p[1])
		if gap < least:
			least = gap
			best = from + to.slide(Vector3.UP).normalized() * (gap + girth)
			best.y = maxf(global_position.y, p[0].y - 1.1)
	return best


func _spots() -> Array: # the head is last
	return [[global_position + forward() * 1.3 + Vector3.UP * 1.1, 1.15], [global_position - forward() * 1.3 + Vector3.UP * 1.1, 1.05],
		[global_position - forward() * 3.0 + Vector3.UP * 1.1, 0.6], [body.head.global_position, 0.8]]


## Was that blow or shot at the head?
func at_head(from: Vector3) -> bool:
	if struck_at != Vector3.INF:
		return struck_at.distance_to(body.head.global_position) < 1.5
	var gaps := _spots().map(func(p): return (p[0] - from).slide(Vector3.UP).length() - p[1])
	return gaps.min() == gaps[-1]


# --- what it does (host only) --------------------------------------------------------------

func simulate(dt: float) -> void:
	_was_pos = global_position
	_was_yaw = rotation.y
	state_t += dt
	shown_speed = 0.0
	_act(dt)
	velocity = (global_position - _was_pos) / dt
	grounded = global_position.y < 0.1
	collision_layer = 0 if state == DEAD else (PARTS if high() or act == RISE_UP and not grounded else FIGHTERS)


func _act(dt: float) -> void:
	if state == DEAD:
		global_position.y = maxf(0.0, global_position.y - dt * (4.0 + state_t * 16.0))
		return
	if not active or match_ref.over:
		if high():
			_circle(dt)
		return
	_drop_gifts(dt)
	_embers_burn(dt)
	_catch(dt)
	_wait -= dt
	_foe_t -= dt
	if not is_instance_valid(_foe) or _foe.state == DEAD or _foe_t <= 0.0 and act in [FLY, WALK]:
		_choose_foe()
	if not _foe:
		return
	if high():
		_air_t += dt
	else:
		_ground_t -= dt
	match act:
		FLY:
			_circle(dt)
			if _air_t > 24.0:
				_fall(false)
			elif _wait <= 0.0:
				_choose_air()
		SPIT:
			_circle(dt)
			if not _done and state_t > _wind(SPIT):
				_done = true
				_spit()
			elif state_t > _wind(SPIT) + 0.4:
				_rest(0.0)
		SWOOP, SNATCH:
			_dive(dt)
		CARRY:
			_carry(dt)
		FALL:
			var time := 0.95 if _shot else 1.5
			var k := clampf(state_t / time, 0.0, 1.0)
			global_position = _from.lerp(_to, k)
			global_position.y = _from.y * (1.0 - (k * k if _shot else smoothstep(0.0, 1.0, k)))
			if k >= 1.0:
				_crash()
		WALK:
			_prowl(dt)
		SWING:
			if state_t < _wind(SWING) * 0.7:
				_turn(_yaw_of(_foe.global_position - global_position), dt * 4.0)
			elif state_t > _wind(SWING):
				_bite()
				if state_t > _wind(SWING) + 0.3:
					_follow_up(0.3)
		TAIL:
			_lash_tail()
			if state_t > _wind(TAIL) + SWEEP + 0.2:
				_follow_up(0.3)
		BREATH:
			if state_t < _wind(BREATH) * 0.6:
				_turn(_yaw_of(_foe.global_position - global_position), dt * 4.0)
			elif state_t > _wind(BREATH):
				_burn_them()
				if state_t > _wind(BREATH) + JET:
					_rest(0.4)
		DIZZY:
			if state_t > _stun_len:
				_rest(0.0)
		RISE_UP:
			var k := clampf((state_t - _wind(RISE_UP)) / 1.0, 0.0, 1.0)
			if k > 0.0 and not _done:
				_done = true
				_gust()
			global_position.y = HIGH * smoothstep(0.0, 1.0, k)
			if k >= 1.0:
				_air_t = 0.0
				_speed = 2.0
				_go(IDLE)
				act = FLY
				_wait = 1.0


func _rest(more: float) -> void:
	act = FLY if high() else WALK
	_wait = (randf_range(0.3, 0.8) + more) / _pace()
	_go(IDLE)


func _begin(next: int) -> void:
	super(next)
	_next_patch = 0.2
	_touched.clear()
	if next in [SWOOP, SNATCH, BREATH, TAIL]:
		Game.event.rpc("boss_growl", [])


## Round and round above everybody.
func _circle(dt: float) -> void:
	var r: float = arena.half * 0.66
	var a := atan2(global_position.z, global_position.x) + 0.55 * _side
	_fly(Vector3(cos(a) * r, 7.0 if act == CARRY else HIGH, sin(a) * r), 10.5, dt)


func _fly(goal: Vector3, speed: float, dt: float) -> void:
	rotation.y = rotate_toward(rotation.y, _yaw_of(goal - global_position), 1.8 * dt)
	_speed = move_toward(_speed, speed, 12.0 * dt)
	global_position += forward() * _speed * dt
	global_position.y = move_toward(global_position.y, goal.y, 5.0 * dt)


func _choose_air() -> void:
	var far := (_foe.global_position - global_position).slide(Vector3.UP).length()
	var likely := [SPIT]
	if far > 9.5:
		likely.append_array([SWOOP, SWOOP])
		if angry:
			likely.append_array([SNATCH, SNATCH])
	likely = likely.filter(func(a): return a != _last or a == SWOOP)
	if likely.is_empty():
		_wait = 0.4
		return
	var next: int = likely.pick_random()
	if next == SPIT:
		_begin(SPIT)
	else:
		_line_up(next)


## Hovers, so that everybody sees which way it will come, then dives along that line.
func _line_up(next: int) -> void:
	_begin(next)
	_speed = 0.0
	_way = (_foe.global_position - global_position).slide(Vector3.UP)
	_aim_s = _way.length()
	_way = _way.normalized()
	_s = 0.0
	_next_patch = 7.0
	_long = 0.0
	while _long < 60.0:
		var at := _from + _way * (_long + 0.5)
		if maxf(absf(at.x), absf(at.z)) > arena.half - 2.0:
			break
		_long += 0.5
	_to = _foe.global_position
	var ground := _from * Vector3(1, 0, 1)
	if next == SWOOP:
		Game.event.rpc("boss_line", [ground + _way * 6.0, ground + _way * maxf(8.0, _long - 2.5), _wind(SWOOP) + _long / SPEED])
	else:
		Game.event.rpc("boss_mark", [_to, 2.2, _wind(SNATCH) + _aim_s / SPEED])


func _dive(dt: float) -> void:
	if state_t < _wind(act):
		_turn(_yaw_of(_way), dt * 5.0)
		return
	rotation.y = _yaw_of(_way)
	_speed = move_toward(_speed, SPEED, 40.0 * dt)
	_s += _speed * dt
	global_position = Vector3(_from.x, 0, _from.z) + _way * _s
	if act == SNATCH:
		var near := 1.0 - smoothstep(1.0, 8.0, absf(_s - _aim_s))
		global_position.y = lerpf(HIGH if _s > _aim_s else _from.y, _to.y + 0.7, near)
		if near > 0.7:
			_smash(global_position, 1.7)
		if absf(_s - _aim_s) < 1.6 and _snatch():
			return
	else:
		global_position.y = lerpf(_from.y, LOW, smoothstep(0.0, 7.0, _s)) + (HIGH - LOW) * smoothstep(_long - 6.0, _long, _s)
		_rain_fire(_s + 3.5)
	if _s >= _long:
		_speed = 10.0
		if _again > 0 and act == SWOOP and (_foe.global_position - global_position).slide(Vector3.UP).length() > 9.5:
			_again -= 1
			_line_up(SWOOP)
		else:
			_again = randi_range(0, 1) if angry else 0
			_rest(0.0)


## `at`: how far along the line the fire reaches the ground.
func _rain_fire(at: float) -> void:
	if at < 6.0 or at > _long - 1.0:
		return
	var mouth := global_position + _way * 2.5 + Vector3.UP * 0.8
	for f: Fighter in _enemies():
		var to := f.global_position - _from
		var along := to.dot(_way)
		if f in _hit_already or along < at - 1.9 or along > at + 0.6 or (to - _way * along).slide(Vector3.UP).length() > WIDE:
			continue
		if f.center().y > mouth.y + 0.5 or f._ray(mouth, f.center(), WORLD): # behind a wall or under a roof
			continue
		_scorch(f, 28.0, 2.5, "SCORCHED!")
		_hit_already.append(f)
	if at >= _next_patch and at < _long - 2.5:
		_next_patch += 2.2
		_ignite(_from + _way * at, LOW + 1.0)


func _scorch(f: Fighter, dmg: float, time: float, note: String) -> void:
	if match_ref._hurt(f, dmg * TOUGH, global_position, 0.8, 0.1, 0.0, note, false) in ["hit", "guardbreak"]:
		f.burning = maxf(f.burning, time)
		f.burnt_by = -1


## Fire comes down here: the ground burns for a while, a platform until it falls, a bush to ashes.
func _ignite(at: Vector3, from_height: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, from_height, at.z), Vector3(at.x, -1.0, at.z), WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit:
		return
	var decks := arena.decks.map(func(d): return d.node)
	var deck := decks.find(hit.collider)
	if deck >= 0:
		if not arena.decks[deck].down and not _embers.any(func(e): return e[0] == deck):
			_embers.append([deck, 2.5])
			Game.event.rpc("boss_deck", [deck])
	elif hit.position.y < 0.5 and not arena.in_water(hit.position):
		var time := (7.0 if angry else 3.5) * (0.4 if Game.look == "rain" else 1.0)
		var bushes := []
		for i in arena.covers.size():
			if arena.covers[i].zone.kind == "bush" and arena.zone_at(hit.position, ["bush"], 0.8) and arena.covers[i].zone.frame.origin.distance_to(hit.position) < 3.6:
				bushes.append(i)
		Game.event.rpc("boss_fire", [hit.position, time, bushes])
		for p in arena.props:
			if not p.gone and p.global_position.distance_to(hit.position) < 1.8:
				match_ref.light(p, id, 0.4)


## Burning platforms: hot for whoever is on them, then a pole gives way.
func _embers_burn(dt: float) -> void:
	for e in _embers.duplicate():
		e[1] -= dt
		for f: Fighter in _enemies():
			if f.grounded and arena.on_deck(e[0], f.global_position) and f.state != DODGE:
				f.burning = maxf(f.burning, 1.0)
				f.burnt_by = -1
		if e[1] <= 0.0:
			_embers.erase(e)
			for k in arena.blocks.size():
				if arena.blocks[k].get("deck", -1) == e[0] and arena.blocks[k].hp > 0.0:
					match_ref._damage_block(k, 999.0, id)
					break


func _spit() -> void:
	var those := _enemies()
	those.shuffle()
	for i in 2 + ceili(those.size() * 0.5) + (2 if angry else 0):
		var f: Fighter = those[i % those.size()]
		var at := f.global_position
		if i % 2 == 1:
			at += f.velocity.slide(Vector3.UP).limit_length(6.0) * 0.7
		if i >= those.size():
			at += Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		var edge: float = arena.half - 1.5
		at = Vector3(clampf(at.x, -edge, edge), at.y, clampf(at.z, -edge, edge))
		var below := _ray(at + Vector3.UP, at + Vector3.DOWN * 8.0, WORLD)
		if below:
			at = below.position
		gifts.append([at, Match.OMEN])
		Game.event.rpc("boss_spit", [body.head.global_position, at])


func _drop_gifts(dt: float) -> void:
	for g in gifts.duplicate():
		g[1] -= dt
		if g[1] > 0.0:
			continue
		gifts.erase(g)
		var at: Vector3 = g[0]
		Game.event.rpc("boss_bang", [at])
		for f: Fighter in _enemies():
			var d := f.global_position.distance_to(at)
			if d < POP and not f._ray(f.center(), at + Vector3.UP * 0.5, WORLD):
				_scorch(f, lerpf(30.0, 12.0, d / POP), 2.0, "FIREBALL!")
		for i in arena.blocks.size():
			if arena.blocks[i].hp > 0.0 and arena.blocks[i].node.global_position.distance_to(at) < 2.0:
				match_ref._damage_block(i, 50.0, id)
		for p in arena.props:
			var to := p.global_position - at
			if not p.gone and to.length() < POP:
				p.shove(id, (to.normalized() + Vector3.UP * 0.6) * p.mass * 4.0)
				match_ref.light(p, id, 0.3)
		_ignite(at, at.y + 1.0)


# --- carrying somebody off

func _snatch() -> bool:
	var hook := global_position + Vector3.UP * 0.2
	for f: Fighter in _enemies():
		var to := f.global_position - hook
		if to.slide(Vector3.UP).length() < 1.9 and absf(to.y) < 2.2 and f.state not in [DODGE, CLIMB] and not f.carried:
			prey = f.id
			f.seize(true)
			_saved = 0.0
			_go(ATTACK)
			act = CARRY
			match_ref._hurt(f, 8.0 * TOUGH, global_position, 0.0, 0.2, 0.0, "GRABBED!", false)
			Game.event.rpc("boss_snatch", [f.id])
			return true
	return false


func _carry(dt: float) -> void:
	_circle(dt)
	var f: Fighter = match_ref.fighters.get(prey)
	if not f or f.state == DEAD:
		_drop_prey(false)
	elif f.struggle >= FREE or _saved >= 30.0 + 10.0 * _enemies().size():
		Game.event.rpc("boss_free", [prey])
		_drop_prey(false)
	elif state_t > 5.0:
		_drop_prey(true)
	else:
		var at: Vector3 = claw()
		f.global_position = Vector3(at.x, maxf(at.y, 0.1), at.z)
		return
	_rest(0.5)


func claw() -> Vector3:
	return global_position + Vector3.DOWN * 1.9 + forward() * 0.6


func _drop_prey(hurts: bool) -> void:
	var f: Fighter = match_ref.fighters.get(prey)
	prey = -1
	if f and f.carried:
		f.seize(false)
		if hurts and f.state != DEAD:
			_dropped.append([f, 3.0])


## Whoever it let fall lands hard.
func _catch(dt: float) -> void:
	for d in _dropped.duplicate():
		d[1] -= dt
		if not is_instance_valid(d[0]) or d[0].state == DEAD or d[1] <= 0.0:
			_dropped.erase(d)
		elif d[0].grounded:
			_dropped.erase(d)
			match_ref._hurt(d[0], 22.0 * TOUGH, d[0].global_position + Vector3.UP, 0.5, 0.2, 0.0, "DROPPED!", false)


# --- coming down

func _fall(shot: bool) -> void:
	if prey >= 0:
		_drop_prey(false)
	_shot = shot
	_begin(FALL)
	_to = _landing()
	Game.event.rpc("boss_mark", [_to, 3.0, 0.95 if shot else 1.5])
	if shot:
		Game.event.rpc("boss_shot", [])


## The nearest place with nothing in the way that it cannot crush.
func _landing() -> Vector3:
	var edge: float = arena.half - 5.5
	var here := global_position * Vector3(1, 0, 1) + forward() * 2.0
	for r in [0.0, 2.0, 4.0, 6.0, 9.0, 12.0, 16.0]:
		for i in (10 if r > 0.0 else 1):
			var at: Vector3 = here + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 10.0) * r
			at = Vector3(clampf(at.x, -edge, edge), 0, clampf(at.z, -edge, edge))
			if _room(at):
				return at
	return Vector3(clampf(here.x, -edge, edge), 0, clampf(here.z, -edge, edge))


func _crash() -> void:
	global_position.y = 0.0
	act = WALK
	_torn = 0.0
	wings = 1.0
	_smash(global_position, 3.2)
	Game.event.rpc("boss_crash", [global_position, _shot])
	for f: Fighter in _enemies():
		var to := f.global_position - global_position
		if to.slide(Vector3.UP).length() < 3.0 and to.y < 2.0:
			match_ref._hurt(f, 25.0 * TOUGH, global_position, 2.4, 0.2, 0.0, "STOMPED!", false)
	_ground_t = 11.5 if _shot else 9.0
	if _shot:
		act = DIZZY
		_stun_len = 3.2
		_go(STUN)
	else:
		_rest(0.0)


func _prowl(dt: float) -> void:
	var to := (_foe.global_position - global_position).slide(Vector3.UP)
	var far := to.length()
	var ahead := forward().dot(to.normalized())
	if _ground_t <= 0.0:
		_begin(RISE_UP)
		return
	rotation.y = rotate_toward(rotation.y, _yaw_of(to), 1.5 * _pace() * dt)
	if far > 5.0 and ahead > 0.3:
		var next := global_position + forward() * 3.4 * _pace() * dt
		if maxf(absf(next.x), absf(next.z)) < arena.half - 4.0 and _room(next + forward() * 0.6):
			global_position = next
			shown_speed = 3.4 * _pace()
			_smash_t -= dt
			if _smash_t <= 0.0:
				_smash_t = 0.2
				_smash(global_position + forward() * 1.5, 2.2)
	if _wait > 0.0:
		return
	_again = randi_range(1, 3) if angry else randi_range(0, 2)
	var next := _pick_blow(far, ahead)
	if next < 0:
		_wait = 0.25
	else:
		_begin(next)


func _pick_blow(far: float, ahead: float) -> int:
	var likely := []
	if far < 6.4 and ahead > 0.75:
		likely = [SWING, SWING, SWING, BREATH]
	elif far < 6.6 and ahead < 0.45:
		likely = [TAIL]
	elif far < 10.0 and ahead > 0.8 and _last != BREATH:
		likely = [BREATH]
	return likely.pick_random() if likely else -1


func _follow_up(more: float) -> void:
	if _again > 0 and is_instance_valid(_foe) and _foe.state != DEAD:
		var to := (_foe.global_position - global_position).slide(Vector3.UP)
		var next := _pick_blow(to.length(), forward().dot(to.normalized()))
		if next >= 0:
			_again -= 1
			_begin(next)
			return
	_rest(more)


func _bite() -> void:
	if not _done:
		_done = true
		Game.event.rpc("boss_snap", [])
		_smash(global_position + forward() * 4.5, 1.2)
	for f: Fighter in _enemies():
		var to := f.global_position - global_position
		var flat := to.slide(Vector3.UP)
		if f in _hit_already or flat.length() < 1.2 or flat.length() > 6.7 or to.y > 2.4 or rad_to_deg(forward().angle_to(flat)) > 27.0:
			continue
		_hit_already.append(f)
		if match_ref._hurt(f, 38.0 * TOUGH, global_position, 2.0, 0.25, 0.35, "", true, self) == "parry":
			return


## The angle of the tail, seen from straight behind: from one flank all the way to the other.
func tail_angle(t: float) -> float:
	return lerpf(-2.3, 2.3, clampf((t - _wind(TAIL)) / SWEEP, 0.0, 1.0)) * (1.0 if int(_from.x * 10.0) % 2 else -1.0)


func _behind(f: Fighter) -> float: # in which direction somebody stands, the same way
	var to := global_basis.inverse() * (f.global_position - global_position)
	return atan2(to.x, to.z)


func _lash_tail() -> void:
	if state_t < _wind(TAIL) or state_t > _wind(TAIL) + SWEEP:
		return
	if not _done:
		_done = true
		_tails += 1
		Game.event.rpc("swing", [id])
		_smash(global_position - forward() * 4.0, 2.4)
	for f: Fighter in _enemies():
		var to := f.global_position - global_position
		if f in _hit_already or to.slide(Vector3.UP).length() > 6.6 or to.y > 0.55 or absf(angle_difference(_behind(f), tail_angle(state_t))) > 0.35:
			continue
		if match_ref._hurt(f, 24.0 * TOUGH, global_position, 3.0, 0.2, 0.0, "TAIL!", false) != "miss":
			_hit_already.append(f)


## Computer fighters jump when this is about to reach them.
func wave_near(f: Fighter) -> Array:
	if act != TAIL or f in _hit_already or f.global_position.distance_to(global_position) > 6.6:
		return []
	var soon := state_t + 0.3
	if soon > _wind(TAIL) and absf(angle_difference(_behind(f), tail_angle(soon))) < 0.3:
		return [Vector3(_tails, id, 0)]
	return []


## Where the jet of fire points, to the side of where it faces.
func jet_angle(t: float) -> float:
	return lerpf(-0.5, 0.5, clampf((t - _wind(BREATH)) / JET, 0.0, 1.0)) * (1.0 if int(_from.z * 10.0) % 2 else -1.0)


func _burn_them() -> void:
	var from := global_position + forward() * 1.4
	var aim := forward().rotated(Vector3.UP, jet_angle(state_t))
	for f: Fighter in _enemies():
		var to := (f.global_position - from).slide(Vector3.UP)
		if to.length() < 1.6 or to.length() > FAR or aim.angle_to(to) > 0.24 or state_t - float(_touched.get(f.id, -9.0)) < 0.45:
			continue
		if f.global_position.y > 3.0 or f._ray(from + aim * 2.5 + Vector3.UP * 1.3, f.center(), WORLD):
			continue
		_touched[f.id] = state_t
		_scorch(f, 17.0, 2.0, "SCORCHED!")
	if state_t - _wind(BREATH) > _next_patch:
		_next_patch += 0.4
		_ignite(from + aim * randf_range(5.5, 9.0), 1.6)


## Off it goes, and everybody near is blown away. Those who shoot find new arrows.
func _gust() -> void:
	Game.event.rpc("boss_gust", [global_position])
	_smash(global_position, 2.0)
	for f: Fighter in _enemies():
		var to := (f.global_position - global_position).slide(Vector3.UP)
		if to.length() < 7.0:
			f._knock = to.normalized() * 15.0
			f.velocity = f._knock + Vector3.UP * 2.0
		if f.main_st.ammo > f.ammo:
			f.ammo = f.main_st.ammo


## Everything it is about to set on fire, crush or grab.
func threat(at: Vector3) -> Vector3:
	for g in gifts:
		if g[0].distance_to(at) < POP + 0.5:
			return g[0]
	var flat := at * Vector3(1, 0, 1)
	match act:
		SWOOP:
			var to := flat - _from * Vector3(1, 0, 1)
			var along := to.dot(_way)
			var line := _from * Vector3(1, 0, 1) + _way * along
			if along > maxf(5.0, _s) and flat.distance_to(line) < WIDE + 0.8:
				return line
		SNATCH:
			if _s < _aim_s + 1.0 and _to.distance_to(at) < 3.0:
				return _to
		FALL:
			if flat.distance_to(_to) < 4.0:
				return _to
		BREATH:
			var to := flat - global_position
			if to.length() < FAR + 1.5 and to.length() > 2.0 and forward().angle_to(to) < 0.7:
				return global_position + forward() * to.length()
	return Vector3.INF


# --- being hit

func take_hit(amount: float, _from_where: Vector3, _knock_by: float, _pierce := 0.0, _guard := 0.0, _blockable := true) -> String:
	if state == DEAD or match_ref.over:
		return "miss"
	var friends: int = match_ref.fighters.values().filter(func(f): return not is_friend(f)).size()
	if high() and act != FALL:
		_torn += amount
		_saved += amount
		wings = clampf(1.0 - _torn / (50.0 + 45.0 * friends), 0.0, 1.0)
		amount *= 0.6
	hp -= amount * (1.5 if act == DIZZY else 1.0)
	held_on = false
	if hp <= 0.0:
		die()
		return "kill"
	if hp < max_hp * _quarters / 4.0:
		_quarters -= 1
		for i in ceili(friends / 2.0):
			match_ref._drop_flask(self, Vector3.FORWARD.rotated(Vector3.UP, i * 1.7) * 2.4)
	if not angry and hp < max_hp * 0.5:
		angry = true
		Game.event.rpc("boss_furious", [])
	if wings <= 0.0 and high() and act != FALL:
		_fall(true)
	return "hit"


func parried() -> void:
	if not high():
		super()


func die() -> void:
	if prey >= 0:
		_drop_prey(false)
	super()


# --- showing it (every computer) ------------------------------------------------------------

func pack() -> Array:
	var d := super()
	d.append_array([wings, prey, _from, act, angry]) # the last two are where Boss looks for them
	return d


func unpack(d: Array) -> void:
	super(d)
	wings = d[-5]
	prey = d[-4]
	_from = d[-3] # says which side tail and fire start from


func _pose(dt: float) -> void:
	var g := DragonBody.STANDING.duplicate()
	var t := state_t
	var wind := maxf(0.01, _wind(act))
	var air := high() and state != DEAD
	body.quick = 7.0
	body.flap = 0.0
	body.beat = 5.0
	body.walk = shown_speed
	body.angry = angry
	var fire := 0.0
	if air or act == RISE_UP and state != DEAD:
		g.merge({"rise": 0.12, "curl": -0.06, "droop": 0.12, "tcurl": 0.0, "fold": 0.0, "tuck": 1.0}, true)
		body.flap = 0.65
	match act:
		_ when state == DEAD:
			g.merge({"tall": 0.75, "rise": -0.2, "curl": 0.012, "jaw": 0.5, "fold": 0.15, "droop": -0.15, "tcurl": 0.03, "roll": 0.12}, true)
			body.quick = 4.0
		SWOOP:
			if t < wind:
				g.merge({"rise": 0.7, "curl": -0.2, "pitch": 0.45, "jaw": 0.3}, true)
				body.flap = 1.0
				body.beat = 10.0
				fire = 0.5
			else:
				g.merge({"rise": -0.35, "curl": -0.03, "jaw": 0.8, "pitch": -0.05}, true)
				body.flap = 0.12
				var down := global_position.y < HIGH - 2.0
				fire = 1.0 if down else 0.5
		SNATCH:
			g.merge({"rise": 0.6, "curl": -0.2, "pitch": 0.45 if t < wind else 0.1, "tuck": 0.2 if t > wind else 1.0}, true)
			body.flap = 1.0 if t < wind else 0.15
			body.beat = 10.0 if t < wind else 5.0
		CARRY:
			g.tuck = 0.3
			body.flap = 0.9
			body.beat = 8.0
		SPIT:
			g.merge({"rise": 0.8 if t < wind * 0.8 else -0.4, "curl": -0.18 if t < wind * 0.8 else -0.05, "jaw": 0.7}, true)
			fire = 0.5 if t < wind else 0.0
		FALL:
			if wings <= 0.01:
				g.merge({"roll": 0.5, "rise": 0.9, "curl": -0.05, "jaw": 0.8, "fold": 0.3, "tuck": 0.4}, true)
				body.beat = 14.0
			else:
				g.merge({"pitch": 0.35, "tuck": 0.1}, true)
				body.flap = 1.0
				body.beat = 9.0
		SWING:
			if t < wind:
				g.merge({"rise": 1.45, "curl": -0.4, "jaw": 0.75}, true)
			else:
				g.merge({"rise": -0.02, "curl": -0.03, "jaw": 0.8 if t < wind + 0.06 else 0.0}, true)
				body.quick = 26.0
		TAIL:
			body.quick = 22.0 if t > wind else 7.0
			g.merge({"tturn": tail_angle(t) * 1.5 / DragonBody.TAIL, "droop": -0.3, "tcurl": 0.06, "tall": 1.25, "turn": -tail_angle(t) * 0.05}, true)
		BREATH:
			if t < wind:
				g.merge({"rise": 1.3, "curl": -0.3, "jaw": 0.4, "turn": jet_angle(t) / DragonBody.NECK}, true)
				fire = 0.5
			else:
				g.merge({"rise": 0.3, "curl": -0.12, "jaw": 0.9, "turn": jet_angle(t) / DragonBody.NECK}, true)
				body.quick = 16.0
				fire = 1.0
		DIZZY:
			g.merge({"rise": 0.35, "curl": -0.14, "jaw": 0.35, "tall": 1.0, "fold": 0.55, "turn": sin(t * 3.0) * 0.07}, true)
		RISE_UP:
			if t < wind:
				g.merge({"tall": 0.95, "tuck": 0.0, "fold": 0.0}, true)
			body.flap = 1.1
			body.beat = 9.0
	var bend := angle_difference(_last_yaw, rotation.y) / maxf(dt, 0.001)
	_last_yaw = rotation.y
	_roll = lerpf(_roll, clampf(bend * 0.35, -0.6, 0.6) if air and act != FALL else 0.0, 1.0 - exp(-dt * 4.0))
	g.roll += _roll
	body.goal = g
	body.pose(dt)
	body.breathe(fire)
	for p in _parts: # so that shots find them
		var n: AnimatableBody3D = p[0]
		if p[2] == "wing":
			n.position = p[1]
			n.get_child(0).disabled = not air
		else:
			n.global_transform = body.head.global_transform.translated_local(p[1])
			n.get_child(0).disabled = state == DEAD
	_flap_t -= dt * body.beat
	if body.flap > 0.3 and _flap_t <= 0.0:
		_flap_t = TAU
		Sfx.play("flap", clampf(-6.0 - _nearest_view() * 0.5, -26.0, -6.0))


func _nearest_view() -> float:
	var near := 99.0
	for v in match_ref.views:
		if is_instance_valid(v.subject):
			near = minf(near, v.subject.global_position.distance_to(global_position))
	return near


func _footsteps() -> void:
	if shown_speed > 0.5 and not high() and state == IDLE:
		_flap_t -= get_process_delta_time() * 9.0
		if _flap_t <= 0.0:
			_flap_t = TAU
			Sfx.play("thud", -10.0)


func _shake(at: Vector3, much: float) -> void:
	for v in match_ref.views:
		if is_instance_valid(v.subject):
			v.shake(clampf(much - v.subject.global_position.distance_to(at) * 0.03, 0.05, much))


func on_event(kind: String, d: Array) -> void:
	match kind:
		"boss_growl", "boss_ho":
			Sfx.play("growl", -3.0)
		"boss_mark":
			_mark(d[0], d[1], d[2])
			Sfx.play("roar", -2.0)
		"boss_line":
			var line := Looks.omen_line(d[0], d[1], WIDE, d[2])
			line.position.y = 0.07
			match_ref.add_child(line)
			line.create_tween().tween_callback(line.queue_free).set_delay(d[2])
			_strip = line
			Sfx.play("roar", 0.0)
		"boss_fire":
			_patch(d[0], d[1])
			for i in d[2]:
				_ash(i)
		"boss_deck":
			var deck: Dictionary = arena.decks[d[0]]
			for x in [-0.3, 0.3]:
				var f := Looks.burning(1.0, x > 0.0)
				f.position = Vector3(x * deck.size.x, deck.size.y * 0.5, -x * deck.size.z * 0.6)
				deck.node.add_child(f)
			Sfx.play("creak", -2.0)
		"boss_spit":
			_mark(d[1], POP, Match.OMEN)
			Sfx.play("breath", -4.0)
			var ball := Node3D.new()
			var trail := Looks.flames(0.3)
			ball.add_child(trail)
			Gear.add(ball, Gear.ball(0.32), Vector3.ZERO, Looks.glow(Color("ffd070")))
			match_ref.add_child(ball)
			Looks.blaze(trail, true)
			var start: Vector3 = d[0]
			var end: Vector3 = d[1]
			ball.global_position = start
			var tw := ball.create_tween()
			tw.tween_method(func(k: float): ball.global_position = start.lerp(end, k) + Vector3.UP * 4.0 * 1.5 * k * (1.0 - k), 0.0, 1.0, Match.OMEN)
			tw.tween_callback(ball.queue_free)
		"boss_bang":
			Sfx.play("boom", -4.0)
			match_ref._fireball(d[0] + Vector3.UP * 0.5)
			match_ref._flash_light(d[0] + Vector3.UP, Color("ffa050"), 0.3)
			_shake(d[0], 0.45)
		"boss_snap":
			Sfx.play("snap", 0.0)
			_shake(global_position, 0.25)
		"boss_snatch":
			Sfx.play("roar", 0.0)
			var f: Fighter = match_ref.fighters.get(d[0])
			for v in match_ref.views:
				if v.fighter == f:
					v.message("STRUGGLE!", 1.5)
		"boss_free":
			var f: Fighter = match_ref.fighters.get(d[0])
			if f:
				match_ref._float_text(f, "FREE!", Color("7dff9a"))
				Sfx.play("go", -4.0)
		"boss_shot":
			if is_instance_valid(_strip):
				_strip.queue_free()
			Sfx.play("roar", 2.0)
			match_ref._tell_all("IT'S FALLING!", 1.4)
		"boss_crash":
			Sfx.play("boom", 2.0)
			arena.burst(d[0] + Vector3.UP * 0.3, Gear.mat(Color("cfc8ba")), 44, 0.25, 9.0)
			_shake(d[0], 0.9)
			if d[1]:
				match_ref._tell_all("NOW! HIT IT!", 1.4)
		"boss_gust":
			Sfx.play("breath", 2.0)
			arena.burst(d[0] + Vector3.UP * 0.2, Gear.mat(Color("ddd5c5")), 40, 0.12, 11.0, Vector3.UP * 0.3, 90.0)
			_shake(d[0], 0.4)
		"boss_furious":
			Sfx.play("roar", 4.0)
			match_ref._tell_all("THE DRAGON IS FURIOUS!", 2.0)
			_shake(global_position, 0.6)
		_:
			super(kind, d)


## Burning ground, on every computer, so that everybody's fighters slide and burn alike.
func _patch(at: Vector3, time: float) -> void:
	var icy := arena.on_ice(at)
	var n := Looks.burning(PATCH, randi() % 3 == 0)
	n.position = at
	arena.add_child(n)
	var z := {"kind": "fire", "frame": Transform3D(Basis.IDENTITY, at), "half": Vector2(PATCH, PATCH), "round": true}
	arena.zones.append(z)
	var tw := n.create_tween()
	tw.tween_interval(time)
	tw.tween_callback(func():
		n.get_child(0).emitting = false
		n.get_child(1).visible = false
		if icy: # it has melted a hole
			z.kind = "wet"
			z.half = Vector2.ONE * Arena.MELTED
			Gear.add(arena, Gear.cyl(Arena.MELTED, Arena.MELTED, 0.02, 20), at + Vector3.UP * 0.025, Gear.mat(Color("7f8d94"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			z.kind = "ashes")
	tw.tween_interval(6.0)
	tw.tween_callback(n.queue_free)


func _ash(i: int) -> void:
	var c: Dictionary = arena.covers[i]
	if c.zone.kind != "bush":
		return
	c.zone.kind = "ashes"
	var at: Vector3 = c.zone.frame.origin
	var f := Looks.burning(1.4, true)
	f.position = at
	arena.add_child(f)
	f.create_tween().tween_callback(f.queue_free).set_delay(3.0)
	arena.burst(at + Vector3.UP, Gear.mat(Color("2a2320")), 26, 0.14, 4.0)
	for n: Node3D in c.solid + c.ghost:
		n.create_tween().tween_property(n, "scale", Vector3.ONE * 0.01, 1.2)
		n.create_tween().tween_callback(n.hide).set_delay(1.25)
