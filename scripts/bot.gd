class_name Bot
## Simple computer opponent. Produces the same input a player would.

## Silly names, one pattern for each level: the name tells how dangerous they are.
const NAMES := [
	["Little %s", ["Noodle", "Pickle", "Muffin", "Meatball", "Dumpling", "Nugget", "Gnocchi", "Crumpet", "Pudding", "Sprout", "Ravioli", "Marzipan"]],
	["Sir %salot", ["Burps", "Sneez", "Snores", "Trips", "Farts", "Naps", "Drools", "Giggles", "Wobbles", "Snacks", "Faints", "Hiccups"]],
	["Baron von %s", ["Burp", "Stink", "Socks", "Grump", "Bonk", "Wurst", "Kaboom", "Toot", "Cheese", "Belch", "Splat", "Undies"]],
	["%s of Doom", ["Waffle", "Poodle", "Hamster", "Granny", "Broccoli", "Teapot", "Duckling", "Turnip", "Bunny", "Toilet", "Banana", "Goldfish"]],
]

# think: seconds between decisions. defend: how often an attack is answered.
# attack: how often a chance is used. aim: shooting error. damage: on what their blows do; never above 1, nobody cheats: the better ones only fight better.
# parry: how often a blocked blow is met at the last moment. shove: how often a push into a danger is seen.
# cunning: how often they use an opening, chase archers and parry shots.
# react: seconds until an attack is noticed (0: only when they happen to think).
# calm: how much of the time they fight with a cool head: face the enemy and wait for the right moment
const LEVELS := [
	{"name": "easy", "think": [0.7, 1.4], "defend": 0.15, "attack": 0.6, "aim": 0.12, "damage": 0.7, "react": 0.0, "parry": 0.0, "shove": 0.1, "calm": 0.0, "cunning": 0.0, "glory": 0.7},
	{"name": "normal", "think": [0.3, 0.75], "defend": 0.75, "attack": 1.0, "aim": 0.02, "damage": 1.0, "react": 0.22, "parry": 0.3, "shove": 0.35, "calm": 0.6, "cunning": 0.0, "glory": 1.0},
	{"name": "hard", "think": [0.15, 0.4], "defend": 0.85, "attack": 1.0, "aim": 0.0, "damage": 1.0, "react": 0.18, "parry": 0.5, "shove": 0.6, "calm": 0.8, "cunning": 0.4, "glory": 1.5},
	{"name": "legendary", "think": [0.05, 0.15], "defend": 0.97, "attack": 1.0, "aim": 0.0, "damage": 1.0, "react": 0.14, "parry": 0.85, "shove": 0.9, "calm": 1.0, "cunning": 1.0, "glory": 2.0},
]

var squad: Squad = null # who it plays together with
var level := -1 # -1: whatever the game is set to
var _saw := false # the enemy's current attack
var _blow_t := 0.0 # how far it was, to tell when the next one of a series begins
var _answer := -1.0 # seconds until it is answered
var _tired := false
var _parry := false # the answer will be a parry
var _shots := {} # arrows it has thought about
var _shot_in := -1.0 # seconds until the guard goes up against one
var _opening := false # the enemy missed or reels, already used
var _drop_t := 0.0 # how long somebody has been in the air above it
var _breath := 100.0 # its guess of the enemy's stamina, from the blows it saw
var _swung := false
var _swing_at := 0.0
var _undermine_t := 0.0 # how long somebody has been up there
var _post := -1 # block of the post it chops
var _calm := true # a cool head right now, see LEVELS
var _calm_t := 0.0
var _parried := 0 # how often this enemy turned its blow back
var _was_parried := false
var _reel_t := 0.0 # how long it has seen a blow coming while it reels
var _patience := 0.5 # a duellist waits this long for a mistake before starting something
var _around := 1.0 # which way around a danger
var _around_t := 0.0
var _off := 0.0 # aiming error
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
var _lost := {} # fighter id -> hid from it
var _lair := -1 # the bush it lies in wait in
var _lair_t := 0.0 # how much longer
var _lair_by := 0.0 # it should be hidden when this much is left
var _lair_wait := 0.3 if randf() < 0.5 else randf_range(8.0, 15.0) # until it thinks of hiding (again)
var _pounce := 0.0
var _way: Array = [] # the way to where it wants to go, see Paths
var _way_to := Vector3.INF
var _way_t := 0.0
var _leg := 0
var _climbs := "" # what the next bit of the way takes: "climb" or "ladder"
var _hop := 0.0
var _hops := 0 # tries to get up the same edge
var _edge_at := Vector3.INF # stand here to climb
var _flee := Vector3.ZERO # where to run with the crown
var _flee_t := 0.0
var _running := false
var _chasing := false
var _switch_wait := 0.0
var target: Fighter = null # who it is after
var _taste := {} # fighter id -> how little it feels like fighting them, in metres
var _ring_at := Vector3.INF # the last shockwave it thought about
var _spin_until := 0.0 # how long it means to whirl its weapon
var _drawing := 0.0 # seconds the bow has been held


func _init(f: Fighter) -> void:
	_f = f
	_presses.resize(Dev.COUNT)


func skill() -> Dictionary:
	return LEVELS[level if level >= 0 else _f.info.get("level", Game.bot_level)]


func _press(b: int) -> void:
	_presses = _presses.duplicate()
	_presses[b] = (_presses[b] + 1) % 256


