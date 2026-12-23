extends RefCounted
## Fights like somebody at the keyboard, to test the computer fighters: sees what the enemy does
## a moment late, aims a little off, and sticks to one trick (or changes between them).

const TRICKS := ["rush", "heavy", "punish", "guard", "shove", "dodge", "stars", "jump", "circle", "hunt", "drop", "high", "mix"]
const LATE := 13 # steps until they react, about 0.22 seconds
const GEAR := {"handle": 1, "head": 4, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 4} # Davide's

const TANK := {"handle": 0, "head": 4, "material": 3, "extra": 0, "offhand": 1, "armor": 3, "ranged": 0} # and Davide's, for the stone keep

var trick := "mix"
var late := LATE
var _now := "mix"
var _now_t := 0.0
var _f: Fighter
var _presses := PackedByteArray()
var _seen: Array = []
var _wait := 0.0
var _hold := 0.0
var _side := 1.0
var _side_t := 0.0
var _bored := 0.0
var _rest := false
var _t := 0.0
var _hit_it := 0.0 # an opening to use


func _init(f: Fighter, what := "mix") -> void:
	_f = f
	trick = what
	_presses.resize(Dev.COUNT)


func _press(b: int) -> void:
	_presses = _presses.duplicate()
	_presses[b] = (_presses[b] + 1) % 256


