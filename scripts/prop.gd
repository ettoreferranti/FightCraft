class_name Prop
extends RigidBody3D
## A crate or barrel. Hurts whoever it lands on. Powder barrels explode (see Match).

signal crushed(fighter: Fighter, prop: Prop, speed: float)

var arena: Arena
var powder := false
var gone := false # blown up
var shover := -1
var _shove_t := 0.0
var _was := Vector3.ZERO # velocity before the latest contact
var _now := Vector3.ZERO
var _net_pos := Vector3.ZERO
var _net_rot := Quaternion.IDENTITY


func setup(barrel: bool, wood: Material, dark: Material) -> void:
	mass = 40.0
	collision_layer = Fighter.PROPS
	collision_mask = Fighter.WORLD | Fighter.FIGHTERS | Fighter.PROPS
	contact_monitor = true
	max_contacts_reported = 6
	var cs := CollisionShape3D.new()
	if barrel:
		var c := CylinderShape3D.new()
		c.radius = 0.45
		c.height = 1.2
		cs.shape = c
		Gear.add(self, Gear.cyl(0.4, 0.4, 1.2, 16), Vector3.ZERO, wood)
		Gear.add(self, Gear.cyl(0.46, 0.46, 0.6, 16), Vector3.ZERO, wood)
		for y in [-0.4, 0.4]:
			Gear.add(self, Gear.cyl(0.47, 0.47, 0.08, 16), Vector3(0, y, 0), dark)
	else:
		var b := BoxShape3D.new()
		b.size = Vector3.ONE * 1.1
		cs.shape = b
		Gear.add(self, Gear.box(1.04, 1.04, 1.04), Vector3.ZERO, wood)
		for a in [-0.5, 0.5]:
			for c in [-0.5, 0.5]:
				Gear.add(self, Gear.box(1.1, 0.12, 0.12), Vector3(0, a, c), dark)
				Gear.add(self, Gear.box(0.12, 1.1, 0.12), Vector3(a, 0, c), dark)
				Gear.add(self, Gear.box(0.12, 0.12, 1.1), Vector3(a, c, 0), dark)
	add_child(cs)
	body_entered.connect(_on_body)


## Red, with a fuse on top.
func fill_with_powder() -> void:
	powder = true
	var red := Gear.mat(Color("b8281c"))
	for i in 2:
		get_child(i).material_override = red
	Gear.add(self, Gear.cyl(0.475, 0.475, 0.2, 16), Vector3.ZERO, Gear.mat(Color("e8c33a")))
	Gear.add(self, Gear.cyl(0.03, 0.03, 0.3, 6), Vector3(0.05, 0.7, 0), Gear.mat(Color("d9cba8")), Vector3(0, 0, -15))


## Runs everywhere. The place in the list stays, so that the others keep their numbers.
func vanish() -> void:
	gone = true
	visible = false
	collision_layer = 0
	collision_mask = 0
	freeze = true
	global_position.y = -60.0
	_net_pos = global_position


func _ready() -> void:
	physics_material_override = PhysicsMaterial.new()
	gravity_scale = Twists.gravity()
	_net_pos = position
	if not Game.is_host():
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


## Walking into it: moves it, and it cannot hurt whoever is pushing.
func push(by: int, impulse: Vector3) -> void:
	shover = by
	_shove_t = maxf(_shove_t, 0.6)
	apply_central_impulse(impulse)


func shove(by: int, impulse: Vector3) -> void:
	shover = by
	_shove_t = 3.0
	apply_central_impulse(impulse)


func _physics_process(dt: float) -> void:
	_was = _now
	_now = linear_velocity
	physics_material_override.friction = 0.04 if arena and not sleeping and arena.on_ice(global_position, 1.0) else 1.0
	_shove_t -= dt
	if _shove_t <= 0.0:
		shover = -1


func _on_body(body: Node) -> void:
	if not Game.is_host() or not body is Fighter or body.id == shover:
		return
	# Hurts only if somebody else sent it this way, or it fell from high up.
	var towards: Vector3 = (body.center() - global_position).normalized()
	var speed := maxf(_was.dot(towards), _now.dot(towards))
	var sent := shover != -1 and speed > 3.0
	var fell := minf(_was.y, _now.y) < -6.5 and speed > 5.0
	if sent or fell:
		crushed.emit(body, self, speed)
		_was = Vector3.ZERO
		_now = Vector3.ZERO


func receive(pos: Vector3, rot: Quaternion) -> void:
	if gone:
		return
	_net_pos = pos
	_net_rot = rot


func _process(dt: float) -> void:
	if not Game.is_host():
		var w := 1.0 - exp(-dt * 18.0)
		global_position = global_position.lerp(_net_pos, w)
		quaternion = quaternion.slerp(_net_rot.normalized(), w)