func update(dt: float, fighters: Array) -> void:
	var skill := skill()
	_climbs = ""
	if _f.carried: # struggle!
		_think -= dt
		if _think <= 0.0:
			_think = randf_range(0.1, 0.3)
			_press(Dev.JUMP)
		_f.set_input(Vector2.ZERO, _f.in_yaw, 0.0, 0, _presses)
		return
	var foe: Fighter = null
	var least := INF
	for f in fighters:
		if not _f.is_friend(f) and f.state != Fighter.DEAD:
			if not _known.has(f.id) or _notices(f) or squad and squad.seen.has(f.id): # friends call out whom they see
				_known[f.id] = f.global_position
				_lost.erase(f.id)
			elif f.concealed and not _lost.has(f.id): # knows the bush only after seeing them go in from nearby
				_lost[f.id] = true
				if _f.global_position.distance_to(f.global_position) > 8.0 or not _sees(f):
					_known[f.id] = f.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			var cost := _cost(f)
			if cost < least:
				foe = f
				least = cost
	if squad and _f.match_ref.over:
		squad = null
	if squad and foe:
		var agreed := squad.pick(self, foe)
		if _known.has(agreed.id): # not when the match is being closed
			foe = agreed
	target = foe
	if not foe:
		var castle: Castle = _f.match_ref.castle
		if castle and _f.state == Fighter.IDLE: # nothing to do: back to the treasure
			var home := _route(castle.home_of(_f), dt) - _f.global_position
			if Vector2(home.x, home.z).length() > 0.8:
				_f.set_input(_mind_step(Vector2(0, -1), atan2(-home.x, -home.z), dt), atan2(-home.x, -home.z), 0.0, 0, _presses)
				return
		_f.set_input(Vector2.ZERO, _f.in_yaw, 0.0, 0, _presses)
		return
	var aware := _notices(foe)
	var to: Vector3 = _known[foe.id] - _f.global_position
	var flat := maxf(0.0, Vector2(to.x, to.z).length() - foe.girth)
	if not aware and flat < 1.2: # gone: look somewhere else
		_known[foe.id] = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)) * (_f.arena.half - 5.0)
	var yaw := atan2(-to.x, -to.z)
	var crown: Crown = _f.match_ref.crown
	if not crown and (skill.cunning > 0.9 and (not squad or not squad.prey) or _lair >= 0) and _ambush(foe, aware, to, flat, dt):
		return
	_calm_t -= dt
	if _calm_t <= 0.0:
		_calm_t = randf_range(0.8, 2.0)
		_calm = randf() < skill.calm
	if skill.react > 0.0 and _calm and not foe is Boss:
		_learn_parries(foe)
		if _roll_out(foe, aware, to, flat, yaw, skill, dt):
			return
	if skill.cunning > 0.3:
		_guess_breath(foe, aware, dt)
		if aware and _calm and _from_above(foe, to, flat, yaw, skill, dt):
			return
	if skill.cunning > 0.9 and _undermine(foe, aware, to, flat, skill, dt):
		return
	var perched: bool = skill.cunning > 0.9 and not foe is Boss and to.y > 1.6 and foe.grounded and not foe.crowned # shoot them down rather than climb into their blow
	var sky: bool = foe is Dragon and foe.high() # out of reach: shoot, or wait for it to come down
	# side weapon from afar, main weapon up close
	_switch_wait -= dt
	if not _f.side_st.is_empty() and _f.state == Fighter.IDLE and _switch_wait <= 0.0:
		var covered: bool = squad != null and squad.covered(self)
		if sky:
			covered = true
		var far := aware and flat > (0.0 if sky else 1.5 if perched else 5.5 if covered else 9.0) and flat < 25.0 and _sees(foe) and (not foe.crowned or to.y > 1.5 and _f.stamina > 60.0) # run after the crown, do not stop to shoot
		if (not _f.aiming and far and _f.ammo > 0) or (_f.aiming and not sky and flat < (1.2 if perched else 99.0 if foe.crowned and to.y < 1.5 else 3.5 if covered else 5.0)):
			_press(Dev.SWITCH)
			_switch_wait = 1.0
	var ranged: bool = _f.st.ranged > 0.0
	var want: float = 9.0 if ranged else (_f.st.reach - (Gear.CHAIN_LENGTH if _f.st.whirl else 0.0)) * 0.85
	if not aware: # go and look
		want = 0.8
	var hold := squad != null and not ranged and squad.holds(self) # only keep them busy
	var move := Vector2(0, -1) if flat > want + (1.2 if hold else 0.0) else Vector2(_strafe * 0.6, 0.8) if hold and flat < want + 0.6 else Vector2(_strafe * 0.6, 0.15)
	if ranged and flat < 5.0:
		move = Vector2(_strafe * 0.5, 1)
	var drift := squad.drift(self) if squad else 0.0
	if drift and flat <= want and not hold:
		move = Vector2(drift, 0.1)
	var spinning: bool = not ranged and _f.st.whirl and _swing_round(foe, aware, to, flat, skill)
	if spinning:
		want = _f.whirl_reach() * 0.75
		move = Vector2(0, -1) if flat > want else Vector2(_strafe * 0.6, 0.5 if flat < want * 0.6 else 0.0)
	elif skill.react > 0.0 and aware and foe.whirling() and not ranged and flat < foe.whirl_reach() + 0.9: # out of the circle until they are out of breath
		move = Vector2(_strafe * 0.5, 1.0)
	var idle := sky and not ranged # spread out and keep an eye on it
	if idle:
		var place := Vector3.FORWARD.rotated(Vector3.UP, _f.id * 2.4) * 7.0 - _f.global_position * Vector3(1, 0, 1)
		var there := place.normalized().rotated(Vector3.UP, -yaw)
		move = Vector2(there.x, there.z) if place.length() > 1.5 else Vector2.ZERO
	elif foe is Dragon and not sky and foe.act != Boss.DIZZY and flat < 6.0 and skill.defend > 0.3 and foe.forward().dot(-to.normalized()) > 0.5:
		move = Vector2(1.0 if _f.id % 2 else -1.0, -0.3) # not in front of its mouth
	# hurt: go for a healing flask if it is closer than the enemy
	var flask := _nearest_flask()
	var healing := false
	if _f.hp < _f.max_hp * 0.65 and flask != Vector3.INF and _f.global_position.distance_to(flask) < flat:
		hold = false
		healing = true
		var tf := _route(flask, dt) - _f.global_position
		yaw = atan2(-tf.x, -tf.z)
		move = Vector2(0, -1)
	var mate := _to_help(foe)
	var helping := false
	if mate:
		var tm := (mate.global_position - _f.global_position).slide(Vector3.UP)
		helping = tm.length() < 1.2
		if not helping:
			tm = (_route(mate.global_position, dt) - _f.global_position).slide(Vector3.UP)
		yaw = atan2(-tm.x, -tm.z)
		move = Vector2.ZERO if helping else Vector2(0, -1)
		if helping:
			_think = maxf(_think, 0.1)
	var pitch := atan2(to.y, flat)
	if ranged: # at the chest, a little higher for what the shot will drop (see Match.shoot and _move_arrows)
		var fly := Vector2(flat, to.y).length() / float(_f.st.ranged)
		pitch = atan2(to.y + foe.center().y - foe.global_position.y - 1.1 - 0.3 + 3.5 * Twists.gravity() * fly * fly - 0.6 * fly, flat)
	var post := squad.post(self) if squad and not _f.crowned and not healing and not helping and not ranged else Vector3.INF
	if crown and not healing:
		var there := _royal_post(crown, foe, flat, dt)
		if there != Vector3.INF:
			post = there
			hold = false
	var routed := false # there is no straight way
	if post == Vector3.INF and not healing and not helping and not idle and not spinning:
		if absf(to.y) > 1.2 or flat > want and not (ranged and aware and _sees(foe)):
			var goal: Vector3 = _known[foe.id]
			if aware and flat > 3.0 and foe.grounded: # where they will be
				goal = _ahead(foe, flat, goal)
			var next := _route(goal, dt)
			if next != goal:
				post = next
				routed = true
				hold = false
	elif post != Vector3.INF:
		var next := _route(post, dt)
		routed = next != post
		post = next
	var way := (post - _f.global_position).slide(Vector3.UP) if post != Vector3.INF else Vector3.ZERO
	if way.length() > 0.4:
		if flat > (2.5 if routed or crown and not crown.wearer else 5.0) or routed and absf(to.y) > 1.2 or squad and squad.plan == "bait": # look where it runs, but never turn the back on somebody close
			yaw = atan2(-way.x, -way.z)
		var step := way.normalized().rotated(Vector3.UP, -yaw)
		move = Vector2(step.x, step.z)
	elif _f.crowned and post != Vector3.INF: # far enough from everybody
		move = Vector2.ZERO
	# Walking into something: jump (which also climbs), then try going around it.
	if (flat > want or routed) and _climbs != "climb" and not helping and move != Vector2.ZERO and _f.state == Fighter.IDLE and _f.global_position.distance_to(_last_pos) < dt * 1.5:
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
		for leg in _way.slice(_leg, _leg + 3): # something stands in front of it
			if routed and leg[1] == "climb":
				_f.match_ref.paths.avoid(leg[2])
				_way_t = 0.0
	_hop -= dt
	if _climbs:
		_detour = 0.0
	if _climbs == "climb":
		var r := _climb_move()
		yaw = r[0]
		move = r[1]
	if _detour > 0.0:
		move = Vector2(_detour_side, -0.35)
	elif not (_f.match_ref.paths and _f.match_ref.paths.ready) and absf(to.y) > 1.7 and flat < want + 1.0 and not sky and (not crown or way.length() <= 0.4 and not _f.crowned): # right above or below: go around and find a way
		_detour = randf_range(0.8, 1.8)
		_detour_side = [-1.0, 1.0].pick_random()
	var archer: bool = skill.cunning > 0.9 and foe.st.ranged > 0.0 and not ranged # no rest for them
	if idle:
		_running = false
	elif flat > (4.5 if archer else 8.0) and _f.stamina > (40.0 if archer else 70.0):
		_running = true
	elif flat < 4.0 or _f.stamina < 35.0:
		_running = false
	_pounce -= dt
	if _pounce > 0.0: # out of the bush and at them
		_running = true
	if way.length() > 1.5 and _f.stamina > 40.0:
		_running = true
	# somebody gets away: long sprints, right up to them, and a real rest in between
	if (foe.crowned or skill.attack >= 1.0) and aware and not ranged and not healing and not helping and not hold and not idle:
		var away := foe.velocity.slide(Vector3.UP).dot(to.slide(Vector3.UP).normalized())
		if away > 1.5 or foe.crowned and flat > 3.0:
			_chasing = _f.stamina > (6.0 if _chasing else 35.0 if flat < 3.0 else 75.0)
			_running = _chasing and flat > want * 0.7
		else:
			_chasing = false
	if _climbs == "climb": # save some breath for it
		_running = false
	_think -= dt
	_hold_block -= dt
	if squad and squad.runs(self):
		_running = _f.stamina > 5.0
		_think = maxf(_think, 0.05)
	if hold or spinning or _climbs == "climb":
		_think = maxf(_think, 0.05)
	var duel: bool = _calm and skill.react > 0.0 and aware and not ranged and not spinning and not hold and not healing and not helping and not idle \
		and not foe is Boss and not foe.crowned and not _f.crowned and absf(to.y) < 1.4 and not _climbs and flat < 5.0
	if skill.react > 0.0:
		_watch(foe, flat, skill, dt)
		_watch_shots(skill, dt)
		if duel:
			move = _duel(foe, to, flat, move, dt)
		else:
			_find_opening(foe, flat < want + 0.6, skill)
		if _tired and flat < 5.0 and absf(to.y) < 1.2 and not _climbs and not ranged: # catch some breath out of reach
			move = Vector2(_strafe * 0.7, 1.0)
	if ranged and skill.react > 0.0: # aim where the enemy will be
		var ahead := foe.global_position + foe.velocity * Vector3(1, 0, 1) * flat / float(_f.st.ranged) - _f.global_position
		yaw = atan2(-ahead.x, -ahead.z)
	elif _calm and not duel and skill.calm > 0.0 and aware and not ranged and not spinning and not healing and not helping and not hold and not idle and not foe is Boss \
		and not _climbs and not _f.crowned and absf(to.y) < 1.4 and flat < want + 0.3: # at least do not show them your side
		move = _face(to)
	if duel:
		_think = maxf(_think, 0.02)
		_running = _running and flat > 3.5
	if _think <= 0.0:
		_think = randf_range(skill.think[0], skill.think[1])
		_off = randf_range(-1.0, 1.0) * float(skill.aim)
		_strafe = [-1.0, 1.0].pick_random()
		var near := aware and flat < want + 0.6 and absf(to.y) < 1.6
		if near and flat < 1.8 and not ranged and foe.state != Fighter.DODGE and _edge(foe, to) and randf() < skill.shove:
			_press(Dev.SHOVE)
		elif near and foe.crowned and flat < 1.7 and not ranged and randf() < 0.25 + skill.cunning * 0.25: # off with it
			_press(Dev.SHOVE)
		elif ranged and aware and flat < 25.0 and _sees(foe):
			_press(Dev.LIGHT if randf() < 0.7 else Dev.HEAVY)
		elif near and foe.state == Fighter.ATTACK and skill.react == 0.0 and randf() < skill.defend:
			if randf() < 0.6:
				_hold_block = 0.8
			else:
				_press(Dev.DODGE)
		elif near and skill.react > 0.0:
			var wait: bool = skill.cunning > 0.9 and _answer >= 0.0 # first the guard, then the answer
			if not _tired and _hold_block <= 0.0 and not wait:
				# a raised guard is shoved aside, somebody reeling gets the big blow
				if foe.state == Fighter.BLOCK:
					_press([Dev.SHOVE, Dev.HEAVY, Dev.LIGHT].pick_random())
				elif skill.cunning > 0.9 and foe.state == Fighter.STUN: # the big blow if it lands in time
					_press(Dev.HEAVY if foe._stun_len - foe.state_t > _f.st.windup * Fighter.heavy_time(_f.st, true) else Dev.LIGHT)
				elif foe.state == Fighter.STUN and foe.state_t < 0.15:
					_press([Dev.LIGHT, Dev.HEAVY].pick_random())
				else:
					_press([Dev.LIGHT, Dev.LIGHT, Dev.LIGHT, Dev.HEAVY].pick_random())
		elif near and randf() < skill.attack:
			_press([Dev.LIGHT, Dev.LIGHT, Dev.LIGHT, Dev.HEAVY, Dev.SHOVE].pick_random())
	var bang: Vector3 = _f.match_ref.threat(_f.global_position) if skill.defend > 0.3 else Vector3.INF
	if _f.match_ref.boss: # jump over the ring on the ground
		var ring: Array = _f.match_ref.boss.wave_near(_f)
		if ring and ring[0] != _ring_at:
			_ring_at = ring[0]
			if randf() < skill.defend + 0.15:
				_press(Dev.JUMP)
	if bang != Vector3.INF: # get away from it, still facing the enemy
		var off := (_f.global_position - bang).slide(Vector3.UP).rotated(Vector3.UP, -yaw)
		move = Vector2(off.x, off.z).normalized() if off.length() > 0.1 else Vector2(1, 0)
	var held := (1 << Dev.BLOCK) if _hold_block > 0.0 else 0
	if _f.match_ref.shaking() and skill.defend > 0.5 and flat > 3.5 and bang == Vector3.INF: # keep steady
		held |= 1 << Dev.SNEAK
	elif _running:
		held |= 1 << Dev.SPRINT
	if spinning:
		held |= 1 << Dev.LIGHT
	_drawing = _drawing + dt if _f.drawing() else 0.0
	if _drawing > 0.0 and (_f.drawn() < 1.0 or _drawing < 2.5 and not _sees(foe)): # let go when it is worth it
		held |= (1 << Dev.LIGHT) | (1 << Dev.HEAVY)
	move = _mind_step(move, yaw, dt)
	_f.set_input(move, yaw + (_off if ranged else 0.0), pitch, held, _presses)


