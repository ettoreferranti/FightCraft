class_name PlayerView
extends SubViewportContainer
## One player's screen: reads their device, moves their camera, draws their HUD.

const PIVOT_UP := 1.75
const SHOULDER := 0.55
const DISTANCE := 3.8

var fighter: Fighter
var subject: Fighter # who the camera follows: yourself, or somebody else once you are dead
var dev := ""
var game_match: Match
var yaw := 0.0
var pitch := -0.15
var _cam := Camera3D.new()
var _view := SubViewport.new()
var _hud := Control.new()
var _presses := PackedByteArray()
var _held := 0
var _lock: Fighter = null
var _lock_lost := 0.0
var _lock_was := false
var _lock_hint := 0.0
var _shake := 0.0
var _msg := ""
var _msg_t := 0.0
var _pos := Vector3.ZERO
var _dist := DISTANCE
var _intro := 6.0
var _time := 0.0
var _forward := false
var _last_tap := -9.0
var _sprint := false
var _pad_was := 0 # controller buttons a step ago
var _crouch := false # on a controller one press goes down, the next gets up
var _run := 0 # and one press runs until you stop: 0 no, 1 yes, more: about to
var _dodge_in := 0 # steps until a dodge out of a crouch
var _wheel := false # turned since the last step
var _wheel_at := -9.0
var _wheel_way := 1
var _raw := 0 # everything held, also what the hammer keeps for itself
var builder: Builder = null # to build a castle


static var _tag_font: Font
var _alone := false # the only one left of a team
var _alone_t := 0.0
var crowned_t := 0.0 # how long it still says that you wear the crown
var _tags := {} # fighter id -> how visible the name is


func setup(m: Match, f: Fighter, device: String) -> void:
	game_match = m
	fighter = f
	subject = f
	dev = device
	yaw = f.rotation.y
	_pos = f.position
	_presses.resize(Dev.COUNT)
	stretch = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	_view.msaa_3d = Viewport.MSAA_2X
	_view.handle_input_locally = false
	add_child(_view)
	_cam.fov = 70
	_view.add_child(_cam)
	_hud.set_anchors_preset(PRESET_FULL_RECT)
	_hud.draw.connect(_draw_hud)
	_view.add_child(_hud)
	m.views.append(self)
	if m.castle:
		builder = Builder.new()
		builder.view = self
		builder.castle = m.castle
		m.castle.add_child(builder)


## What this camera leaves out: hidden enemies, and the bush you are in (you see its ghost).
func look_from(in_bush: bool, bush: int) -> void:
	var out := bush if in_bush else Arena.GHOST
	for f: Fighter in game_match.fighters.values():
		if f.concealed and not f.is_friend(subject):
			out |= f.hidden_layer()
	_cam.cull_mask = 0xFFFFF & ~out


func _ready() -> void:
	_cam.make_current()


## Fallen, but back in the fight somewhere else.
func come_back(at: Vector3, facing: float) -> void:
	subject = fighter
	_pos = at
	yaw = facing
	pitch = 0.0
	_lock = null


func message(text: String, time: float) -> void:
	_msg = text
	_msg_t = time


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _input(e: InputEvent) -> void:
	if dev == "kbm" and e is InputEventMouseMotion and Dev.mouse_captured:
		var turn: float = 0.003 * Game.MOUSE[Game.mouse][1]
		yaw -= e.relative.x * turn
		pitch = clampf(pitch - e.relative.y * turn, -1.1, 0.9)
	elif dev == "kbm" and Dev.mouse_captured and (e is InputEventPanGesture or e is InputEventMouseButton and e.pressed
			and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]):
		if _time - _wheel_at > 0.25: # one flick sends many of these but means one switch
			_wheel = true
			_wheel_way = -1 if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_WHEEL_UP or e is InputEventPanGesture and e.delta.y < 0.0 else 1
		_wheel_at = _time


func _sees(f: Fighter) -> bool:
	return fighter._ray(fighter.center() + Vector3.UP * 0.4, f.center() + Vector3.UP * 0.4, Fighter.WORLD).is_empty()


## From how far this player may lock on: the host decides that for everybody.
func _lock_reach() -> float:
	match int(fighter.info.get("lock", Game.LOCK_ON)):
		Game.LOCK_OFF: return 0.0
		Game.LOCK_CLOSE: return 0.0 if fighter.st.ranged > 0.0 else 6.0
	return 25.0


func _nearest(limit: float) -> Fighter:
	var best: Fighter = null
	for f: Fighter in game_match.fighters.values():
		var d := f.global_position.distance_to(fighter.global_position)
		if f.concealed or f.sneaking and d > 7.0 or Game.look == "fog" and d > 14.0:
			continue
		if not fighter.is_friend(f) and f.state != Fighter.DEAD and d < limit and _sees(f):
			best = f
			limit = d
	return best


