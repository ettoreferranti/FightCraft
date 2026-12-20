class_name Rig
extends Node3D
## The visible knight: built from simple shapes and posed by code.

var team := Color.RED
var loadout := {}
var st := {}
var _body: Node3D
var _head: Node3D
var _arm_r: Node3D
var _arm_l: Node3D
var _leg_r: Node3D
var _leg_l: Node3D
var _grip: Node3D
var _flash := 0.0
var _flash_mat: StandardMaterial3D
var _meshes: Array = []
var _walk := 0.0


func setup(l: Dictionary, color: Color) -> void:
	for c in get_children():
		c.free()
	_meshes.clear()
	loadout = l
	team = color
	st = Gear.stats(l)
	var tier: int = l.armor
	var cloth := Gear.mat(color)
	var armor := Gear.mat(Gear.part(l, "armor").col, 0.85 if tier >= 2 else 0.0)
	var skin := Gear.mat(Color("d9a37c"))
	var dark := Gear.mat(Color("352a24"))
	var bulk := 1.0 + tier * 0.06
	_body = _pivot(self, Vector3(0, 0.85, 0))
	Gear.add(_body, Gear.box(0.46 * bulk, 0.58, 0.28 * bulk), Vector3(0, 0.3, 0), armor)
	Gear.add(_body, Gear.box(0.3, 0.62, 0.3 * bulk + 0.02), Vector3(0, 0.22, 0), cloth) # tabard
	Gear.add(_body, Gear.box(0.48 * bulk, 0.09, 0.3 * bulk + 0.03), Vector3(0, 0.03, 0), dark)
	Gear.add(_body, Gear.box(0.4, 0.75, 0.04), Vector3(0, 0.12, 0.2 * bulk), cloth, Vector3(8, 0, 0)) # cape
	_head = _pivot(_body, Vector3(0, 0.6, 0))
	Gear.add(_head, Gear.ball(0.17), Vector3(0, 0.17, 0), skin)
	for x in [-0.06, 0.06]:
		Gear.add(_head, Gear.ball(0.025), Vector3(x, 0.19, -0.155), dark)
	if tier == 0:
		Gear.add(_head, Gear.cyl(0.0, 0.19, 0.3), Vector3(0, 0.36, 0.03), cloth, Vector3(-12, 0, 0))
	elif tier == 1:
		Gear.add(_head, Gear.cyl(0.12, 0.19, 0.16), Vector3(0, 0.3, 0), armor)
	else:
		Gear.add(_head, Gear.cyl(0.08 if tier == 2 else 0.17, 0.2, 0.2), Vector3(0, 0.32, 0), armor)
		Gear.add(_head, Gear.box(0.04, 0.2, 0.04), Vector3(0, 0.2, -0.18), armor)
	if tier == 3:
		Gear.add(_head, Gear.cyl(0.2, 0.2, 0.16), Vector3(0, 0.07, 0), armor)
		Gear.add(_head, Gear.box(0.05, 0.22, 0.34), Vector3(0, 0.48, 0.04), cloth) # plume
	_arm_r = _limb(_body, Vector3(0.31 * bulk, 0.52, 0), armor, skin, 0.56, tier)
	_arm_l = _limb(_body, Vector3(-0.31 * bulk, 0.52, 0), armor, skin, 0.56, tier)
	_leg_r = _limb(self, Vector3(0.13, 0.85, 0), armor, dark, 0.8, 0)
	_leg_l = _limb(self, Vector3(-0.13, 0.85, 0), armor, dark, 0.8, 0)
	_grip = _pivot(_arm_r, Vector3(0, -0.56, 0))
	_grip.add_child(Gear.build_weapon(l))
	var shield := Gear.build_shield(l, color)
	shield.position = Vector3(0, -0.45, -0.12)
	shield.rotation_degrees.x = -80
	_arm_l.add_child(shield)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_meshes = find_children("*", "MeshInstance3D", true, false)


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _limb(parent: Node3D, pos: Vector3, upper: Material, lower: Material, length: float, pad: int) -> Node3D:
	var n := _pivot(parent, pos)
	Gear.add(n, Gear.box(0.14, length * 0.55, 0.15), Vector3(0, -length * 0.25, 0), upper)
	Gear.add(n, Gear.box(0.12, length * 0.5, 0.13), Vector3(0, -length * 0.72, 0), lower)
	if pad >= 2:
		Gear.add(n, Gear.ball(0.13), Vector3(0, 0.02, 0), upper)
	return n


func flash(col: Color) -> void:
	_flash = 1.0
	_flash_mat.albedo_color = col
	for m in _meshes:
		m.material_overlay = _flash_mat


## weapon_angle is in body space: 90 = straight up... 0 = forward, negative = down.
func _aim_weapon(arm_deg: float, weapon_angle: float) -> void:
	_arm_r.rotation_degrees.x = arm_deg
	_grip.rotation_degrees.x = weapon_angle - 90.0 - arm_deg