## Only going somewhere, by any way there is.
func walk_to(goal: Vector3, dt: float, guard := false) -> void:
	_climbs = ""
	_hop -= dt
	var next := _route(goal, dt)
	var way := next - _f.global_position
	var yaw := atan2(-way.x, -way.z)
	var move := Vector2(0, -1)
	if _climbs == "climb":
		var r := _climb_move()
		yaw = r[0]
		move = r[1]
	_f.set_input(_mind_step(move, yaw, dt), yaw, 0.0, (1 << Dev.BLOCK) if guard else 0, _presses)


## Up a ledge: to its edge, a breath, a jump, and pull up. Returns [yaw, move].
func _climb_move() -> Array:
	var up: Vector3 = (_way[_leg][0] - _edge_at).slide(Vector3.UP)
	var off := (_edge_at - _f.global_position).slide(Vector3.UP)
	var yaw := atan2(-up.x, -up.z)
	var move := Vector2(0, -1)
	if _f.grounded and _hop <= 0.0:
		var step := off.rotated(Vector3.UP, -yaw) * 3.0
		move = Vector2(step.x, step.z).limit_length(1.0)
		if off.length() < 0.25:
			move = Vector2.ZERO
			if _f.stamina > 26.0 and _f.state == Fighter.IDLE and _f.velocity.length() < 2.0:
				_hop = 0.7
				_hops += 1
				_press(Dev.JUMP)
				if _hops > 2:
					_f.match_ref.paths.avoid(_way[_leg][2])
					_way_t = 0.0
					_hops = 0
	elif _f.velocity.y > 3.0: # not under it
		move = Vector2.ZERO
	return [yaw, move]