func _physics_process(dt: float) -> void:
	if dev == "" or not is_instance_valid(fighter):
		return
	_time += dt
	var move := Dev.move(dev)
	_watch_double_tap(move)
	var held := Dev.buttons(dev)
	if dev.begins_with("pad"):
		held = _pad_habits(held, move)
	if _sprint:
		held |= 1 << Dev.SPRINT
	if builder:
		var fresh := held & ~_raw
		_raw = held
		held = builder.steer(held, fresh, _wheel_way if _wheel else 0)
		_wheel = _wheel and not builder.active()
	for i in Dev.COUNT:
		if held & (1 << i) and not _held & (1 << i):
			_presses = _presses.duplicate()
			_presses[i] = (_presses[i] + 1) % 256
	if _wheel:
		_wheel = false
		_presses = _presses.duplicate()
		_presses[Dev.SWITCH] = (_presses[Dev.SWITCH] + 1) % 256
	if fighter.state == Fighter.DEAD:
		_lock = null
		_spectate(held & ~_held)
	elif subject != fighter: # helped up again
		subject = fighter
		_pos = fighter.shown_position()
	_held = held
	var pressed := Dev.lock_pressed(dev)
	if pressed and not _lock_was and builder and builder.active():
		Game.castle_ask.rpc_id(1, fighter.id, "ready", [])
	elif pressed and not _lock_was and fighter.state != Fighter.DEAD:
		var most := _lock_reach()
		if _lock:
			_lock = null
		elif most > 0.0:
			_lock = _nearest(most)
		else:
			_lock_hint = 2.0
	_lock_was = pressed
	if dev == "keys" and not _lock and fighter.state != Fighter.DEAD: # no way to look around, so help out
		_lock = _nearest(16.0)
		yaw -= move.x * dt * 2.0
	_lock_hint -= dt
	if _lock and dev != "keys" and _lock_reach() < 25.0 and (_lock_reach() == 0.0 or _lock.global_position.distance_to(fighter.global_position) > 7.5):
		_lock = null
	if _lock:
		var to := _lock.global_position - fighter.global_position
		var lost := not _sees(_lock) or _lock.concealed or (_lock.sneaking and to.length() > 9.0)
		_lock_lost = _lock_lost + dt if lost else 0.0
		if _lock.state == Fighter.DEAD or _lock_lost > 1.2 or to.length() > 28.0:
			_lock = null
		else:
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-dt * 10.0))
			var up := atan2(to.y - 0.5 + _lock.extra * 0.5, Vector2(to.x, to.z).length())
			pitch = lerpf(pitch, clampf(up, -0.8, 0.6), 1.0 - exp(-dt * 8.0))
	if Game.is_host():
		game_match.set_input(fighter.id, move, yaw, pitch, held, _presses)
	else:
		Game.send_input.rpc_id(1, fighter.id, move, yaw, pitch, held, _presses)


## Crouching and running stay on after one press, so that no thumb has to hold them.
func _pad_habits(raw: int, move: Vector2) -> int:
	var fresh := raw & ~_pad_was
	_pad_was = raw
	var held := raw & ~(1 << Dev.SNEAK | 1 << Dev.SPRINT)
	if fighter.state == Fighter.DEAD:
		_crouch = false
		_run = 0
		_dodge_in = 0
		return held
	if fresh & (1 << Dev.SNEAK):
		_crouch = not _crouch
		_run = 0
		_sprint = false
	if fresh & (1 << Dev.SPRINT):
		_crouch = false
		_sprint = false
		_run = 4 # a short gap first: after running out of breath it takes a fresh press
	if fresh & (1 << Dev.JUMP):
		_crouch = false
	if fresh & (1 << Dev.DODGE) and _crouch: # get up first: crouching rests you, so this is no free escape
		_crouch = false
		_dodge_in = 9
	if _dodge_in > 0:
		_dodge_in -= 1
		held &= ~(1 << Dev.DODGE)
		if _dodge_in == 0:
			held |= 1 << Dev.DODGE
	if _run > 1:
		_run -= 1
	elif _run == 1:
		if move.length() < 0.3:
			_run = 0
		else:
			held |= 1 << Dev.SPRINT
	if _crouch:
		held |= 1 << Dev.SNEAK
	return held


## Dead, but the others fight on: watch over their shoulder. Attack picks the next one.
func _spectate(pressed: int) -> void:
	var alive: Array = game_match.fighters.values().filter(func(f): return f.state != Fighter.DEAD)
	var mates := alive.filter(func(f): return f.is_friend(fighter))
	if mates: # your own team first
		alive = mates
	if game_match.crown or game_match.castle or game_match.over or alive.is_empty() or subject.state == Fighter.DEAD and subject.state_t < 1.8:
		return
	if subject.state == Fighter.DEAD:
		subject = alive[0]
	elif subject != fighter and pressed & (1 << Dev.LIGHT):
		subject = alive[(alive.find(subject) + 1) % alive.size()]
	else:
		return
	_pos = subject.shown_position()
	yaw = subject.in_yaw
	pitch = subject.in_pitch


