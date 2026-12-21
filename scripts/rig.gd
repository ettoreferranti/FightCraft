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
var _flash_col := Color.WHITE
var _blood := 0.0
# drawn over the whole body: patches of blood, and the flash of a hit
var _skin := ShaderMaterial.new()
static var _skin_shader: Shader
const SKIN := """
shader_type spatial;
render_mode depth_draw_never;
uniform float blood = 0.0;
uniform vec4 flash : source_color = vec4(0.0);
varying vec3 at;
float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	at = VERTEX;
}
void fragment() {
	float n = noise(at * vec3(9.0, 6.0, 9.0) + 40.0) * 0.7 + noise(at * 24.0 + 70.0) * 0.3;
	float edge = mix(0.74, 0.55, blood);
	float wet = blood > 0.01 ? smoothstep(edge, edge + 0.04, n) : 0.0;
	ALBEDO = mix(vec3(0.2, 0.005, 0.004), flash.rgb, flash.a);
	EMISSION = flash.rgb * flash.a;
	ROUGHNESS = 0.3;
	ALPHA = max(wet * 0.93, flash.a);
}
"""
var _meshes: Array = []
var _walk := 0.0
var _hold := 0.0
var _crouch := 0.0
# a blow pushes these like a spring: [pitch, twist, roll]
var _jolt := Vector3.ZERO
var _jolt_v := Vector3.ZERO
var _whip := Vector3.ZERO # the head follows a moment later
var _joints: Array = []
var _smooth: Array = []
var _lean := Vector3.ZERO
var _last_at := Vector3.ZERO
# chain: points[0] is fixed to the handle, the last one is the weapon head
var _points: Array = []
var _before: Array = []
var _links: Array = []
var _chain_head: Node3D
var _chain_time := 0.0
var _trail: MeshInstance3D
# side weapon: one weapon is in the hand, the other hangs on the back
var _main_l := {}
var _side_l := {}
var _main_w: Node3D
var _side_w: Node3D
var _main_chain: Node3D
var holding_side := false
var _trail_pts: Array = []


func setup(l: Dictionary, color: Color) -> void:
	for c in get_children():
		c.free()
	_points.clear()
	_links.clear()
	_trail_pts.clear()
	_smooth.clear()
	_chain_head = null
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
	var weapon := Gear.build_weapon(l)
	_grip.add_child(weapon)
	_main_l = l
	_main_w = weapon
	_side_l = Gear.side_loadout(l)
	_side_w = null
	holding_side = false
	if not _side_l.is_empty():
		_side_w = Gear.build_weapon(_side_l)
		_body.add_child(_side_w)
		_on_back(_side_w)
	_joints = [_body, _arm_r, _arm_l, _leg_r, _leg_l, _grip]
	if st.chain:
		for i in Gear.CHAIN_LINKS:
			_links.append(weapon.get_node("Link%d" % i))
		_chain_head = weapon.get_node("Head")
	_main_chain = _chain_head
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	_trail.top_level = true
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = tm
	add_child(_trail)
	var shield := Gear.build_shield(l, color)
	shield.position = Vector3(0, -0.45, -0.12)
	shield.rotation_degrees.x = -80
	_arm_l.add_child(shield)
	if not _skin_shader:
		_skin_shader = Shader.new()
		_skin_shader.code = SKIN
	_skin.shader = _skin_shader
	_find_meshes()


func _on_back(w: Node3D) -> void:
	w.position = Vector3(0.05, 0.3, 0.2)
	w.rotation_degrees = Vector3(0, 0, -40)


## Puts the side weapon (or the main one again) in the hand.
func equip(side: bool) -> void:
	if not _side_w or side == holding_side:
		return
	holding_side = side
	var out := _side_w if side else _main_w
	var away := _main_w if side else _side_w
	away.reparent(_body, false)
	_on_back(away)
	away.visible = not (away == _main_w and _main_chain) # a loose chain would flap around
	out.reparent(_grip, false)
	out.transform = Transform3D.IDENTITY
	out.visible = true
	loadout = _side_l if side else _main_l
	st = Gear.side_stats(_main_l) if side else Gear.stats(_main_l)
	_chain_head = null if side else _main_chain
	_points.clear()
	_trail_pts.clear()