## Where somebody who runs will be. Of several hunters the closest one follows, the others cut off the way.
func _ahead(foe: Fighter, flat: float, at: Vector3) -> Vector3:
	var run := foe.velocity.slide(Vector3.UP)
	var rank := 0
	for b: Bot in _f.match_ref.bots:
		if b != self and b.target == foe and b._f.state != Fighter.DEAD and b._f.global_position.distance_to(at) < _f.global_position.distance_to(at):
			rank += 1
	if rank == 0 or run.length() < 2.0 or not foe.crowned and not squad:
		return at + (run * clampf(flat / 7.0, 0.0, 1.2)).limit_length(flat * 0.5)
	var time := minf(rank * 1.2, flat / 6.0) + 0.3
	var out := at * Vector3(1, 0, 1)
	if out.length() < _f.arena.half * 0.5:
		return at + run * time
	# along the edge of the arena they have to turn with the walls
	var turn := signf(out.cross(run).y) * run.length() * time / out.length()
	var there := out.rotated(Vector3.UP, turn)
	var most := maxf(absf(there.x), absf(there.z))
	there *= maxf(absf(out.x), absf(out.z)) / most
	return Vector3(there.x, at.y, there.z)


## Where to walk next on the way there: the place itself if nothing is in between.
func _route(goal: Vector3, dt: float, raid := false) -> Vector3:
	var paths: Paths = _f.match_ref.paths
	var me := _f.global_position
	_climbs = ""
	if not paths or not paths.ready:
		return goal
	if _f.grounded and paths.straight(me, goal, raid):
		_way = []
		return goal
	_way_t -= dt
	if _way.is_empty() or _way_t <= 0.0 or goal.distance_to(_way_to) > 2.0 and _way_t < 0.5:
		if _f.grounded or _way.is_empty():
			_way = paths.way(me, goal, raid)
			_way_to = goal
			_way_t = randf_range(0.7, 1.0)
			_leg = 0
	if _way.is_empty():
		return goal
	# as far along as one can walk straight, but never past something to climb or to drop from
	while _leg < _way.size() - 1:
		var at: Vector3 = _way[_leg][0]
		var here := Vector2(at.x - me.x, at.z - me.z).length() < 0.45 and absf(at.y - me.y) < 0.7
		var below: bool = _way[_leg][1] == "walk" and me.y < at.y - 0.7 and _f.grounded # fell off
		if below:
			_way_t = 0.0
			break
		if not here and not (_way[_leg + 1][1] == "walk" and absf(_way[_leg + 1][0].y - at.y) < 0.5 and _f.grounded and paths.straight(me, _way[_leg + 1][0], raid)):
			break
		_leg += 1
	if _way[_leg][1] != "walk" and _leg > 0:
		_edge_at = paths.run_up(_way[_leg - 1][0], _way[_leg][0])
		if _f.grounded and Vector2(_edge_at.x - me.x, _edge_at.z - me.z).length() > 1.2: # pushed away
			_way_t = 0.0
		_climbs = _way[_leg][1]
	elif _f.grounded:
		_hops = 0
	return _way[_leg][0]


