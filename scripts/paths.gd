class_name Paths
extends RefCounted
## A map of the arena for computer fighters: where one can walk, what one can climb and where one
## can jump down. A grid of columns, each with every floor above another. Built on the host during
## the countdown, a little in each step, and mended where walls break or platforms fall.

const CELL := 0.5
const STEP := 0.4 # higher than this needs a jump
const REACH := 2.45 # as high as a jump and a pull get you
const CLIMB_WEIGHT := 5.0 # climbing takes time and breath
const LADDER_WEIGHT := 2.0
const DANGER_WEIGHT := 12.0
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]

var ready := false
var _arena: Arena
var _space: PhysicsDirectSpaceState3D
var _star := AStar3D.new()
var _floors := {} # column -> ids of the floors in it
var _ups := {} # id between a floor and the one above it -> true if there is a ladder
var _of := {} # floor id -> those ids next to it
var _ladders: Array = []
var _walls := {} # id of a place inside something players have built -> its block
var _raid := false # may the next way go through walls?
var _next := 1
var _todo: Array = [] # columns whose floors are still to be found
var _to_link: Array = []
var _shunned := {} # id of a climb -> seconds until it is worth another try
var _broken: Array = [] # [seconds left, place, how far around]
var _body := PhysicsShapeQueryParameters3D.new()


func _init(arena: Arena) -> void:
	_arena = arena
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.3
	_body.shape = cap
	_body.collision_mask = Fighter.WORLD | Fighter.FENCE
	var n := int((arena.half - 1.3) / CELL)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			_todo.append(Vector2i(x, z))
	_to_link = _todo.duplicate()


## Something broke here: look again once it is gone.
func touch(at: Vector3, around: float, wait := 0.1) -> void:
	_broken.append([wait, at, around])


func update(dt: float) -> void:
	if not _space:
		_space = _arena.get_world_3d().direct_space_state
	_ladders = _arena.get_tree().get_nodes_in_group("climbable").filter(func(c): return c.get_parent() == _arena and not c.is_queued_for_deletion()) if _to_link else []
	for b in _broken.duplicate():
		b[0] -= dt
		if b[0] <= 0.0 and ready:
			_broken.erase(b)
			_forget(b[1], b[2])
	for up in _shunned.keys():
		_shunned[up] -= dt
		if _shunned[up] <= 0.0:
			_shunned.erase(up)
			if _star.has_point(up):
				_star.set_point_weight_scale(up, LADDER_WEIGHT if _ups[up] else CLIMB_WEIGHT)
	for i in mini(350, _todo.size()):
		_find_floors(_todo.pop_back())
	if _todo.is_empty():
		for i in mini(600, _to_link.size()):
			_link(_to_link.pop_back())
		ready = ready or _to_link.is_empty()


func _forget(at: Vector3, around: float) -> void:
	var c := _column(at)
	var n := ceili(around / CELL)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var col := c + Vector2i(x, z)
			if not _floors.has(col):
				continue
			for id in _floors[col]:
				for up in _of.get(id, []):
					if _star.has_point(up):
						_star.remove_point(up)
					_ups.erase(up)
				_of.erase(id)
				_walls.erase(id)
				_star.remove_point(id)
			_floors.erase(col)
			_todo.append(col)
	for x in range(-n - 1, n + 2):
		for z in range(-n - 1, n + 2):
			if maxi(absi(x), absi(z)) <= n or _floors.has(c + Vector2i(x, z)):
				_to_link.append(c + Vector2i(x, z))


static func _column(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))


func _fits(at: Vector3) -> bool:
	_body.transform.origin = at + Vector3.UP * 1.1
	return _space.intersect_shape(_body, 1).is_empty()


