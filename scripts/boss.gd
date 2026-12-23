class_name Boss
extends Fighter
## The giant Santa everybody fights together. The host decides what he does;
## the other computers only see his moves and the events he sends.

enum { WALK, SWING, STOMP, LEAP, THROW, DIZZY }

const SIZE := 2.8
const REACH := 4.9 # of the candy cane, from his middle
const WIND := {SWING: 0.95, STOMP: 1.0, LEAP: 0.7, THROW: 0.8} # seconds of warning before each move
const CROUCH := 0.55 # of the stomp's warning, the rest is the hop
const AIR := 0.9 # seconds a leap lasts
const LANDS := 2.4 # how close to a landing is too close
const WAVE := 9.0 # metres per second
const WAVE_END := 11.0
const POP := 2.8 # how far an exploding present reaches
const TOUGH := 1.25 # his blows were tuned for 100 health, now it is normally 125
const HELPED_AT := 50.0 # health of somebody who was helped up
const HELP_TIME := 3.0

var act: int = WALK
var angry := false
var waves: Array = [] # [middle, radius, ids that are done with it]
var gifts: Array = [] # [where it lands, seconds left]
var _foe: Fighter = null
var _foe_t := 0.0
var _wait := 1.2
var _last: int = WALK
var _done := false
var _bound := 0.0 # moon walking
var _again := 0 # moves he adds without a pause
var _stuck := 0.0
var _smash_t := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _quarters := 3
var _big := Node3D.new()
var _glow: OmniLight3D


static func health(players: int) -> float:
	return 420.0 if players == 1 else 200.0 + 400.0 * players # nobody helps you up when you are alone


static func elves(players: int) -> int:
	return clampi(1 + players / 2, 2, 4)


func setup(slot: Dictionary, color: Color) -> void:
	super(slot, color)
	girth = 0.9
	extra = 3.6
	collision_mask = WORLD | FENCE
	_shape.shape.radius = girth
	_shape.shape.height = TALL + extra
	_shape.position.y = (TALL + extra) * 0.5
	st = st.duplicate()
	st.reach = REACH - girth
	_glide.remove_child(rig)
	_glide.add_child(_big)
	_big.scale = Vector3.ONE * SIZE
	_big.add_child(rig)


func center() -> Vector3:
	return global_position + Vector3.UP * 2.3


## Everything goes faster when he is angry.
func _pace() -> float:
	return 1.4 if angry else 1.0


func _wind(a: int) -> float:
	return WIND[a] / _pace()


## On the moon he floats: longer and higher.
func _air() -> float:
	return AIR * (1.8 if Game.twist == "moon" else 1.0)


func _high(usual: float) -> float:
	return usual * (1.7 if Game.twist == "moon" else 1.0)


## Back to the ground, slowly on the moon.
func _sink(dt: float) -> void:
	global_position.y = move_toward(global_position.y, 0.0, dt * (3.0 if Game.twist == "moon" else 20.0))
	grounded = global_position.y < 0.1


func simulate(dt: float) -> void:
	_was_pos = global_position
	_was_yaw = rotation.y
	state_t += dt
	shown_speed = 0.0
	if not active or match_ref.over:
		_sink(dt)
		return
	_roll_waves(dt)
	_drop_gifts(dt)
	_wait -= dt
	_foe_t -= dt
	if not is_instance_valid(_foe) or _foe.state == DEAD or _foe_t <= 0.0:
		_choose_foe()
	if not _foe:
		return
	if act in [SWING, THROW, DIZZY]:
		_sink(dt)
	match act:
		WALK:
			_walk(dt)
		SWING:
			if state_t < _wind(SWING) * 0.75:
				_turn(_yaw_of(_foe.global_position - global_position), dt * 5.0)
			elif state_t > _wind(SWING):
				_sweep()
				if state_t > _wind(SWING) + 0.25:
					_follow_up(0.4)
		STOMP:
			var hop := _wind(STOMP) * (1.0 - CROUCH) * _air() / AIR
			var k := clampf((state_t - _wind(STOMP) * CROUCH) / hop, 0.0, 1.0)
			global_position.y = _from.y * (1.0 - k) + 4.0 * _high(1.5) * k * (1.0 - k)
			grounded = k <= 0.0 or k >= 1.0
			if k >= 1.0:
				_land()
		LEAP:
			var k := clampf((state_t - _wind(LEAP)) / _air(), 0.0, 1.0)
			global_position = _from.lerp(_to, k) + Vector3.UP * 4.0 * _high(5.0) * k * (1.0 - k)
			grounded = k <= 0.0 or k >= 1.0
			if k >= 1.0:
				_land()
		THROW:
			_turn(_yaw_of(_foe.global_position - global_position), dt * 5.0)
			if not _done and state_t > _wind(THROW):
				_done = true
				_throw()
			elif state_t > _wind(THROW) + 0.6:
				_follow_up(0.1)
		DIZZY:
			if state_t > _stun_len:
				_rest(0.0)


