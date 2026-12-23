class_name Fighter
extends CharacterBody3D
## One knight. Simulated on the host from input; on clients only interpolated.

enum { IDLE, ATTACK, BLOCK, DODGE, STUN, CLIMB, DEAD }

## Ways to strike, picked by how you are moving when you attack.
enum { FROM_RIGHT, FROM_LEFT, CHOP, RISE, THRUST, PLUNGE, WHIRL, LASH }

# A head on a chain: tap for a short blow with the haft, hold to whirl it, let go to strike far.
const HOLD := 0.16 # seconds until holding the button counts
const SPIN_UP := 0.25 # until the whirling head hurts
const WHIRL_COST := 18.0 # stamina per second
const CHARGE := 1.5 # seconds of whirling for the hardest strike
const LASH_T := [0.2, 0.12, 0.36] # wind-up, strike, recovery

const MAX_HP := 100.0
const GRAVITY := 20.0
const JUMP_SPEED := 7.0
const MANTLE := 2.5
const TALL := 1.8
const CROUCHED := 1.3
const SPRINT_COST := 20.0 # stamina per second
const JUMP_COST := 10.0
const EDGE := 6.2 # how hard skates bite in a turn, in m/s per second
const SHARP := 1.95 # turning further than this on ice means braking
const SURPRISE := 1.5 # seconds after leaving a bush
const PARRY := 0.2 # a guard raised this shortly before a blow turns it back
const PARRY_REST := 0.45 # hammering the button does not help
const CLIMB_COST := 15.0 # pulling yourself up a ledge; ladders are free
const WORLD := 1
const FIGHTERS := 2
const PROPS := 4
const FENCE := 8 # invisible, keeps fighters off the outer walls

var id := 0
var info := {}
var st := {}
var rig: Rig
var arena: Arena
var match_ref: Node
var hp := MAX_HP
var max_hp := MAX_HP
var girth := 0.0 # how much wider and taller than a normal fighter
var extra := 0.0
var help := 0.0 # fallen in a boss fight: 1 is back on your feet
var manning := -1 # the ballista in their hands, see Castle
var carried := false # in the claws of the dragon
var struggle := 0.0 # presses to get loose
var absent := false # an elf who has not been called yet
var stamina := 100.0
var state := IDLE
var state_t := 0.0
var heavy := false
var dir := FROM_RIGHT
var slide := false # attack started from a dodge
var grounded := true
var shown_speed := 0.0
var active := false # false during the countdown
var sneaking := false
var concealed := false # in a bush, where enemies see nothing of you
var _guard_foe: Fighter = null # who the guard is raised against, without a mouse
var crowned := false # wears the crown: cannot hide or sprint, see Crown
var safe := 0.0 # seconds nobody can hurt them, just after coming back
var poised := false # hidden long enough for a surprise attack
var _spray_wait := 0.0
var _scraped := false
var _hidden_t := 0.0
var _rustle_in := 0.0 # seconds until the leaves give a hint
var _surprise := 0.0 # seconds left for it
var sprinting := false
var main_st := {}
var side_st := {} # empty without a side weapon
var aiming := false # holding the side weapon
var ammo := 0

# input, written by the match
var in_move := Vector2.ZERO
var in_yaw := 0.0
var in_pitch := 0.0
var in_held := 0
var _presses := PackedByteArray()
var _queued := -1
var _queue_t := 0.0

var felled_by := -1 # who defeated you, and with what
var felled_how := ""

var _hit_already: Array = []
var _combo := 0
var _combo_t := 0.0
var _ball_was := Vector3.ZERO
var _struck := false
var charge := 0.0 # how much swing the whirl gave the strike
var swept := false # being hit by a whirling head, which stops any blow
var whirled := {} # fighter id -> when the whirling head last hit them
var _whoosh := 0.0
var _ring: Node3D # on the ground: how far the whirl reaches, and where the strike will land
var _spot: Node3D
var draw_power := 1.0 # how far a bow was drawn when it was let go
const LEAST_DRAW := 0.3
var _plunge_speed := 0.0 # how fast you fell during an attack from the air
var _let_go := false # the weapon held high during a fall comes down
var _net_t := 0.0
var _stun_len := 0.3
var _escape_at := 0.0 # into a stagger, when dodging or blocking out of it is allowed
# hits taken in a row: each staggers less, the third knocks you clear
var _streak := 0
var _since_hit := 9.0
var _target: Fighter = null # who the current swing is meant for
var _aim_yaw := 0.0
var _own_aim := false # swinging where the stick points, not where the camera looks
var _breather := 0.0 # after a chain of hits: blows hurt but cannot stagger you, so you can get away
var _knock := Vector3.ZERO
var held_on := false # the last hit did not stop the swing
var _tangle_wait := 0.0
var _guard_age := 9.0 # since the block button went down
var _guard_sharp := false # that press can still parry
var pushed_by := -1 # who last sent this fighter flying, and how long ago
var pushed_age := 9.0
var burning := 0.0 # seconds left on fire
var burnt_by := -1
var spike_wait := 0.0
var _scorch_t := 0.0
var _flames: Node3D
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _dodge_dir := Vector3.ZERO
var _regen_wait := 0.0
var _winded := false # ran out of breath: needs a fresh double tap
var _steps_taken := 0
var _on_layer := false
var _fall_speed := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_vel := Vector3.ZERO
var _net_clock := -1.0
var _net_age := 0.0
# The rules run 60 times a second, screens often 120: draw in between the steps.
var _glide := Node3D.new()
var _was_pos := Vector3.ZERO
var _was_yaw := 0.0
var _shape: CollisionShape3D


## Seconds from the start of the current blow until it can land.
func lands_at() -> float:
	if dir == WHIRL:
		return 99.0
	return (LASH_T[0] if dir == LASH else st.windup) * heavy_time(st, heavy)


