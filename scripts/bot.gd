class_name Bot
## Simple computer opponent. Produces the same input a player would.

var _f: Fighter
var _t := 0.0
var _think := 0.0
var _strafe := 1.0
var _hold_block := 0.0
var _presses := PackedByteArray()
var _last_pos := Vector3.ZERO
var _stuck := 0.0
var _detour := 0.0
var _detour_side := 1.0
var _known := {} # fighter id -> where it was last noticed
var _running := false
var _switch_wait := 0.0


func _init(f: Fighter) -> void:
	_f = f
	_presses.resize(Dev.COUNT)


func _press(b: int) -> void:
	_presses = _presses.duplicate()
	_presses[b] = (_presses[b] + 1) % 256


func update(dt: float, fighters: Array) -> void:
	var foe: Fighter = null
	for f in fighters:
		if f != _f and f.state != Fighter.DEAD:
			if not _known.has(f.id) or _notices(f):
				_known[f.id] = f.global_position
			if not foe or _f.global_position.distance_to(_known[f.id]) < _f.global_position.distance_to(_known[foe.id]):
				foe = f
	if not foe:
		_f.set_input(Vector2.ZERO, _f.in_yaw, 0.0, 0, _presses)
		return
	var aware := _notices(foe)
	var to: Vector3 = _known[foe.id] - _f.global_position
	var flat := Vector2(to.x, to.z).length()
	if not aware and flat < 2.5: # gone: look somewhere else
		_known[foe.id] = Vector3(randf_range(-17, 17), 0.0, randf_range(-17, 17))
	var yaw := atan2(-to.x, -to.z)
	# side weapon from afar, main weapon up close
	_switch_wait -= dt
	if not _f.side_st.is_empty() and _f.state == Fighter.IDLE and _switch_wait <= 0.0:
		var far := aware and flat > 9.0 and flat < 25.0 and _sees(foe)
		if (not _f.aiming and far and _f.ammo > 0) or (_f.aiming and flat < 5.0):
			_press(Dev.SWITCH)
			_switch_wait = 1.0
	var ranged: bool = _f.st.ranged > 0.0
	var want: float = 9.0 if ranged else _f.st.reach * 0.85
	var move := Vector2(0, -1) if flat > want else Vector2(_strafe * 0.6, 0.15)
	if ranged and flat < 5.0:
		move = Vector2(_strafe * 0.5, 1)
	# hurt: go for a healing flask if it is closer than the enemy
	var flask := _nearest_flask()
	if _f.hp < 65.0 and flask != Vector3.INF and _f.global_position.distance_to(flask) < flat:
		var tf := flask - _f.global_position
		yaw = atan2(-tf.x, -tf.z)
		move = Vector2(0, -1)
	var pitch := atan2(to.y, flat) + (flat * 0.004 if ranged else 0.0)
	# Walking into something: jump (which also climbs), then try going around it.
	if flat > want and _f.state == Fighter.IDLE and _f.global_position.distance_to(_last_pos) < dt * 1.5:
		_stuck += dt
	else:
		_stuck = maxf(0.0, _stuck - dt)
	_last_pos = _f.global_position
	_detour -= dt
	if _stuck > 0.35:
		_stuck = 0.0
		_press(Dev.JUMP)
		_detour = randf_range(0.6, 1.4)
		_detour_side = [-1.0, 1.0].pick_random()
	if _detour > 0.0:
		move = Vector2(_detour_side, -0.35)
	elif absf(to.y) > 1.7 and flat < want + 1.0: # right above or below: go around and find a way
		_detour = randf_range(0.8, 1.8)
		_detour_side = [-1.0, 1.0].pick_random()
	if flat > 8.0 and _f.stamina > 70.0:
		_running = true
	elif flat < 4.0 or _f.stamina < 35.0:
		_running = false
	_think -= dt
	_hold_block -= dt
	if _think <= 0.0:
		_think = randf_range(0.3, 0.75)
		_strafe = [-1.0, 1.0].pick_random()
		var near := aware and flat < want + 0.6 and absf(to.y) < 1.6
		if ranged and aware and flat < 25.0 and _sees(foe):
			_press(Dev.LIGHT if randf() < 0.7 else Dev.HEAVY)
		elif near and foe.state == Fighter.ATTACK and randf() < 0.45:
			if randf() < 0.6:
				_hold_block = 0.8
			else:
				_press(Dev.DODGE)
		elif near:
			_press([Dev.LIGHT, Dev.LIGHT, Dev.LIGHT, Dev.HEAVY, Dev.SHOVE].pick_random())
	var held := (1 << Dev.BLOCK) if _hold_block > 0.0 else 0
	if _running:
		held |= 1 << Dev.SPRINT
	_f.set_input(move, yaw, pitch, held, _presses)


## Somebody sneaking is only noticed up close or in plain view nearby.
func _notices(f: Fighter) -> bool:
	if Game.look == "fog" and _f.global_position.distance_to(f.global_position) > 14.0:
		return false
	if not f.sneaking:
		return true
	var to := f.global_position - _f.global_position
	if to.length() < 2.0:
		return true
	return to.length() < 9.0 and _f.forward().dot(to.normalized()) > 0.3 and _sees(f)


func _sees(foe: Fighter) -> bool:
	return _f._ray(_f.center(), foe.center(), Fighter.WORLD).is_empty()


func _nearest_flask() -> Vector3:
	var best := Vector3.INF
	for n: Node3D in _f.match_ref.flasks.values():
		if best == Vector3.INF or _f.global_position.distance_to(n.global_position) < _f.global_position.distance_to(best):
			best = n.global_position
	return best
