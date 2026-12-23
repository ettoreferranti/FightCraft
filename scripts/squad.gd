class_name Squad
## Two to four computer fighters of one team who play together, and with the people on their side.
## They tell each other whom they see and agree on a plan. All they get out of it is better
## fighting: no extra health, damage or eyes.
##   hunt: one enemy at a time, preferably one who is alone or hurt. Whoever they look at keeps
##         them busy while the others go round and strike from behind. A bow keeps them busy too.
##   rest: whoever is badly hurt steps back behind the others; who follows shows them their back.
##   bait: some hide in a bush, one shows up, provokes the enemy and runs back past the bush.

const CLEVER := 0.3 # cunning it takes to play together
const MASTER := 0.9 # and to encircle somebody or set a trap
const LURE := 25.0 # seconds until they give up on a bait

static var without := "" # tactics switched off, to measure what they are worth

var bots: Array = []
var plan := "hunt"
var prey: Fighter = null
var front: Fighter = null # friend the prey looks at
var bait: Bot = null
var seen := {} # fighter id -> true: somebody of the squad notices them now
var tally := {"hunt": 0, "bait": 0, "sprung": 0, "round": 0, "rest": 0} # for the checks
var _match: Match
var _t := 0.0 # until the next look at whom to hunt
var _lure := 0.0
var _back := false # the bait has been noticed and runs for the bush
var _bush := Vector3.ZERO
var _bait_wait := 0.0 if randf() < 0.6 else randf_range(10.0, 20.0)
var _patience := 0.0 # how long the front has waited for the others
var _rested := {} # bot -> seconds spent stepping back, or below 0: not again yet
var _ready := false # somebody stands behind the prey


## Everybody clever enough in a team, in groups of two to four.
static func form(m: Match) -> Array:
	var all := []
	if not Game.teams or m.boss:
		return all
	var by_team := {}
	for b: Bot in m.bots:
		if b.skill().cunning > CLEVER:
			by_team.get_or_add(b._f.info.team, []).append(b)
	for team in by_team.values():
		var groups := ceili(team.size() / 4.0)
		for g in groups:
			var s := Squad.new()
			s._match = m
			for i in range(g, team.size(), groups):
				s.bots.append(team[i])
				team[i].squad = s
			all.append(s)
	return all


func update(dt: float) -> void:
	var up: Array = bots.filter(func(b): return b._f.state != Fighter.DEAD)
	if up.is_empty():
		return
	seen.clear()
	var foes := []
	for f: Fighter in _match.fighters.values():
		if f.state == Fighter.DEAD or f.is_friend(up[0]._f):
			continue
		foes.append(f)
		if up.any(func(b): return b._notices(f)):
			seen[f.id] = true
	_t -= dt
	if not prey or not is_instance_valid(prey) or prey.state == Fighter.DEAD or _t <= 0.0 and plan == "hunt":
		_choose(up, foes)
	if not prey:
		return
	if plan == "bait":
		_run_bait(up, dt)
	else:
		_bait_wait -= dt
		if _bait_wait <= 0.0:
			_bait_wait = 1.0
			_set_bait(up)
	_find_front(up, dt)
	for b in up:
		if _rested.get(b, 0.0) < 0.0:
			_rested[b] += dt


## Counts how long somebody has been at it. False when it takes too long, and then for a while.
func _may_rest(b: Bot, most: float, pause: float) -> bool:
	var t: float = _rested.get(b, 0.0)
	if t < 0.0:
		return false
	_rested[b] = t + 1.0 / 60.0 if t < most else -pause
	return t < most


func _friends(up: Array) -> Array:
	return _match.fighters.values().filter(func(f): return f.state != Fighter.DEAD and f.is_friend(up[0]._f))


## Close to all of us, hurt, far from their friends, already fighting a person on our side.
func _choose(up: Array, foes: Array) -> void:
	_t = 2.0
	var friends := _friends(up)
	var best := INF
	var was := prey
	prey = null
	for f: Fighter in foes:
		var cost := 0.0
		for b in up:
			cost += b._f.global_position.distance_to(b._known.get(f.id, f.global_position)) / up.size()
		cost += 6.0 * f.hp / f.max_hp
		var alone := 12.0
		for o: Fighter in foes:
			if o != f:
				alone = minf(alone, o.global_position.distance_to(f.global_position))
		cost -= alone * 0.4
		for m: Fighter in friends:
			if not m.info.bot and m.global_position.distance_to(f.global_position) < 5.0:
				cost -= 4.0
		if f == was:
			cost -= 4.0
		if f.crowned:
			cost -= 25.0
		if not seen.has(f.id):
			cost += 8.0
		if cost < best:
			best = cost
			prey = f
	if prey != was:
		tally.hunt += int(prey != null)
		_patience = 0.0