func whirling() -> bool:
	return state == ATTACK and dir == WHIRL


func whirl_reach() -> float:
	return st.reach - 0.25


static func heavy_time(s: Dictionary, is_heavy: bool) -> float:
	return (1.35 if s.ranged > 0.0 else 1.5) if is_heavy else 1.0


func setup(slot: Dictionary, color: Color) -> void:
	info = slot
	id = slot.id
	max_hp = slot.get("hp", MAX_HP)
	hp = max_hp
	st = Gear.stats(slot.loadout)
	main_st = st
	side_st = Gear.side_stats(slot.loadout)
	ammo = st.ammo
	_presses.resize(Dev.COUNT)
	collision_layer = FIGHTERS
	collision_mask = WORLD | FIGHTERS | PROPS | FENCE
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.3
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = TALL
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	rig = Rig.new()
	add_child(_glide)
	_glide.add_child(rig)
	var worn: Dictionary = slot.loadout
	if Game.look == "ice": # skates for everybody
		worn = worn.duplicate()
		worn.look = Wardrobe.clean(worn.get("look")).merged({"shoes": Wardrobe.SKATES}, true)
	rig.setup(worn, color)


func place(pos: Vector3, yaw: float) -> void:
	position = pos
	rotation.y = yaw
	in_yaw = yaw
	_net_pos = pos
	_net_yaw = yaw
	_net_vel = Vector3.ZERO
	_was_pos = pos
	_was_yaw = yaw


func set_input(move: Vector2, yaw: float, pitch: float, held: int, presses: PackedByteArray) -> void:
	in_move = move.limit_length(1.0)
	in_yaw = yaw
	in_pitch = clampf(pitch, -1.3, 1.3)
	in_held = held
	for i in Dev.COUNT:
		if presses[i] != _presses[i]:
			if i == Dev.BLOCK:
				_guard_sharp = _guard_age > PARRY_REST
				_guard_age = 0.0
			struggle += 1.0
			if i < Dev.SNEAK: # sneak and sprint are held, not queued
				_queued = i
				_queue_t = 0.3
	_presses = presses


func forward() -> Vector3:
	return -global_basis.z


## Yourself or somebody from your team: weapons pass them by.
func is_friend(f: Fighter) -> bool:
	return f == self or Game.same_side(info, f.info)


## Where a blow from there meets this fighter. Only the dragon is long enough for that to matter.
func spot(_from_where: Vector3) -> Vector3:
	return global_position


func aim_point(_from_where: Vector3) -> Vector3:
	return center()


## Grabbed, or let go again.
func seize(on: bool) -> void:
	carried = on
	struggle = 0.0
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	grounded = false
	aiming = aiming and not on
	if state != DEAD:
		_stun_len = 0.3
		_go(STUN if on else IDLE)


func center() -> Vector3:
	return global_position + Vector3.UP * (0.75 if sneaking else 1.1)


func _go(s: int) -> void:
	state = s
	state_t = 0.0


func _take(button: int) -> bool:
	if _queued == button:
		_queued = -1
		return true
	return false


## Where to draw this fighter right now.
func shown_position() -> Vector3:
	return _glide.global_position


func simulate(dt: float) -> void:
	_was_pos = global_position
	_was_yaw = rotation.y
	state_t += dt
	if carried: # the dragon moves us
		stamina = minf(100.0, stamina + dt * 10.0)
		return
	if manning >= 0:
		in_move = Vector2.ZERO
		in_held = 0
		_queued = -1
		_turn(in_yaw, dt * 14.0)
	_queue_t -= dt
	_combo_t -= dt
	if _queue_t <= 0.0 or not active:
		_queued = -1
	_regen_wait -= dt
	_since_hit += dt
	_breather -= dt
	_tangle_wait -= dt
	_guard_age += dt
	pushed_age += dt
	spike_wait -= dt
	_gait(dt)
	_hide(dt)
	if aiming and ammo <= 0 and state != ATTACK: # out of arrows: back to the main weapon
		equip(false)
	if _regen_wait <= 0.0 and state in [IDLE, BLOCK]:
		stamina = minf(100.0, stamina + dt * (30.0 if state == IDLE else 10.0))
	var wish := Vector3.ZERO
	if active and state != DEAD:
		wish = Basis(Vector3.UP, in_yaw) * Vector3(in_move.x, 0, in_move.y)
	var target := Vector3.ZERO
	match state:
		IDLE:
			target = wish * st.speed * (0.45 if sneaking else (1.55 if sprinting else 1.0))
			if wish.length() > 0.1:
				if grounded and arena.on_ice(global_position):
					_turn(_skate_yaw(wish), dt * 9.0)
				else:
					_turn(_yaw_of(wish), dt * 18.0)
			_free_actions(wish)
		BLOCK:
			target = wish * st.speed * (0.3 if sneaking else 0.45)
			_turn(_guard_yaw(wish), dt * 16.0)
			if not in_held & (1 << Dev.BLOCK):
				_go(IDLE)
			else:
				_free_actions(wish)
		ATTACK:
			if _queued == Dev.BLOCK and _may_call_off():
				_queued = -1
				_combo = 0
				_guard()
			else:
				target = _attack_motion(wish)
				_attack(dt)
		DODGE:
			target = _dodge_dir * lerpf(11.0, 4.0, state_t / 0.36)
			if state_t > 0.1 and (_queued == Dev.LIGHT or _queued == Dev.HEAVY):
				_start_attack(wish, true)
			elif state_t > 0.36:
				_go(IDLE)
		STUN:
			# staggered, but never frozen: you can turn, stumble and defend yourself early
			target = wish * st.speed * 0.4
			if not _steers():
				_turn(in_yaw, dt * 8.0)
			elif wish.length() > 0.3:
				_turn(_yaw_of(wish), dt * 8.0)
			if state_t > _stun_len:
				_go(IDLE)
			elif _stun_len < 1.0 and state_t > _escape_at and active:
				if _queued == Dev.DODGE or in_held & (1 << Dev.BLOCK):
					_go(IDLE)
					_free_actions(wish)
		CLIMB:
			var k := state_t / 0.45
			global_position = _climb_from.lerp(Vector3(_climb_from.x, _climb_to.y, _climb_from.z), minf(k * 1.6, 1.0))
			if k > 0.6:
				var up := Vector3(_climb_from.x, _climb_to.y, _climb_from.z)
				global_position = up.lerp(_climb_to, minf((k - 0.6) / 0.4, 1.0))
			velocity = Vector3.ZERO
			if k >= 1.0:
				_go(IDLE)
			return
	var accel := (30.0 if state == STUN else 45.0) if grounded else 14.0
	var icy := grounded and arena.on_ice(global_position)
	if icy: # hard to get going, harder to stop
		accel = 3.0 if state == STUN else (6.5 if wish.length() > 0.1 else 3.0)
	elif grounded and arena.in_water(global_position):
		target *= 0.6
	if icy and state in [IDLE, BLOCK] and wish.length() > 0.1 and _knock.length() < 0.5:
		_steer(target, dt)
	else:
		velocity.x = move_toward(velocity.x, target.x + _knock.x, accel * dt)
		velocity.z = move_toward(velocity.z, target.z + _knock.z, accel * dt)
	_knock *= exp(-(4.0 if icy or Game.twist == "moon" else 9.0) * dt)
	var on_ladder := false
	if state in [IDLE, BLOCK] and wish.length() > 0.3:
		on_ladder = _ladder(wish.normalized())
		if not on_ladder and not grounded and velocity.y < 3.0 and _try_mantle(wish.normalized()):
			return
	if on_ladder:
		velocity.y = 3.4
	else:
		velocity.y -= GRAVITY * Twists.gravity() * dt
	_fall_speed = -velocity.y
	move_and_slide()
	grounded = is_on_floor()
	if Game.twist == "bouncy":
		_bounce()
	shown_speed = Vector2(velocity.x, velocity.z).length()
	if on_ladder:
		shown_speed = 3.0
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body is RigidBody3D and col.get_normal().y < 0.5:
			body.push(id, -col.get_normal().slide(Vector3.UP) * minf(shown_speed, 5.0) * 4.0)


