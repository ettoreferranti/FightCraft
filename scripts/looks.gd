class_name Looks
## Weather and special themes: how an arena looks and sounds, plus the models of
## themed pieces, dangers and ice that Arena places.

const ALL := ["sun", "sunrise", "rain", "snow", "ice", "fog", "garden", "christmas"]
const NAMES := {"": "Surprise", "sun": "Sun", "sunrise": "Sunrise", "rain": "Rain", "snow": "Snow", "ice": "Ice",
	"fog": "Fog", "garden": "Garden", "christmas": "Christmas"}

## sun colour, strength, height | sky top, horizon | fog colour, density | ground | ambient light
const LIGHT := {
	"sun": ["fff3df", 1.5, -55.0, "2f6fb8", "b9d3ea", "c4d2e0", 0.002, "64803f", "8fa85c", 0.9],
	"sunrise": ["ffa64d", 1.9, -23.0, "4f6ca8", "ffbe73", "ffc488", 0.007, "87874a", "b8a55f", 1.1],
	"rain": ["aab8cc", 0.6, -55.0, "4b545f", "7d8791", "7c8690", 0.014, "45423b", "625c50", 1.0],
	"snow": ["ffd9a8", 1.3, -38.0, "3a5684", "e3b592", "c8b3a8", 0.004, "c9ced6", "f2f5fa", 0.9],
	"ice": ["eaf4ff", 1.35, -36.0, "4f94d4", "d3ebf8", "cbe3f2", 0.006, "6fb0d8", "b7def2", 1.0],
	"fog": ["e4e6ea", 0.7, -50.0, "b4b9bf", "b9bdc1", "b7bbbf", 0.075, "6b7762", "8b9578", 1.0],
	"garden": ["ffeedb", 1.4, -42.0, "5a94cf", "f3d9e2", "f0dde4", 0.003, "6f9150", "a0b873", 1.0],
	"christmas": ["a8bcff", 0.7, -42.0, "101a3a", "3d4378", "39406b", 0.006, "c9d2e6", "f2f6ff", 1.0],
}


## A random round never turns into Christmas by itself: that one is chosen.
static func random() -> String:
	return ALL[randi() % (ALL.size() - 1)]


static func next(look: String) -> String:
	var all := [""] + ALL
	return all[(all.find(look) + 1) % all.size()]


## Materials that differ from the usual ones: [dark colour, light colour]
static func tint(look: String, kind: String) -> Array:
	if kind == "ground":
		return [LIGHT[look][7], LIGHT[look][8]]
	if look == "garden":
		return {"dark": ["9c2a1c", "c23a26"], "stone": ["a9a59b", "d6d1c4"], "bush": ["3c6b35", "7fa04f"]}.get(kind, [])
	if look in ["snow", "christmas", "ice"] and kind == "bush":
		return ["3f6a4a", "c9dccf"]
	return []


# --- falling things -----------------------------------------------------------------

static func weather(look: String) -> CPUParticles3D:
	if look not in ["snow", "ice", "christmas", "rain", "garden", "sunrise"]:
		return null
	var p := CPUParticles3D.new()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(21, 0.5, 21)
	p.gravity = Vector3.ZERO
	p.position.y = 13
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var col := Color.WHITE
	match look:
		"rain":
			p.amount = 900
			p.lifetime = 0.8
			p.direction = Vector3(0.08, -1, 0)
			p.spread = 1
			p.initial_velocity_min = 16
			p.initial_velocity_max = 19
			p.mesh = Gear.box(0.015, 0.55, 0.015)
			col = Color(0.78, 0.85, 0.95, 0.45)
		"garden": # petals on the wind
			p.amount = 700
			p.lifetime = 11.0
			p.position = Vector3(-7, 9, 0)
			p.emission_box_extents = Vector3(24, 3, 21)
			p.direction = Vector3(1, -0.75, 0.25)
			p.spread = 22
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 2.0
			p.angular_velocity_min = -220
			p.angular_velocity_max = 220
			p.angle_max = 360
			p.particle_flag_rotate_y = true
			p.tangential_accel_min = -0.25
			p.tangential_accel_max = 0.25
			p.scale_amount_min = 0.6
			p.mesh = Gear.box(0.14, 0.09, 0.015)
			col = Color("ffc3d6")
		"sunrise": # golden dust
			p.amount = 160
			p.lifetime = 9.0
			p.position.y = 3
			p.emission_box_extents = Vector3(21, 3, 21)
			p.direction = Vector3(1, 0.2, 0)
			p.spread = 60
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.4
			p.mesh = Gear.box(0.025, 0.025, 0.025)
			col = Color("ffe2a0")
		_:
			p.amount = 120 if look == "ice" else 500
			p.lifetime = 9.0
			p.direction = Vector3(0.2, -1, 0)
			p.spread = 12
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.0
			p.mesh = Gear.box(0.04, 0.04, 0.04)
	p.preprocess = p.lifetime
	var m := glow(col)
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.mesh.material = m
	return p


