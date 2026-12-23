class_name DragonBody
extends Node3D
## The dragon's looks: one smooth skin along a spine that bends, with wings, legs and a jaw.
## It faces -Z. Dragon says what it should look like (`goal`), it gets there by itself.

const NECK := 7
const TAIL := 12
const STEP := 0.5
const SIDES := 12
## neck: how steeply it starts, how much it bends on the way, to the side; tail: the same.
const STANDING := {"rise": 0.95, "curl": -0.24, "turn": 0.0, "droop": -0.22, "tcurl": 0.05, "tturn": 0.0,
	"tall": 1.45, "jaw": 0.05, "fold": 1.0, "tuck": 0.0, "roll": 0.0, "pitch": 0.0}

var goal := STANDING.duplicate()
var now := STANDING.duplicate()
var flap := 0.0 # how wide the wings beat
var beat := 5.0 # and how fast
var walk := 0.0 # metres per second
var quick := 8.0 # how fast it changes
var head := Node3D.new()
var claws := Vector3.ZERO # where somebody would hang
var tail_tip := Vector3.ZERO
var angry := false
var _jaw := Node3D.new()
var _fire: CPUParticles3D
var _glow := OmniLight3D.new()
var _skin := ArrayMesh.new()
var _hide: StandardMaterial3D
var _wings: Array = [] # [root, outer half]
var _legs: Array = [] # [hip, knee, front]
var _spikes: Array = []
var _fixed: Array = [] # what never changes about the skin
var _flash := 0.0
var _t := 0.0
var _stride := 0.0
var _eyes: StandardMaterial3D


func _init() -> void:
	_hide = StandardMaterial3D.new()
	_hide.vertex_color_use_as_albedo = true
	_hide.vertex_color_is_srgb = true
	_hide.roughness = 0.5
	_hide.metallic_specular = 0.6
	var scales := FastNoiseLite.new()
	scales.noise_type = FastNoiseLite.TYPE_CELLULAR
	scales.frequency = 0.07
	scales.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	for bumpy in [false, true]:
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		tex.noise = scales
		if bumpy:
			tex.as_normal_map = true
			tex.bump_strength = 6.0
			_hide.normal_enabled = true
			_hide.normal_texture = tex
		else:
			var ramp := Gradient.new()
			ramp.set_color(0, Color(0.5, 0.45, 0.45))
			ramp.set_color(1, Color.WHITE)
			ramp.set_offset(1, 0.35)
			tex.color_ramp = ramp
			_hide.albedo_texture = tex
	_hide.uv1_scale = Vector3(2, 1, 1)
	var skin := MeshInstance3D.new()
	skin.mesh = _skin
	add_child(skin)
	_build_head()
	for side in [1.0, -1.0]:
		_build_wing(side)
		for front in [true, false]:
			_build_leg(side, front)
	var bone := Gear.mat(Color("e6d3a8"))
	for i in 20:
		var big := 0.42 if i in range(5, 11) else 0.3
		_spikes.append(Gear.add(self, Gear.cyl(0.0, 0.1, big, 5), Vector3.ZERO, bone))