func update(dt: float, foe: Fighter) -> void:
	_t += dt
	_wait -= dt
	_hold -= dt
	_side_t -= dt
	_now_t -= dt
	_hit_it -= dt
	_bored += dt
	if _now_t <= 0.0:
		_now_t = randf_range(3.0, 7.0)
		_now = TRICKS[randi() % (TRICKS.size() - 4)] if trick == "mix" else trick
	if _side_t <= 0.0:
		_side_t = randf_range(0.7, 2.0)
		_side = [-1.0, 1.0].pick_random()
	_seen.append([foe.state, foe.state_t, foe.lands_at() if foe.state == Fighter.ATTACK else 0.0, foe.st.ranged > 0.0])
	if _seen.size() > late:
		_seen.pop_front()
	var see: Array = _seen[0]
	var to := foe.global_position - _f.global_position
	var flat := Vector2(to.x, to.z).length()
	var yaw := atan2(-to.x, -to.z) + sin(_t * 1.7) * 0.05
	var pitch := atan2(to.y, flat)
	var reach: float = _f.st.reach if _f.st.ranged <= 0.0 else 2.1
	var swings: bool = see[0] == Fighter.ATTACK and not see[3] and flat < foe.st.reach + 1.2
	var coming: bool = swings and see[1] < see[2]
	var spent: bool = see[0] == Fighter.STUN or swings and see[1] > see[2] + 0.1
	_rest = _f.stamina < (55.0 if _rest else 22.0)
	var free: bool = _f.state == Fighter.IDLE and _wait <= 0.0
	var near := flat < reach * 0.95 and absf(to.y) < 1.4
	var move := Vector2(0, -1) if flat > reach * 0.75 else Vector2(_side * 0.5, 0)
	var held := 0
	if _f.aiming and _now not in ["stars", "high"] and free:
		_press(Dev.SWITCH)
		_wait = 0.4
	match _now:
		"rush", "heavy":
			if near and free and not _rest:
				_press(Dev.HEAVY if _now == "heavy" else Dev.LIGHT)
				_wait = 0.1
		"punish": # just out of reach until they miss
			var keep: float = foe.st.reach + 0.55
			move = Vector2(_side * 0.5, 1.0 if flat < keep else -1.0 if flat > keep + 0.7 else 0.0)
			if spent or _bored > 4.0:
				move = Vector2(0, -1)
				if near and free:
					_press(Dev.HEAVY if see[0] == Fighter.STUN else Dev.LIGHT)
					_wait = 0.1
					_bored = 0.0
		"guard":
			if coming:
				_hold = 0.35
				_hit_it = 1.0
			if near and free and _hold <= 0.0 and not _rest and (_hit_it > 0.0 or _bored > 2.0):
				_press(Dev.LIGHT)
				_bored = 0.0
				_wait = 0.1
		"shove":
			move = Vector2(0, -1) if flat > 1.2 else Vector2.ZERO
			if see[0] == Fighter.STUN and near and free:
				_press(Dev.HEAVY)
				_wait = 0.1
			elif flat < 1.7 and free and not _rest:
				_press(Dev.SHOVE)
				_wait = 0.3
		"dodge":
			if coming and free:
				move = Vector2(_side, -0.2)
				_press(Dev.DODGE)
				_wait = 0.15
				_hit_it = 1.0
			elif near and free and not _rest and (_hit_it > 0.0 or _bored > 2.0):
				_press(Dev.HEAVY)
				_bored = 0.0
				_wait = 0.1
		"stars":
			if _f.ammo > 0 and flat > 4.0:
				move = Vector2(_side, 0.6)
				if not _f.aiming and free:
					_press(Dev.SWITCH)
					_wait = 0.4
				elif free:
					yaw += randf_range(-0.03, 0.03)
					pitch = atan2(to.y + 0.1 * flat / 10.0, flat)
					_press(Dev.LIGHT)
					_wait = 0.12
			else:
				if _f.aiming and free:
					_press(Dev.SWITCH)
					_wait = 0.4
				elif near and free and not _rest:
					_press(Dev.LIGHT)
					_wait = 0.1
		"drop": # as in Davide's video: wait up there, jump on whoever comes close, and do not stop hitting
			if to.y < -1.4 and _f.grounded:
				move = Vector2.ZERO
				if flat < 3.6 and free:
					move = Vector2(0, -1)
					if flat < 3.2:
						_press(Dev.JUMP)
						_wait = 0.05
			elif not _f.grounded:
				if flat < reach * 1.1 and to.y > -2.2 and _f.velocity.y < 0.0 and free:
					_press(Dev.LIGHT)
					_wait = 0.2
			elif near and free and _f.stamina > 12.0:
				_press(Dev.LIGHT)
				_wait = 0.05
		"hunt": # Davide on the stone keep: go to the edge above them, jump on them, give them no room
			if to.y < -0.9 and _f.grounded:
				# wait a step from the edge until they are right below, or on the ladder
				move = Vector2(0, -1) if flat > 1.7 else Vector2.ZERO
				if flat > 1.7 and _f.velocity.length() < 0.5: # something is in the way
					move = Vector2(_side, -0.4)
				if _brink(foe) and flat > 1.7:
					move = Vector2.ZERO
				if flat < 1.7 and to.y > -3.6 and free:
					move = Vector2(0, -1)
					_press(Dev.JUMP)
					_wait = 0.05
			elif not _f.grounded:
				move = Vector2(0, -1) if flat > 0.4 else Vector2.ZERO
				if flat < reach * 1.2 and to.y > -2.6 and _f.velocity.y < 0.0 and free:
					_press(Dev.LIGHT)
					_wait = 0.2
			else:
				move = Vector2(0, -1) if flat > 0.9 else Vector2.ZERO
				if to.y > 1.4: # they are up there now: wait below for them
					move = Vector2(_side * 0.5, 1.0) if flat < 3.0 else Vector2.ZERO
				if near and free and _f.stamina > 12.0:
					_press(Dev.LIGHT)
					_wait = 0.05
		"high": # up on a platform: shoot whoever comes, hit whoever climbs up
			move = Vector2.ZERO
			if flat < 2.6 and to.y > -2.4:
				if _f.aiming and free:
					_press(Dev.SWITCH)
					_wait = 0.4
				elif flat < reach and free and not _rest and to.y > -1.4:
					_press(Dev.HEAVY)
					_wait = 0.1
				elif to.y > -1.0:
					move = Vector2(0, -1)
			elif _f.ammo > 0 and flat < 20.0 and free:
				if not _f.aiming:
					_press(Dev.SWITCH)
					_wait = 0.4
				else:
					pitch = atan2(to.y, flat)
					_press(Dev.LIGHT)
					_wait = 0.15
		"jump":
			if flat < 3.6 and flat > 2.2 and free and _f.grounded and not _rest:
				_press(Dev.JUMP)
				_wait = 0.2
			elif not _f.grounded and _f.velocity.y < 1.0 and near and free:
				_press(Dev.LIGHT)
				_wait = 0.2
			if flat > 2.2 and _f.stamina > 40.0:
				held |= 1 << Dev.SPRINT
		"circle":
			move = Vector2(_side, -0.35 if flat > 1.6 else 0.1)
			_side_t = maxf(_side_t, 0.3)
			if _f.stamina > 45.0:
				held |= 1 << Dev.SPRINT
			if near and free and not _rest and (foe.forward().dot(to.normalized()) > 0.2 or _bored > 2.5):
				_press(Dev.LIGHT)
				_bored = 0.0
				_wait = 0.1
	if _rest and _now != "guard" and flat < foe.st.reach + 1.0: # out of breath
		move = Vector2(_side * 0.5, 1.0)
		if coming:
			_hold = 0.35
	if _hold > 0.0:
		held |= 1 << Dev.BLOCK
	_f.set_input(move, yaw, pitch, held, _presses)


## Is there nothing to stand on one step further towards them?
func _brink(foe: Fighter) -> bool:
	var way := (foe.global_position - _f.global_position).slide(Vector3.UP).normalized() * 0.7
	var at := _f.global_position + way + Vector3.UP * 0.5
	return _f._ray(at, at + Vector3.DOWN * 1.6, Fighter.WORLD).is_empty()