static func glow(col: Color) -> StandardMaterial3D:
	var m := Gear.mat(col)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


# --- everything frozen --------------------------------------------------------------------

const GLAZE := """
shader_type spatial;
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cracks : repeat_enable, filter_linear_mipmap;
uniform float grain = 0.3;
uniform bool in_world = false;
uniform float ground = 0.0;
varying vec3 at;
varying vec3 way;
varying float up;
varying vec3 spot;
void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	at = in_world ? spot : VERTEX;
	way = in_world ? n : NORMAL;
	up = n.y;
}
void fragment() {
	vec3 w = pow(abs(normalize(way)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = at * grain;
	vec3 under = texture(tex, p.zy).rgb * w.x + texture(tex, p.xz).rgb * w.y + texture(tex, p.xy).rgb * w.z;
	float top = smoothstep(0.5, 0.85, up);
	vec2 flat_ = spot.xz;
	float cloud = texture(tex, flat_ * 0.045).g;
	float line = smoothstep(0.16, 0.03, texture(cracks, flat_ * 0.07).r) * 0.8;
	line = max(line, smoothstep(0.12, 0.02, texture(cracks, flat_ * 0.19 + 0.37).r) * 0.35);
	vec3 sheet = mix(vec3(0.24, 0.52, 0.72), vec3(0.62, 0.84, 0.94), smoothstep(0.35, 0.75, cloud));
	sheet = mix(mix(under, sheet, 0.72), vec3(0.93, 0.98, 1.0), line);
	// down the sides it ran and froze: thicker in streaks
	float streak = texture(tex, vec2((spot.x + spot.z) * 0.35, spot.y * 0.03)).g;
	vec3 side = mix(under, vec3(0.68, 0.86, 0.95), 0.22 + 0.4 * smoothstep(0.45, 0.7, streak));
	ALBEDO = mix(side, sheet, max(top, ground));
	ROUGHNESS = mix(0.22, 0.07 + 0.35 * line, top);
	METALLIC = 0.25 * top;
	SPECULAR = 0.75;
}
"""
static var _glaze: Shader
static var _cracks: NoiseTexture2D


## The usual material under a layer of ice, thickest on top.
static func glaze(under: Texture2D, grain: float, in_world: bool) -> ShaderMaterial:
	if not _glaze:
		_glaze = Shader.new()
		_glaze.code = GLAZE
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.022
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 12.0
		_cracks = NoiseTexture2D.new()
		_cracks.width = 512
		_cracks.height = 512
		_cracks.seamless = true
		_cracks.seamless_blend_skirt = 0.05
		_cracks.noise = noise
	var m := ShaderMaterial.new()
	m.shader = _glaze
	m.set_shader_parameter("tex", under)
	m.set_shader_parameter("cracks", _cracks)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("in_world", in_world)
	return m