## Somebody on our side who fell, if it is our turn to help and the enemy leaves us the time.
func _to_help(foe: Fighter) -> Fighter:
	if not _f.match_ref.boss or _f.info.has("foe"):
		return null
	var best: Fighter = null
	var least := 30.0
	for f: Fighter in _f.match_ref.fighters.values():
		if not _f.match_ref.can_be_helped(f) or f.global_position.distance_to(foe.global_position) < 2.2 + foe.girth:
			continue
		var d := f.global_position.distance_to(_f.global_position)
		var others: Array = _f.match_ref.bots.filter(func(b): return b != self and b._f.state != Fighter.DEAD and b._f.is_friend(f) and b._f.global_position.distance_to(f.global_position) < d)
		if d < least and others.is_empty():
			best = f
			least = d
	return best


## A weapon on a chain: whirl it on the way in, let go when they are in reach. True: keep holding.
func _swing_round(foe: Fighter, aware: bool, to: Vector3, flat: float, skill: Dictionary) -> bool:
	if not _f.whirling():
		if _f.state == Fighter.ATTACK and _spin_until > 0.0 and _f.dir != Fighter.LASH:
			return true
		_spin_until = 0.0
		if _f.state == Fighter.IDLE and aware and _think <= 0.0 and _hold_block <= 0.0 and flat > 2.0 and flat < _f.st.reach + 2.2 and absf(to.y) < 1.5 and _f.stamina > 50.0 and randf() < skill.attack:
			_spin_until = randf_range(0.5, 1.4)
			_press(Dev.LIGHT)
			return true
		return false
	var there: bool = flat < _f.st.reach - 0.1 and absf(to.y) < 1.6 and _f.forward().dot(to.slide(Vector3.UP).normalized()) > 0.9
	var open := foe.state == Fighter.STUN or foe.state == Fighter.ATTACK
	if there and (_f.state_t > _spin_until or open and skill.cunning > 0.3) or _f.stamina < 12.0 or _f.state_t > 3.0:
		_spin_until = 0.0
		return false
	return true


## Hide in this bush for the others (see Squad).
func lie_in_wait(bush: int, time: float) -> void:
	_lair = bush
	_lair_t = time
	_lair_by = time - 11.0


func jump_out() -> void:
	_lair = -1
	_pounce = 1.2
	_think = 0.0


## The best ones hide in a bush nobody saw them enter, and jump out at whoever comes by.
## True while that is what they are doing.
func _ambush(foe: Fighter, aware: bool, to: Vector3, flat: float, dt: float) -> bool:
	var me := _f.global_position
	if _lair < 0:
		_lair_wait -= dt
		if _lair_wait > 0.0:
			return false
		_lair_wait = 1.0
		if _f.match_ref.boss or _f._since_hit < 3.0 or flat < 9.0 or (_sees(foe) and flat < 14.0):
			return false
		var least := 13.0
		for i in _f.arena.covers.size():
			var at: Vector3 = _f.arena.covers[i].zone.frame.origin
			var d := me.distance_to(at)
			var free: bool = _f.match_ref.fighters.values().all(func(f): return f == _f or not f.is_friend(_f) or f.global_position.distance_to(at) > 2.5)
			if free and d < least and d < at.distance_to(foe.global_position) - 3.0:
				_lair = i
				least = d
		if _lair < 0:
			return false
		_lair_t = 14.0
		_lair_by = 9.0
	_lair_t -= dt
	var way: Vector3 = (_f.arena.covers[_lair].zone.frame.origin - me).slide(Vector3.UP)
	var there := way.length() < 0.5
	var found := _f._since_hit < 1.0 or _f.burning > 0.0 or (_lair_t < _lair_by and not there and not _f.concealed)
	var away := foe.forward().dot(-to.slide(Vector3.UP).normalized()) < 0.2 # looking somewhere else
	var now := aware and flat < (5.0 if away else 3.2) and absf(to.y) < 1.6
	if found or _lair_t <= 0.0 or now or (not _f.concealed and flat < 6.0):
		if now and _f.poised:
			_pounce = 1.2
			_think = 0.0
		_lair = -1
		_lair_wait = randf_range(12.0, 25.0)
		return false
	if _f.aiming and there and _switch_wait <= 0.0:
		_press(Dev.SWITCH)
		_switch_wait = 1.0
	_switch_wait -= dt
	var yaw := atan2(-to.x, -to.z) if there else atan2(-way.x, -way.z)
	_f.set_input(Vector2.ZERO if there else _mind_step(Vector2(0, -1), yaw, dt), yaw, 0.0, 1 << Dev.SNEAK if there else 0, _presses)
	return true


## Leaves rustle: somebody close enough to hear it may go and look.
func hear(f: Fighter) -> void:
	if not _f.is_friend(f) and _f.global_position.distance_to(f.global_position) < 12.0 and randf() < skill().defend:
		_known[f.id] = f.global_position