func _build_head() -> void:
	add_child(head)
	var red := Gear.mat(Color("a3211b"), 0.0, 0.5)
	var dark := Gear.mat(Color("5c1210"), 0.0, 0.6)
	var bone := Gear.mat(Color("e6d3a8"))
	_eyes = Looks.glow(Color("ffd21f"))
	Gear.add(head, Gear.ball(0.46), Vector3(0, 0.05, -0.05), red).scale = Vector3(0.95, 0.85, 1.15)
	Gear.add(head, Gear.ball(0.36), Vector3(0, 0.02, -0.62), red).scale = Vector3(0.85, 0.62, 1.7)
	Gear.add(head, Gear.ball(0.2), Vector3(0, 0.1, -1.08), red).scale = Vector3(1.2, 0.75, 0.9)
	for x in [-1.0, 1.0]:
		Gear.add(head, Gear.ball(0.05), Vector3(x * 0.11, 0.2, -1.17), dark)
		Gear.add(head, Gear.ball(0.1), Vector3(x * 0.3, 0.2, -0.36), _eyes).scale = Vector3(0.6, 0.8, 1.2)
		Gear.add(head, Gear.box(0.05, 0.05, 0.2), Vector3(x * 0.305, 0.2, -0.37), Gear.mat(Color.BLACK)).scale.x = 0.95 # slit
		Gear.add(head, Gear.box(0.16, 0.1, 0.5), Vector3(x * 0.27, 0.33, -0.34), dark, Vector3(14, x * -12, x * -18)) # brow
		Gear.add(head, Gear.cyl(0.03, 0.12, 0.62, 8), Vector3(x * 0.24, 0.45, 0.32), bone, Vector3(58, 0, x * -14))
		Gear.add(head, Gear.cyl(0.0, 0.045, 0.45, 8), Vector3(x * 0.33, 0.66, 0.78), bone, Vector3(80, 0, x * -8))
		Gear.add(head, Gear.cyl(0.0, 0.08, 0.4, 6), Vector3(x * 0.42, -0.02, 0.25), bone, Vector3(75, 0, x * -50))
		for i in 5: # upper teeth
			Gear.add(head, Gear.cyl(0.045, 0.0, 0.17 if i else 0.26, 5), Vector3(x * (0.17 + i * 0.022), -0.18, -1.08 + i * 0.17), bone)
	_jaw.position = Vector3(0, -0.14, -0.1)
	head.add_child(_jaw)
	Gear.add(_jaw, Gear.ball(0.3), Vector3(0, -0.08, -0.45), red).scale = Vector3(0.85, 0.42, 1.8)
	Gear.add(_jaw, Gear.ball(0.2), Vector3(0, 0.0, -0.42), Gear.mat(Color("d8566a"))).scale = Vector3(0.8, 0.35, 2.0) # tongue
	for x in [-1.0, 1.0]:
		for i in 4:
			Gear.add(_jaw, Gear.cyl(0.0, 0.04, 0.16, 5), Vector3(x * (0.13 + i * 0.022), 0.07, -0.9 + i * 0.18), bone)
		Gear.add(_jaw, Gear.cyl(0.0, 0.05, 0.22, 5), Vector3(x * 0.12, -0.2, -0.75), dark, Vector3(180, 0, 0))
	_fire = Looks.fire_breath()
	_fire.position = Vector3(0, -0.12, -1.0)
	head.add_child(_fire)
	_glow.light_color = Color("ff8a30")
	_glow.omni_range = 9.0
	_glow.position = Vector3(0, -0.2, -1.4)
	_glow.light_energy = 0.0
	head.add_child(_glow)


## Arm, then fingers with skin between them. The outer half folds in at the elbow.
func _build_wing(side: float) -> void:
	var root := Node3D.new()
	root.scale.x = side
	add_child(root)
	var skin := Gear.mat(Color("c8562c"), 0.0, 0.8)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.backlight_enabled = true # the sun shines through
	skin.backlight = Color(0.5, 0.16, 0.05)
	var bone := Gear.mat(Color("7d1a15"), 0.0, 0.5)
	_web(root, Vector3.ZERO, [Vector3(2.4, 0, -0.5), Vector3(2.4, 0, 2.3), Vector3(1.2, 0, 1.75), Vector3(0.0, 0, 2.1)], skin)
	_rod(root, Vector3.ZERO, Vector3(2.4, 0, -0.5), 0.15, bone)
	var outer := Node3D.new()
	outer.position = Vector3(2.4, 0, -0.5)
	root.add_child(outer)
	var tips := [Vector3(3.7, 0, 1.0), Vector3(2.9, 0, 2.6), Vector3(1.5, 0, 3.1), Vector3(0.0, 0, 2.8)]
	var edge := []
	for i in tips.size():
		edge.append(tips[i])
		if i < tips.size() - 1:
			edge.append((tips[i] + tips[i + 1]) * 0.5 * 0.82)
	_web(outer, Vector3.ZERO, edge, skin)
	for i in tips.size():
		_rod(outer, Vector3.ZERO, tips[i], 0.09 if i == 0 else 0.05, bone)
	Gear.add(outer, Gear.cyl(0.0, 0.07, 0.4, 6), Vector3(0, 0.05, -0.25), Gear.mat(Color("e6d3a8")), Vector3(-70, 0, 0))
	_wings.append([root, outer])


