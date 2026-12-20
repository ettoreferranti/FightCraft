class_name Arena
extends Node3D
## The castle courtyard. Built in a fixed order, so a block or crate has the
## same index on every computer.

const DECK_WARNING := 0.4 # seconds between the pole breaking and the platform falling
const SPAWNS := [Vector3(-16, 0.1, 0), Vector3(16, 0.1, 0), Vector3(0, 0.1, -11.5), Vector3(0, 0.1, 11.5)]

var blocks: Array = [] # {node, hp, min, above, col}
var props: Array[Prop] = []
var decks: Array = [] # platforms held up by poles: {node, size, down}
var _stains: Array = []
var _mats := {}


func _ready() -> void:
	_environment()
	_box(Vector3(0, -0.5, 0), Vector3(44, 1, 44), "ground")
	for s in [-1.0, 1.0]:
		_box(Vector3(s * 21.5, 3, 0), Vector3(1, 6, 44), "stone")
		_box(Vector3(0, 3, s * 21.5), Vector3(44, 6, 1), "stone")
		for i in range(-10, 11):
			_box(Vector3(s * 21.5, 6.4, i * 2.1), Vector3(1.1, 0.8, 1.0), "stone")
			_box(Vector3(i * 2.1, 6.4, s * 21.5), Vector3(1.0, 0.8, 1.1), "stone")
		for t in [-1.0, 1.0]:
			_tower(Vector3(s * 20, 0, t * 20))
		_balcony(s)
		_scaffold(Vector3(-s, 0, s * 8.2))
	_keep()
	for s in [-1.0, 1.0]:
		_wall(Vector3(s * 10.5, 0, 0), true, 3, 2, "brick")
		_wall(Vector3(s * 7, 0, -9 * s), false, 3, 2, "brick")
		_wall(Vector3(s * 13, 0, 8 * s), true, 4, 1, "wood")
		_wall(Vector3(s * 9, 0, 9 * s), false, 3, 1, "wood")
		_box(Vector3(s * 14, 0.5, -7 * s), Vector3(3, 1, 1.2), "stone") # fallen slabs to climb
		_box(Vector3(s * 15.5, 1.0, -8.2 * s), Vector3(1.4, 2, 1.4), "stone")
		for p in [Vector3(s * 12, 0, 4.5 * s), Vector3(s * 5.5, 0, 12.5 * s), Vector3(s * 18.5, 0, 6 * s), Vector3(s * 17.5, 0, -12 * s)]:
			_bush(p)
		for p in [Vector3(s * 13, 0.6, -3.5), Vector3(s * 13, 1.7, -3.5), Vector3(s * 14.2, 0.6, -3.5), Vector3(s * 6.5, 0.6, 4 * s)]:
			_prop(p, false)
		_prop(Vector3(s * 9, 0.7, -5 * s), true)
		_prop(Vector3(s * 16, 0.7, 10 * s), true)
	_snow()