## Thrown against a wall: back you come.
func _bounce() -> void:
	if _knock.length() < 4.0:
		return
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if absf(n.y) < 0.5 and _knock.dot(n) < 0.0 and get_slide_collision(i).get_collider() is StaticBody3D:
			_knock = _knock.bounce(n.slide(Vector3.UP).normalized()) * 0.85
			velocity.x = _knock.x
			velocity.z = _knock.z
			Game.event.rpc("boing", [])
			return


## Sneaking or standing still in a bush, for a moment, with nobody hitting you: hidden.
func _hide(dt: float) -> void:
	var quiet := active and state == IDLE and grounded and burning <= 0.0 and not crowned and _since_hit > 1.0 and (sneaking or shown_speed < 0.5) and not info.has("foe")
	_hidden_t = _hidden_t + dt if quiet and arena.zone_at(global_position, ["bush"]) else 0.0
	var before := concealed
	concealed = _hidden_t > 0.4
	if not before:
		_rustle_in = randf_range(5.0, 8.0)
	elif concealed: # creeping about makes more noise than sitting still
		_rustle_in -= dt * (2.5 if shown_speed > 0.5 else 1.0)
		if _rustle_in <= 0.0:
			_rustle_in = randf_range(5.0, 8.0)
			Game.event.rpc("rustle", [arena.cover_at(global_position), id])
	poised = _hidden_t > 1.0
	_surprise = SURPRISE if poised else _surprise - dt


## A blow just after coming out of hiding. It works once.
func surprises() -> bool:
	var yes: bool = _surprise > 0.0 and st.ranged <= 0.0
	_surprise = 0.0
	return yes


func startled() -> void:
	if state == DEAD or held_on:
		return
	_stun_len = 0.8
	_escape_at = 0.5
	_go(STUN)


func _wants_sneak() -> bool:
	return bool(in_held & (1 << Dev.SNEAK))


## Sneaking (slow, low, silent) or sprinting (fast, burns stamina).
func _gait(dt: float) -> void:
	var low := active and state in [IDLE, BLOCK] and grounded and _wants_sneak()
	if sneaking and not low and state in [IDLE, BLOCK] and _ray(global_position + Vector3.UP * 0.5, global_position + Vector3.UP * TALL, WORLD | PROPS):
		low = true # no room to stand up
	if low != sneaking:
		sneaking = low
		_shape.shape.height = CROUCHED if low else TALL
		_shape.position.y = (CROUCHED if low else TALL) * 0.5
	if not in_held & (1 << Dev.SPRINT):
		_winded = false
	sprinting = active and state == IDLE and not crowned and not sneaking and not _winded and in_held & (1 << Dev.SPRINT) and in_move.length() > 0.3
	if sprinting:
		stamina = maxf(0.0, stamina - SPRINT_COST * dt)
		_regen_wait = 0.5
		if stamina <= 0.0:
			_winded = true
			sprinting = false


## Skating: the way you glide bends round in an arc, wider the faster you go.
## Straight back again means braking first.
func _steer(target: Vector3, dt: float) -> void:
	var flat := velocity.slide(Vector3.UP)
	var speed := flat.length()
	if speed < 1.0:
		flat = flat.move_toward(target, 6.5 * dt)
	else:
		var off := flat.signed_angle_to(target, Vector3.UP)
		if absf(off) > SHARP:
			flat = flat.move_toward(Vector3.ZERO, 6.0 * dt)
		else:
			var want := target.length() * lerpf(1.0, 0.6, absf(off) / SHARP) # a tight turn costs speed
			speed = move_toward(speed, want, (6.0 if want > speed else 4.0) * dt)
			flat = flat.normalized().rotated(Vector3.UP, clampf(off, -EDGE / speed * dt, EDGE / speed * dt)) * speed
	velocity.x = flat.x
	velocity.z = flat.z


