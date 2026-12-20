class_name Fighter
extends CharacterBody3D
## One knight. Simulated on the host from input; on clients only interpolated.

enum { IDLE, ATTACK, BLOCK, DODGE, STUN, CLIMB, DEAD }

const MAX_HP := 100.0
const GRAVITY := 20.0
const JUMP_SPEED := 7.0
const MANTLE := 2.5
const WORLD := 1
const FIGHTERS := 2
const PROPS := 4

var id := 0
var info := {}
var st := {}
var rig: Rig
var arena: Arena
var match_ref: Node
var hp := MAX_HP
var stamina := 100.0
var state := IDLE
var state_t := 0.0
var heavy := false
var grounded := true
var shown_speed := 0.0
var active := false # false during the countdown

# input, written by the match
var in_move := Vector2.ZERO
var in_yaw := 0.0
var in_pitch := 0.0
var in_held := 0
var _presses := PackedByteArray()
var _queued := -1
var _queue_t := 0.0

var _hit_already: Array = []
var _struck := false
var _stun_len := 0.3
var _knock := Vector3.ZERO
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _dodge_dir := Vector3.ZERO
var _regen_wait := 0.0
var _fall_speed := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _shape: CollisionShape3D


static func heavy_time(s: Dictionary, is_heavy: bool) -> float:
	return (1.35 if s.ranged > 0.0 else 1.5) if is_heavy else 1.0


func setup(slot: Dictionary, color: Color) -> void:
	info = slot
	id = slot.id
	st = Gear.stats(slot.loadout)
	_presses.resize(Dev.COUNT)
	collision_layer = FIGHTERS
	collision_mask = WORLD | FIGHTERS | PROPS
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.3
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	_shape.shape = cap
	_shape.position.y = 0.9
	add_child(_shape)
	rig = Rig.new()
	add_child(rig)
	rig.setup(slot.loadout, color)


func place(pos: Vector3, yaw: float) -> void:
	position = pos
	rotation.y = yaw
	in_yaw = yaw
	_net_pos = pos
	_net_yaw = yaw


func set_input(move: Vector2, yaw: float, pitch: float, held: int, presses: PackedByteArray) -> void:
	in_move = move.limit_length(1.0)
	in_yaw = yaw
	in_pitch = clampf(pitch, -1.3, 1.3)
	in_held = held
	for i in Dev.COUNT:
		if presses[i] != _presses[i]:
			_queued = i
			_queue_t = 0.3
	_presses = presses


func forward() -> Vector3:
	return -global_basis.z


func center() -> Vector3:
	return global_position + Vector3.UP * 1.1


func _go(s: int) -> void:
	state = s
	state_t = 0.0


func _take(button: int) -> bool:
	if _queued == button:
		_queued = -1
		return true
	return false


func simulate(dt: float) -> void:
	state_t += dt
	_queue_t -= dt
	if _queue_t <= 0.0 or not active:
		_queued = -1
	_regen_wait -= dt
	if _regen_wait <= 0.0 and state in [IDLE, BLOCK]:
		stamina = minf(100.0, stamina + dt * (30.0 if state == IDLE else 10.0))
	var wish := Vector3.ZERO
	if active and state != DEAD:
		wish = Basis(Vector3.UP, in_yaw) * Vector3(in_move.x, 0, in_move.y)
	var target := Vector3.ZERO
	match state:
		IDLE:
			target = wish * st.speed
			if wish.length() > 0.1:
				_turn(atan2(-wish.x, -wish.z), dt * 12.0)
			_free_actions(wish)
		BLOCK:
			target = wish * st.speed * 0.45
			_turn(in_yaw, dt * 16.0)
			if not in_held & (1 << Dev.BLOCK):
				_go(IDLE)
			else:
				_free_actions(wish)
		ATTACK:
			target = wish * st.speed * 0.4
			_attack(dt)
		DODGE:
			target = _dodge_dir * lerpf(11.0, 4.0, state_t / 0.36)
			if state_t > 0.36:
				_go(IDLE)
		STUN:
			if state_t > _stun_len:
				_go(IDLE)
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
	var accel := 45.0 if grounded else 14.0
	velocity.x = move_toward(velocity.x, target.x + _knock.x, accel * dt)
	velocity.z = move_toward(velocity.z, target.z + _knock.z, accel * dt)
	_knock = _knock.move_toward(Vector3.ZERO, 30.0 * dt)
	var on_ladder := false
	if state in [IDLE, BLOCK] and wish.length() > 0.3:
		on_ladder = _ladder(wish.normalized())
		if not on_ladder and not grounded and velocity.y < 3.0 and _try_mantle(wish.normalized()):
			return
	if on_ladder:
		velocity.y = 3.4
	else:
		velocity.y -= GRAVITY * dt
	_fall_speed = -velocity.y
	move_and_slide()
	grounded = is_on_floor()
	shown_speed = Vector2(velocity.x, velocity.z).length()
	if on_ladder:
		shown_speed = 3.0
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		var body := col.get_collider()
		if body is RigidBody3D and col.get_normal().y < 0.5:
			body.apply_central_impulse(-col.get_normal() * minf(shown_speed, 5.0) * 4.0)


