extends RefCounted
## A person with habits drawn at random: how close they get, when they strike, jump, guard, roll,
## run, throw, wait up high. Used to look for ways to beat the computer fighters that nobody thought of.

const RANGES := { # habit -> least, most
	"close": [0.3, 1.0], # distance they like, as a share of their reach
	"back": [0.0, 1.5], # how far they step back after a blow
	"rest": [5.0, 55.0], # stamina at which they stop to breathe
	"pause": [0.02, 0.9], # between their own blows
	"heavy": [0.0, 1.0],
	"jump": [0.0, 1.0], # jumping blows
	"guard": [0.0, 1.0],
	"roll": [0.0, 1.0],
	"parry": [0.0, 0.8], # guard just before a blow lands
	"sharp": [0.02, 0.09], # how far off they are, in seconds
	"shove": [0.0, 0.6],
	"fake": [0.0, 0.5], # call their own blow off
	"circle": [0.0, 1.0],
	"run": [0.0, 1.0],
	"throw": [0.0, 1.0],
	"wait": [0.0, 1.0], # for the enemy to make a mistake first
	"stay": [0.0, 25.0], # seconds they wait up high
	"drop": [0.6, 3.5], # how close somebody below must be to be jumped on
	"late": [8.0, 18.0], # steps until they react
}

var style := {}
var _f: Fighter
var _presses := PackedByteArray()
var _seen: Array = []
var _t := 0.0
var _wait := 0.0
var _hold := 0.0
var _back := 0.0
var _side := 1.0
var _side_t := 0.0
var _dice := {}
var _dice_t := 0.0
var _rest := false
var _judged := false
var _parry_at := -1.0 # when their blow has this long to go
var _calm := 0.0


## How good players fight, going by the recordings of real fights: they wait, turn blows back, hit back at once and stay fresh.
const PATIENT := {
	"wait": [0.75, 1.0], "parry": [0.5, 1.0], "sharp": [0.015, 0.06], "guard": [0.5, 1.0], "rest": [15.0, 45.0], "pause": [0.02, 0.2], "back": [0.6, 1.5],
	"heavy": [0.0, 0.3], "roll": [0.0, 0.2], "shove": [0.0, 0.2], "fake": [0.0, 0.0], "circle": [0.0, 0.4], "late": [8.0, 13.0], "jump": [0.0, 0.3],
}


static func draw_patient(r: RandomNumberGenerator) -> Dictionary:
	var s := draw(r)
	for k in PATIENT:
		s[k] = r.randf_range(PATIENT[k][0], PATIENT[k][1])
	return s


static func draw(r: RandomNumberGenerator) -> Dictionary:
	var s := {}
	for k in RANGES:
		s[k] = r.randf_range(RANGES[k][0], RANGES[k][1])
	for k in ["heavy", "jump", "guard", "roll", "parry", "shove", "fake", "throw", "wait"]: # most people do not do everything
		if r.randf() < 0.4:
			s[k] = 0.0
	s.high = r.randf() < 0.4
	return s