## Skaters look where they glide, and a little into the turn. To brake they turn sideways.
func _skate_yaw(wish: Vector3) -> float:
	var flat := velocity.slide(Vector3.UP)
	if flat.length() < 1.5:
		return _yaw_of(wish)
	var off := flat.signed_angle_to(wish, Vector3.UP)
	var most := 1.4 if absf(off) > SHARP else 0.5
	return _yaw_of(flat) + clampf(off, -most, most)


func _turn(yaw: float, w: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, minf(w, 1.0))


static func _yaw_of(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


## Without a mouse, the stick (or arrows) says where to strike, not the camera.
func _steers() -> bool:
	return info.dev == "keys" or String(info.dev).begins_with("pad")


## The closest enemy in reach, at most `spread` degrees away from a direction.
func _closest(way: Vector3, spread: float, reach: float) -> Fighter:
	var best: Fighter = null
	for f: Fighter in match_ref.fighters.values():
		var there := f.spot(global_position)
		var to := (there - global_position).slide(Vector3.UP)
		if is_friend(f) or f.state == DEAD or f.concealed and to.length() > 1.5 or to.length() - f.girth > reach or there.y - global_position.y > 2.0 or global_position.y - there.y > (2.0 if grounded else 7.0) + f.extra:
			continue
		if to.length() > 0.3 and rad_to_deg(way.angle_to(to)) > spread or _ray(center(), f.aim_point(global_position), WORLD):
			continue
		best = f
		reach = to.length()
	# pointing straight at a pole or wall with somebody next to it: you mean the pole
	if best and rad_to_deg(way.angle_to((best.spot(global_position) - global_position).slide(Vector3.UP))) > 15.0:
		var ahead := _ray(center(), center() + way.normalized() * st.reach, WORLD)
		if ahead and ahead.collider.has_meta("block"):
			return null
	return best


## Decides where a blow goes: at somebody near where you push, else at somebody
## in front of the camera, else simply where you push (or face).
func _take_aim(wish: Vector3, reach: float) -> void:
	var pushing := wish.length() > 0.3
	_target = _closest(wish, 60.0, reach) if pushing else null
	if not _target:
		_target = _closest(Basis(Vector3.UP, in_yaw) * Vector3.FORWARD, 60.0, reach)
	if not _target and not pushing and _steers():
		_target = _closest(forward(), 110.0, reach)
	_own_aim = not _target and _steers()
	_aim_yaw = _yaw_of(wish) if pushing else rotation.y
	_aim_yaw = _aim()


func _aim() -> float:
	if is_instance_valid(_target) and _target.state != DEAD:
		var to := _target.spot(global_position) - global_position
		if to.length() < st.reach + 4.0 + _target.girth:
			return _yaw_of(to)
	if not _own_aim:
		return in_yaw
	if in_move.length() > 0.3:
		_aim_yaw = in_yaw + atan2(-in_move.x, -in_move.y)
	return _aim_yaw


## Without a mouse, a guard turns towards the enemy by itself.
func _guard_yaw(wish: Vector3) -> float:
	if not _steers():
		return in_yaw
	# keeps facing the same one, instead of turning to and fro between two
	if is_instance_valid(_guard_foe) and _guard_foe.state != DEAD and not _guard_foe.concealed and _guard_foe.global_position.distance_to(global_position) < 5.5:
		return _yaw_of(_guard_foe.global_position - global_position)
	var foe := _closest(forward(), 110.0, 5.0)
	if not foe:
		foe = _closest(Basis(Vector3.UP, in_yaw) * Vector3.FORWARD, 60.0, 5.0)
	_guard_foe = foe
	if foe:
		return _yaw_of(foe.global_position - global_position)
	return _yaw_of(wish) if wish.length() > 0.3 else rotation.y


func _spend(amount: float) -> bool:
	if stamina < amount * 0.5:
		return false
	stamina = maxf(0.0, stamina - amount)
	_regen_wait = 0.6
	return true


func _guard() -> void:
	_guard_foe = null
	_go(BLOCK)


## Still winding up: think better of it and raise the guard. The stamina is gone.
func _may_call_off(asking := false) -> bool:
	return st.ranged <= 0.0 and not slide and dir != PLUNGE and grounded and (asking or in_held & (1 << Dev.BLOCK)) \
		and (state_t < lands_at() * 0.7 and dir != LASH)


func _free_actions(wish: Vector3) -> void:
	if not active:
		return
	if _queued == Dev.LIGHT or _queued == Dev.HEAVY:
		_start_attack(wish, false)
	elif _take(Dev.DODGE):
		# sneaking rests you, so dodging out of it would be a free escape
		if grounded and not sneaking and not _wants_sneak() and _spend(22.0):
			_dodge_dir = wish.normalized() if wish.length() > 0.2 else forward() * -1.0
			if arena.on_ice(global_position): # push off once, then glide
				velocity.x = _dodge_dir.x * 9.0
				velocity.z = _dodge_dir.z * 9.0
			_go(DODGE)
	elif _take(Dev.SHOVE):
		if _spend(15.0):
			_take_aim(wish, 2.4)
			rotation.y = _aim_yaw
			match_ref.shove(self)
			_stun_len = 0.25
			_regen_wait = 0.6
			Game.event.rpc("swing", [id])
	elif _take(Dev.SWITCH):
		if not side_st.is_empty() and (aiming or ammo > 0):
			equip(not aiming)
	elif _take(Dev.JUMP):
		if grounded:
			var d := wish.normalized() if wish.length() > 0.2 else forward()
			if not _try_mantle(d) and _spend(JUMP_COST):
				velocity.y = JUMP_SPEED
				grounded = false
	elif in_held & (1 << Dev.BLOCK) and state != BLOCK and grounded:
		_guard()


## Side weapon in the hand (true) or the main weapon.
func equip(side: bool) -> void:
	if side_st.is_empty():
		return
	aiming = side
	st = side_st if side else main_st
	rig.equip(side)


func _start_attack(wish: Vector3, from_slide: bool) -> void:
	var is_heavy := _queued == Dev.HEAVY
	_queued = -1
	if not _spend(st.swing_cost * (1.6 if is_heavy else 1.0) * (0.6 if st.whirl else 1.0)):
		return
	heavy = is_heavy
	slide = from_slide and st.ranged <= 0.0
	_target = null
	_own_aim = false
	_aim_yaw = in_yaw
	if st.ranged <= 0.0: # bows shoot at the crosshair
		_take_aim(wish, st.reach + (4.0 if slide else 1.3))
	# striking away from the camera: the push chose where, so the cuts take turns
	dir = _pick_direction(wish if absf(angle_difference(in_yaw, _aim_yaw)) < 0.8 else Vector3.ZERO)
	if st.ranged <= 0.0 and not slide and _in_the_air():
		dir = PLUNGE
	_plunge_speed = 0.0
	_let_go = false
	_combo = _combo + 1 if _combo_t > 0.0 else 1
	_combo_t = 1.2
	_hit_already.clear()
	_struck = false
	draw_power = 1.0
	rotation.y = _aim_yaw
	_go(ATTACK)
	_ball_was = rig.ball_position()
	if st.ranged <= 0.0:
		Game.event.rpc("swing", [id])


func _in_the_air() -> bool:
	return not grounded and (velocity.y > 1.0 or not _ray(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 0.5, WORLD | PROPS))


## Falling with the weapon raised: is there somebody, or the ground, close enough below?
func _plunge_lands() -> bool:
	if grounded:
		return true
	if velocity.y > -2.0:
		return false
	for f: Fighter in match_ref.fighters.values():
		if not is_friend(f) and f.state != DEAD and match_ref.below(self, f):
			return true
	return not _ray(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 0.6, WORLD | PROPS).is_empty()


## The blade follows your feet: step left to cut towards the left, forward to
## chop or thrust, back to cut upwards. Standing still mixes it up by itself.
func _pick_direction(wish: Vector3) -> int:
	var lance: bool = info.loadout.head == 5 and not st.chain
	var local := Basis(Vector3.UP, -in_yaw) * wish
	if local.length() > 0.3:
		if absf(local.x) > absf(local.z) * 1.2:
			return FROM_RIGHT if local.x < 0.0 else FROM_LEFT
		if local.z > 0.0:
			return RISE
		return THRUST if lance else CHOP
	if lance:
		return THRUST
	if heavy:
		return CHOP
	return [FROM_RIGHT, FROM_LEFT, CHOP][_combo % 3]


func _attack_motion(wish: Vector3) -> Vector3:
	var k := heavy_time(st, heavy)
	var wind: float = st.windup * k
	if dir == WHIRL:
		return wish * st.speed * 0.65
	if dir == LASH:
		return Vector3.ZERO
	if dir == PLUNGE: # drop onto the enemy
		if grounded:
			return Vector3.ZERO
		if is_instance_valid(_target) and _target.state != DEAD:
			var to := (_target.global_position - global_position).slide(Vector3.UP)
			if to.length() < 3.5:
				return to.limit_length(1.0) * 5.0 if to.length() > 0.6 else Vector3.ZERO
		return wish * st.speed * 0.8
	if slide:
		return _dodge_dir * lerpf(9.5, 1.5, clampf(state_t / (wind + st.active * k + 0.1), 0.0, 1.0))
	if st.ranged <= 0.0 and state_t > wind * 0.7 and state_t < wind + st.active * k:
		return forward() * (5.0 if heavy or dir in [CHOP, THRUST] else 3.5) # step into the blow
	if dir == RISE:
		return Vector3.ZERO # stepping back only chooses the cut, do not back out of range
	return wish * st.speed * 0.45


## How a strike's direction changes it: [damage, arc, extra reach, knockback, guard pierce]
func strike_mods() -> Array:
	var m: Array = {FROM_RIGHT: [1.0, 1.0, 0.0, 1.0, 0.0], FROM_LEFT: [1.0, 1.0, 0.0, 1.0, 0.0],
		CHOP: [1.2, 0.6, 0.1, 1.1, 0.15], RISE: [0.9, 0.7, 0.0, 1.2, 0.0], THRUST: [1.0, 1.0, 0.3, 0.9, 0.0],
		PLUNGE: [1.2, 1.0, 0.0, 1.1, 0.15], WHIRL: [0.35, 1.0, 0.0, 1.2, 0.0], LASH: [lerpf(0.95, 1.75, charge), 1.0, 0.0, 1.1, 0.1]}[dir].duplicate()
	if slide:
		m[0] *= st.slide
		m[3] *= 1.6
	return m


## Round and round over the head. Ends by letting go or running out of breath.
func _whirl(dt: float) -> void:
	charge = clampf(state_t / CHARGE, 0.0, 1.0)
	stamina = maxf(0.0, stamina - WHIRL_COST * dt)
	_regen_wait = 0.6
	_turn(in_yaw, dt * 12.0)
	_whoosh -= dt
	if _whoosh <= 0.0:
		_whoosh = 0.5
		Game.event.rpc("swing", [id])
	if _queued == Dev.DODGE and not _wants_sneak():
		_go(IDLE)
		_free_actions(Basis(Vector3.UP, in_yaw) * Vector3(in_move.x, 0, in_move.y))
	elif stamina <= 0.0 or not in_held & (1 << (Dev.HEAVY if heavy else Dev.LIGHT)):
		_target = _lash_target()
		_own_aim = false
		_aim_yaw = _yaw_of(_target.global_position - global_position) if _target else in_yaw
		dir = LASH
		_queued = -1
		_struck = false
		_hit_already.clear()
		_go(ATTACK)
		Game.event.rpc("swing", [id])
	elif state_t > SPIN_UP:
		match_ref.whirl(self)


func _lash_target() -> Fighter:
	return _closest(Basis(Vector3.UP, in_yaw) * Vector3.FORWARD, 18.0, st.reach + 0.3)


## Where the head would strike if it were let go now.
func lash_spot() -> Vector3:
	var f := _lash_target()
	return f.global_position if f else global_position + Basis(Vector3.UP, in_yaw) * Vector3.FORWARD * st.reach


func _lash(dt: float) -> void:
	var k := heavy_time(st, heavy)
	if state_t < LASH_T[0] * k:
		rotation.y = lerp_angle(rotation.y, _yaw_of(_target.global_position - global_position) if is_instance_valid(_target) else _aim_yaw, minf(dt * 25.0, 1.0))
	elif state_t < (LASH_T[0] + LASH_T[1]) * k:
		match_ref.lash(self, _hit_already, not _struck)
		_struck = true
	elif state_t > (LASH_T[0] + LASH_T[1] + LASH_T[2]) * k:
		_go(IDLE)


func _attack(dt: float) -> void:
	if dir == WHIRL:
		_whirl(dt)
		return
	if dir == LASH:
		_lash(dt)
		return
	if st.whirl and dir != PLUNGE and not slide and state_t >= HOLD and state_t < lands_at() and in_held & (1 << (Dev.HEAVY if heavy else Dev.LIGHT)):
		dir = WHIRL
		charge = 0.0
		whirled.clear()
		_whoosh = 0.0
		_go(ATTACK)
		return
	var k := heavy_time(st, heavy)
	var wind: float = st.windup * k
	var done_at: float = wind + (st.active + st.recover) * k
	if dir == PLUNGE:
		_plunge_speed = maxf(_plunge_speed, _fall_speed)
		if not _let_go and state_t >= wind:
			_let_go = _plunge_lands()
			if not _let_go: # keep it raised until there is something to hit
				state_t = wind - 0.001
	if st.draw and not _struck and state_t - dt < wind:
		if _queued in [Dev.BLOCK, Dev.DODGE, Dev.SWITCH]: # think better of it: the arrow stays yours
			_go(IDLE)
			_free_actions(Basis(Vector3.UP, in_yaw) * Vector3(in_move.x, 0, in_move.y))
			return
		if in_held & (1 << (Dev.HEAVY if heavy else Dev.LIGHT)):
			state_t = minf(state_t, wind - 0.001) # shoots only when you let go
		elif state_t >= wind * LEAST_DRAW:
			draw_power = clampf(state_t / wind + 0.01, 0.0, 1.0)
			state_t = wind
	# flow into the next move instead of standing still until the swing is over
	if state_t > wind + (st.active + st.recover * 0.35) * k and st.ranged <= 0.0:
		var wish := Basis(Vector3.UP, in_yaw) * Vector3(in_move.x, 0, in_move.y)
		if _queued in [Dev.LIGHT, Dev.HEAVY]:
			_start_attack(wish, false)
			return
		if _queued == Dev.DODGE and not _wants_sneak():
			_go(IDLE)
			_free_actions(wish)
			return
	if aiming and _struck and _take(Dev.SWITCH): # the shot is out: no need to wait for the reload
		equip(false)
		_go(IDLE)
		return
	if st.chain and not st.whirl:
		var ball := rig.ball_position()
		if state_t > wind * 0.8:
			match_ref.chain_sweep(self, _ball_was, ball, dt, _hit_already)
		_ball_was = ball
		if state_t < wind:
			_turn(_aim(), dt * 14.0)
		else:
			_turn(_aim(), dt * 3.5)
		if state_t > done_at:
			_go(IDLE)
		return
	if state_t < wind:
		_turn(_aim(), dt * 14.0)
	elif state_t < wind + st.active * k or not _struck:
		if st.ranged > 0.0:
			if not _struck:
				match_ref.shoot(self)
		else:
			match_ref.melee(self, _hit_already, not _struck)
		_struck = true
	else: # swing is over: free to turn again
		_turn(_aim() if _steers() else in_yaw, dt * 8.0)
		if state_t > done_at:
			_go(IDLE)


func damage_out() -> float:
	if dir in [WHIRL, LASH]:
		return st.damage * strike_mods()[0] * (1.25 if heavy else 1.0)
	if st.whirl and dir != PLUNGE: # only the short end
		return st.damage * strike_mods()[0] * (1.2 if heavy else 0.68)
	var d: float = st.damage * ((1.5 if st.ranged > 0.0 else 1.75) if heavy else 1.0)
	return d if st.ranged > 0.0 else d * strike_mods()[0]


## Holding a bow or crossbow back?
func drawing() -> bool:
	return state == ATTACK and st.draw and state_t < st.windup * heavy_time(st, heavy)


func drawn() -> float:
	return clampf(state_t / (st.windup * heavy_time(st, heavy)) + 0.01, 0.0, 1.0)


func is_falling_attack() -> bool:
	if dir == PLUNGE and state == ATTACK:
		return _plunge_speed > 2.0
	return not grounded and _fall_speed > 2.0


## A heavy swing that is well under way cannot be stopped by a light blow.
func _steady(amount: float) -> bool:
	if state != ATTACK or dir == WHIRL or st.heft < 0.2 or amount > 22.0 + 6.0 * st.heft:
		return false
	var k := heavy_time(st, heavy)
	return state_t > lands_at() * lerpf(0.75, 0.5, st.heft) and state_t < lands_at() + (LASH_T[1] if dir == LASH else st.active) * k


## A chain wrapped around the shield or weapon that blocked it.
func tangle() -> bool:
	if _tangle_wait > 0.0 or state != BLOCK:
		return false
	_tangle_wait = 3.0
	_stun_len = 0.65
	_escape_at = 0.4
	_go(STUN)
	return true


## Is the guard up, and only just?
func _parries() -> bool:
	return state == BLOCK and _guard_sharp and _guard_age <= PARRY


## Their blow was turned back: wide open for a moment, however heavy the weapon.
func parried() -> void:
	if state == DEAD:
		return
	_stun_len = 0.9
	_escape_at = 0.6
	_streak = 0
	_breather = 0.0
	_queued = -1
	_go(STUN)


## The ground moves under your feet: a short stagger, nothing more.
func stumble() -> void:
	_stun_len = 0.35
	_escape_at = 0.2
	velocity.x *= 0.4
	velocity.z *= 0.4
	_go(STUN)


## Returns what happened: "hit", "block", "parry", "guardbreak", "miss" or "kill".
func take_hit(amount: float, from: Vector3, knock: float, pierce := 0.0, guard := 0.0, blockable := true) -> String:
	if state == DEAD or safe > 0.0 or (state == DODGE and state_t < 0.28) or Game.royal and match_ref.over:
		return "miss"
	var away := global_position - from
	away.y = 0
	away = away.normalized()
	var result := "hit"
	if blockable and state == BLOCK and forward().dot(-away) > 0.25:
		if _parries():
			stamina = minf(100.0, stamina + 15.0)
			return "parry"
		var stop: float = st.block * (1.0 - guard)
		stamina -= amount * 1.3
		_regen_wait = 0.8
		amount *= 1.0 - stop
		knock *= 0.4
		result = "block"
		if stamina <= 0.0:
			stamina = 0.0
			result = "guardbreak"
	var dealt := amount * (1.0 - maxf(0.0, st.def - pierce))
	if Game.twist == "glass" and result != "block" and amount >= (6.0 if blockable else 20.0):
		dealt = hp # wading into spikes, shoves and flames do not count as proper hits
	if Game.twist == "bouncy":
		knock *= 3.0
	hp -= dealt
	held_on = result == "hit" and _steady(amount) and hp > 0.0 and not swept
	_knock = away * knock * (1.5 if held_on else 5.0)
	velocity.x = _knock.x
	velocity.z = _knock.z
	if hp <= 0.0:
		hp = 0.0
		die()
		return "kill"
	if Game.twist in ["moon", "bouncy"] and result != "block" and not held_on: # off the ground, so nothing slows you
		velocity.y = maxf(velocity.y, 3.0)
		grounded = false
	if result == "guardbreak":
		_stun_len = 1.1
		_go(STUN)
	elif result == "hit":
		# A chain of blows must not lock you in place: every hit in a row staggers
		# less and can be dodged out of at once, and the third throws you clear.
		_streak = _streak + 1 if _since_hit < 1.0 else 1
		_since_hit = 0.0
		if held_on:
			return result
		if _breather > 0.0:
			_knock *= 0.3
			return result
		if _streak >= 3:
			_streak = 0
			_breather = 1.0
			_knock = away * minf(maxf(knock, 1.0) * 11.0, 45.0)
			velocity.x = _knock.x
			velocity.z = _knock.z
		if state != ATTACK or dealt > 12.0 or swept:
			_stun_len = clampf(0.1 + dealt * 0.006 + maxf(dealt - 20.0, 0.0) * 0.008 + knock * 0.05, 0.14, 0.6) * (1.0 if _streak == 1 else 0.6) # a scratch barely slows you
			_escape_at = _stun_len * 0.55 if _streak == 1 else 0.05
			_go(STUN)
	return result


func die() -> void:
	hp = 0.0
	burning = 0.0
	_go(DEAD)
	collision_layer = 0
	collision_mask = WORLD


## Back into the fight, where they lie or somewhere else.
func revive(health: float, at := Vector3.INF) -> void:
	hp = health
	help = 0.0
	stamina = 60.0
	burning = 0.0
	_streak = 0
	_breather = 1.5
	_knock = Vector3.ZERO
	velocity = Vector3.ZERO
	collision_layer = FIGHTERS
	collision_mask = WORLD | FIGHTERS | PROPS | FENCE
	if at != Vector3.INF:
		place(at, rotation.y)
	_go(IDLE)


# --- climbing ------------------------------------------------------------------

func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var past: Array[RID] = [get_rid()]
	for gate in get_collision_exceptions(): # the bars of your own gates stop nothing of yours
		past.append(gate.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, past))