func pose(state: int, t: float, heavy: bool, speed: float, grounded: bool, pitch: float, dt: float) -> void:
	if _flash > 0.0:
		_flash -= dt * 6.0
		_flash_mat.albedo_color.a = maxf(_flash, 0.0) * 0.7
		if _flash <= 0.0:
			for m in _meshes:
				m.material_overlay = null
	_walk += speed * dt * 2.3
	var swing := sin(_walk) * clampf(speed / 5.0, 0.0, 1.0)
	position = Vector3(0, absf(cos(_walk)) * 0.04 * clampf(speed / 5.0, 0.0, 1.0), 0)
	rotation = Vector3.ZERO
	_body.rotation = Vector3(-0.1 * clampf(speed / 6.0, 0, 1), 0, 0)
	_leg_r.rotation_degrees = Vector3(swing * 42, 0, 0)
	_leg_l.rotation_degrees = Vector3(-swing * 42, 0, 0)
	_arm_l.rotation_degrees = Vector3(30 - swing * 18, 0, -8)
	_arm_r.rotation_degrees = Vector3(0, 0, 8)
	_aim_weapon(38 + swing * 12, 55)
	if loadout.head >= 6:
		_aim_weapon(50, 60)
	if not grounded:
		_leg_r.rotation_degrees.x = 35
		_leg_l.rotation_degrees.x = -20
	match state:
		Fighter.ATTACK:
			_pose_attack(t, heavy, pitch)
		Fighter.BLOCK:
			_body.rotation_degrees.y = 18 if loadout.offhand > 0 else -10
			if loadout.offhand > 0:
				_arm_l.rotation_degrees = Vector3(82, -20, 12)
			else:
				_arm_r.rotation_degrees.z = -35
				_aim_weapon(78, 75)
				_grip.rotation_degrees.z = 50
		Fighter.DODGE:
			_body.rotation_degrees.x = -50
			position.y = -0.35
			_leg_r.rotation_degrees.x = 70
			_leg_l.rotation_degrees.x = -50
		Fighter.STUN:
			_body.rotation_degrees = Vector3(22, sin(t * 18) * 8, 0)
			_arm_l.rotation_degrees.x = -25
			_aim_weapon(-15, 0)
		Fighter.CLIMB:
			_arm_l.rotation_degrees.x = 165 - t * 180
			_aim_weapon(165 - t * 180, 120)
			_leg_r.rotation_degrees.x = 60
		Fighter.DEAD:
			var f := ease(clampf(t * 2.2, 0, 1), 2.0)
			rotation_degrees.x = 88 * f
			position.y = 0.15 * f
			_arm_l.rotation_degrees.z = -60 * f
	if state != Fighter.BLOCK:
		_grip.rotation_degrees.z = 0


func _pose_attack(t: float, heavy: bool, pitch: float) -> void:
	var k := Fighter.heavy_time(st, heavy)
	var wind: float = st.windup * k
	var act: float = st.active * k
	var rec: float = st.recover * k
	var a := ease(clampf(t / wind, 0, 1), 0.5) # 0..1 raising
	var b := clampf((t - wind) / act, 0, 1) # 0..1 striking
	var c := smoothstep(0.35, 1.0, clampf((t - wind - act) / rec, 0, 1)) # 0..1 returning
	if st.ranged > 0.0:
		var aim := 90.0 + rad_to_deg(pitch)
		_body.rotation_degrees.y = 0
		_aim_weapon(lerpf(50, aim, a * (1 - c)), lerpf(60, 90 + rad_to_deg(pitch), a * (1 - c)))
		_arm_l.rotation_degrees = Vector3(aim - 10, 0, lerpf(10, 45, a) * (1 - b))
	elif loadout.head == 5 and not heavy: # thrust
		var reach := lerpf(lerpf(0.0, -0.35, a), 0.75, b) * (1 - c)
		_body.rotation_degrees.y = lerpf(lerpf(0, -35, a), 25, b) * (1 - c)
		_arm_r.position.z = -reach * 0.4
		_aim_weapon(lerpf(lerpf(38, 20, a), 85, b), lerpf(lerpf(55, 4, a), 0, b))
		if c > 0.95:
			_arm_r.position.z = 0
	elif heavy: # overhead
		_body.rotation_degrees.x = lerpf(lerpf(0, 14, a), -32, b) * (1 - c)
		_aim_weapon(lerpf(lerpf(lerpf(38, 175, a), 35, b), 38, c), lerpf(lerpf(lerpf(55, 150, a), -35, b), 55, c))
		_arm_l.rotation_degrees.x = lerpf(lerpf(30, 150, a), 30, b)
	else: # sideways slash
		_body.rotation_degrees.y = lerpf(lerpf(0, -75, a), 70, b) * (1 - c)
		_aim_weapon(lerpf(lerpf(38, 85, a), 38, c), lerpf(lerpf(55, 12, a), 55, c))
