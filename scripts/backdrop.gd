class_name Backdrop
extends Node3D
## The moving picture behind the menus: a slow flight around a real arena.

const ROUND := 110.0 # seconds for one lap
static var _angle := randf() * TAU # carries on where it was between menus
var _arena: Arena
var _cam := Camera3D.new()
var _look := ""
var _wait := -1.0 # somebody is still choosing the weather


func _ready() -> void:
	_cam.fov = 60
	add_child(_cam)
	_move(0.0)
	_cam.make_current()
	_build(Game.fixed_look if Game.fixed_look else ["sun", "sunrise", "snow", "garden"].pick_random())


func _build(look: String) -> void:
	_look = look
	if _arena:
		_arena.free()
	_arena = Arena.new()
	_arena.seed_no = Game.fixed_seed if Game.fixed_seed >= 0 else randi_range(1, 999999)
	_arena.look = look
	add_child(_arena)


## Shows the weather that was just chosen in the lobby.
func show_look(look: String) -> void:
	_wait = 0.45 if look and look != _look else -1.0


func _move(dt: float) -> void:
	_angle += dt * TAU / ROUND
	var far := 15.5 + sin(_angle * 1.7) * 1.5
	var high := 6.6 + sin(_angle * 2.3) * 1.6
	_cam.look_at_from_position(Vector3(sin(_angle) * far, high, cos(_angle) * far), Vector3(sin(_angle + 2.4) * 3.0, 1.8, cos(_angle + 2.4) * 3.0))


func _process(dt: float) -> void:
	_move(dt)
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0 and Game.fixed_look:
			_build(Game.fixed_look)