func _environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("ffd9a8")
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("3a5684")
	sky_mat.sky_horizon_color = Color("e3b592")
	sky_mat.ground_horizon_color = Color("c9a58c")
	sky_mat.ground_bottom_color = Color("4d4a50")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("c8b3a8")
	env.fog_density = 0.004
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _material(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var look: Array = {
		"ground": [Color("c9ced6"), Color("f2f5fa"), 0.06], "stone": [Color("6b6a70"), Color("96939a"), 0.25],
		"brick": [Color("7d7672"), Color("a59c94"), 0.5], "wood": [Color("6a4527"), Color("94663c"), 0.4],
		"dark": [Color("3d2a1b"), Color("57402c"), 0.4], "bush": [Color("24452c"), Color("4d7a4d"), 0.9],
	}[kind]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.seed = kind.hash() % 1000
	var ramp := Gradient.new()
	ramp.set_color(0, look[0])
	ramp.set_color(1, look[1])
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = ramp
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_triplanar = true
	m.uv1_world_triplanar = kind in ["ground", "stone"]
	m.uv1_scale = Vector3.ONE * look[2]
	m.roughness = 0.95
	_mats[kind] = m
	return m


func _box(pos: Vector3, size: Vector3, kind: String, rot := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Fighter.WORLD
	b.collision_mask = 0
	b.position = pos
	b.rotation_degrees = rot
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	Gear.add(b, Gear.box(size.x, size.y, size.z), Vector3.ZERO, _material(kind))
	add_child(b)
	return b


func _tower(pos: Vector3) -> void:
	_box(pos + Vector3.UP * 4, Vector3(4, 8, 4), "stone")
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			_box(pos + Vector3(x, 8.4, z), Vector3(1, 0.8, 1), "stone")


## Walkway along the north/south wall: ramp at one end, ladder at the other.
## Every pole holds up its own piece, so smashing one drops that piece.
func _balcony(s: float) -> void:
	var z := s * 18.2
	for part in [[-11.0, -7.0, -9.0], [-7.0, -2.5, -5.0], [-2.5, 2.5, 0.0], [2.5, 7.0, 5.0], [7.0, 11.0, 9.0]]:
		var deck := _deck(Vector3((part[0] + part[1]) * 0.5, 2.25, z), Vector3(part[1] - part[0], 0.4, 4))
		_pole(Vector3(part[2], 1.0, s * 16.5), 2.1, deck)
	var run := 5.0
	var ramp := _box(Vector3(s * (11 + run * 0.5 - 0.1), 1.13, s * 18.8), Vector3(sqrt(run * run + 2.45 * 2.45), 0.3, 2.6), "wood")
	ramp.rotation.z = -s * atan2(2.45, run)
	_ladder(Vector3(-s * 11.1, 1.25, z), Vector3(0.2, 2.5, 1.2))
	for x in [-9.0, -5.0, 0.0, 5.0, 9.0]:
		_prop(Vector3(x, 3.05, s * 16.9), false)


## Platform in the open, with crates on top and room to walk underneath.
func _scaffold(pos: Vector3) -> void:
	var deck := _deck(pos + Vector3.UP * 2.25, Vector3(3.6, 0.3, 3.6))
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]:
			_pole(pos + Vector3(x, 1.05, z), 2.1, deck)
	_prop(pos + Vector3(-0.8, 3.0, 0.4), false)
	_prop(pos + Vector3(0.8, 3.0, -0.4), false)


func _deck(pos: Vector3, size: Vector3) -> int:
	var b := _box(pos, size, "wood")
	for i in int(size.x / 0.5):
		Gear.add(b, Gear.box(0.03, size.y + 0.02, size.z), Vector3(-size.x * 0.5 + 0.25 + i * 0.5, 0, 0), Gear.mat(Color("2e1f14")))
	decks.append({"node": b, "size": size, "down": false})
	return decks.size() - 1


## Rope around the middle marks the poles that can be smashed.
func _pole(pos: Vector3, height: float, deck: int) -> void:
	var b := _box(pos, Vector3(0.4, height, 0.4), "dark")
	for y in [-0.12, 0.0, 0.12]:
		Gear.add(b, Gear.box(0.46, 0.07, 0.46), Vector3(0, y, 0), Gear.mat(Color("d8b87a")))
	b.set_meta("block", blocks.size())
	blocks.append({"node": b, "hp": 30.0, "min": 4.0, "above": -1, "kind": "dark", "deck": deck})


## Who or what is on top of (or below) a platform.
func on_deck(index: int, at: Vector3, below := false, margin := 0.2) -> bool:
	var d: Dictionary = decks[index]
	var to: Vector3 = at - d.node.get_meta("home", d.node.position)
	if absf(to.x) > d.size.x * 0.5 + margin or absf(to.z) > d.size.z * 0.5 + margin:
		return false
	return to.y < -0.8 if below else to.y > 0.0 and to.y < 3.0


## Runs everywhere: the platform creaks and tilts, then comes down.
func drop_deck(index: int) -> void:
	var n: Node3D = decks[index].node
	decks[index].down = true
	n.set_meta("home", n.position)
	var tw := n.create_tween()
	tw.tween_property(n, "rotation", Vector3(0.05, 0, 0.05), DECK_WARNING)
	tw.tween_property(n, "position:y", 0.25, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n, "rotation", Vector3(0.12, 0, -0.1), 0.32)
	tw.tween_callback(_shatter_deck.bind(index))


func _shatter_deck(index: int) -> void:
	var n: Node3D = decks[index].node
	var size: Vector3 = decks[index].size
	n.visible = false
	n.collision_layer = 0
	for i in 4:
		var at := n.position + Vector3(randf_range(-0.4, 0.4) * size.x, 0.2, randf_range(-0.4, 0.4) * size.z)
		burst(at, _material("wood"), 14, 0.3, 5.0)
		Gear.add(self, Gear.box(0.3, 0.06, randf_range(1.0, 2.2)), Vector3(at.x, 0.04 + i * 0.01, at.z), _material("wood"), Vector3(0, randf() * 180, 0))


func _ladder(pos: Vector3, size: Vector3) -> void:
	var b := _box(pos, size, "dark")
	b.add_to_group("climbable")
	b.get_child(1).visible = false
	var along_x := size.x > size.z
	var width := maxf(size.x, size.z)
	for e in [-0.45, 0.45]:
		var p := Vector3(e * width, 0, 0) if along_x else Vector3(0, 0, e * width)
		Gear.add(b, Gear.box(0.1, size.y, 0.1), p, _material("dark"))
	for i in int(size.y / 0.35):
		var r := Vector3(width, 0.06, 0.08) if along_x else Vector3(0.08, 0.06, width)
		Gear.add(b, Gear.box(r.x, r.y, r.z), Vector3(0, -size.y * 0.5 + 0.2 + i * 0.35, 0), _material("wood"))


## Two-storey ruin in the middle: breakable walls below, crates to push off above.
func _keep() -> void:
	for x in [-3.6, 3.6]:
		for z in [-3.6, 3.6]:
			_box(Vector3(x, 1.5, z), Vector3(0.9, 3, 0.9), "stone")
	_box(Vector3(0, 3.2, 0), Vector3(8.4, 0.4, 8.4), "stone")
	for s in [-1.0, 1.0]:
		_wall(Vector3(s * 3.6, 0, 0), true, 3, 2, "brick")
		for x in [-2.1, 2.1]:
			_wall(Vector3(x, 0, s * 3.6), false, 1, 2, "brick")
		_ladder(Vector3(s * 2.1, 1.7, s * 4.3), Vector3(1.2, 3.4, 0.2))
		_wall(Vector3(0, 3.4, s * 3.9), false, 2, 1, "wood", 0.8)
		_prop(Vector3(s * 3.6, 4.0, 1.8), false)
		_prop(Vector3(s * 3.6, 4.0, -1.8), false)
	_box(Vector3(0, 4.0, 0), Vector3(1.2, 1.2, 1.2), "stone")


func _wall(pos: Vector3, along_z: bool, cols: int, rows: int, kind: String, h := 1.5) -> void:
	var w := 2.0
	for c in cols:
		for r in rows:
			var off := (c - (cols - 1) * 0.5) * w
			var p := pos + (Vector3(0, 0, off) if along_z else Vector3(off, 0, 0)) + Vector3.UP * (r * h + h * 0.5)
			var size := Vector3(0.45, h, w) if along_z else Vector3(w, h, 0.45)
			if kind == "wood":
				size = Vector3(0.2, h, w) if along_z else Vector3(w, h, 0.2)
			var b := _box(p, size, kind)
			b.set_meta("block", blocks.size())
			_wall_detail(b, size, kind, along_z)
			var above := blocks.size() + 1 if r < rows - 1 else -1
			blocks.append({"node": b, "hp": 80.0 if kind == "brick" else 35.0,
				"min": 14.0 if kind == "brick" else 4.0, "above": above, "kind": kind})


## Mortar lines on stone, gaps between planks on wood, so you can tell them apart.
func _wall_detail(b: Node3D, size: Vector3, kind: String, along_z: bool) -> void:
	var w := maxf(size.x, size.z)
	var d := minf(size.x, size.z) + 0.02
	var m := Gear.mat(Color("4b4643") if kind == "brick" else Color("2e1f14"))
	var pieces := [] # centre along the wall, height, width, height size
	if kind == "brick":
		for i in 4:
			var y := -size.y * 0.5 + (i + 0.02) * size.y / 4.0
			pieces.append([0.0, y, w, 0.035])
			for k in 2:
				pieces.append([-w * 0.25 + k * w * 0.5 + (w * 0.2 if i % 2 else 0.0), y + size.y / 8.0, 0.035, size.y / 4.0])
	else:
		for i in 5:
			pieces.append([-w * 0.5 + i * w / 4.0, 0.0, 0.04, size.y])
	for p in pieces:
		var pos := Vector3(0, p[1], p[0]) if along_z else Vector3(p[0], p[1], 0)
		var sz := Vector3(d, p[3], p[2]) if along_z else Vector3(p[2], p[3], d)
		Gear.add(b, Gear.box(sz.x, sz.y, sz.z), pos, m)


func _bush(pos: Vector3) -> void:
	for o in [Vector3(0, 0.7, 0), Vector3(0.8, 0.6, 0.3), Vector3(-0.7, 0.6, -0.4), Vector3(0.2, 0.6, -0.9), Vector3(-0.3, 0.65, 0.8), Vector3(0.1, 1.3, 0.1)]:
		Gear.add(self, Gear.ball(0.85), pos + o, _material("bush"))


func _prop(pos: Vector3, barrel: bool) -> void:
	var p := Prop.new()
	p.setup(barrel, _material("wood"), _material("dark"))
	p.position = pos
	add_child(p)
	props.append(p)


func _snow() -> void:
	var p := CPUParticles3D.new()
	p.amount = 500
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(21, 0.5, 21)
	p.position.y = 13
	p.direction = Vector3(0.2, -1, 0)
	p.spread = 12
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.0
	p.mesh = Gear.box(0.04, 0.04, 0.04)
	var m := Gear.mat(Color.WHITE)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.mesh.material = m
	add_child(p)


## Host only. Returns true if the hit was strong enough to count.
func hit_block(index: int, power: float) -> bool:
	var b: Dictionary = blocks[index]
	if b.hp <= 0.0 or power < b.min:
		return false
	b.hp -= power
	return true


## Runs everywhere.
func break_block(index: int) -> void:
	var b: Dictionary = blocks[index]
	b.hp = 0.0
	b.node.visible = false
	b.node.collision_layer = 0
	burst(b.node.global_position, _material(b.kind), 26, 0.28, 5.0)


## Drops flying away from the blow, and stains where they land.
func bleed(pos: Vector3, away: Vector3, amount: float) -> void:
	var red := _blood_material()
	burst(pos, red, int(clampf(8 + amount, 8, 45)), 0.05, 3.0 + amount * 0.06, away + Vector3.UP * 0.5, 35)
	for i in clampi(int(amount / 6.0) + 1, 1, 6):
		var off := away * randf_range(0.2, 1.8) + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
		_stain(pos + off, randf_range(0.08, 0.16) + amount * 0.004)


func pool(pos: Vector3) -> void:
	var s := _stain(pos, 0.75)
	if s:
		var full := s.scale
		s.scale = full * 0.1
		s.create_tween().tween_property(s, "scale", full, 2.5).set_ease(Tween.EASE_OUT)


func _blood_material() -> StandardMaterial3D:
	if not _mats.has("blood"):
		_mats.blood = Gear.mat(Color("7d0f0c"), 0.0, 0.3)
	return _mats.blood


func _stain(pos: Vector3, radius: float) -> MeshInstance3D:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.2, pos + Vector3.DOWN * 6.0, Fighter.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit or hit.normal.y < 0.5:
		return null
	# child of what it landed on, so it goes away together with a platform
	var s := Gear.add(hit.collider, Gear.cyl(radius, radius, 0.01, 10), Vector3.ZERO, _blood_material())
	var side: Vector3 = hit.normal.cross(Vector3.FORWARD).normalized()
	s.global_transform = Transform3D(Basis(side, hit.normal, side.cross(hit.normal)), hit.position + hit.normal * randf_range(0.004, 0.012))
	s.scale = Vector3(randf_range(0.7, 1.3), 1, randf_range(0.7, 1.3))
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stains.append(s)
	if _stains.size() > 150:
		_stains.pop_front().queue_free()
	return s


func clean_blood() -> void:
	for s in _stains:
		s.queue_free()
	_stains.clear()


func burst(pos: Vector3, m: Material, count: int, size: float, speed: float, way := Vector3.UP, spread := 120.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = count
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 2.0
	p.direction = way
	p.spread = spread
	p.initial_velocity_min = speed * 0.3
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.3
	p.mesh = Gear.box(size, size, size)
	p.mesh.material = m
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)