## Christmas outfits: "hat" for players, "santa" and "elf" for computer fighters.
func dress_up(costume: String) -> void:
	var red := Gear.mat(Color("c4161c"))
	var white := Gear.mat(Color("fbfbff"))
	var cloth := Gear.mat(Color("1f7a3a")) if costume == "elf" else red
	if costume in ["santa", "elf"]:
		for c in _head.get_children() + _body.get_children():
			if c is MeshInstance3D:
				c.visible = false
		Gear.add(_head, Gear.ball(0.18), Vector3(0, 0.17, 0), Gear.mat(Color("e8b08c")))
		for x in [-1.0, 1.0]:
			Gear.add(_head, Gear.ball(0.027), Vector3(x * 0.06, 0.2, -0.165), Gear.mat(Color.BLACK))
			if costume == "elf":
				Gear.add(_head, Gear.cyl(0.0, 0.06, 0.22, 6), Vector3(x * 0.25, 0.2, 0), Gear.mat(Color("e8b08c")), Vector3(0, 0, -x * 80))
		Gear.add(_head, Gear.ball(0.04), Vector3(0, 0.14, -0.18), Gear.mat(Color("e07a62")))
		var belly := Gear.add(_body, Gear.ball(0.4 if costume == "santa" else 0.28), Vector3(0, 0.22, -0.02), cloth)
		belly.scale = Vector3(0.95, 1.0, 0.85)
		Gear.add(_body, Gear.box(0.56, 0.36, 0.32), Vector3(0, 0.42, 0), cloth)
		Gear.add(_body, Gear.cyl(0.41, 0.41, 0.1, 18) if costume == "santa" else Gear.cyl(0.29, 0.29, 0.07, 18), Vector3(0, 0.12, -0.02), Gear.mat(Color("191616")))
		Gear.add(_body, Gear.box(0.16, 0.13, 0.04), Vector3(0, 0.12, -0.42 if costume == "santa" else -0.3), Gear.mat(Color("f2c84b"), 1.0))
		for limb in [_arm_r, _arm_l, _leg_r, _leg_l]:
			Gear.add(limb, Gear.box(0.17, 0.4, 0.18), Vector3(0, -0.2, 0), cloth)
			Gear.add(limb, Gear.box(0.19, 0.08, 0.2), Vector3(0, -0.42, 0), white)
	if costume == "santa":
		var beard := Gear.add(_head, Gear.ball(0.17), Vector3(0, 0.02, -0.12), white)
		beard.scale = Vector3(1.0, 1.25, 0.6)
		Gear.add(_head, Gear.box(0.2, 0.04, 0.06), Vector3(0, 0.1, -0.18), white)
		_candy_cane()
	var up := 0.3 if costume in ["santa", "elf"] else 0.33
	Gear.add(_head, Gear.cyl(0.215, 0.215, 0.08, 16), Vector3(0, up - 0.02, 0), white)
	Gear.add(_head, Gear.cyl(0.07, 0.205, 0.26, 14), Vector3(0, up + 0.13, 0.02), cloth, Vector3(8, 0, 0))
	Gear.add(_head, Gear.cyl(0.02, 0.075, 0.24, 10), Vector3(0.07, up + 0.28, 0.08), cloth, Vector3(30, 0, -50))
	Gear.add(_head, Gear.ball(0.06), Vector3(0.17, up + 0.31, 0.14), white)
	scale = Vector3.ONE * {"santa": 1.12, "elf": 0.85}.get(costume, 1.0)
	_find_meshes()


func _candy_cane() -> void:
	if st.chain or st.ranged > 0.0:
		return
	for c in _main_w.get_children():
		c.visible = false
	var cols := [Gear.mat(Color("d3141c")), Gear.mat(Color("ffffff"))]
	var length: float = st.tip - 0.15
	var n := 9
	for i in n:
		Gear.add(_grip, Gear.cyl(0.055, 0.055, (length + 0.25) / n, 10), Vector3(0, -0.25 + (i + 0.5) * (length + 0.25) / n, 0), cols[i % 2])
	for i in 7: # the hook, towards the striking side
		var a := (i + 0.5) / 7.0 * PI
		Gear.add(_grip, Gear.cyl(0.055, 0.055, 0.12, 10), Vector3(0, length + sin(a) * 0.2, -0.2 + cos(a) * 0.2), cols[(n + i) % 2], Vector3(-rad_to_deg(a), 0, 0))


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


func _find_meshes() -> void:
	_meshes = find_children("*", "MeshInstance3D", true, false)
	_meshes.erase(_trail)
	_cover()


func _cover() -> void:
	for m in _meshes:
		m.material_overlay = _skin if _flash > 0.0 or _blood > 0.0 else null