func _web(n: Node3D, from: Vector3, edge: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in edge.size() - 1:
		for p in [from, edge[i], edge[i + 1]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	Gear.add(n, st.commit(), Vector3.ZERO, m)


func _rod(n: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var rod := Gear.add(n, Gear.cyl(r * 0.35, r, a.distance_to(b), 8), (a + b) * 0.5, m)
	rod.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


func _build_leg(side: float, front: bool) -> void:
	var red := Gear.mat(Color("8f1d18"), 0.0, 0.5)
	var bone := Gear.mat(Color("2b2320"), 0.0, 0.4)
	var hip := Node3D.new()
	hip.position = Vector3(side * 0.72, 0, -1.1 if front else 1.15)
	add_child(hip)
	var thick := 0.8 if front else 1.0
	Gear.add(hip, Gear.ball(0.42 * thick), Vector3(side * 0.08, -0.28, 0), red).scale = Vector3(0.75, 1.4, 1.0)
	var knee := Node3D.new()
	knee.position = Vector3(side * 0.1, -0.72, 0)
	hip.add_child(knee)
	Gear.add(knee, Gear.cyl(0.21 * thick, 0.14, 0.8, 9), Vector3(0, -0.34, 0), red)
	Gear.add(knee, Gear.ball(0.21), Vector3(0, -0.66, -0.12), red).scale = Vector3(1.1, 0.5, 1.6)
	for i in 3:
		Gear.add(knee, Gear.cyl(0.0, 0.055, 0.26, 6), Vector3((i - 1) * 0.15, -0.7, -0.48), bone, Vector3(-100, (1 - i) * 14, 0))
	_legs.append([hip, knee, front, side])


func flash() -> void:
	_flash = 1.0


## 0: nothing, 0.5: it glows in the throat, 1: fire.
func breathe(how: float) -> void:
	_fire.emitting = how >= 1.0
	_glow.light_energy = lerpf(_glow.light_energy, how * (3.0 + sin(_t * 30.0) * 0.4), 0.3)


func pose(dt: float) -> void:
	_t += dt
	var w := 1.0 - exp(-dt * quick)
	for k in now:
		now[k] = lerpf(now[k], goal[k], w)
	_flash = maxf(0.0, _flash - dt * 5.0)
	_hide.emission_enabled = _flash > 0.0
	_hide.emission = Color(1.0, 0.25, 0.12) * _flash
	_eyes.albedo_color = Color("ff5a1f") if angry else Color("ffd21f")
	var wave := sin(_t * beat)
	var lift: float = now.tall + (-wave * 0.22 * flap)
	rotation = Vector3(now.pitch, 0, now.roll)
	# the spine, from the head to the tip of the tail
	var spots := []
	var breath := sin(_t * 1.7) * 0.02
	var at := Vector3(0, lift + 0.12, -1.4)
	var neck := []
	for i in NECK:
		var b := Basis.from_euler(Vector3(now.rise + now.curl * i + sin(_t * 1.3 - i * 0.5) * 0.03, now.turn * (i + 1), 0))
		at -= b.z * STEP
		neck.push_front([at, b, lerpf(0.66, 0.36, float(i + 1) / NECK)])
	head.position = neck[0][0]
	head.basis = Basis.from_euler(Vector3((now.rise + now.curl * NECK) * 0.5, now.turn * NECK, 0))
	_jaw.rotation.x = -now.jaw
	spots.append_array(neck)
	for z in [[-1.4, 0.82], [-0.8, 1.02], [0.0, 1.1 + breath], [0.8, 0.98], [1.4, 0.78]]:
		spots.append([Vector3(0, lift + 0.12 - absf(z[0]) * 0.05, z[0]), Basis.IDENTITY, z[1]])
	at = Vector3(0, lift + 0.04, 1.4)
	for i in TAIL:
		var b := Basis.from_euler(Vector3(-(now.droop + now.tcurl * i), now.tturn * (i + 1) + sin(_t * 1.6 - i * 0.45) * 0.035 * (i + 1), 0))
		at += b.z * STEP * (1.1 if i else 0.7)
		at.y = maxf(at.y, 0.12) if now.tuck < 0.5 else at.y
		spots.append([at, b, lerpf(0.62, 0.05, pow(float(i + 1) / TAIL, 0.8))])
	tail_tip = at
	_wrap(spots)
	for i in _spikes.size():
		var s: Array = spots[mini(i + 1, spots.size() - 2)]
		_spikes[i].position = s[0] + s[1].y * (s[2] + 0.1)
		_spikes[i].basis = s[1] * Basis(Vector3.RIGHT, 0.5) * Basis.from_scale(Vector3.ONE * clampf(s[2] * 1.4, 0.3, 1.2))
	for i in 2: # wings
		var root: Node3D = _wings[i][0]
		var side := 1.0 if i == 0 else -1.0
		root.position = Vector3(side * 0.55, lift + 0.72, -0.85)
		var up: float = lerpf(wave * 0.75 * flap + 0.12, 1.15, now.fold)
		root.basis = Basis.from_euler(Vector3(0, side * -0.5 * now.fold, side * up)) * Basis.from_scale(Vector3(side, 1, 1))
		_wings[i][1].rotation = Vector3(0, lerpf(0.0, -1.0, now.fold), lerpf(sin(_t * beat - 0.9) * 0.5 * flap, -2.35, now.fold))
	_stride += walk * dt * 2.2
	for i in _legs.size():
		var l: Array = _legs[i]
		var phase := _stride + (PI if (l[2] == (l[3] > 0.0)) else 0.0)
		var swing := sin(phase) * minf(walk * 0.16, 0.5)
		l[0].position.y = lift
		var splay: float = clampf((1.45 - now.tall) * 1.3, 0.0, 1.3) # lying down
		l[0].rotation = Vector3(lerpf(swing + (0.25 if l[2] else -0.35), -0.9 if l[2] else -1.2, now.tuck), 0, l[3] * splay)
		l[1].rotation.x = lerpf((-0.45 if l[2] else 0.5) + maxf(0.0, cos(phase)) * minf(walk * 0.2, 0.7), 1.5, now.tuck)
	claws = Vector3(0, lift - 1.2, -0.9)


## The skin: rings around the spine. Red above, cream below.
func _wrap(spots: Array) -> void:
	if _fixed.is_empty():
		var uv := PackedVector2Array()
		var cols := PackedColorArray()
		var tris := PackedInt32Array()
		for i in spots.size():
			for k in SIDES + 1:
				uv.append(Vector2(float(k) / SIDES, i * 0.28))
				var low := smoothstep(0.35, 0.75, -cos(k * TAU / SIDES))
				cols.append(Color("a3211b").darkened(0.12 * float(i % 2)).lerp(Color("e0b070"), low))
				if i and k < SIDES:
					var a := i * (SIDES + 1) + k
					var b := a - SIDES - 1
					tris.append_array([a, b, a + 1, b, b + 1, a + 1])
		_fixed = [uv, cols, tris]
	var ps := PackedVector3Array()
	var ns := PackedVector3Array()
	for s in spots:
		for k in SIDES + 1:
			var a := k * TAU / SIDES
			var out: Vector3 = s[1].y * cos(a) + s[1].x * sin(a)
			ps.append(s[0] + out * s[2])
			ns.append(out)
	var tangents := PackedFloat32Array()
	for n in ps.size():
		tangents.append_array([0.0, 0.0, 1.0, 1.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = ps
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = _fixed[0]
	arrays[Mesh.ARRAY_COLOR] = _fixed[1]
	arrays[Mesh.ARRAY_INDEX] = _fixed[2]
	_skin.clear_surfaces()
	_skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_skin.surface_set_material(0, _hide)