func _ladder(dir: Vector3) -> bool:
	for h in [0.2, 1.0]:
		var hit := _ray(global_position + Vector3.UP * h, global_position + Vector3.UP * h + dir * 0.75, WORLD)
		if hit and hit.collider.is_in_group("climbable"):
			return true
	return false


func _try_mantle(dir: Vector3) -> bool:
	var hit := {}
	for h in [1.0, 0.5, 1.6]:
		hit = _ray(global_position + Vector3.UP * h, global_position + Vector3.UP * h + dir * 0.9, WORLD | PROPS)
		if hit:
			break
	if not hit or absf(hit.normal.y) > 0.5:
		return false
	var top: Vector3 = hit.position + dir * 0.4
	top.y = global_position.y + MANTLE
	var ledge := _ray(top, top + Vector3.DOWN * (MANTLE - 0.45), WORLD | PROPS)
	if not ledge or ledge.normal.y < 0.7:
		return false
	var goal: Vector3 = ledge.position + Vector3.UP * 0.03
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	q.shape = cap
	q.transform = Transform3D(Basis(), goal + Vector3.UP * 0.92)
	q.collision_mask = WORLD | PROPS | FENCE
	q.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_shape(q, 1).size() > 0:
		return false
	if not _spend(CLIMB_COST):
		return false
	_climb_from = global_position
	_climb_to = goal
	rotation.y = atan2(-dir.x, -dir.z)
	_go(CLIMB)
	return true