func flash(col: Color) -> void:
	_flash = 1.0
	_flash_col = col
	_cover()


## How much blood covers the body, 0 to 1.
func bloody(amount: float) -> void:
	if absf(amount - _blood) < 0.005:
		return
	_blood = amount
	_skin.set_shader_parameter("blood", amount)
	_cover()


## weapon_angle is in body space: 90 = straight up... 0 = forward, negative = down.
func _aim_weapon(arm_deg: float, weapon_angle: float) -> void:
	_arm_r.rotation_degrees.x = arm_deg
	_grip.rotation_degrees.x = weapon_angle - 90.0 - arm_deg


func strides() -> int:
	return int(_walk / PI)


## Recoil away from a blow. `away` is in the fighter's own space.
func jolt(away: Vector3, side: float, strength: float) -> void:
	_jolt_v += Vector3(away.z, side * 0.6, -away.x) * strength * 9.0


func _spring(dt: float) -> void:
	var left := minf(dt, 0.05)
	while left > 0.0: # small steps, so it behaves the same on every screen
		var h := minf(left, 0.008)
		_jolt_v += (-_jolt * 190.0 - _jolt_v * 15.0) * h
		_jolt += _jolt_v * h
		left -= h
	_whip = _whip.lerp(_jolt, 1.0 - exp(-dt * 14.0))


func hold(time: float) -> void:
	_hold = time


func pose(state: int, t: float, heavy: bool, speed: float, grounded: bool, pitch: float, dt: float, dir := 0, slide := false, sneak := false) -> void:
	_hold -= dt
	_spring(dt)
	if _hold <= 0.0:
		for i in _smooth.size(): # targets are set from scratch, then eased towards
			_joints[i].quaternion = _smooth[i]
		_set_pose(state, t, heavy, speed, grounded, pitch, dt, dir, slide)
		_crouch = lerpf(_crouch, 1.0 if sneak else 0.0, 1.0 - exp(-dt * 14.0))
		if sneak:
			_body.rotation_degrees.x -= 38
			_head.rotation_degrees.x = 30
			_leg_r.rotation_degrees.x = 48 + _leg_r.rotation_degrees.x * 0.6
			_leg_l.rotation_degrees.x = -42 + _leg_l.rotation_degrees.x * 0.6
		else:
			_head.rotation_degrees.x = 0
		position.y -= 0.28 * _crouch
		if state != Fighter.DEAD:
			_recoil()
		var quick := 45.0 if state == Fighter.ATTACK else 20.0
		var w := 1.0 - exp(-dt * quick)
		var eased := []
		for i in _joints.size():
			var goal: Quaternion = _joints[i].quaternion.normalized()
			eased.append(_smooth[i].slerp(goal, w).normalized() if _smooth else goal)
			_joints[i].quaternion = eased[i]
		_smooth = eased
		_sway(dt, state)
	_swing_chain(dt)
	_draw_trail(state, t, heavy)


func _recoil() -> void:
	_body.rotation += _jolt
	_head.rotation.x += (_jolt.x - _whip.x) * -1.2
	_head.rotation.z = (_jolt.z - _whip.z) * -1.2
	_arm_l.rotation.x -= _whip.x * 1.5
	_arm_l.rotation.z -= absf(_whip.x) * 1.2
	_arm_r.rotation.z += absf(_whip.x) * 0.8
	position.y -= minf(_jolt.length() * 0.18, 0.12) # knees give way


## Lean into acceleration and turns, so running has some weight.
func _sway(dt: float, state: int) -> void:
	if not is_inside_tree() or dt <= 0.0:
		return
	var v := (global_position - _last_at) / dt
	_last_at = global_position
	if v.length() > 15.0:
		v = Vector3.ZERO
	_lean = _lean.lerp(v, 1.0 - exp(-dt * 7.0))
	if state != Fighter.DEAD:
		var local := global_basis.inverse() * _lean
		rotation.x += clampf(local.z * 0.022, -0.2, 0.2)
		rotation.z += clampf(-local.x * 0.03, -0.22, 0.22)


# --- chain ------------------------------------------------------------------------

func _chain_anchor() -> Vector3:
	return _grip.global_transform * Vector3(0, Gear.part(loadout, "handle").len + 0.02, 0)


func ball_position() -> Vector3:
	return _points[-1] if _points else global_position


func bounce_ball() -> void:
	if _points:
		var v: Vector3 = _points[-1] - _before[-1]
		_before[-1] = _points[-1] + v * 0.45