## Who this one goes for: the prey, unless somebody else is at their throat.
func pick(b: Bot, own: Fighter) -> Fighter:
	if "focus" in without and plan == "hunt" or not prey or prey.state == Fighter.DEAD:
		return own
	if not "guard" in without: # "behind you!": first answer whoever is striking at them
		for f: Fighter in _match.fighters.values():
			var here := b._f.global_position - f.global_position
			if f != prey and seen.has(f.id) and f.state == Fighter.ATTACK and here.length() < f.st.reach + 0.8 and f.forward().dot(here.normalized()) > 0.6:
				return f
	if not "spare" in without and own != prey and plan == "hunt" and b._f.global_position.distance_to(own.global_position) < 8.0:
		var mine := b._f.global_position.distance_to(prey.global_position)
		if bots.filter(func(o): return o != b and o._f.state != Fighter.DEAD and o._f.global_position.distance_to(prey.global_position) < mine).size() >= 2:
			return own # two are enough, keep the next one off their backs
	if own != prey and plan == "hunt":
		var to := b._f.global_position - own.global_position
		if to.length() < 3.2 and own.forward().dot(to.normalized()) > 0.4 and b._f.global_position.distance_to(prey.global_position) > 2.5:
			return own
	return prey


func _find_front(up: Array, dt: float) -> void:
	var best := -INF
	var was := front
	for f: Fighter in _friends(up):
		var to := (f.global_position - prey.global_position).slide(Vector3.UP)
		if to.length() > 14.0:
			continue
		var looks := prey.forward().dot(to.normalized()) - to.length() * 0.05 + (0.35 if f == was else 0.0)
		if looks > best:
			best = looks
			front = f
	if best == -INF:
		front = null
	_ready = up.any(func(b): return b._f != front and _behind(b._f) and b._f.global_position.distance_to(prey.global_position) < 4.0)
	if front and front.global_position.distance_to(prey.global_position) < 5.0 and not _ready:
		_patience += dt
	elif _ready:
		_patience = 0.0


func _behind(f: Fighter) -> bool:
	return prey.forward().dot((f.global_position - prey.global_position).slide(Vector3.UP).normalized()) < -0.2


## Should this one only keep the prey busy for now?
func holds(b: Bot) -> bool:
	if "hold" in without or plan != "hunt" or b._f != front or b.target != prey or _ready or _patience > 2.5:
		return false
	return bots.any(func(o): return o != b and o._f.state != Fighter.DEAD and o.target == prey and o._f.global_position.distance_to(prey.global_position) < 10.0)


## Somebody else keeps the prey busy, so there is time for the bow.
func covered(b: Bot) -> bool:
	return not "bow" in without and plan == "hunt" and front and front != b._f and front.global_position.distance_to(prey.global_position) < 5.0


## Where this one should go instead of straight at the enemy, or INF.
func post(b: Bot) -> Vector3:
	if not prey or b.target != prey:
		return Vector3.INF
	if plan == "bait":
		return _bait_post() if b == bait else Vector3.INF
	var back := _step_back(b)
	if back != Vector3.INF:
		return back
	if "round" in without or b.skill().cunning < MASTER or not front or b._f == front or not seen.has(prey.id):
		return Vector3.INF
	var from := (b._f.global_position - prey.global_position).slide(Vector3.UP)
	if from.length() > 13.0 or _behind(b._f) or from.length() < b._f.st.reach and prey.state in [Fighter.STUN, Fighter.ATTACK]:
		return Vector3.INF
	if from.length() < 5.0: # from here on they fight, see drift()
		return Vector3.INF
	# not all from the same direction
	var side := _side(b, from)
	tally.round += 1
	return prey.global_position + from.normalized().rotated(Vector3.UP, side * 0.8) * clampf(from.length(), 3.0, 4.5)


## Which way round the prey to get behind them: 1 or -1.
func _side(b: Bot, from: Vector3) -> float:
	var ahead := (front.global_position - prey.global_position).slide(Vector3.UP)
	var side := signf(ahead.signed_angle_to(from, Vector3.UP))
	var twin := bots.filter(func(o): return o != b and o._f != front and o._f.state != Fighter.DEAD and o.target == prey)
	if twin and absf(ahead.angle_to(from)) < 0.6: # two on the same side: split up
		side = 1.0 if bots.find(b) > bots.find(twin[0]) else -1.0
	return side if side else 1.0