# --- network -------------------------------------------------------------------

func pack() -> Array:
	return [id, global_position, rotation.y, state, state_t, heavy, hp, stamina, shown_speed, grounded, in_pitch, dir, slide, sneaking, sprinting, aiming, ammo, in_yaw, burning, help, concealed, poised]


func unpack(d: Array) -> void:
	var gap: float = match_ref.clock - _net_clock
	_net_clock = match_ref.clock
	if gap > 0.0:
		_net_vel = (d[1] - _net_pos) / gap if gap < 0.3 else Vector3.ZERO
		if _net_vel.length() > 25.0:
			_net_vel = Vector3.ZERO
		_net_age = 0.0
	_net_pos = d[1]
	_net_yaw = d[2]
	if d[3] != state or d[4] < state_t - 0.1 or d[4] > state_t + 0.15 or d[11] == PLUNGE:
		state_t = d[4]
	_net_t = d[4]
	state = d[3]
	heavy = d[5]
	hp = d[6]
	stamina = d[7]
	shown_speed = d[8]
	grounded = d[9]
	in_pitch = d[10]
	dir = d[11]
	slide = d[12]
	sneaking = d[13]
	sprinting = d[14]
	ammo = d[16]
	in_yaw = d[17] # for whoever is watching them
	burning = d[18]
	help = d[19]
	concealed = d[20]
	poised = d[21]
	if d[15] != aiming:
		equip(d[15])