## Walks around spikes and fire instead of into them.
func _mind_step(move: Vector2, yaw: float, dt: float) -> Vector2:
	_around_t -= dt
	var inside: Dictionary = _f.arena.zone_at(_f.global_position, ["spikes", "fire"], 0.15)
	if inside: # straight out again
		var out := (_f.global_position - _f.arena.heart(inside, _f.global_position)).slide(Vector3.UP).rotated(Vector3.UP, -yaw)
		return Vector2(out.x, out.z).normalized()
	var glide := _f.velocity.slide(Vector3.UP)
	if glide.length() > 1.5 and _f.arena.on_ice(_f.global_position): # brake while there is still room
		var room := glide.length_squared() / 11.0 + 0.7
		for i in range(1, ceili(room / 0.4) + 1):
			if _f.arena.zone_at(_f.global_position + glide.normalized() * minf(i * 0.4, room), ["spikes", "fire"], 0.4):
				var back := -glide.normalized().rotated(Vector3.UP, -yaw)
				return Vector2(back.x, back.z)
	if move.length() < 0.1 or _safe(move, yaw):
		return move
	if _around_t <= 0.0:
		_around = [-1.0, 1.0].pick_random()
	_around_t = 1.0
	for turn in [0.7, 1.3, -0.7, -1.3, 2.0, -2.0]:
		var other := move.rotated(turn * _around)
		if _safe(other, yaw):
			return other
	return Vector2.ZERO


func _safe(move: Vector2, yaw: float) -> bool:
	var at := _f.global_position
	if _f.arena.zone_at(at, ["spikes", "fire"], 0.3): # already in it: any way out will do
		return true
	var way := Basis(Vector3.UP, yaw) * Vector3(move.x, 0, move.y).normalized()
	for d in [0.6, 1.2, 1.8]:
		if _f.arena.zone_at(at + way * d, ["spikes", "fire"], 0.4):
			return false
	return true


## Would a shove send them into something nasty?
func _edge(foe: Fighter, to: Vector3) -> bool:
	var way := to.slide(Vector3.UP).normalized()
	return [0.7, 1.4].any(func(d): return not _f.arena.zone_at(foe.global_position + way * d, ["spikes", "fire"]).is_empty())


## Who to go for: somebody close, but not where others are already busy, and
## not always the same person. Whoever it is after already comes a little cheaper.
func _cost(f: Fighter) -> float:
	var cost := _f.global_position.distance_to(_known[f.id])
	if not _taste.has(f.id):
		_taste[f.id] = randf_range(0.0, 5.0)
	cost += _taste[f.id]
	for b: Bot in _f.match_ref.bots:
		if b != self and b.target == f and b._f.state != Fighter.DEAD:
			cost += 5.0
	var crown: Crown = _f.match_ref.crown
	if crown and f.crowned:
		cost -= 18.0
	elif crown and crown.wearer and crown.wearer != _f and crown.wearer.is_friend(_f): # keep them off our own
		cost += f.global_position.distance_to(crown.wearer.global_position) - 6.0
	return cost - 3.0 if f == target else cost


## Steal the crown: to it if it lies around, away from the others when wearing it, close to a friend
## who wears it. INF: just fight.
func _royal_post(crown: Crown, foe: Fighter, flat: float, dt: float) -> Vector3:
	var me := _f.global_position
	if not crown.wearer:
		var busy := flat < 2.2 and foe.state == Fighter.ATTACK
		return Vector3.INF if busy else crown.spot
	if crown.wearer == _f:
		_flee_t -= dt
		if flat < 3.2: # no running away from somebody faster
			return Vector3.INF
		if _flee_t <= 0.0:
			_flee_t = 0.5
			_flee = _far_from_all()
		return _flee
	if crown.wearer.is_friend(_f) and flat > 6.0 and me.distance_to(crown.wearer.global_position) > 4.5:
		return crown.wearer.global_position
	return Vector3.INF


func _far_from_all() -> Vector3:
	var me := _f.global_position
	var room := _f.arena.half - 3.0
	var foes: Array = _f.match_ref.fighters.values().filter(func(f): return f.state != Fighter.DEAD and not f.is_friend(_f))
	var near := func(at: Vector3) -> float: return foes.reduce(func(least, f): return minf(least, f.global_position.distance_to(at)), 99.0)
	var best: float = near.call(me) + (1.5 if near.call(me) > 9.0 else -1.0)
	var to := me
	for i in 12:
		var at := me + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * 5.0
		if maxf(absf(at.x), absf(at.z)) > room or _f._ray(_f.center(), at + Vector3.UP * 1.1, Fighter.WORLD):
			continue
		var worth: float = near.call(at) - at.length() * 0.12 # rather not into a corner
		if worth > best:
			best = worth
			to = at
	return to


## Better fighters see a blow coming, answer it and strike back.
func _watch(foe: Fighter, flat: float, skill: Dictionary, dt: float) -> void:
	_tired = _f.stamina < (45.0 if _tired else 18.0)
	var danger: bool = foe.state == Fighter.ATTACK and not (foe is Boss and foe.act != Boss.SWING) and not foe.whirling() and flat < float(foe.st.reach) + 1.0
	if danger and _calm and foe.state_t < _blow_t: # one blow right after the other
		_saw = false
	_blow_t = foe.state_t if danger else 0.0
	var busy: bool = _calm and _f.state in [Fighter.STUN, Fighter.DODGE, Fighter.ATTACK, Fighter.CLIMB] and not _too_late(foe) # look again once it can do something
	if danger and not _saw and not (busy and foe.state_t < foe.lands_at()):
		_saw = true
		if randf() < skill.defend and (_f.state in [Fighter.IDLE, Fighter.BLOCK] or _calm and _too_late(foe)):
			_answer = skill.react
			_parry = randf() < skill.parry
			if _parry: # wait until just before it lands
				_answer = maxf(_answer, foe.lands_at() - foe.state_t - 0.1)
	elif not danger:
		if _saw and _hold_block > 0.0: # their blow is spent
			_hold_block = 0.0
			_think = 0.05
		_saw = false
	if _answer >= 0.0:
		_answer -= dt
		if _answer < 0.0 and danger:
			if _parry:
				_press(Dev.BLOCK)
				_hold_block = 0.4
			elif _f.stamina > 45.0 and randf() < 0.3:
				_press(Dev.DODGE)
			else:
				if _f.state == Fighter.ATTACK: # call off the own blow
					_press(Dev.BLOCK)
				_hold_block = 0.7


## Winding up, but their blow will land first: better call it off.
func _too_late(foe: Fighter) -> bool:
	if _f.state != Fighter.ATTACK or not _f._may_call_off(true):
		return false
	var mine: float = _f.lands_at() - _f.state_t
	var theirs: float = foe.lands_at() - foe.state_t
	if theirs < mine + 0.05:
		return true
	if foe.st.heft < 0.2 or _f.st.damage > 22.0 + 6.0 * foe.st.heft: # a heavy blow on its way is not stopped by a light one
		return false
	return foe.state_t + mine > foe.lands_at() * lerpf(0.75, 0.5, foe.st.heft)