func _find_floors(col: Vector2i) -> void:
	var ids := []
	var from := Vector3(col.x * CELL, 9.0, col.y * CELL)
	for i in 6:
		var hit := _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(from.x, -0.5, from.z), Fighter.WORLD))
		if not hit:
			break
		if hit.normal.y > 0.7 and _fits(hit.position):
			_star.add_point(_next, hit.position, DANGER_WEIGHT if _arena.zone_at(hit.position, ["spikes", "fire"], 0.5) else 1.0)
			ids.append(_next)
			_next += 1
		from.y = hit.position.y - 0.05
		if from.y < 0.1:
			break
	if _arena.pieces:
		var in_piece := _arena.piece_at(from, 0.35)
		if in_piece >= 0:
			for id in ids.duplicate():
				if _star.get_point_position(id).y < 0.5:
					_star.remove_point(id)
					ids.erase(id)
			var piece: String = _arena.blocks[in_piece].piece
			_star.add_point(_next, Vector3(from.x, 0.0, from.z), Castle.PIECES[piece].toil if _raid else 1.0)
			_star.set_point_disabled(_next, not _raid and piece != "gate")
			_walls[_next] = in_piece
			ids.append(_next)
			_next += 1
	_floors[col] = ids


func _link(col: Vector2i) -> void:
	for side in SIDES:
		for a in _floors.get(col, []):
			for b in _floors.get(col + side, []):
				_join(a, b, side.x == 0 or side.y == 0)
	# diagonally the other way round is covered by the neighbours themselves
	for l: Node3D in _ladders:
		var foot := l.global_position
		if Vector2(col.x * CELL - foot.x, col.y * CELL - foot.z).length() < 1.3:
			_link_ladder(col, l)


func _join(a: int, b: int, straight: bool) -> void:
	var pa := _star.get_point_position(a)
	var pb := _star.get_point_position(b)
	var rise := pb.y - pa.y
	if absf(rise) <= (STEP if straight else STEP * 1.4):
		if straight or _fits((pa + pb) * 0.5):
			_star.connect_points(a, b)
		return
	if not straight or _walls.has(a) or _walls.has(b):
		return
	var low := a if rise > 0.0 else b
	var high := b if rise > 0.0 else a
	var edge := _star.get_point_position(low)
	edge.y = _star.get_point_position(high).y
	if not _fits(edge):
		return
	# nothing overhead: one cannot climb or drop through a platform
	if _space.intersect_ray(PhysicsRayQueryParameters3D.create(_star.get_point_position(low) + Vector3.UP * 0.3, edge + Vector3.UP * 1.5, Fighter.WORLD)):
		return
	_star.connect_points(high, low, false)
	if absf(rise) <= REACH:
		_climb(low, high, false)


func _climb(low: int, high: int, ladder: bool) -> void:
	for up in _of.get(low, []): # already there
		if _star.has_point(up) and _star.are_points_connected(up, high, false):
			return
	var id := _next
	_next += 1
	_star.add_point(id, (_star.get_point_position(low) + _star.get_point_position(high)) * 0.5, LADDER_WEIGHT if ladder else CLIMB_WEIGHT)
	_star.connect_points(low, id, false)
	_star.connect_points(id, high, false)
	_ups[id] = ladder
	_of.get_or_add(low, []).append(id)
	_of.get_or_add(high, []).append(id)


## From in front of the ladder to whatever is at its top.
func _link_ladder(col: Vector2i, l: Node3D) -> void:
	var size: Vector3 = l.get_child(0).shape.size
	var top := l.global_position.y + size.y * 0.5
	var thin := l.global_basis * (Vector3.RIGHT if size.x < size.z else Vector3.BACK)
	var along := l.global_basis * (Vector3.BACK if size.x < size.z else Vector3.RIGHT)
	for low in _floors.get(col, []):
		var p := _star.get_point_position(low)
		var off := p - l.global_position
		if p.y > top - 1.0 or absf(off.dot(along)) > 0.45 or absf(off.dot(thin)) > 0.75 or absf(off.dot(thin)) < 0.35:
			continue
		if _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, Vector3(p.x, top + 1.5, p.z), Fighter.WORLD)): # from below the platform
			continue
		var over := Vector3(l.global_position.x, top, l.global_position.z) - thin * signf(off.dot(thin)) * 0.6
		var high := _floor_at(over, 0.6)
		if high >= 0:
			_climb(low, high, true)