## Where the camera sits: to the right of the fighter, above the feet, behind. A big head needs more room.
static func seat_of() -> Vector3:
	return Vector3(1.0, 2.3, 4.6) if Game.twist == "heads" else Vector3(SHOULDER, PIVOT_UP, DISTANCE)


## Forward twice quickly starts a sprint, which lasts until you let go.
func _watch_double_tap(move: Vector2) -> void:
	if not _forward and move.y < -0.6:
		_forward = true
		_sprint = _time - _last_tap < 0.32
		_last_tap = _time
	elif _forward and move.y > -0.3:
		_forward = false
		_sprint = false


func _process(dt: float) -> void:
	var look := Dev.look(dev)
	if look != Vector2.ZERO and not _lock:
		yaw -= look.x * absf(look.x) * dt * 4.6
		pitch = clampf(pitch - look.y * absf(look.y) * dt * 2.2, -1.1, 0.9)
	if not is_instance_valid(fighter):
		return
	if dev == "": # spectating (tests)
		yaw = lerp_angle(yaw, subject.in_yaw, dt * 4.0)
	elif subject != fighter:
		yaw = lerp_angle(yaw, subject.in_yaw, 1.0 - exp(-dt * 12.0))
		pitch = lerpf(pitch, subject.in_pitch, 1.0 - exp(-dt * 12.0))
	_pos = _pos.lerp(subject.shown_position(), 1.0 - exp(-dt * 25.0))
	var look_basis := Basis.from_euler(Vector3(pitch, yaw, 0))
	# Sweep a small ball head -> shoulder -> camera, so the camera never enters a wall.
	var seat := seat_of()
	var head := _pos + Vector3.UP * seat.y
	var pivot := head + look_basis.x * seat.x * _clear(head, look_basis.x * seat.x)
	var want := seat.z * _clear(pivot, look_basis.z * seat.z)
	_dist = want if want < _dist else lerpf(_dist, want, 1.0 - exp(-dt * 6.0))
	_shake = maxf(0.0, _shake - dt * 1.2)
	var jolt := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.25
	_cam.global_transform = Transform3D(look_basis, pivot + look_basis.z * _dist + look_basis * jolt)
	_watch_team(dt)
	_msg_t -= dt
	_intro -= dt
	_hud.queue_redraw()


## Tells you when everybody else on your side is down.
func _watch_team(dt: float) -> void:
	_alone_t -= dt
	var mates: Array = game_match.fighters.values().filter(func(f): return f != fighter and f.is_friend(fighter))
	var alone := mates.size() > 0 and not game_match.crown and not game_match.castle and fighter.state != Fighter.DEAD and not game_match.over \
		and mates.all(func(f): return f.state == Fighter.DEAD)
	if alone and not _alone:
		_alone_t = 4.0
		Sfx.play("go", -8.0)
	_alone = alone


## Who defeated whom, small and in the corner, gone after a few seconds.
func _draw_feed(s: Vector2, y: float) -> void:
	var now := Time.get_ticks_msec()
	var news := game_match.feed.filter(func(n): return now - n[0] < 6000 and is_instance_valid(n[1]))
	news = news.slice(-clampi(int((s.y * 0.8 - y) / 27.0), 1, 4))
	for n in news:
		var seen := clampf((6000 - (now - n[0])) / 700.0, 0.0, 1.0)
		var by: Fighter = n[2] if is_instance_valid(n[2]) else null
		var how: String = n[3] if n[3] else ("bite" if by is Dragon else "candy cane" if by is Boss else "defeated")
		var parts := []
		if by:
			parts.append([Game.slot_name(by.info), Game.color_of(by.info).lightened(0.45)])
		parts.append([how, Color(1, 1, 1, 0.75)])
		parts.append([Game.slot_name(n[1].info), Game.color_of(n[1].info).lightened(0.45)])
		var px := 16
		var wide := _feed_width(parts, px)
		while px > 10 and wide > s.x * 0.6:
			px -= 1
			wide = _feed_width(parts, px)
		var box := Rect2((Vector2(s.x - 24 - wide - 16, y - 4)).round(), Vector2(wide + 16, 23))
		_hud.draw_rect(box, Color(0, 0, 0, 0.5 * seen))
		if fighter in [by, n[1]]: # about you
			_hud.draw_rect(box, Color(1, 0.35, 0.25, 0.9 * seen), false, 1.5)
		var x := box.position.x + 8
		for i in parts.size():
			var base := Vector2(x, box.position.y + 17)
			_hud.draw_string(_names_font(), base + Vector2.ONE, parts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.7 * seen))
			_hud.draw_string(_names_font(), base, parts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(parts[i][1], parts[i][1].a * seen))
			x += _names_font().get_string_size(parts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 9
			if i == parts.size() - 2: # points at whoever fell
				var at := Vector2(x, box.position.y + 11.5)
				_hud.draw_colored_polygon([at + Vector2(0, -4), at + Vector2(7, 0), at + Vector2(0, 4)], Color(1, 1, 1, 0.75 * seen))
				x += 16
		y += 27


func _feed_width(parts: Array, px: int) -> float:
	var wide := 9.0 * (parts.size() - 1) + 16.0
	for p in parts:
		wide += _names_font().get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return wide


## How far (0..1) a small ball can travel along the motion before touching a wall.
func _clear(from: Vector3, motion: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	q.shape = ball
	q.transform = Transform3D(Basis(), from)
	q.motion = motion
	q.collision_mask = Fighter.WORLD
	return fighter.get_world_3d().direct_space_state.cast_motion(q)[0]


func _text(pos: Vector2, text: String, size_px: int, col: Color, centered := true) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if centered and w > _hud.size.x * 0.96: # long names in a narrow view
		size_px = maxi(10, int(size_px * _hud.size.x * 0.96 / w))
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if centered:
		pos.x -= w * 0.5
	_hud.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, maxi(4, size_px / 5), Color(0, 0, 0, 0.8 * col.a))
	_hud.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


func _bar(r: Rect2, frac: float, col: Color) -> void:
	_hud.draw_rect(r.grow(3), Color(0, 0, 0, 0.65))
	_hud.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0, 1), r.size.y)), col)