## Loose links (Verlet integration): every point keeps its own momentum and the
## links only stop them from drifting apart.
func _swing_chain(dt: float) -> void:
	if not _chain_head or not is_inside_tree():
		return
	var n := Gear.CHAIN_LINKS
	var seg := Gear.CHAIN_LENGTH / n
	var anchor := _chain_anchor()
	if _points.is_empty() or _points[0].distance_to(anchor) > 3.0:
		_points.clear()
		for i in n + 1:
			_points.append(anchor + Vector3.DOWN * seg * i)
		_before = _points.duplicate()
	const STEP := 1.0 / 240.0
	_chain_time = minf(_chain_time + dt, 0.1)
	var steps := int(_chain_time / STEP)
	_chain_time -= steps * STEP
	var start: Vector3 = _points[0]
	var chest := global_position + Vector3.UP * 1.1
	for s in steps:
		_points[0] = start.lerp(anchor, float(s + 1) / steps)
		for i in range(1, n + 1):
			var p: Vector3 = _points[i]
			var v: Vector3 = (p - _before[i]) * 0.9975
			v = v.limit_length(26.0 * STEP)
			_before[i] = p
			_points[i] = p + v + Vector3.DOWN * 16.0 * STEP * STEP
		for pass_no in 8:
			for i in n:
				var d: Vector3 = _points[i + 1] - _points[i]
				var off := d * (1.0 - seg / maxf(d.length(), 0.0001))
				# the head is heavy: it drags the links, not the other way round
				var share := 1.0 if i == 0 else (0.15 if i == n - 1 else 0.5)
				_points[i + 1] -= off * share
				if i > 0:
					_points[i] += off * (1.0 - share)
		# keep the head out of the ground and out of your own body
		var ball: Vector3 = _points[n]
		ball.y = maxf(ball.y, global_position.y + 0.14)
		var out := Vector3(ball.x - chest.x, 0, ball.z - chest.z)
		if out.length() < 0.38 and ball.y < chest.y + 0.8:
			ball += out.normalized() * (0.38 - out.length())
		_points[n] = ball
	if steps == 0:
		return
	for i in n:
		_along(_links[i], (_points[i] + _points[i + 1]) * 0.5, _points[i + 1] - _points[i])
	_along(_chain_head, _points[n], _points[n] - _points[n - 1])


func _along(node: Node3D, at: Vector3, up: Vector3) -> void:
	up = up.normalized() if up.length() > 0.0001 else Vector3.DOWN
	var side := up.cross(_grip.global_basis.z.normalized())
	if side.length() < 0.05:
		side = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	side = side.normalized()
	node.global_transform = Transform3D(Basis(side, up, side.cross(up)), at)


# --- blade trail -----------------------------------------------------------------------

func _draw_trail(state: int, t: float, heavy: bool) -> void:
	if not is_inside_tree():
		return
	var mesh: ImmediateMesh = _trail.mesh
	mesh.clear_surfaces()
	_trail.global_transform = Transform3D.IDENTITY
	var k := Fighter.heavy_time(st, heavy)
	if state == Fighter.ATTACK and st.ranged <= 0.0 and t > st.windup * k * 0.85 and t < (st.windup + st.active) * k + 0.08:
		if st.chain:
			_trail_pts.append([_points[-2], _points[-1]])
		else:
			_trail_pts.append([_grip.global_transform * Vector3(0, st.tip * 0.45, 0), _grip.global_transform * Vector3(0, st.tip, 0)])
	elif _trail_pts:
		_trail_pts.pop_front()
	while _trail_pts.size() > 12:
		_trail_pts.pop_front()
	if _trail_pts.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_pts.size():
		var a := float(i) / _trail_pts.size()
		mesh.surface_set_color(Color(1, 1, 1, 0.0))
		mesh.surface_add_vertex(_trail_pts[i][0])
		mesh.surface_set_color(Color(1, 0.96, 0.85, a * 0.55))
		mesh.surface_add_vertex(_trail_pts[i][1])
	mesh.surface_end()