## After a while, or when the one he was after is down. Closer ones are likelier.
func _choose_foe() -> void:
	_foe_t = randf_range(3.0, 5.0)
	_foe = null
	var least := INF
	for f: Fighter in _enemies():
		var cost := f.global_position.distance_to(global_position) + randf_range(0.0, 8.0)
		if cost < least:
			least = cost
			_foe = f


func _enemies() -> Array:
	return match_ref.fighters.values().filter(func(f): return f.state != DEAD and not is_friend(f))


func _walk(dt: float) -> void:
	var y := global_position.y
	var to := (_foe.global_position - global_position).slide(Vector3.UP)
	var far := to.length()
	_turn(_yaw_of(to), dt * 4.0)
	if far > REACH * 0.65:
		velocity = forward() * (6.0 if angry else 4.2)
		_smash_t -= dt
		if _smash_t <= 0.0:
			_smash_t = 0.15
			_smash(global_position + forward() * 0.8, 1.9)
		move_and_slide()
		if Game.twist == "moon": # in big slow bounds
			_bound += dt * 2.6
			y = maxf(y - dt * 3.0, absf(sin(_bound)) * 1.1)
		var moved := (global_position - _was_pos).slide(Vector3.UP).length() / dt
		shown_speed = moved
		_stuck = _stuck + dt if moved < 1.2 else maxf(0.0, _stuck - dt)
	global_position.y = y
	if y > 0.0 and (Game.twist != "moon" or far <= REACH * 0.65):
		_sink(dt)
	grounded = global_position.y < 0.1
	if _stuck > 0.8:
		_stuck = 0.0
		if _leap():
			return
		_begin(THROW)
	if _wait > 0.0:
		return
	var likely := []
	if far < REACH:
		likely = [SWING, SWING, SWING, STOMP, STOMP, THROW]
	elif far < 11.0:
		likely = [THROW, THROW, LEAP, STOMP, WALK]
	else:
		likely = [LEAP, THROW]
	if _foe.global_position.y > 1.8 and far < REACH: # up on something: the stomp would do nothing
		likely = [SWING, THROW]
	likely = likely.filter(func(a): return a == SWING or a != _last)
	var next: int = likely.pick_random() if likely else SWING
	if far < REACH and forward().dot(to.normalized()) < 0.2: # hiding behind him does not help
		next = STOMP
	_again = randi_range(0, 2) if angry else (1 if randf() < 0.25 else 0)
	if next == WALK:
		_wait = 1.0
	elif next != LEAP or not _leap():
		_begin(next if next != LEAP else THROW)


func _begin(next: int) -> void:
	_from = global_position
	act = next
	_last = next
	_done = false
	_hit_already.clear()
	dir = [FROM_RIGHT, FROM_LEFT].pick_random() if next == SWING else RISE
	st.windup = _wind(next) # computer fighters read this
	_go(ATTACK)
	if next == SWING:
		Game.event.rpc("boss_ho", [])


func _rest(more: float) -> void:
	act = WALK
	grounded = true
	_wait = (randf_range(0.5, 1.1) + more) / _pace()
	_go(IDLE)


## Angry, he often strikes again at once: two or three moves in a row.
func _follow_up(more: float) -> void:
	if _again <= 0 or not is_instance_valid(_foe) or _foe.state == DEAD:
		_rest(more)
		return
	_again -= 1
	var near := (_foe.global_position - global_position).slide(Vector3.UP).length() < REACH + 1.0
	_begin([SWING, SWING, STOMP].pick_random() if near else [THROW, STOMP].pick_random())


func _sweep() -> void:
	if not _done:
		_done = true
		Game.event.rpc("swing", [id])
		_smash(global_position + forward() * 2.6, 2.0)
	for f: Fighter in _enemies():
		var to := f.global_position - global_position
		var flat := to.slide(Vector3.UP)
		if f in _hit_already or flat.length() > REACH + 0.3 or to.y > 4.5 or flat.length() > 0.8 and rad_to_deg(forward().angle_to(flat)) > 80.0:
			continue
		_hit_already.append(f)
		if match_ref._hurt(f, 30.0 * TOUGH, global_position, 2.6, 0.2, 0.35, "", true, self) == "parry":
			return


