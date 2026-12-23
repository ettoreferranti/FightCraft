class_name Raider
extends Bot
## A computer fighter after the treasure. It takes the way that costs least: around a wall, over
## it or through it. Whoever gets close, or can be shot at, is fought first.

var _swing_t := 0.0


func update(dt: float, fighters: Array) -> void:
	var castle: Castle = _f.match_ref.castle
	var archer := not _f.side_st.is_empty() and _f.ammo > 0
	var foe: Fighter = null
	var least := 19.0 if archer else 5.0
	for f: Fighter in fighters:
		var to := f.global_position - _f.global_position
		if f.info.has("foe") or f.state == Fighter.DEAD or not archer and absf(to.y) > 1.4 or to.length() > least or not _sees(f):
			continue
		foe = f
		least = to.length()
	if foe:
		super.update(dt, [foe])
		return
	target = null
	_climbs = ""
	if _f.aiming and _f.state == Fighter.IDLE and _switch_wait <= 0.0:
		_press(Dev.SWITCH)
		_switch_wait = 1.0
	_switch_wait -= dt
	_swing_t -= dt
	_hop -= dt
	_detour -= dt
	var me := _f.global_position
	var flat := me * Vector3(1, 0, 1)
	if flat.length() < Castle.GRAB - 0.3 and me.y < 1.2: # filling its bags
		_f.set_input(Vector2.ZERO, atan2(me.x, me.z), 0.0, 0, _presses)
		return
	var next := _route(Vector3.UP * 0.05 + flat.normalized() * 1.5, dt, true)
	var way := (next - me).slide(Vector3.UP)
	var yaw := atan2(-way.x, -way.z)
	var move := Vector2(0, -1) if way.length() > 0.2 else Vector2.ZERO
	if _climbs == "climb":
		var r := _climb_move()
		yaw = r[0]
		move = r[1]
	elif _climbs == "smash":
		var b: Dictionary = _f.arena.blocks[_way[_leg][2]]
		if b.hp <= 0.0:
			_way_t = 0.0
		else:
			var ground := Castle.ground_of(b.piece, b.at, b.rot)
			var spot := Vector3(clampf(me.x, ground.position.x, ground.end.x), me.y, clampf(me.z, ground.position.y, ground.end.y))
			var off := spot - me
			yaw = atan2(-off.x, -off.z)
			if off.length() < maxf(0.75, _f.st.reach * 0.7):
				move = Vector2.ZERO
				if _swing_t <= 0.0:
					_swing_t = randf_range(0.6, 1.0)
					_press(Dev.HEAVY if _f.stamina > 70.0 and randf() < 0.4 else Dev.LIGHT)
	elif move != Vector2.ZERO and _f.state == Fighter.IDLE:
		_stuck = _stuck + dt if me.distance_to(_last_pos) < dt * 1.5 else maxf(0.0, _stuck - dt)
		if _stuck > 0.4:
			_stuck = 0.0
			_detour = randf_range(0.5, 1.1)
			_detour_side = [-1.0, 1.0].pick_random()
			_press(Dev.JUMP)
	if _detour > 0.0 and _climbs == "":
		move = Vector2(_detour_side, -0.35)
	_last_pos = me
	_f.set_input(_mind_step(move, yaw, dt), yaw, 0.0, 0, _presses)