## The same habits, a little different.
static func change(old: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var s := old.duplicate()
	for k in RANGES:
		if r.randf() < 0.35:
			s[k] = clampf(s[k] + r.randfn(0.0, 0.2) * (RANGES[k][1] - RANGES[k][0]), RANGES[k][0], RANGES[k][1])
	return s


## Any gear that uses most of the points.
static func gear(r: RandomNumberGenerator) -> Dictionary:
	while true:
		var l := {}
		for slot in Gear.SLOTS:
			l[slot] = r.randi() % Gear.PARTS[slot].size()
		if Gear.is_valid(l) and Gear.cost(l) > 78 and Gear.cost(l) <= Gear.BUDGET and not Gear.PARTS.head[l.head].has("side") and l.extra != 2:
			return l
	return {}


func _init(f: Fighter, s: Dictionary) -> void:
	_f = f
	style = s
	_presses.resize(Dev.COUNT)


func _press(b: int) -> void:
	_presses = _presses.duplicate()
	_presses[b] = (_presses[b] + 1) % 256


func _does(habit: String) -> bool:
	return _dice.get(habit, 1.0) < float(style[habit])


func update(dt: float, foe: Fighter) -> void:
	_t += dt
	_wait -= dt
	_hold -= dt
	_back -= dt
	_side_t -= dt
	_dice_t -= dt
	_calm += dt
	if _dice_t <= 0.0:
		_dice_t = randf_range(0.4, 1.0)
		for k in style:
			_dice[k] = randf()
	if _side_t <= 0.0:
		_side_t = randf_range(0.7, 2.0)
		_side = [-1.0, 1.0].pick_random()
	_seen.append([foe.state, foe.state_t, foe.lands_at() if foe.state == Fighter.ATTACK else 0.0, foe.st.ranged > 0.0, foe.global_position])
	if _seen.size() > int(style.late):
		_seen.pop_front()
	var see: Array = _seen[0]
	var to := foe.global_position - _f.global_position
	var flat := Vector2(to.x, to.z).length()
	var yaw := atan2(-to.x, -to.z) + sin(_t * 1.7) * 0.05
	var pitch := atan2(to.y + 0.1 * flat / 10.0, flat)
	var reach: float = _f.st.reach if _f.st.ranged <= 0.0 else 2.1
	var free: bool = _f.state == Fighter.IDLE and _wait <= 0.0
	var coming: bool = see[0] == Fighter.ATTACK and not see[3] and flat < foe.st.reach + 1.2 and see[1] < see[2]
	var spent: bool = see[0] == Fighter.STUN or see[0] == Fighter.ATTACK and see[1] > see[2] + 0.1
	var near := flat < reach * 0.95 and absf(to.y) < 1.4
	var held := 0
	var move := Vector2(_side * float(style.circle), -1.0 if flat > reach * float(style.close) else 0.0)
	_rest = _f.stamina < (float(style.rest) + 25.0 if _rest else float(style.rest))
	# up high: wait at the edge, then down on them
	if style.high and _f.grounded and to.y < -1.2:
		var waits := _t < float(style.stay)
		move = Vector2(0, -1)
		if flat < float(style.drop) and free:
			_press(Dev.JUMP)
			_wait = 0.05
		elif waits and _brink(foe):
			move = Vector2.ZERO
		elif _f.velocity.length() < 0.5:
			move = Vector2(_side, -0.4)
		if _throws(foe, flat, free, 3.0):
			held = 0
		_f.set_input(move, yaw, pitch, held, _presses)
		return
	if not _f.grounded:
		if flat < reach * 1.2 and to.y > -2.6 and _f.velocity.y < 1.0 and free and (to.y < -1.0 or _does("jump")):
			_press(Dev.LIGHT)
			_wait = 0.2
		_f.set_input(Vector2(0, -1) if flat > 0.4 else Vector2.ZERO, yaw, pitch, 0, _presses)
		return
	if _throws(foe, flat, free, 4.5):
		_f.set_input(Vector2(_side, 0.4), yaw, pitch, 0, _presses)
		return
	if _f.aiming and free:
		_press(Dev.SWITCH)
		_wait = 0.4
	if not coming:
		_judged = false
		_parry_at = -1.0
	elif not _judged: # one decision for each blow
		_judged = true
		if _does("parry"):
			_parry_at = 0.1 + randfn(0.0, float(style.sharp))
		elif _does("roll") and free:
			move = Vector2(_side, 0.2)
			_press(Dev.DODGE)
			_wait = 0.1
		elif _does("guard"):
			_hold = 0.35
	if _f.state == Fighter.ATTACK and _f.state_t < 0.12 and _does("fake"):
		_press(Dev.BLOCK)
		_dice.fake = 1.0
	if _parry_at >= 0.0 and foe.state == Fighter.ATTACK and foe.lands_at() - foe.state_t < _parry_at:
		_parry_at = -1.0
		_press(Dev.BLOCK) # only a fresh press turns a blow back
		_hold = 0.2
	if _rest or _back > 0.0:
		move = Vector2(_side * 0.5, 1.0) if flat < foe.st.reach + 1.0 else Vector2(_side * 0.5, 0)
		if coming:
			_hold = 0.35
	elif spent or not _does("wait") or _calm > 3.0 + 4.0 * float(style.wait):
		if flat < 1.7 and free and _does("shove"):
			_press(Dev.SHOVE)
			_wait = 0.3
			_dice.shove = 1.0
		elif flat < 3.6 and flat > 1.6 and free and _does("jump"):
			_press(Dev.JUMP)
			_wait = 0.15
			_dice.jump = 1.0
		elif near and free and _hold <= 0.0:
			_press(Dev.HEAVY if _does("heavy") else Dev.LIGHT)
			_wait = 0.02 if spent else float(style.pause)
			_back = 0.0 if spent else float(style.back) * 0.4
			_calm = 0.0
	elif flat < foe.st.reach + 0.6:
		move = Vector2(_side * 0.5, 1.0)
	else:
		move = Vector2(_side * 0.6, 0)
	if _does("run") and flat > 2.5 and _f.stamina > 35.0:
		held |= 1 << Dev.SPRINT
	if _hold > 0.0:
		held |= 1 << Dev.BLOCK
	_f.set_input(move, yaw, pitch, held, _presses)


func _throws(foe: Fighter, flat: float, free: bool, least: float) -> bool:
	if _f.ammo <= 0 or _f.side_st.is_empty() or flat < least or flat > 20.0 or _f.side_st.get("draw", false) or not _does("throw"):
		return false
	if free:
		_press(Dev.LIGHT if _f.aiming else Dev.SWITCH)
		_wait = 0.15 if _f.aiming else 0.4
	return true


## Is there nothing to stand on one step further towards them?
func _brink(foe: Fighter) -> bool:
	var way := (foe.global_position - _f.global_position).slide(Vector3.UP).normalized() * 0.7
	var at := _f.global_position + way + Vector3.UP * 0.5
	return _f._ray(at, at + Vector3.DOWN * 1.6, Fighter.WORLD).is_empty()