## Jumps onto somebody. Returns false if there is no room to land.
func _leap() -> bool:
	for off in [0.0, 1.5, 3.0]:
		for i in (8 if off > 0.0 else 1):
			var at: Vector3 = (_foe.global_position * Vector3(1, 0, 1)) + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * off
			var edge: float = arena.half - 2.6
			at = Vector3(clampf(at.x, -edge, edge), 0, clampf(at.z, -edge, edge))
			if at.distance_to(global_position) > 2.0 and _room(at):
				_begin(LEAP)
				_to = at
				rotation.y = _yaw_of(_to - _from)
				Game.event.rpc("boss_mark", [_to, LANDS, _wind(LEAP) + _air()])
				return true
	return false


## Only what he cannot smash is in the way.
func _room(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := CylinderShape3D.new()
	ball.radius = girth
	ball.height = 2.0
	q.shape = ball
	q.transform = Transform3D(Basis(), at + Vector3.UP * 1.3)
	q.collision_mask = WORLD
	var planks := arena.decks.map(func(d): return d.node)
	return get_world_3d().direct_space_state.intersect_shape(q, 16).all(func(h): return h.collider.has_meta("block") or h.collider in planks)


func _land() -> void:
	global_position.y = 0.0
	Game.event.rpc("boss_stomp", [global_position])
	_smash(global_position, 2.6)
	var done := []
	for f: Fighter in _enemies():
		var to := f.global_position - global_position
		if to.slide(Vector3.UP).length() < LANDS and to.y < 2.0:
			done.append(f.id)
			match_ref._hurt(f, 30.0 * TOUGH, global_position, 2.4, 0.2, 0.0, "STOMPED!", false)
	waves.append([global_position, LANDS - 0.6, done])
	_follow_up(0.3)


## The ring on the ground hurts whoever stands on it when it passes. Jump!
func _roll_waves(dt: float) -> void:
	for w in waves.duplicate():
		w[1] += WAVE * dt
		if w[1] > WAVE_END:
			waves.erase(w)
			continue
		for f: Fighter in _enemies():
			if f.id in w[2] or not f.grounded or f.global_position.y > 0.6:
				continue
			if absf((f.global_position - w[0]).slide(Vector3.UP).length() - w[1]) < 0.4:
				if match_ref._hurt(f, 15.0 * TOUGH, w[0], 1.6, 0.2, 0.0, "", false) != "miss":
					w[2].append(f.id)


## Is a ring about to reach this fighter? Returns it once it is time to jump, or an empty list.
func wave_near(f: Fighter) -> Array:
	for w in waves:
		var gap: float = (f.global_position - w[0]).slide(Vector3.UP).length() - w[1]
		if gap > 0.0 and gap < 2.2 and f.id not in w[2]:
			return w
	return []


func _throw() -> void:
	var those := _enemies()
	those.shuffle()
	var from := global_position + Vector3.UP * 4.0 + forward()
	for i in 1 + ceili(those.size() * 0.6) + (2 if angry else 0):
		var f: Fighter = those[i % those.size()]
		var at := f.global_position
		if i % 2 == 1: # some land where you are going
			at += f.velocity.slide(Vector3.UP).limit_length(6.0) * 0.7
		if i >= those.size():
			at += Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		var edge: float = arena.half - 1.5
		at = Vector3(clampf(at.x, -edge, edge), at.y, clampf(at.z, -edge, edge))
		var below := _ray(at + Vector3.UP, at + Vector3.DOWN * 8.0, WORLD)
		if below:
			at = below.position
		gifts.append([at, Match.OMEN])
		Game.event.rpc("boss_gift", [from, at])


func _drop_gifts(dt: float) -> void:
	for g in gifts.duplicate():
		g[1] -= dt
		if g[1] > 0.0:
			continue
		gifts.erase(g)
		var at: Vector3 = g[0]
		Game.event.rpc("boss_pop", [at])
		for f: Fighter in _enemies():
			var d := f.global_position.distance_to(at)
			if d < POP and not f._ray(f.center(), at + Vector3.UP * 0.5, WORLD):
				match_ref._hurt(f, lerpf(28.0, 12.0, d / POP) * TOUGH, at, 1.8, 0.2, 0.0, "MERRY CHRISTMAS!", false)
		for i in arena.blocks.size():
			if arena.blocks[i].hp > 0.0 and arena.blocks[i].node.global_position.distance_to(at) < 2.0:
				match_ref._damage_block(i, 70.0, id)
		for p in arena.props:
			var to := p.global_position - at
			if not p.gone and to.length() < POP:
				p.shove(id, (to.normalized() + Vector3.UP * 0.6) * p.mass * 5.0)
				match_ref.light(p, id, 0.3)


## Somewhere to get away from: where he lands, or a present does.
func threat(at: Vector3) -> Vector3:
	if act == LEAP and _to.distance_to(at) < LANDS + 0.8:
		return _to
	for g in gifts:
		if g[0].distance_to(at) < POP + 0.4:
			return g[0]
	return Vector3.INF


## Walls, poles and crates do not stop him.
func _smash(at: Vector3, reach: float) -> void:
	for i in arena.blocks.size():
		var b: Dictionary = arena.blocks[i]
		if b.hp > 0.0 and (b.node.global_position - at).slide(Vector3.UP).length() < reach:
			match_ref._damage_block(i, 999.0, id)
	for i in arena.decks.size(): # his head would hit it: break a pole
		if not arena.decks[i].down and arena.on_deck(i, at, true, 0.8):
			for k in arena.blocks.size():
				if arena.blocks[k].get("deck", -1) == i and arena.blocks[k].hp > 0.0:
					match_ref._damage_block(k, 999.0, id)
					break
	for p in arena.props:
		var to := p.global_position - at
		if not p.gone and to.slide(Vector3.UP).length() < reach and to.y < 4.0:
			p.shove(id, (to.slide(Vector3.UP).normalized() + Vector3.UP * 0.4) * p.mass * 4.0)
			match_ref.light(p, id)


# --- being hit ------------------------------------------------------------------

## Too heavy to be pushed or staggered, but a parry makes him dizzy, and then everything hurts more.
func take_hit(amount: float, _from_where: Vector3, _knock_by: float, _pierce := 0.0, _guard := 0.0, _blockable := true) -> String:
	if state == DEAD or match_ref.over:
		return "miss"
	hp -= amount * (1.5 if act == DIZZY else 1.0)
	held_on = false
	if hp <= 0.0:
		die()
		return "kill"
	if hp < max_hp * _quarters / 4.0:
		_quarters -= 1
		var friends: int = match_ref.fighters.values().filter(func(f): return not is_friend(f)).size()
		for i in ceili(friends / 2.0): # one for every two of them
			match_ref._drop_flask(self, Vector3.FORWARD.rotated(Vector3.UP, i * 1.7) * (1.6 if friends > 2 else 0.0))
	if not angry and hp < max_hp * 0.5:
		angry = true
		match_ref.call_elves(self)
		if act != DIZZY: # he roars: a moment to get ready
			_rest(0.0)
			_wait = 2.0
	return "hit"


func parried() -> void:
	if state == DEAD:
		return
	act = DIZZY
	_stun_len = 2.2
	_go(STUN)


func stumble() -> void:
	pass


## The elves give up with him.
func die() -> void:
	super()
	waves.clear()
	gifts.clear()
	for f: Fighter in match_ref.fighters.values():
		if f != self and is_friend(f) and f.state != DEAD:
			f.die()


# --- showing him (every computer) -------------------------------------------------

func pack() -> Array:
	return super() + [act, angry]


func unpack(d: Array) -> void:
	super(d)
	act = d[-2]
	angry = d[-1]


func _pose(dt: float) -> void:
	var t := state_t
	var how := state
	var low := false
	if state == ATTACK:
		var wind: float = rig.st.windup
		match act:
			SWING, THROW: # slow down the windup to how long he really takes
				t = t / _wind(act) * wind if t < _wind(act) else wind + t - _wind(act)
			STOMP:
				how = IDLE
				low = t < _wind(STOMP) * CROUCH
			LEAP:
				how = IDLE
				low = t < _wind(LEAP)
	rig.bloody(0.0)
	rig.pose(how, t, false, shown_speed / SIZE, grounded, 0.0, dt, dir, false, low)
	if angry and state != DEAD:
		if not _glow:
			_glow = OmniLight3D.new()
			_glow.light_color = Color("ff2a10")
			_glow.omni_range = 6.0
			_glow.position = Vector3(0, 4.6, -1.2)
			_glide.add_child(_glow)
		_glow.light_energy = 2.5 + sin(match_ref.clock * 9.0)
	elif _glow:
		_glow.light_energy = 0.0


func _footsteps() -> void:
	var n := rig.strides()
	if n == _steps_taken:
		return
	_steps_taken = n
	if state != IDLE or shown_speed < 0.5:
		return
	Sfx.play("thud", -9.0)
	for v in match_ref.views:
		v.shake(clampf(0.16 - v.subject.global_position.distance_to(global_position) * 0.008, 0.0, 0.12))


func on_event(kind: String, d: Array) -> void:
	match kind:
		"boss_ho":
			Sfx.play("ho", -2.0)
		"boss_mark":
			_mark(d[0], d[1], d[2])
			Sfx.play("ho", 0.0)
		"boss_stomp":
			Sfx.play("boom", 0.0)
			arena.burst(d[0] + Vector3.UP * 0.2, Gear.mat(Color("cfc8ba")), 30, 0.2, 7.0)
			for v in match_ref.views:
				v.shake(clampf(0.8 - v.subject.global_position.distance_to(d[0]) * 0.03, 0.15, 0.7))
			var m := Looks.glow(Color(1.0, 0.75, 0.3, 0.9))
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var ring := TorusMesh.new()
			ring.inner_radius = 0.93
			ring.outer_radius = 1.0
			ring.rings = 64
			var n := Gear.add(match_ref, ring, d[0] + Vector3.UP * 0.12, m)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var start := LANDS - 0.6
			n.scale = Vector3(start, 3.0, start)
			var time := (WAVE_END - start) / WAVE
			var tw := n.create_tween()
			tw.tween_property(n, "scale", Vector3(WAVE_END, 3.0, WAVE_END), time)
			tw.parallel().tween_property(m, "albedo_color:a", 0.25, time)
			tw.tween_callback(n.queue_free)
		"boss_gift":
			_mark(d[1], POP, Match.OMEN)
			Sfx.play("arrow", -2.0)
			var box := _present()
			match_ref.add_child(box)
			box.global_position = d[0]
			var start: Vector3 = d[0]
			var end: Vector3 = d[1]
			var tw := box.create_tween()
			tw.tween_method(func(k: float):
				box.global_position = start.lerp(end, k) + Vector3.UP * 4.0 * 3.5 * k * (1.0 - k)
				box.rotation = Vector3(k * 9.0, k * 5.0, 0), 0.0, 1.0, Match.OMEN)
			tw.tween_callback(box.queue_free)
		"boss_pop":
			Sfx.play("boom", -3.0)
			for c in ["d3141c", "2f9e4d", "ffd75e", "ffffff"]:
				arena.burst(d[0] + Vector3.UP * 0.4, Looks.glow(Color(c)), 14, 0.12, 8.0)
			match_ref._flash_light(d[0] + Vector3.UP, Color("ffc070"), 0.3)
			for v in match_ref.views:
				v.shake(clampf(0.6 - v.subject.global_position.distance_to(d[0]) * 0.05, 0.05, 0.5))
		"boss_elves":
			Sfx.play("ho", 4.0)
			match_ref._tell_all("SANTA IS ANGRY!", 2.0)
			for at in d[0]:
				arena.burst(at + Vector3.UP, Looks.glow(Color("7dff9a")), 24, 0.09, 5.0)
			rig.flash(Color("ff3020"))
		"boss_help":
			var f: Fighter = match_ref.fighters.get(d[0])
			if f:
				Sfx.play("go", -2.0)
				f.rig.flash(Color("7dff9a"))
				match_ref._float_text(f, "BACK ON YOUR FEET!", Color("7dff9a"))


func _mark(at: Vector3, r: float, time: float) -> void:
	var ring := Looks.omen(r, time, Color(1.0, 0.3, 0.2, 0.7))
	ring.position = at + Vector3.UP * 0.06
	match_ref.add_child(ring)
	ring.create_tween().tween_callback(ring.queue_free).set_delay(time)


func _present() -> Node3D:
	var n := Node3D.new()
	var paper: Array = [["d3141c", "ffd75e"], ["2f9e4d", "ffffff"], ["3a6fd8", "ffd75e"]].pick_random()
	Gear.add(n, Gear.box(0.8, 0.7, 0.8), Vector3.ZERO, Gear.mat(Color(paper[0])))
	var ribbon := Gear.mat(Color(paper[1]))
	Gear.add(n, Gear.box(0.82, 0.72, 0.16), Vector3.ZERO, ribbon)
	Gear.add(n, Gear.box(0.16, 0.72, 0.82), Vector3.ZERO, ribbon)
	for x in [-1.0, 1.0]:
		Gear.add(n, Gear.ball(0.13), Vector3(x * 0.14, 0.42, 0), ribbon).scale = Vector3(1.2, 0.7, 0.7)
	return n