func _turn(yaw: float, w: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, minf(w, 1.0))


func _spend(amount: float) -> bool:
	if stamina < amount * 0.5:
		return false
	stamina = maxf(0.0, stamina - amount)
	_regen_wait = 0.6
	return true


func _free_actions(wish: Vector3) -> void:
	if not active:
		return
	if _queued == Dev.LIGHT or _queued == Dev.HEAVY:
		heavy = _queued == Dev.HEAVY
		_queued = -1
		if _spend(st.swing_cost * (1.6 if heavy else 1.0)):
			_hit_already.clear()
			_struck = false
			rotation.y = in_yaw
			_go(ATTACK)
			if st.ranged <= 0.0:
				Game.event.rpc("swing", [id])
	elif _take(Dev.DODGE):
		if grounded and _spend(22.0):
			_dodge_dir = wish.normalized() if wish.length() > 0.2 else forward() * -1.0
			_go(DODGE)
	elif _take(Dev.SHOVE):
		if _spend(15.0):
			rotation.y = in_yaw
			match_ref.shove(self)
			_stun_len = 0.25
			_regen_wait = 0.6
			Game.event.rpc("swing", [id])
	elif _take(Dev.JUMP):
		if grounded:
			var d := wish.normalized() if wish.length() > 0.2 else forward()
			if not _try_mantle(d):
				velocity.y = JUMP_SPEED
				grounded = false
	elif in_held & (1 << Dev.BLOCK) and state != BLOCK and grounded:
		_go(BLOCK)


func _attack(dt: float) -> void:
	var k := heavy_time(st, heavy)
	var wind: float = st.windup * k
	if state_t < wind:
		_turn(in_yaw, dt * 10.0)
	elif state_t < wind + st.active * k or not _struck:
		if st.ranged > 0.0:
			if not _struck:
				match_ref.shoot(self)
		else:
			match_ref.melee(self, _hit_already, not _struck)
		_struck = true
	elif state_t > wind + (st.active + st.recover) * k:
		_go(IDLE)


func damage_out() -> float:
	return st.damage * ((1.5 if st.ranged > 0.0 else 1.75) if heavy else 1.0)


func is_falling_attack() -> bool:
	return not grounded and _fall_speed > 2.0


## Returns what happened: "hit", "block", "guardbreak", "miss" or "kill".
func take_hit(amount: float, from: Vector3, knock: float, pierce := 0.0, guard := 0.0, blockable := true) -> String:
	if state == DEAD or (state == DODGE and state_t < 0.28):
		return "miss"
	var away := global_position - from
	away.y = 0
	away = away.normalized()
	var result := "hit"
	if blockable and state == BLOCK and forward().dot(-away) > 0.25:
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
	hp -= dealt
	_knock = away * knock * 5.0
	velocity.x = _knock.x
	velocity.z = _knock.z
	if hp <= 0.0:
		hp = 0.0
		die()
		return "kill"
	if result == "guardbreak":
		_stun_len = 1.1
		_go(STUN)
	elif result == "hit" and (state != ATTACK or dealt > 12.0):
		_stun_len = 0.28 + knock * 0.08
		_go(STUN)
	return result


func die() -> void:
	hp = 0.0
	_go(DEAD)
	collision_layer = 0
	collision_mask = WORLD


# --- climbing ------------------------------------------------------------------

func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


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
	q.collision_mask = WORLD | PROPS
	q.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_shape(q, 1).size() > 0:
		return false
	_climb_from = global_position
	_climb_to = goal
	rotation.y = atan2(-dir.x, -dir.z)
	_go(CLIMB)
	return true


# --- network -------------------------------------------------------------------

func pack() -> Array:
	return [id, global_position, rotation.y, state, state_t, heavy, hp, stamina, shown_speed, grounded, in_pitch]


func unpack(d: Array) -> void:
	_net_pos = d[1]
	_net_yaw = d[2]
	if d[3] != state or d[4] < state_t - 0.1 or d[4] > state_t + 0.15:
		state_t = d[4]
	state = d[3]
	heavy = d[5]
	hp = d[6]
	stamina = d[7]
	shown_speed = d[8]
	grounded = d[9]
	in_pitch = d[10]


func _process(dt: float) -> void:
	if not Game.is_host():
		state_t += dt
		if global_position.distance_to(_net_pos) > 4.0:
			global_position = _net_pos
		global_position = global_position.lerp(_net_pos, 1.0 - exp(-dt * 20.0))
		rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-dt * 20.0))
	rig.pose(state, state_t, heavy, shown_speed, grounded, in_pitch, dt)