func _process(dt: float) -> void:
	if not Game.is_host():
		state_t += dt
		if (dir == PLUNGE or st.draw) and state == ATTACK:
			var wind: float = st.windup * heavy_time(st, heavy)
			if _net_t < wind: # the host is still waiting for the landing, or for the bow to be let go
				state_t = minf(state_t, wind - 0.001)
		if global_position.distance_to(_net_pos) > 4.0:
			global_position = _net_pos
		_net_age += dt # keep moving between two messages instead of stopping and starting
		global_position = global_position.lerp(_net_pos + _net_vel * minf(_net_age, 0.1), 1.0 - exp(-dt * 20.0))
		rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-dt * 20.0))
	elif global_position.distance_to(_was_pos) < 1.0:
		var f := Engine.get_physics_interpolation_fraction()
		_glide.global_position = _was_pos.lerp(global_position, f)
		_glide.rotation.y = wrapf(lerp_angle(_was_yaw, rotation.y, f) - rotation.y, -PI, PI)
	else:
		_glide.transform = Transform3D.IDENTITY
	rig.bloody(1.0 - hp / max_hp if Game.blood else 0.0)
	_pose(dt)
	if absent and state != DEAD:
		absent = false
	visible = not absent
	_show_layers()
	_show_whirl()
	if burning > 0.0 and not _flames:
		_flames = Looks.flames(0.45)
		_flames.position.y = 0.7
		_glide.add_child(_flames)
	if _flames:
		Looks.blaze(_flames, burning > 0.0)
	_footsteps()