## The floor somebody stands on, or the next one around. -1 if there is none.
func _floor_at(at: Vector3, most := 3.0) -> int:
	var c := _column(at)
	var best := -1
	var least := INF
	for r in 4:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				for id in _floors.get(c + Vector2i(x, z), []):
					if _star.is_point_disabled(id):
						continue
					var p := _star.get_point_position(id)
					var d := Vector2(p.x - at.x, p.z - at.z).length() + absf(p.y - at.y) * (1.0 if p.y < at.y + 0.3 else 4.0)
					if d < least and absf(p.y - at.y) < most:
						least = d
						best = id
		if best >= 0 and least < (r + 1) * CELL:
			break
	return best


## Can one just walk there in a straight line?
func straight(from: Vector3, to: Vector3, raid := false) -> bool:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var steps := ceili(flat / 0.4)
	var y := from.y
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		var found := false
		for id in _floors.get(_column(at), []):
			var p := _star.get_point_position(id)
			if _walls.has(id) and (raid or _arena.blocks[_walls[id]].piece != "gate"):
				continue
			if absf(p.y - y) < 0.55 and _star.get_point_weight_scale(id) < DANGER_WEIGHT:
				y = p.y
				found = true
				break
		if not found and i < steps - 1: # right at the end they may stand close to a wall
			return false
	return absf(to.y - y) < 0.9


## The way from here to there: [[place, kind, id]], kind being "walk", "climb" or "ladder". It ends as close as one can get.
## A raider may also hack through walls (kind "smash", with the block as id), if that is worth it.
func way(from: Vector3, to: Vector3, raid := false) -> Array:
	if raid != _raid:
		_raid = raid
		for id in _walls:
			var piece: String = _arena.blocks[_walls[id]].piece
			_star.set_point_disabled(id, not raid and piece != "gate")
			_star.set_point_weight_scale(id, Castle.PIECES[piece].toil if raid else 1.0)
	var a := _floor_at(from)
	var b := _floor_at(to)
	if a < 0 or b < 0:
		return []
	var ids := _star.get_id_path(a, b, true)
	for i in 4: # crates may stand where one would climb up
		var bad := false
		for k in range(1, ids.size() - 1):
			if _ups.has(ids[k]) and not _shunned.has(ids[k]) and not _clear(_star.get_point_position(ids[k + 1])):
				avoid(ids[k])
				bad = true
		if not bad:
			break
		ids = _star.get_id_path(a, b, true)
	var out := []
	var kind := "walk"
	var up := -1
	for id in ids:
		if _ups.has(id):
			kind = "ladder" if _ups[id] else "climb"
			up = id
			continue
		if raid and _walls.has(id):
			kind = "smash"
			up = _walls[id]
		out.append([_star.get_point_position(id), kind, up])
		kind = "walk"
	return out


## Somebody tried twice and did not get up here: better somewhere else.
func avoid(up: int) -> void:
	if _star.has_point(up):
		_star.set_point_weight_scale(up, 40.0)
		_shunned[up] = 10.0


func _clear(at: Vector3) -> bool:
	_body.transform.origin = at + Vector3.UP * 1.1
	_body.collision_mask = Fighter.WORLD | Fighter.FENCE | Fighter.PROPS
	var free := _space.intersect_shape(_body, 1).is_empty()
	_body.collision_mask = Fighter.WORLD | Fighter.FENCE
	return free


## Where to stand for a jump up from here: a step back from the edge if there is room, so that the head stays clear of it.
func run_up(low: Vector3, high: Vector3) -> Vector3:
	var back := low - (high - low).slide(Vector3.UP).normalized() * CELL
	for id in _floors.get(_column(back), []):
		if absf(_star.get_point_position(id).y - low.y) < STEP:
			return back
	return low


func size() -> int:
	return _star.get_point_count()