## Somebody jumps down on it: roll out from under them, just before they land.
func _from_above(foe: Fighter, to: Vector3, flat: float, yaw: float, skill: Dictionary, dt: float) -> bool:
	if foe.grounded or foe is Boss or foe.state == Fighter.CLIMB or to.y < 0.5 or flat > 3.4:
		_drop_t = 0.0
		return false
	_drop_t += dt
	if _drop_t < skill.react or not _f.state in [Fighter.IDLE, Fighter.BLOCK, Fighter.ATTACK]:
		return false
	var g := Fighter.GRAVITY * Twists.gravity()
	var v := foe.velocity.y
	var lands := (v + sqrt(maxf(0.0, v * v + 2.0 * g * maxf(0.0, to.y - 0.9)))) / g # until their feet are at its shoulders
	if foe.state != Fighter.ATTACK: # no blow yet: just get out from under them
		_f.set_input(_mind_step(Vector2(_strafe * 0.5, 1.0), yaw, dt), yaw, 0.0, 0, _presses)
		return true
	if maxf(lands, foe.lands_at() - foe.state_t) > 0.13: # too early is no better than not at all
		return false
	_hold_block = 0.0
	if _f.state != Fighter.ATTACK or _f._may_call_off(true):
		_press(Dev.DODGE)
	_drop_t = -1.0 # once for each jump
	_patience = 0.0
	_f.set_input(_mind_step(Vector2(_strafe, 0.5), yaw, dt), yaw, 0.0, 0, _presses)
	return true


## Counts how often they turn its blows back.
func _learn_parries(foe: Fighter) -> void:
	var now := _f.state == Fighter.STUN and _f._stun_len == 0.9
	if now and not _was_parried and foe.state == Fighter.BLOCK:
		_parried += 1
	_was_parried = now


## It reels and the next blow is on its way: roll out of it as soon as the legs obey.
func _roll_out(foe: Fighter, aware: bool, to: Vector3, flat: float, yaw: float, skill: Dictionary, dt: float) -> bool:
	if _f.state != Fighter.STUN or not aware or foe.state != Fighter.ATTACK or foe.st.ranged > 0.0 or foe.state_t > foe.lands_at() + 0.1 or flat > float(foe.st.reach) + 1.0 or absf(to.y) > 1.8:
		_reel_t = 0.0
		return false
	_reel_t += dt
	if _reel_t < skill.react or _f.state_t < _f._escape_at or foe.lands_at() - foe.state_t > 0.2:
		return false
	_reel_t = -0.4
	if _f.stamina < 22.0: # too tired: at least the guard
		_press(Dev.BLOCK)
		_hold_block = 0.4
		_f.set_input(Vector2.ZERO, yaw, 0.0, 1 << Dev.BLOCK, _presses)
		return true
	_hold_block = 0.0
	_press(Dev.DODGE)
	_f.set_input(_mind_step(Vector2(_strafe, 0.6), yaw, dt), yaw, 0.0, 0, _presses)
	return true


## Everybody can count blows: whoever has just swung a lot is out of breath.
func _guess_breath(foe: Fighter, aware: bool, dt: float) -> void:
	if aware and foe.state == Fighter.ATTACK and foe.st.ranged <= 0.0:
		if not _swung or foe.state_t < _swing_at:
			_breath = maxf(0.0, _breath - foe.st.swing_cost * (1.6 if foe.heavy else 1.0))
		_swung = true
		_swing_at = foe.state_t
	else:
		_swung = false
		_breath = minf(100.0, _breath + dt * 25.0)


## Somebody waits up on a platform for whoever climbs up. Better to chop through a post that holds it.
func _undermine(foe: Fighter, aware: bool, to: Vector3, flat: float, skill: Dictionary, dt: float) -> bool:
	var arena := _f.arena
	_undermine_t = _undermine_t + dt if aware and to.y > 1.5 and foe.grounded and not foe is Boss else maxf(0.0, _undermine_t - dt * 2.0)
	if _undermine_t < (0.2 if flat < 5.0 else 0.8) or _f.aiming and _f.ammo > 0 and flat > 3.0 or _f.state == Fighter.CLIMB:
		return false
	if _post < 0 or arena.blocks[_post].hp <= 0.0 or not arena.on_deck(arena.blocks[_post].deck, foe.global_position):
		_post = -1
		var least := 14.0
		for i in arena.blocks.size():
			var b: Dictionary = arena.blocks[i]
			if not b.has("deck") or b.hp <= 0.0 or arena.decks[b.deck].down or not arena.on_deck(b.deck, foe.global_position):
				continue
			var far := _f.global_position.distance_to(b.node.global_position)
			if far < least and not arena.zone_at(b.node.global_position * Vector3(1, 0, 1), ["spikes", "fire"], 0.8):
				least = far
				_post = i
		if _post < 0:
			return false
		for f: Fighter in _f.match_ref.fighters.values(): # not with a friend on it
			if f != _f and f.is_friend(_f) and f.state != Fighter.DEAD and arena.on_deck(arena.blocks[_post].deck, f.global_position):
				return false
	if arena.on_deck(arena.blocks[_post].deck, _f.global_position):
		return false
	var post: Vector3 = arena.blocks[_post].node.global_position
	var off := (post - _f.global_position).slide(Vector3.UP)
	_watch_shots(skill, dt)
	_hold_block -= dt
	_switch_wait -= dt
	if off.length() > 1.05 + minf(_f.st.reach - 1.2, 0.4) or absf(_f.global_position.y - post.y) > 2.2:
		var in_the_way := _f.global_position.distance_to(_last_pos) < dt * 1.5 and _f.state == Fighter.IDLE
		_stuck = _stuck + dt if in_the_way else maxf(0.0, _stuck - dt)
		_last_pos = _f.global_position
		if _stuck > 0.5:
			_stuck = 0.0
			_undermine_t = -3.0 # no way there: think of something else
			return false
		walk_to(Vector3(post.x, 0.05, post.z) - off.normalized() * 0.8, dt, _hold_block > 0.0)
		return true
	var yaw := atan2(-off.x, -off.z)
	if _f.aiming and _f.state == Fighter.IDLE and _switch_wait <= 0.0:
		_press(Dev.SWITCH)
		_switch_wait = 1.0
	elif _f.state == Fighter.IDLE and _hold_block <= 0.0 and _f.forward().dot(off.normalized()) > 0.93 and _f.stamina > 15.0:
		_press(Dev.LIGHT)
	_f.set_input(Vector2(0, -0.12), yaw, 0.0, (1 << Dev.BLOCK) if _hold_block > 0.0 else 0, _presses)
	return true