## Icicles all around the lower edge of a slab.
static func icicles(slab: Node3D, size: Vector3) -> void:
	var places := []
	for side in 4:
		var long := size.x if side % 2 == 0 else size.z
		var n := int(long / 0.17)
		for i in n:
			var k := (i * 37 + side * 11) % 17 / 17.0
			if k < 0.25:
				continue
			var along := -long * 0.5 + (i + 0.5) * long / n
			var edge := (size.z if side % 2 == 0 else size.x) * 0.5 - 0.02
			var at := Vector3(along, -size.y * 0.5, edge if side < 2 else -edge)
			if side % 2:
				at = Vector3(at.z, at.y, at.x)
			var tall := 0.12 + 0.5 * k * k
			places.append(Transform3D(Basis.from_scale(Vector3(0.6 + k * 0.7, tall, 0.6 + k * 0.7)), at + Vector3.DOWN * tall * 0.5))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Gear.cyl(0.04, 0.0, 1.0, 6)
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Gear.mat(Color("cfeafa"), 0.3)
	mi.material_override.roughness = 0.08
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slab.add_child(mi)


# --- dangers and ice ---------------------------------------------------------------------

## Many alike sharpened poles, `length` long from the place and in the direction (+Y) given.
static func _poles(n: Node3D, places: Array, length: float) -> void:
	for part in [[0.065, 0.075, length - 0.3, (length - 0.3) * 0.5, "8a6237"], [0.0, 0.065, 0.3, length - 0.15, "e6cf9f"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Gear.cyl(part[0], part[1], part[2], 7)
		mm.instance_count = places.size()
		for i in places.size():
			mm.set_instance_transform(i, places[i].translated_local(Vector3(0, part[3], 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Gear.mat(Color(part[4]))
		n.add_child(mi)


static func _pointing(at: Vector3, way: Vector3) -> Transform3D:
	return Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), at)


## Two rows leaning away from the wall at +Z, held by beams.
static func stakes(n: Node3D, size: Vector2) -> void:
	var long := []
	var short := []
	for i in int(size.x * 2.0 / 0.4):
		var x := -size.x + 0.2 + i * 0.4
		long.append(_pointing(Vector3(x, 0.1, size.y - 0.1), Vector3((i * 7 % 5 - 2) * 0.05, 0.85 + i % 3 * 0.08, -0.85)))
		short.append(_pointing(Vector3(x + 0.2, 0.0, size.y - 0.55), Vector3((i * 3 % 5 - 2) * 0.05, 0.6 + i % 2 * 0.1, -0.85)))
	_poles(n, long, 1.6)
	_poles(n, short, 1.1)
	var dark := Gear.mat(Color("4a3220"))
	Gear.add(n, Gear.box(size.x * 2.0, 0.16, 0.16), Vector3(0, 0.55, size.y - 0.42), dark)
	Gear.add(n, Gear.box(size.x * 2.0, 0.2, 0.3), Vector3(0, 0.1, size.y - 0.15), dark)


static func barricade(n: Node3D, size: Vector2) -> void:
	var places := []
	for i in int(size.x * 2.0 / 0.32):
		var lean := 0.85 if i % 2 else -0.85
		var way := Vector3(0, 0.8, lean).normalized()
		places.append(_pointing(Vector3(-size.x + 0.16 + i * 0.32, 0.55, 0) - way * 0.75, way))
	_poles(n, places, 1.6)
	Gear.add(n, Gear.cyl(0.14, 0.14, size.x * 2.0 + 0.3, 9), Vector3(0, 0.55, 0), Gear.mat(Color("4a3220")), Vector3(0, 0, 90))


static func fire_pit(n: Node3D, r: float, lit: bool) -> void:
	var stone := Gear.mat(Color("5d5a5e"))
	for i in 11:
		var a := i * TAU / 11.0
		Gear.add(n, Gear.box(0.34, 0.24, 0.26), Vector3(cos(a), 0, sin(a)) * r + Vector3.UP * 0.1, stone, Vector3(0, -rad_to_deg(a) + 90 + i % 3 * 7, 0))
	Gear.add(n, Gear.cyl(r, r, 0.03, 16), Vector3(0, 0.015, 0), Gear.mat(Color("1d1816")))
	for i in 3:
		Gear.add(n, Gear.cyl(0.08, 0.09, r * 1.5, 7), Vector3(0, 0.12 + i * 0.05, 0), Gear.mat(Color("2f1e14")), Vector3(90, i * 60, 0))
	if not lit:
		n.add_child(_smoke())
		return
	campfire(n, r)


static func campfire(n: Node3D, r: float) -> void:
	var f := flames(r * 0.75)
	f.position.y = 0.15
	n.add_child(f)
	blaze(f, true)
	for i in 5: # tongues of fire that never stand still
		var a := i * TAU / 4.0
		var tall := 1.0 if i == 4 else 0.62
		var at := Vector3.ZERO if i == 4 else Vector3(cos(a), 0, sin(a)) * r * 0.32
		var tongue := Node3D.new()
		tongue.position = at + Vector3.UP * 0.12
		n.add_child(tongue)
		for c in [["ff7a1c", 1.0], ["ffd65a", 0.58]]:
			var m := glow(Color(c[0], 0.85))
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var cone := Gear.add(tongue, Gear.cyl(0.0, 0.2 * c[1], tall * c[1], 8), Vector3(0, tall * c[1] * 0.5, 0), m)
			cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tw := tongue.create_tween().set_loops()
		for k in 3:
			tw.tween_property(tongue, "scale", Vector3(1.0 - k * 0.12, 0.75 + (k * 2 + i) % 3 * 0.25, 1.0 - k * 0.12), 0.11 + i * 0.017)
			tw.parallel().tween_property(tongue, "rotation", Vector3((k - 1) * 0.12, 0, ((k + i) % 3 - 1) * 0.14), 0.11 + i * 0.017)


## Flames about as wide as `r`, with their light. Switched on and off with blaze().
static func flames(r: float) -> Node3D:
	var n := Node3D.new()
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 60
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = r
	p.direction = Vector3.UP
	p.spread = 12
	p.gravity = Vector3(0, 2.0, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.angular_velocity_max = 200
	p.scale_amount_min = 0.5
	var small := Curve.new()
	small.add_point(Vector2(0, 1))
	small.add_point(Vector2(1, 0.3))
	p.scale_amount_curve = small
	var fade := Gradient.new()
	fade.set_color(0, Color("ffe27a"))
	fade.set_color(1, Color("d3260c"))
	fade.add_point(0.35, Color("ff8a1f"))
	p.color_ramp = fade
	p.mesh = Gear.ball(0.2)
	p.mesh.radial_segments = 6
	p.mesh.rings = 3
	var m := glow(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	p.mesh.material = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(p)
	var light := OmniLight3D.new()
	light.light_color = Color("ff9a3d")
	light.light_energy = 1.6
	light.omni_range = 5.0
	light.position.y = 0.6
	light.visible = false
	n.add_child(light)
	return n


static func blaze(f: Node3D, on: bool) -> void:
	f.get_child(0).emitting = on
	f.get_child(1).visible = on


static func _smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 2.6
	p.position.y = 0.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3(0.15, 1, 0)
	p.spread = 8
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.9
	p.mesh = Gear.ball(0.22)
	p.mesh.radial_segments = 8
	p.mesh.rings = 4
	var m := glow(Color(0.62, 0.64, 0.68, 0.22))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.mesh.material = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func ice(n: Node3D, shore: PackedVector2Array) -> void:
	var clear := Gear.mat(Color("86bfe0"), 0.5)
	clear.roughness = 0.06
	for layer in [[1.0, 0.008, Gear.mat(Color("e4f1fa"))], [0.96, 0.02, clear]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for i in shore.size():
			var a: Vector2 = shore[i] * layer[0]
			var b: Vector2 = shore[(i + 1) % shore.size()] * layer[0]
			for p in [Vector2.ZERO, a, b]:
				st.add_vertex(Vector3(p.x, layer[1], p.y))
		var mi := Gear.add(n, st.commit(), Vector3.ZERO, layer[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var crack := Gear.mat(Color("d8eefb"))
	for i in 26: # forks of cracks all over it
		var out: Vector2 = shore[i * 29 % shore.size()] * (0.15 + 0.7 * (i * 5 % 13) / 13.0)
		for k in 3:
			var long := 0.7 + (i + k) % 4 * 0.45
			var turn := i * 1.13 + k * 2.2
			var c := Gear.add(n, Gear.box(long, 0.002, 0.03), Vector3(out.x, 0.022, out.y) + Vector3(cos(turn), 0, -sin(turn)) * long * 0.5, crack, Vector3(0, rad_to_deg(turn), 0))
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Where lightning is about to strike.
static func omen(r: float, time := Match.OMEN, col := Color(0.7, 0.85, 1.0, 0.75)) -> Node3D:
	var ring := Node3D.new()
	var m := glow(col)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var edge := TorusMesh.new()
	edge.inner_radius = r - 0.1
	edge.outer_radius = r
	Gear.add(ring, edge, Vector3.ZERO, m).scale.y = 0.2
	var core := Gear.add(ring, Gear.cyl(r, r, 0.01, 24), Vector3.ZERO, m)
	core.scale = Vector3(0.05, 1, 0.05)
	core.create_tween().tween_property(core, "scale", Vector3.ONE, time)
	return ring


## How far a whirled weapon reaches.
static func whirl_ring(r: float, col: Color) -> Node3D:
	var m := glow(Color(col.lightened(0.4), 0.5))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var edge := TorusMesh.new()
	edge.inner_radius = r - 0.05
	edge.outer_radius = r
	var n := Node3D.new()
	var ring := Gear.add(n, edge, Vector3.ZERO, m)
	ring.scale.y = 0.2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Where it will strike when it is let go: grows with the swing.
static func whirl_mark() -> Node3D:
	var m := glow(Color(1.0, 0.82, 0.3, 0.85))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var edge := TorusMesh.new()
	edge.inner_radius = 0.42
	edge.outer_radius = 0.52
	var n := Node3D.new()
	Gear.add(n, edge, Vector3.ZERO, m).scale.y = 0.2
	for i in 4:
		Gear.add(n, Gear.box(0.07, 0.01, 0.22), Vector3(sin(i * PI / 2), 0, cos(i * PI / 2)) * 0.5, m, Vector3(0, i * 90, 0))
	for c in n.get_children():
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


static func lightning() -> Node3D:
	var n := Node3D.new()
	var m := glow(Color("eef6ff"))
	var at := Vector3.ZERO
	while at.y < 22.0:
		var to := Vector3(randf_range(-0.9, 0.9), at.y + randf_range(1.2, 2.4), randf_range(-0.9, 0.9))
		var bit := Gear.add(n, Gear.box(0.13, at.distance_to(to) + 0.1, 0.13), (at + to) * 0.5, m)
		bit.basis = Basis(Quaternion(Vector3.UP, (to - at).normalized()))
		at = to
	var light := OmniLight3D.new()
	light.light_color = Color("cfe2ff")
	light.light_energy = 9.0
	light.omni_range = 22.0
	light.position.y = 3.0
	n.add_child(light)
	return n


# --- Japanese garden --------------------------------------------------------------------

static func cherry_tree(n: Node3D, rng: RandomNumberGenerator) -> void:
	var bark := Gear.mat(Color("4a332b"))
	Gear.add(n, Gear.cyl(0.24, 0.42, 2.9), Vector3(0, -0.1, 0), bark)
	var pinks := [Gear.mat(Color("ffb7cf")), Gear.mat(Color("ffd0de")), Gear.mat(Color("f79bbb"))]
	for i in 5:
		var a := i * TAU / 5.0 + rng.randf() * 0.6
		var out := Vector3(cos(a), 0, sin(a))
		var limb := Gear.add(n, Gear.cyl(0.07, 0.17, 2.2), Vector3(0, 1.9, 0) + out * 0.75, bark)
		limb.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + out * 0.9).normalized()))
		Gear.add(n, Gear.ball(rng.randf_range(1.0, 1.3)), Vector3(0, rng.randf_range(2.7, 3.2), 0) + out * 1.7, pinks[i % 3])
		Gear.add(n, Gear.ball(rng.randf_range(0.6, 0.8)), Vector3(0, rng.randf_range(2.4, 3.6), 0) + out.rotated(Vector3.UP, 0.6) * 2.3, pinks[(i + 1) % 3])
	Gear.add(n, Gear.ball(1.5), Vector3(0, 3.8, 0), pinks[1])


## Shaken out of a cherry tree for `time` seconds.
static func petal_shower(time: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 160
	p.lifetime = 2.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 2.2
	p.direction = Vector3.DOWN
	p.spread = 50
	p.gravity = Vector3(0, -1.2, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.6
	p.angular_velocity_min = -300
	p.angular_velocity_max = 300
	p.angle_max = 360
	p.particle_flag_rotate_y = true
	p.mesh = Gear.box(0.15, 0.1, 0.015)
	p.mesh.material = glow(Color("ffb4cc"))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := p.create_tween()
	tw.tween_interval(time)
	tw.tween_property(p, "emitting", false, 0.0)
	tw.tween_interval(3.0)
	tw.tween_callback(p.queue_free)
	return p


static func fallen_petals(n: Node3D, floor_y: float) -> void:
	var m := Gear.mat(Color("f7c6d4"))
	for r in [[2.6, Vector3.ZERO], [1.5, Vector3(1.8, 0.003, 1.0)], [1.2, Vector3(-1.9, 0.006, -0.9)]]:
		Gear.add(n, Gear.cyl(r[0], r[0], 0.01, 18), Vector3(0, floor_y + 0.008, 0) + r[1], m)


static func lantern(n: Node3D) -> void:
	var stone := Gear.mat(Color("a7a59c"))
	Gear.add(n, Gear.cyl(0.14, 0.2, 0.8, 8), Vector3(0, -0.35, 0), stone)
	Gear.add(n, Gear.box(0.5, 0.12, 0.5), Vector3(0, 0.1, 0), stone)
	Gear.add(n, Gear.box(0.3, 0.28, 0.3), Vector3(0, 0.3, 0), glow(Color("ffdf9a")))
	Gear.add(n, Gear.cyl(0.04, 0.48, 0.28, 4), Vector3(0, 0.57, 0), stone, Vector3(0, 45, 0))


static func pond(n: Node3D) -> void:
	var water := Gear.mat(Color("3f7f93"), 0.4)
	Gear.add(n, Gear.cyl(2.1, 2.1, 0.02, 28), Vector3(0, 0.012, 0), Gear.mat(Color("8b887d")))
	Gear.add(n, Gear.cyl(1.85, 1.85, 0.02, 28), Vector3(0, 0.022, 0), water)
	for i in 3: # koi going round
		var pivot := Node3D.new()
		n.add_child(pivot)
		pivot.rotation.y = i * 2.2
		var koi := Gear.add(pivot, Gear.ball(0.16), Vector3(0.7 + i * 0.35, 0.03, 0), Gear.mat(Color("f0642c") if i != 1 else Color("fff4ea")))
		koi.scale = Vector3(0.6, 0.12, 1.6)
		turn_forever(pivot, (7.0 + i * 2.0) * (1 if i % 2 else -1))


static func turn_forever(n: Node3D, seconds: float) -> void:
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "rotation:y", signf(seconds) * TAU, absf(seconds)).as_relative()


# --- Christmas --------------------------------------------------------------------------

static func snowman(n: Node3D) -> void:
	var snow := Gear.mat(Color("f7faff"))
	var coal := Gear.mat(Color("1d1b1b"))
	Gear.add(n, Gear.ball(0.55), Vector3(0, -0.4, 0), snow)
	Gear.add(n, Gear.ball(0.4), Vector3(0, 0.25, 0), snow)
	Gear.add(n, Gear.ball(0.28), Vector3(0, 0.78, 0), snow)
	Gear.add(n, Gear.cyl(0.0, 0.05, 0.32, 8), Vector3(0, 0.78, -0.4), Gear.mat(Color("f07a1f")), Vector3(-90, 0, 0))
	for x in [-0.1, 0.1]:
		Gear.add(n, Gear.ball(0.035), Vector3(x, 0.87, -0.25), coal)
		Gear.add(n, Gear.cyl(0.02, 0.025, 0.7, 5), Vector3(x * 6.0, 0.4, 0), Gear.mat(Color("5a3d28")), Vector3(0, 0, -signf(x) * 60))
	for y in [0.12, 0.28, 0.44]:
		Gear.add(n, Gear.ball(0.04), Vector3(0, y, -0.39 + absf(y - 0.25) * 0.2), coal)
	Gear.add(n, Gear.cyl(0.29, 0.29, 0.1), Vector3(0, 0.56, 0), Gear.mat(Color("c62828")))
	Gear.add(n, Gear.cyl(0.34, 0.34, 0.04), Vector3(0, 0.99, 0), coal)
	Gear.add(n, Gear.cyl(0.2, 0.2, 0.3), Vector3(0, 1.14, 0), coal)


## Faces -Z, stands on y = 0.
static func reindeer(red_nose: bool) -> Node3D:
	var n := Node3D.new()
	var fur := Gear.mat(Color("8a5a35"))
	var pale := Gear.mat(Color("d9bd97"))
	var horn := Gear.mat(Color("e0cba4"))
	Gear.add(n, Gear.box(0.5, 0.52, 1.15), Vector3(0, 1.0, 0), fur)
	Gear.add(n, Gear.box(0.4, 0.1, 1.0), Vector3(0, 0.73, 0), pale)
	Gear.add(n, Gear.ball(0.1), Vector3(0, 1.18, 0.62), pale)
	for x in [-0.17, 0.17]:
		for z in [-0.45, 0.45]:
			Gear.add(n, Gear.box(0.12, 0.8, 0.12), Vector3(x, 0.4, z), fur)
	var neck := Node3D.new()
	neck.name = "Neck"
	neck.position = Vector3(0, 1.15, -0.5)
	n.add_child(neck)
	Gear.add(neck, Gear.box(0.22, 0.65, 0.24), Vector3(0, 0.2, -0.14), fur, Vector3(-30, 0, 0))
	Gear.add(neck, Gear.box(0.26, 0.26, 0.48), Vector3(0, 0.55, -0.4), fur)
	Gear.add(neck, Gear.ball(0.085), Vector3(0, 0.54, -0.67), glow(Color("ff2a1c")) if red_nose else Gear.mat(Color("2a1d17")))
	Gear.add(neck, Gear.cyl(0.2, 0.2, 0.08), Vector3(0, 0.15, -0.12), Gear.mat(Color("c62828")), Vector3(-30, 0, 0))
	for x in [-1.0, 1.0]:
		Gear.add(neck, Gear.ball(0.03), Vector3(x * 0.135, 0.6, -0.5), Gear.mat(Color.BLACK))
		Gear.add(neck, Gear.box(0.05, 0.6, 0.05), Vector3(x * 0.22, 0.93, -0.25), horn, Vector3(0, 0, -x * 28))
		Gear.add(neck, Gear.box(0.04, 0.3, 0.04), Vector3(x * 0.2, 1.05, -0.38), horn, Vector3(-50, 0, 0))
		Gear.add(neck, Gear.box(0.04, 0.28, 0.04), Vector3(x * 0.42, 1.12, -0.25), horn, Vector3(0, 0, x * 30))
	return n


static func graze(deer: Node3D, slow: float) -> void:
	var neck: Node3D = deer.get_node("Neck")
	var tw := neck.create_tween().set_loops()
	for pose in [Vector3(0, 0.5, 0), Vector3(-1.3, 0.2, 0), Vector3(-1.2, -0.1, 0), Vector3(0, -0.5, 0), Vector3.ZERO]:
		tw.tween_property(neck, "rotation", pose, slow).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(slow)


## Santa's sleigh circling over the castle.
static func sleigh() -> Node3D:
	var pivot := Node3D.new()
	pivot.position.y = 13.0
	var team := Node3D.new()
	team.position.x = 29.0
	pivot.add_child(team)
	for i in 4:
		for x in [-0.6, 0.6]:
			var d := reindeer(i == 0 and x < 0)
			d.position = Vector3(x, sin(i * 1.3) * 0.15, -3.0 - (3 - i) * 2.0)
			team.add_child(d)
	var red := Gear.mat(Color("c62828"))
	var gold := Gear.mat(Color("e8b93c"), 1.0)
	Gear.add(team, Gear.box(1.4, 0.7, 2.2), Vector3(0, 0.9, 0.2), red)
	Gear.add(team, Gear.box(1.4, 0.8, 0.2), Vector3(0, 1.5, 1.3), red)
	for x in [-0.6, 0.6]:
		Gear.add(team, Gear.box(0.08, 0.08, 3.2), Vector3(x, 0.2, 0), gold)
	Gear.add(team, Gear.ball(0.7), Vector3(0, 1.6, 0.8), Gear.mat(Color("7a4b2a")))
	for k in 5:
		Gear.add(team, Gear.box(0.4, 0.4, 0.4), Vector3(-0.4 + k * 0.2, 1.4, -0.3 + (k % 2) * 0.3), Gear.mat(Arena.BULBS[k]), Vector3(0, k * 20, 0))
	return pivot


static func mistletoe(n: Node3D, at: Vector3) -> void:
	var green := Gear.mat(Color("4f8a3c"))
	Gear.add(n, Gear.box(0.015, 0.2, 0.015), at + Vector3(0, -0.1, 0), Gear.mat(Color("c62828")))
	Gear.add(n, Gear.box(0.2, 0.07, 0.07), at + Vector3(0, -0.2, 0), Gear.mat(Color("d93030")))
	for i in 6:
		var a := i * TAU / 6.0
		var leaf := Gear.add(n, Gear.ball(0.1), at + Vector3(cos(a) * 0.11, -0.32, sin(a) * 0.11), green, Vector3(0, -rad_to_deg(a), -55))
		leaf.scale = Vector3(1.3, 0.25, 0.55)
	for i in 4:
		Gear.add(n, Gear.ball(0.03), at + Vector3(cos(i * 1.6) * 0.06, -0.36, sin(i * 1.6) * 0.06), Gear.mat(Color.WHITE))


# --- the dragon ----------------------------------------------------------------------------

## A jet of fire along -Z, about nine metres long.
static func fire_breath() -> CPUParticles3D:
	var p: CPUParticles3D = flames(0.12).get_child(0)
	p.get_parent().remove_child(p)
	p.amount = 130
	p.lifetime = 0.62
	p.direction = Vector3.FORWARD
	p.spread = 11
	p.gravity = Vector3(0, 1.0, 0)
	p.initial_velocity_min = 11.0
	p.initial_velocity_max = 16.0
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.1
	_thin_near(p, 2.5, 7.0)
	var grow := Curve.new()
	grow.max_value = 1.6
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.5))
	p.scale_amount_curve = grow
	return p


## Flames close to the camera are see-through, or they would fill the screen.
static func _thin_near(p: CPUParticles3D, gone: float, full: float) -> void:
	var m: StandardMaterial3D = p.mesh.material
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = gone
	m.distance_fade_max_distance = full


## A patch of burning ground. Few of the flames of a fire pit, as there can be many.
static func burning(r: float, lit: bool) -> Node3D:
	var n := flames(r * 0.7)
	var p: CPUParticles3D = n.get_child(0)
	p.amount = 16
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(r * 0.75, 0.05, r * 0.75)
	p.ready.connect(func(): p.emitting = true)
	_thin_near(p, 1.0, 3.5)
	n.get_child(1).visible = lit
	var black := Gear.mat(Color(0.07, 0.05, 0.04, 0.8))
	black.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Gear.add(n, Gear.cyl(r, r, 0.012, 14), Vector3.UP * 0.02, black).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## A strip on the ground where fire is about to rain down.
static func omen_line(a: Vector3, b: Vector3, wide: float, time: float) -> Node3D:
	var n := Node3D.new()
	var m := glow(Color(1.0, 0.3, 0.15, 0.28))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var long := a.distance_to(b)
	n.transform = Transform3D(Basis(Vector3.UP, atan2(a.x - b.x, a.z - b.z)), (a + b) * 0.5)
	Gear.add(n, Gear.box(wide * 2.0, 0.01, long), Vector3.ZERO, m)
	var edge := glow(Color(1.0, 0.45, 0.2, 0.9))
	edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for x in [-wide, wide]:
		Gear.add(n, Gear.box(0.09, 0.02, long), Vector3(x, 0, 0), edge)
	var run := Gear.add(n, Gear.box(wide * 2.0, 0.02, 0.4), Vector3(0, 0, long * 0.5), edge) # which way it comes
	run.create_tween().set_loops().tween_property(run, "position:z", -long * 0.5, time * 0.6).from(long * 0.5)
	for c in n.get_children():
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n