## How tired its wings are, where it is when you cannot see it, and what to do in its claws.
func _draw_dragon(d: Dragon, s: Vector2, w: float) -> void:
	if d.high():
		_bar(Rect2(s.x * 0.5 - w * 0.3, 42, w * 0.6, 8), d.wings, Color("8fd0ff"))
	if d.prey == subject.id and subject == fighter:
		_text(Vector2(s.x * 0.5, s.y * 0.68), "Press any buttons, fast, to break free!", int(minf(30, s.x * 0.036)), Color("ffe08a"))
	_pointer(d.center(), s, Color(1.0, 0.35, 0.2, 0.85))


## An arrow at the edge of the picture towards something out of sight. False if it is in sight.
func _pointer(at: Vector3, s: Vector2, col: Color) -> bool:
	var behind := _cam.is_position_behind(at)
	var p := _cam.unproject_position(at)
	if not behind and Rect2(Vector2.ZERO, s).grow(-20).has_point(p):
		return false
	var way := (p - s * 0.5) * (-1.0 if behind else 1.0)
	if way.length() < 1.0:
		way = Vector2.UP
	way = way.normalized()
	var k := minf((s.x * 0.5 - 46.0) / maxf(absf(way.x), 0.001), (s.y * 0.5 - 90.0) / maxf(absf(way.y), 0.001))
	var tip := s * 0.5 + way * k
	var wide := way.orthogonal()
	_hud.draw_colored_polygon([tip + way * 18.0, tip - way * 12.0 + wide * 15.0, tip - way * 12.0 - wide * 15.0], col)
	return true


## Points of each side towards the goal, and where the crown is.
func _draw_crown(s: Vector2) -> void:
	var c := game_match.crown
	crowned_t -= get_process_delta_time()
	if c.wearer == fighter and crowned_t > 0.0 and not game_match.over:
		_text(Vector2(s.x * 0.5, s.y * 0.66), "The crown is yours: keep away from the others!", int(minf(30, s.x * 0.036)), Color(1.0, 0.81, 0.25, clampf(crowned_t * 2.0, 0.0, 1.0)))
	if c.wearer != subject and (c.wearer or c.visible):
		var gold := Color("ffcf3f")
		var at := c.shown_at()
		if not _pointer(at, s, gold):
			_crown_sign(_cam.unproject_position(at), 1.0, gold)
	if fighter.state == Fighter.DEAD and not game_match.over:
		_text(Vector2(s.x * 0.5, s.y * 0.62), "Back in %d" % maxi(1, ceili(Crown.BACK - fighter.state_t)), int(minf(40, s.x * 0.05)), Color.WHITE)


func _crown_sign(at: Vector2, k: float, col: Color) -> void:
	for d in [[Vector2(1.5, 1.5), Color(0, 0, 0, 0.7)], [Vector2.ZERO, col]]:
		var o: Vector2 = at + d[0]
		_hud.draw_colored_polygon([o + Vector2(-10, 0) * k, o + Vector2(-12, -13) * k, o + Vector2(-5, -6) * k, o + Vector2(0, -16) * k, o + Vector2(5, -6) * k, o + Vector2(12, -13) * k, o + Vector2(10, 0) * k], d[1])