## Which way to sidestep while fighting the prey, so as to end up behind them. 0: any.
func drift(b: Bot) -> float:
	if "drift" in without or b.skill().cunning < MASTER or not prey or b.target != prey or plan != "hunt" or not front or b._f == front or _behind(b._f):
		return 0.0
	return _side(b, (b._f.global_position - prey.global_position).slide(Vector3.UP))


## Away from whoever is after a badly hurt one, if there are fitter friends to take over.
func _step_back(b: Bot) -> Vector3:
	var f := b._f
	if "rest" in without or f.hp > f.max_hp * 0.35 or f.hp > prey.hp:
		return Vector3.INF
	var to := (f.global_position - prey.global_position).slide(Vector3.UP)
	if to.length() > 5.0 or prey.forward().dot(to.normalized()) < 0.3 or prey.state == Fighter.STUN:
		return Vector3.INF
	var fit := _friends([b]).filter(func(o): return o != f and o.hp > f.hp and o.global_position.distance_to(prey.global_position) < 6.0)
	if fit.is_empty() or not _may_rest(b, 2.5, 3.0):
		return Vector3.INF
	tally.rest += 1
	return f.global_position + to.normalized() * 3.0


# --- bait -------------------------------------------------------------------------------

func _set_bait(up: Array) -> void:
	if _match.crown or "bait" in without or up.size() < 2 or up.any(func(b): return b._f._since_hit < 3.0 or b.skill().cunning < MASTER):
		return
	var best := 26.0
	var at := -1
	for i in _match.arena.covers.size():
		var bush: Vector3 = _match.arena.covers[i].zone.frame.origin
		var far := prey.global_position.distance_to(bush)
		var walk: float = up.map(func(b): return b._f.global_position.distance_to(bush)).max()
		if far > 9.0 and far < 20.0 and walk < 11.0 and walk < far - 2.0 and far * 0.5 + walk < best:
			best = far * 0.5 + walk
			at = i
	if at < 0:
		return
	_bush = _match.arena.covers[at].zone.frame.origin
	var order := up.duplicate() # the fittest is the bait, the others hide
	order.sort_custom(func(a, b): return a._f.hp > b._f.hp)
	bait = order[0]
	var hidden := 0
	var spots := range(_match.arena.covers.size())
	spots.sort_custom(func(a, b): return _match.arena.covers[a].zone.frame.origin.distance_to(_bush) < _match.arena.covers[b].zone.frame.origin.distance_to(_bush))
	for b in order.slice(1):
		if hidden < spots.size() and _match.arena.covers[spots[hidden]].zone.frame.origin.distance_to(_bush) < 7.0:
			b.lie_in_wait(spots[hidden], LURE)
			hidden += 1
	plan = "bait"
	tally.bait += 1
	_lure = LURE
	_back = false


func _run_bait(up: Array, dt: float) -> void:
	_lure -= dt
	var gone: bool = bait._f.state == Fighter.DEAD
	var waiting := up.filter(func(b): return b._lair >= 0)
	var jumped := up.any(func(b): return b._pounce > 0.0)
	var near := (bait._f.global_position - prey.global_position).length()
	var strayed := bait._f.global_position.distance_to(_bush)
	if not _back and (near < 8.5 or strayed > 11.0 or bait._f._since_hit < 0.5) and _lure < LURE - 1.0:
		_back = true
	elif _back and near > 13.0 and strayed < 5.0:
		_back = false # they did not fall for it: once more
	var trouble: bool = _back and strayed > 5.0 and bait._f.hp < bait._f.max_hp * 0.55
	if jumped or gone or trouble or waiting.is_empty() or _lure <= 0.0:
		tally.sprung += int(jumped)
		for b in waiting: # now all of them
			b.jump_out()
		plan = "hunt"
		_bait_wait = randf_range(12.0, 22.0)
		_patience = 9.0


## The bait only wants to get away.
func runs(b: Bot) -> bool:
	return plan == "bait" and b == bait and _back and b._f.global_position.distance_to(_bush) > 4.0


## Towards them while the others creep into the bush, then back and past it.
func _bait_post() -> Vector3:
	if _back:
		return _bush + (_bush - prey.global_position).slide(Vector3.UP).normalized() * 3.0
	if bots.any(func(b): return b._lair >= 0 and not b._f.concealed and b._f.state != Fighter.DEAD):
		return _bush + (prey.global_position - _bush).slide(Vector3.UP).normalized() * 3.0
	return prey.global_position