## Everybody sees how far the head flies, and where it will come down.
func _show_whirl() -> void:
	var on := whirling() and visible
	if on and not _ring:
		_ring = Looks.whirl_ring(whirl_reach(), Game.color_of(info))
		_spot = Looks.whirl_mark()
		for n in [_ring, _spot]:
			n.top_level = true
			add_child(n)
	if not _ring:
		return
	_ring.visible = on
	_spot.visible = on
	if on:
		_ring.global_position = shown_position() + Vector3.UP * 0.05
		var spot := lash_spot()
		var floor_hit := _ray(spot + Vector3.UP * 0.8, spot + Vector3.DOWN * 3.0, WORLD)
		_spot.global_position = (floor_hit.position if floor_hit else spot) + Vector3.UP * 0.06
		_spot.scale = Vector3.ONE * lerpf(0.55, 1.0, clampf(state_t / CHARGE, 0.0, 1.0))


## Hidden fighters are on a layer of their own, which their enemies' cameras leave out.
func hidden_layer() -> int:
	return Arena.HIDDEN << (match_ref.fighters.keys().find(id) % 8)


func _show_layers() -> void:
	if not concealed and not _on_layer:
		return
	_on_layer = concealed
	for n: VisualInstance3D in rig.find_children("*", "VisualInstance3D", true, false):
		n.layers = hidden_layer() if concealed else 1


func _pose(dt: float) -> void:
	rig.on_ice = grounded and arena.on_ice(global_position)
	rig.pose(state, state_t, heavy, shown_speed, grounded, in_pitch, dt, dir, slide, sneaking)
	_spray_wait -= dt
	if _spray_wait <= 0.0 and grounded and rig.on_ice and not concealed and rig.scraping():
		_spray_wait = 0.09
		arena.burst(shown_position() + Vector3.UP * 0.06, Gear.mat(Color("f4f9ff")), 12, 0.06, 3.0, rig._lean.normalized() + Vector3.UP * 0.7, 40.0)
		if not _scraped:
			Sfx.play("skate", -9.0)
		_scraped = true
	elif _spray_wait < -0.3:
		_scraped = false


## Others hear you run up to them, unless you sneak.
func _footsteps() -> void:
	var n := rig.strides()
	if n == _steps_taken:
		return
	_steps_taken = n
	if not grounded or sneaking or state not in [IDLE, BLOCK] or not match_ref:
		return
	var near := 99.0
	for v in match_ref.views:
		near = minf(near, v.subject.global_position.distance_to(global_position))
	if near < 16.0:
		var on_skates := rig.skating() > 0.5
		Sfx.play("skate" if on_skates else "step", (-17.0 if on_skates else -20.0) - near * 0.9 + (5.0 if sprinting else 0.0))