## Treasure, wave and supplies across the top, where they come from, and the hammer.
func _draw_castle(s: Vector2) -> void:
	var c := game_match.castle
	if c.wave == 0:
		return
	var small := s.x < 900.0
	var w := minf(s.x * 0.36, 520)
	var mid := s.x * 0.5
	_bar(Rect2(mid - w * 0.5, 22, w, 14), c.gold / Castle.GOLD, Color("e8b021") if c.gold > 35.0 else Color("ff5a30"))
	_text(Vector2(mid, 34), "TREASURE", 12, Color.WHITE)
	var line := "Wave %d in %d s   |   Supplies %d" % [c.wave, maxi(0, ceili(c.left)), c.supplies] if c.building else "Wave %d" % c.wave
	_text(Vector2(mid, 60), line, 15 if small else 20, Color("ffe08a"))
	var coming := game_match.fighters.values().filter(func(f): return f.info.has("foe") and f.state != Fighter.DEAD)
	for side in c.sides: # an arrow to every gateway they use
		if c.building or c.to_come > 0:
			var at := Castle.way_in(game_match.arena.half, side) + Vector3.UP * 2.5
			if not _pointer(at, s, Color(1.0, 0.35, 0.2, 0.85)) and c.building:
				_text(_cam.unproject_position(at), "They come from here", 15, Color("ff8a70"))
	if not c.building and coming.size() <= 2:
		for f in coming:
			_pointer(f.shown_position() + Vector3.UP, s, Color(1.0, 0.35, 0.2, 0.85))
	for i in c.arena.pieces: # how much is left of what is damaged
		var b: Dictionary = c.arena.blocks[i]
		var over: Vector3 = b.at + Vector3.UP * (Castle.PIECES[b.piece].size.y + 0.3)
		if b.hp <= 0.0 or b.hp >= b.max or over.distance_to(_cam.global_position) > 16.0 or _cam.is_position_behind(over):
			continue
		var at := _cam.unproject_position(over)
		_bar(Rect2(at - Vector2(22, 3), Vector2(44, 5)), b.hp / b.max, Color("7dd35f") if b.hp > b.max * 0.5 else Color("ff9a3c"))
	if fighter.state == Fighter.DEAD and not game_match.over:
		_text(Vector2(mid, s.y * 0.62), "Back in %d" % maxi(1, ceili(Castle.BACK - fighter.state_t)), int(minf(40, s.x * 0.05)), Color.WHITE)
	var keys: Array = {"kbm": ["Mouse wheel", "Left click", "F", "Right click", "Q", "E"], "keys": ["J", ",", ".", "/", "L", "M"]}.get(dev, ["LB", "RT", "RB", "LT", "Press right stick", "Y"])
	if fighter.manning >= 0:
		var load: float = c.loads.get(fighter.manning, 0.0)
		_text(Vector2(mid, s.y * 0.8), "%s: shoot    %s: let go" % [keys[1], keys[5]] if load <= 0.0 else "Loading...", 17, Color.WHITE)
		if load > 0.0:
			_hud.draw_arc(s * 0.5, 18, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - load / Castle.RELOAD), 32, Color("ffcf4a"), 4.0)
	elif builder.active():
		_draw_builder(s, keys)
	elif fighter.state == Fighter.IDLE and c.ballista_near(fighter) >= 0:
		_text(Vector2(mid, s.y * 0.8), "%s: use the ballista" % keys[5], 17, Color.WHITE)


func _draw_builder(s: Vector2, keys: Array) -> void:
	var c := game_match.castle
	var mid := s.x * 0.5
	var ready := c.agreed.has(fighter.id)
	_text(Vector2(mid, 82), "Waiting for the others..." if ready else "%s: ready, let them come" % keys[4], 14 if s.x < 900.0 else 16, Color(1, 1, 1, 0.8))
	var names := ["Weapon"] + Castle.ORDER.map(func(k): return "Mend" if k == "mend" else Castle.PIECES[k].name)
	var wide := minf(118.0, s.x * 0.94 / names.size())
	var left := mid - wide * names.size() * 0.5
	var y := s.y - 128.0
	for i in names.size():
		var box := Rect2(left + i * wide + 2, y, wide - 4, 40)
		var on := i == builder.chosen
		_hud.draw_rect(box, Color(0.36, 0.25, 0.15, 0.9) if on else Color(0, 0, 0, 0.55))
		if on:
			_hud.draw_rect(box, Color("ffcf4a"), false, 2.0)
		var px := int(minf(15, wide * 0.14))
		_text(box.get_center() + Vector2(0, -3), names[i], px, Color.WHITE)
		if i > 0 and i <= Castle.PIECES.size():
			var cost: int = Castle.PIECES[Castle.ORDER[i - 1]].cost
			_text(box.get_center() + Vector2(0, 13), str(cost), px, Color("ffe08a") if cost <= c.supplies else Color("ff7a60"))
	var what := builder.kind()
	var help := "%s: choose something to build" % keys[0]
	if what == "mend":
		help = "Look at something damaged"
		if builder.aimed >= 0:
			var b: Dictionary = c.arena.blocks[builder.aimed]
			help = "%s: mend for %d" % [keys[1], Castle.mend_cost(b)] if b.hp < b.max else "Nothing to mend here"
	elif what:
		help = "%s: build    %s: turn    %s: take away" % [keys[1], keys[2], keys[3]]
	_text(Vector2(mid, y + 62), help, 15, Color.WHITE)
	if what and what != "mend":
		_text(Vector2(mid, y - 12), builder.why if builder.why else Castle.PIECES[what].about, 16, Color("ff9a80") if builder.why else Color("ffe08a"))