func _set_pose(state: int, t: float, heavy: bool, speed: float, grounded: bool, pitch: float, dt: float, dir: int, slide: bool) -> void:
	if _flash > 0.0:
		_flash -= dt * 6.0
		_skin.set_shader_parameter("flash", Color(_flash_col, maxf(_flash, 0.0) * 0.7))
		if _flash <= 0.0:
			_cover()
	_walk += speed * dt * 2.3
	var swing := sin(_walk) * clampf(speed / 5.0, 0.0, 1.0)
	position = Vector3(0, absf(cos(_walk)) * 0.04 * clampf(speed / 5.0, 0.0, 1.0), 0)
	rotation = Vector3.ZERO
	_body.rotation = Vector3(-0.1 * clampf(speed / 6.0, 0, 1) - 0.25 * clampf((speed - 6.0) / 2.5, 0, 1), 0, 0)
	_leg_r.rotation_degrees = Vector3(swing * 42, 0, 0)
	_leg_l.rotation_degrees = Vector3(-swing * 42, 0, 0)
	_arm_l.rotation_degrees = Vector3(30 - swing * 18, 0, -8)
	_arm_r.rotation_degrees = Vector3(0, 0, 8)
	_aim_weapon(38 + swing * 12, 55)
	if st.ranged > 0.0:
		_aim_weapon(50, 60)
	if not grounded:
		_leg_r.rotation_degrees.x = 35
		_leg_l.rotation_degrees.x = -20
	match state:
		Fighter.ATTACK:
			_pose_attack(t, heavy, pitch, dir, slide)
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
			# the recoil does most of it; only a long stun (broken guard) looks dizzy
			var dizzy := clampf((t - 0.3) * 4.0, 0.0, 1.0)
			_body.rotation_degrees = Vector3(6 + 12 * dizzy, sin(t * 9) * 10 * dizzy, sin(t * 7) * 6 * dizzy)
			_arm_l.rotation_degrees.x = lerpf(20, -20, dizzy)
			_aim_weapon(lerpf(30, -10, dizzy), lerpf(40, 5, dizzy))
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
	if Gear.part(loadout, "head").has("two_hands") and loadout.offhand == 0 and not st.chain and state in [Fighter.IDLE, Fighter.ATTACK]:
		_arm_r.rotation_degrees.z = -22 # both hands on the grip
		_arm_l.rotation_degrees = Vector3(_arm_r.rotation_degrees.x - 6, 0, 34)


func _pose_attack(t: float, heavy: bool, pitch: float, dir: int, slide: bool) -> void:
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
		return
	_arm_r.position.z = 0.0
	var big := 1.25 if heavy else 1.0
	match dir:
		Fighter.THRUST:
			var reach := lerpf(lerpf(0.0, -0.35, a), 0.75, b) * (1 - c)
			_body.rotation_degrees.y = lerpf(lerpf(0, -40, a), 30, b) * big * (1 - c)
			_body.rotation_degrees.x = -18 * b * (1 - c)
			_arm_r.position.z = -reach * 0.4
			_aim_weapon(lerpf(lerpf(38, 20, a), 88, b), lerpf(lerpf(55, 4, a), 0, b))
		Fighter.CHOP:
			_body.rotation_degrees.x = lerpf(lerpf(0, 16, a), -30 * big, b) * (1 - c)
			_aim_weapon(lerpf(lerpf(lerpf(38, 175, a), 35, b), 38, c), lerpf(lerpf(lerpf(55, 150, a), -35, b), 55, c))
			_arm_l.rotation_degrees.x = lerpf(lerpf(30, 150 if heavy else 60, a), 30, b)
		Fighter.RISE:
			_body.rotation_degrees.x = lerpf(lerpf(0, -30, a), 18, b) * (1 - c)
			_body.rotation_degrees.y = lerpf(lerpf(0, -40, a), 20, b) * (1 - c)
			_aim_weapon(lerpf(lerpf(lerpf(38, -35, a), 150, b), 38, c), lerpf(lerpf(lerpf(55, -75, a), 100, b), 55, c))
		_: # sideways, with a slight diagonal so it does not look like a door hinge
			var side := 1.0 if dir == Fighter.FROM_RIGHT else -1.0
			_body.rotation_degrees.y = side * lerpf(lerpf(0, -80, a), 75, b) * big * (1 - c)
			_body.rotation_degrees.z = side * lerpf(lerpf(0, 12, a), -10, b) * (1 - c)
			_aim_weapon(lerpf(lerpf(38, 92, a), 38, c), lerpf(lerpf(55, lerpf(28, -8, b), a), 55, c))
	if slide and c < 0.9: # low lunge out of the dodge
		position.y = -0.3 * (1 - c)
		_leg_r.rotation_degrees.x = 65 * (1 - c)
		_leg_l.rotation_degrees.x = -55 * (1 - c)
