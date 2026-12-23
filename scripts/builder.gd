class_name Builder
extends Node3D
## One player's hammer: choose a piece, see where it would stand, put it there.
## Lives in their view; the host has the last word, see Castle.ask.

var view: PlayerView
var castle: Castle
var chosen := 0 # 0: the weapon, else Castle.ORDER[chosen - 1]
var turned := 0
var at := Vector3.ZERO
var rot := 0
var aimed := -1 # the piece looked at, to mend or take away
var why := "" # it cannot stand there
var _ghost: MeshInstance3D
var _ghost_kind := ""
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func active() -> bool:
	return castle.building and castle._begun_here() and not castle.lost and view.fighter.state != Fighter.DEAD and view.fighter.manning < 0


func kind() -> String:
	return Castle.ORDER[chosen - 1] if chosen > 0 else ""


func step(by: int) -> void:
	chosen = posmod(chosen + by, Castle.ORDER.size() + 1)
	turned = 0
	Sfx.play("tick", -10.0)


## Takes its buttons out of what the fighter gets to see.
func steer(held: int, fresh: int, wheel: int) -> int:
	if not active():
		_show("")
		return held
	if fresh & (1 << Dev.SWITCH):
		step(1)
	elif wheel:
		step(wheel)
	held &= ~(1 << Dev.SWITCH)
	if chosen == 0:
		_show("")
		return held
	_look()
	var id := view.fighter.id
	if fresh & (1 << Dev.HEAVY):
		turned += 1
	if fresh & (1 << Dev.LIGHT):
		if kind() == "mend":
			if aimed >= 0:
				Game.castle_ask.rpc_id(1, id, "mend", [aimed])
		elif why == "":
			Game.castle_ask.rpc_id(1, id, "build", [kind(), at, rot])
		else:
			Sfx.play("thud", -12.0)
	if fresh & (1 << Dev.BLOCK) and aimed >= 0:
		Game.castle_ask.rpc_id(1, id, "remove", [aimed])
	return held & ~(1 << Dev.LIGHT | 1 << Dev.HEAVY | 1 << Dev.BLOCK | 1 << Dev.SHOVE)


func _look() -> void:
	var f := view.fighter
	var eyes := f.global_position + Vector3.UP * PlayerView.PIVOT_UP
	var way := -Basis.from_euler(Vector3(view.pitch, view.yaw, 0)).z
	aimed = castle.looked_at(eyes, way)
	if kind() == "mend":
		if aimed < 0:
			_show("")
			return
		var b: Dictionary = castle.arena.blocks[aimed]
		_show(b.piece)
		_ghost.global_transform = Castle.frame_of(b.at, b.rot).scaled_local(Vector3.ONE * 1.04)
		_mat.albedo_color = Color(1.0, 0.8, 0.3, 0.4) if b.hp < b.max else Color(1, 1, 1, 0.15)
		return
	var far := clampf(eyes.y / maxf(0.01, -way.y), 0.0, 60.0) * Vector2(way.x, way.z).length() if way.y < 0.0 else 60.0
	var flat := way.slide(Vector3.UP).normalized() * clampf(far, 2.6, 8.0)
	at = castle.settle(kind(), f.global_position + flat)
	rot = posmod(roundi(view.yaw / (PI / 2.0)) + turned, 4)
	why = castle.trouble(kind(), at, rot)
	_show(kind())
	_ghost.global_transform = Castle.frame_of(at + Vector3.UP * 0.01, rot)
	_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.45) if why == "" else Color(1.0, 0.3, 0.25, 0.4)


func _show(what: String) -> void:
	if what != _ghost_kind:
		_ghost_kind = what
		if _ghost:
			_ghost.queue_free()
			_ghost = null
		if what:
			_ghost = Castle.model(what, func(_m): return _mat)
			_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_ghost)