## The boss's health across the top, and who needs help.
func _draw_boss(s: Vector2) -> void:
	var boss := game_match.boss
	if not boss:
		return
	var w := minf(s.x * 0.42, 620)
	_bar(Rect2(s.x * 0.5 - w * 0.5, 22, w, 16), boss.hp / boss.max_hp, Color("ff3b20") if boss.angry else Color("c8342b"))
	_hud.draw_line(Vector2(s.x * 0.5, 20), Vector2(s.x * 0.5, 40), Color(0, 0, 0, 0.6), 2.0) # gets angry here
	if boss is Dragon and boss.state != Fighter.DEAD:
		_draw_dragon(boss, s, w)
	for f: Fighter in game_match.fighters.values():
		if f == subject and f != fighter or not game_match.can_be_helped(f):
			continue
		if f == fighter:
			_text(Vector2(s.x * 0.5, s.y * 0.7), "A teammate can help you up" if f.help <= 0.0 else "Getting up...", int(minf(26, s.x * 0.032)), Color("7dff9a"))
		var over := f.shown_position() + Vector3.UP * 0.9
		if _cam.is_position_behind(over):
			continue
		var at := _cam.unproject_position(over)
		_hud.draw_circle(at, 17, Color(0, 0, 0, 0.6))
		_hud.draw_rect(Rect2(at - Vector2(3, 9), Vector2(6, 18)), Color("7dff9a"))
		_hud.draw_rect(Rect2(at - Vector2(9, 3), Vector2(18, 6)), Color("7dff9a"))
		if f.help > 0.0:
			_hud.draw_arc(at, 21, -PI * 0.5, -PI * 0.5 + TAU * f.help, 32, Color("7dff9a"), 5.0)
		if f != fighter and fighter.state != Fighter.DEAD:
			_text(at + Vector2(0, 42), "Stand here to help" if not game_match.helps(fighter, f) else "Helping...", 16, Color.WHITE)


## Names over the others in the colour of their team. Your own side always, also behind walls.
## Enemies only when you could see them anyway: a name must not give away who is hiding.
func _draw_names(s: Vector2) -> void:
	for f: Fighter in game_match.fighters.values():
		if f == subject or f.info.has("foe"):
			continue
		var over := f.shown_position() + Vector3.UP * ((2.7 if Game.twist == "heads" else 2.25) + f.extra)
		var far := _cam.global_position.distance_to(over)
		var on := f.state != Fighter.DEAD and not _cam.is_position_behind(over)
		var friend := f.is_friend(subject)
		if on and not friend:
			var hidden := f.concealed or f.sneaking and f.global_position.distance_to(subject.global_position) > 7.0 or Game.look == "fog" and far > 16.0
			on = not hidden and fighter._ray(_cam.global_position, f.center() + Vector3.UP * 0.5, Fighter.WORLD).is_empty()
		_tags[f.id] = move_toward(_tags.get(f.id, 0.0), 1.0 if on else 0.0, get_process_delta_time() * 6.0) # no flicker
		if _tags[f.id] <= 0.0 or _cam.is_position_behind(over):
			continue
		var at := _cam.unproject_position(over)
		if not Rect2(Vector2.ZERO, s).has_point(at):
			continue
		if friend:
			_mate_health(at - Vector2(0, 18), f.hp / f.max_hp, _tags[f.id])
		_tag(at - Vector2(0, 25 if friend else 6), Game.slot_name(f.info), roundi(clampf(150.0 / far, 17.0, 22.0)), Game.color_of(f.info).lightened(0.45), _tags[f.id])


## A slim bar between a friend's name and the arrow: green, yellow below 60%, red below 30%.
func _mate_health(at: Vector2, left: float, seen: float) -> void:
	var bar := Rect2((at - Vector2(26, 0)).round(), Vector2(52, 5))
	var col := Color("6fd66a") if left >= 0.6 else (Color("ffd04a") if left >= 0.3 else Color("ff4b3a"))
	_hud.draw_rect(bar.grow(1), Color(0, 0, 0, 0.65 * seen))
	_hud.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(left, 0.0, 1.0), bar.size.y)), Color(col, seen))


static func _names_font() -> Font:
	if not _tag_font:
		var plain := SystemFont.new() # the first of these that the computer has
		plain.font_names = ["DIN Alternate", "Avenir Next Condensed", "Bahnschrift", "Roboto Condensed", "Arial Narrow", "sans-serif"]
		plain.font_weight = 700
		var spaced := FontVariation.new()
		spaced.base_font = plain
		spaced.spacing_glyph = 1
		_tag_font = spaced
	return _tag_font