## One against one, for the best: strike when they cannot answer, else wait at the edge of their
## reach until they do something. Not for ever: then it starts something itself.
func _duel(foe: Fighter, to: Vector3, flat: float, move: Vector2, dt: float) -> Vector2:
	var reach: float = _f.st.reach
	var light: float = _f.st.windup * Fighter.heavy_time(_f.st, false)
	var heavy: float = _f.st.windup * Fighter.heavy_time(_f.st, true)
	var helpless := 0.0 # seconds they can do nothing
	if foe.state == Fighter.STUN and foe.state_t > 0.08:
		helpless = foe._stun_len - foe.state_t
	elif foe.state == Fighter.ATTACK and foe.st.ranged <= 0.0 and not foe.whirling():
		var k := Fighter.heavy_time(foe.st, foe.heavy)
		var struck: float = foe.lands_at() + float(Fighter.LASH_T[1] if foe.dir == Fighter.LASH else foe.st.active) * k
		if foe.state_t > struck:
			helpless = struck + float(Fighter.LASH_T[2] if foe.dir == Fighter.LASH else foe.st.recover) * k - foe.state_t
	var free := _f.state in [Fighter.IDLE, Fighter.BLOCK] and _answer < 0.0
	_patience -= dt
	if helpless > 0.0:
		if free and flat < reach + 0.35 and not _tired and helpless > light * 0.7:
			_hold_block = 0.0
			_press(Dev.HEAVY if helpless > heavy * 0.95 else Dev.LIGHT)
			_patience = randf_range(0.3, 0.9)
		return Vector2(0, -1) if flat > reach * 0.7 else _face(to)
	if foe.state == Fighter.ATTACK and foe.st.ranged <= 0.0: # the guard is up to _watch: stand and face it
		return _face(to)
	if foe.state == Fighter.BLOCK: # push the guard aside
		if flat < 1.7 and free and not _tired and _patience < 0.0:
			_press(Dev.SHOVE)
			_patience = 0.35
		return Vector2(0, -1) if flat > 1.4 else _face(to)
	if foe.st.ranged > 0.0: # no rest for them
		if flat < reach and free and not _tired:
			_press(Dev.LIGHT)
		return Vector2(_strafe * 0.35, -1)
	if _breath < 25.0 and foe.state == Fighter.IDLE: # no rest for them now
		_patience = minf(_patience, 0.05)
	if _patience < 0.0 and not _tired and _f.stamina > float(_f.st.swing_cost) + 26.0: # keep enough to roll away
		if flat < reach * 0.9:
			if free:
				_strafe = [-1.0, 1.0].pick_random()
				_patience = randf_range(1.5, 2.4) + minf(2.0, _parried) # whoever turns blows back has to come to it
				if flat < 1.7 and _edge(foe, to):
					_press(Dev.SHOVE)
				else:
					_press(Dev.LIGHT)
		return Vector2(_strafe * 0.2, -1)
	var edge: float = foe.st.reach + 0.4
	if flat < edge + 0.3: # you look where you walk: circling would mean showing them your side
		return _face(to)
	return Vector2(_strafe * 0.2, -0.8) if flat > edge + 0.8 else _face(to)


## Turn towards them, without walking there.
func _face(to: Vector3) -> Vector2:
	return Vector2(0, -0.12) if _f.forward().dot(to.slide(Vector3.UP).normalized()) < 0.97 else Vector2.ZERO


## Good fighters turn arrows and knives back.
func _watch_shots(skill: Dictionary, dt: float) -> void:
	var arrows: Dictionary = _f.match_ref._arrows
	for id in arrows:
		var w: Dictionary = arrows[id]
		var by: Fighter = _f.match_ref.fighters.get(w.owner)
		if _shots.has(id) or w.vel == Vector3.ZERO or not by or by.is_friend(_f):
			continue
		var to: Vector3 = _f.center() - w.node.global_position
		var t: float = to.dot(w.vel) / w.vel.length_squared()
		if t < 0.0 or t > 0.35 or (to - w.vel * t).length() > 0.9:
			continue
		_shots[id] = true
		if randf() < skill.defend * skill.cunning and _f.state in [Fighter.IDLE, Fighter.BLOCK]:
			_shot_in = maxf(0.0, t - 0.1)
	if _shot_in >= 0.0:
		_shot_in -= dt
		if _shot_in < 0.0:
			_press(Dev.BLOCK)
			_hold_block = 0.3


## The enemy's blow is spent, or they reel: strike at once.
func _find_opening(foe: Fighter, near: bool, skill: Dictionary) -> void:
	var open: bool = foe.state == Fighter.STUN or foe.state == Fighter.ATTACK and foe.st.ranged <= 0.0 \
		and foe.state_t > foe.lands_at() + float(Fighter.LASH_T[1] if foe.dir == Fighter.LASH else foe.st.active) * Fighter.heavy_time(foe.st, foe.heavy)
	if not open:
		_opening = false
	elif near and not _opening:
		_opening = true
		if randf() < skill.cunning:
			_hold_block = 0.0
			_think = 0.0


## Somebody sneaking is only noticed up close or in plain view nearby.
func _notices(f: Fighter) -> bool:
	if f.crowned: # it shines, everybody sees where they are
		return true
	if Game.look == "fog" and _f.global_position.distance_to(f.global_position) > 14.0:
		return false
	if f.concealed:
		return _f.global_position.distance_to(f.global_position) < 1.6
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
		if _f.arena.zone_at(n.global_position, ["spikes", "fire"], 0.4):
			continue
		if best == Vector3.INF or _f.global_position.distance_to(n.global_position) < _f.global_position.distance_to(best):
			best = n.global_position
	return best


## A name for this level that nobody here has yet.
static func funny_name(level: int, taken: Array) -> String:
	var pattern: Array = NAMES[clampi(level, 0, NAMES.size() - 1)]
	var all: Array = pattern[1].map(func(w): return pattern[0] % w)
	var free := all.filter(func(n): return n not in taken)
	return (free if free else all).pick_random()