## Small, narrow and clean, with a soft shadow instead of an outline, like in Counter-Strike.
func _tag(at: Vector2, text: String, size_px: int, col: Color, seen: float) -> void:
	_names_font()
	at.x -= _tag_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x * 0.5
	at = at.round() # sharp letters
	for by in [[Vector2(0, 1), 0.35], [Vector2(1, 1), 0.7], [Vector2(2, 2), 0.25]]:
		_hud.draw_string(_tag_font, at + by[0], text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0, 0, 0, by[1] * seen))
	_hud.draw_string(_tag_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(col, seen))


func _draw_hud() -> void:
	if not is_instance_valid(fighter):
		return
	var s := _hud.size
	_draw_names(s)
	var w := minf(s.x * 0.36, 340)
	var col: Color = Game.color_of(subject.info)
	_text(Vector2(24, s.y - 72), Game.slot_name(subject.info) + "  -  " + Gear.weapon_name(subject.info.loadout), 18, col.lightened(0.45), false)
	_bar(Rect2(24, s.y - 60, w, 20), subject.hp / subject.max_hp, Color("c8342b"))
	_bar(Rect2(24, s.y - 32, w * 0.8, 10), subject.stamina / 100.0, Color("6fbf4b"))
	var x := s.x - 24.0
	var y := 34.0 if not Game.together() else 62.0 # below Santa's health
	var all: Array = game_match.fighters.values()
	if Game.teams:
		all.sort_custom(func(a, b): return a.info.team < b.info.team if a.info.team != b.info.team else a.id < b.id)
	var shown_team := -1
	for f: Fighter in all:
		var slot := Game.slot(f.id)
		if slot.is_empty() or slot.has("foe"):
			continue
		var c: Color = Game.color_of(slot)
		var crown := game_match.crown
		if crown: # one line for each side: its points instead of everybody's health
			if Game.teams and slot.team == shown_team:
				continue
			var has: float = crown.points.get(Crown.side(slot), 0.0)
			_bar(Rect2(x - 220, y - 6, 130, 12), has / crown.goal, c.lightened(0.15))
			_text(Vector2(x - 244, y + 6), str(int(has)), 17, Color.WHITE)
			if crown.wearer and Crown.side(crown.wearer.info) == Crown.side(slot):
				_crown_sign(Vector2(x - 274, y + 7), 0.8, Color("ffcf3f"))
		for i in (0 if Game.castle or Game.teams and slot.team == shown_team else Game.WINS_NEEDED): # wins once per team
			var at := Vector2(x - i * 22 - 8, y)
			_hud.draw_circle(at, 8, Color(0, 0, 0, 0.6))
			_hud.draw_circle(at, 6, c if i < slot.wins else Color(1, 1, 1, 0.15))
		if f != subject and not crown:
			_bar(Rect2(x - 220, y - 5, 130, 9), f.hp / f.max_hp, c)
		shown_team = slot.team
		y += 26
	_draw_feed(s, y)
	if _alone_t > 0.0 and _alone:
		_text(Vector2(s.x * 0.5, s.y * 0.26), "You're the last one standing!" if Game.boss_fight else "You're the last one left in your team!",
			int(minf(30, s.x * 0.038)), Color(1.0, 0.88, 0.54, clampf(_alone_t, 0.0, 1.0)))
	if Game.boss_fight:
		_draw_boss(s)
	if game_match.crown:
		_draw_crown(s)
	if game_match.castle:
		_draw_castle(s)
	if Game.teams or Game.together(): # an arrow over everybody on your side, also behind walls
		for f: Fighter in all:
			var over := f.shown_position() + Vector3.UP * 2.25
			if f == subject or f.state == Fighter.DEAD or not f.is_friend(subject) or _cam.is_position_behind(over):
				continue
			var at := _cam.unproject_position(over)
			if not Rect2(Vector2.ZERO, s).has_point(at):
				continue
			_hud.draw_colored_polygon([at + Vector2(-6, -9), at + Vector2(8, -9), at + Vector2(1, -1)], Color(0, 0, 0, 0.55))
			_hud.draw_colored_polygon([at + Vector2(-7, -10), at + Vector2(7, -10), at + Vector2(0, -2)], Game.color_of(f.info).lightened(0.35))
	if not subject.side_st.is_empty() and not (builder and builder.active()):
		var side: String = Gear.part(subject.info.loadout, "ranged").name
		var key: String = {"kbm": "Mouse wheel", "keys": "J"}.get(dev, "LB")
		var shots := "%s: %d" % [side, subject.ammo]
		_text(Vector2(24 + w + 16, s.y - 46), shots + ("" if subject.aiming or subject != fighter else "  [%s]" % key), 18,
			Color("ffe08a") if subject.aiming else (Color(1, 1, 1, 0.75) if subject.ammo > 0 else Color(1, 1, 1, 0.3)), false)
	if subject.st.ranged > 0.0 or subject.manning >= 0:
		_hud.draw_circle(s * 0.5, 3, Color(1, 1, 1, 0.9))
		_hud.draw_arc(s * 0.5, 12, 0, TAU, 24, Color(1, 1, 1, 0.6), 2.0)
		if subject.drawing(): # fills while you hold, gold when fully drawn
			var full := subject.drawn()
			_hud.draw_arc(s * 0.5, 18, -PI * 0.5, -PI * 0.5 + TAU * full, 32, Color("ffcf4a") if full > 0.98 else Color.WHITE, 5.0)
	if _lock and is_instance_valid(_lock):
		var p := _lock.global_position + Vector3.UP * (2.15 + _lock.extra)
		if not _cam.is_position_behind(p):
			_hud.draw_circle(_cam.unproject_position(p), 5, Color("ffcf4a"))
	var down := 40.0 if Game.boss_fight else 0.0 # below Santa's health
	if subject != fighter and not game_match.over:
		var next: String = {"kbm": "Left click", "keys": ","}.get(dev, "RT")
		_text(Vector2(s.x * 0.5, 40 + down), "Watching " + Game.slot_name(subject.info), 26, Game.color_of(subject.info).lightened(0.45))
		_text(Vector2(s.x * 0.5, 66 + down), "%s: next player" % next, 16, Color(1, 1, 1, 0.8))
	if _lock_hint > 0.0 and subject == fighter:
		_text(Vector2(s.x * 0.5, s.y * 0.68), "Locking on is off" if fighter.info.get("lock", 0) == Game.LOCK_OFF else "Not with a bow or knives", 18, Color(1, 1, 1, 0.85))
	if subject.concealed:
		_text(Vector2(s.x * 0.5, s.y * 0.8), "HIDDEN", int(minf(30, s.x * 0.04)), Color("9be07a"))
		_text(Vector2(s.x * 0.5, s.y * 0.8 + 24), "Surprise attack ready!" if subject.poised else "...", 17, Color.WHITE)
	if subject == fighter and fighter.state == Fighter.DEAD:
		_hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0.25, 0, 0, 0.25))
	var n := ceili(Match.COUNTDOWN - game_match.clock)
	if Game.twist:
		var about: Array = Twists.INFO[Game.twist]
		if game_match.clock < Match.COUNTDOWN + 1.5:
			var big := int(minf(76, s.x * 0.085))
			_text(Vector2(s.x * 0.5, s.y * 0.17), String(about[0]).to_upper() + "!", big, Color("ff9ad5"))
			_text(Vector2(s.x * 0.5, s.y * 0.17 + big * 0.55), about[1], int(minf(24, s.x * 0.031)), Color.WHITE)
		else:
			_text(Vector2(24, 34), about[0], 20, Color("ff9ad5"), false)
	elif Game.boss_fight and game_match.clock < Match.COUNTDOWN + 1.5:
		_text(Vector2(s.x * 0.5, s.y * 0.2), "THE %s!" % String(Game.BOSSES[Game.boss_kind()][0]).to_upper(), int(minf(70, s.x * 0.08)), Color("ff6a5a"))
		_text(Vector2(s.x * 0.5, s.y * 0.2 + minf(38, s.x * 0.044)), Game.BOSSES[Game.boss_kind()][1], int(minf(22, s.x * 0.027)), Color.WHITE)
	if game_match.castle and game_match.clock < Match.COUNTDOWN + 1.5:
		_text(Vector2(s.x * 0.5, s.y * 0.2), "HOLD THE CASTLE!", int(minf(60, s.x * 0.07)), Color("ffcf3f"))
		_text(Vector2(s.x * 0.5, s.y * 0.2 + minf(36, s.x * 0.042)), "Build walls around the treasure before the raiders come.", int(minf(22, s.x * 0.027)), Color.WHITE)
	if game_match.crown and game_match.clock < Match.COUNTDOWN + 1.5:
		var under := s.y * 0.6
		_text(Vector2(s.x * 0.5, under), "STEAL THE CROWN!", int(minf(60, s.x * 0.07)), Color("ffcf3f"))
		_text(Vector2(s.x * 0.5, under + minf(36, s.x * 0.042)), "Wear it for %d seconds. A shove or a hard blow makes it fall!" % game_match.crown.goal, int(minf(22, s.x * 0.027)), Color.WHITE)
	if n > 0:
		_text(Vector2(s.x * 0.5, s.y * 0.42), str(n), 110, Color("ffe08a"))
	elif _msg_t > 0.0:
		_text(Vector2(s.x * 0.5, s.y * 0.4), _msg, int(minf(84, s.x * 0.11)), Color("ffe08a"))
	if _intro > 0.0 and dev != "" and subject == fighter:
		var lines := Dev.help(dev).split("  |  ")
		for i in lines.size():
			_text(Vector2(24, clampf(s.y - 96 - lines.size() * 26, 50, s.y * 0.3) + i * 26), lines[i], 18, Color.WHITE, false)
