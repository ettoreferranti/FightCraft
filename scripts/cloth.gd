class_name Cloth
## A thin sheet of cloth: a cape, the flap of a tabard, an apron, a skirt.
## A few chains of points hang from the body, drag through the air and rest on the legs.
## The graphics card bends the sheet along them and adds the folds, so it costs very little.

const N := 7 # points in a chain
const GRAVITY := 15.0
const PLAIN := 0
const TARTAN := 1
const LUCY := 2
const APRON := 3
const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 pts[28];
uniform bool ring = false;
uniform float side = 1.0; // 1 behind the body, -1 in front of it
uniform vec2 bulge = vec2(0.0); // how far the middle stands out, at the top and at the hem
uniform float fold = 0.015;
uniform float folds = 3.0;
uniform int pattern = 0;
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 col2 : source_color = vec4(1.0);
uniform vec2 size = vec2(0.5, 0.8); // at the hem
uniform float top = 0.5; // how wide it is where it hangs
uniform float blood = 0.0;
uniform vec4 flash : source_color = vec4(0.0);
varying float dip;

vec3 chain(int c, float v) {
	float at = clamp(v, 0.0, 1.0) * 6.0;
	int i = min(int(at), 5);
	float t = at - float(i);
	vec3 b = pts[c * 7 + i];
	vec3 d = pts[c * 7 + i + 1];
	vec3 a = i > 0 ? pts[c * 7 + i - 1] : b * 2.0 - d;
	vec3 e = i < 5 ? pts[c * 7 + i + 2] : d * 2.0 - b;
	return 0.5 * (2.0 * b + (d - a) * t + (2.0 * a - 5.0 * b + 4.0 * d - e) * t * t + (3.0 * b - a - 3.0 * d + e) * t * t * t);
}
float wave(float u, float v) {
	return sin(u * folds * TAU + 0.8 + v * 0.9) + (ring ? 0.0 : 0.45 * sin(u * folds * 1.7 * TAU + 2.0 - v * 1.4));
}
vec3 sheet(float u, float v) {
	if (ring) {
		float a = u * TAU;
		vec3 f = chain(0, v);
		vec3 r = chain(1, v);
		vec3 b = chain(2, v);
		vec3 l = chain(3, v);
		vec3 c = (f + r + b + l) * 0.25;
		float k = 1.0 + fold * wave(u, 0.0) * smoothstep(0.0, 0.7, v);
		return c + ((cos(a) > 0.0 ? f : b) - c) * pow(abs(cos(a)), 0.55) * k + ((sin(a) > 0.0 ? r : l) - c) * pow(abs(sin(a)), 0.55) * k;
	}
	vec3 a = chain(0, v);
	vec3 b = chain(1, v);
	vec3 down = chain(0, v + 0.06) - chain(0, v - 0.06) + chain(1, v + 0.06) - chain(1, v - 0.06);
	vec3 way = normalize(cross(b - a, down)) * -side;
	float m = 1.0 - pow(2.0 * u - 1.0, 2.0);
	return mix(a, b, u) + way * (mix(bulge.x, bulge.y, v) * m + fold * wave(u, v) * smoothstep(0.0, 0.8, v));
}
void vertex() {
	vec3 p = sheet(UV.x, UV.y);
	vec3 du = sheet(UV.x + 0.02, UV.y) - sheet(UV.x - 0.02, UV.y);
	vec3 dv = sheet(UV.x, UV.y + 0.03) - sheet(UV.x, UV.y - 0.03);
	VERTEX = p;
	NORMAL = normalize(cross(du, dv)) * (ring ? 1.0 : -side);
	dip = wave(UV.x, ring ? 0.0 : UV.y) * smoothstep(0.0, 0.8, UV.y);
}
float hash(vec2 p) {
	p = fract(p * vec2(0.3183, 0.3678) + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * (p.x + p.y));
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float paw(vec2 p) {
	float d = length(p * vec2(0.9, 1.15)) - 0.034;
	for (int i = 0; i < 4; i++) {
		float a = (float(i) - 1.5) * 0.52;
		d = min(d, length(p - vec2(sin(a), -cos(a)) * 0.055) - 0.014);
	}
	return d;
}
void fragment() {
	vec2 at = UV * size;
	vec3 c = col.rgb;
	float edge = ring ? size.y - at.y : min(min(at.x, size.x - at.x), size.y - at.y);
	if (pattern == 1) {
		vec2 g = abs(fract(vec2(UV.x * 10.0, UV.y * 3.2)) - 0.5);
		c = mix(c, c * 0.62, 0.5 * step(0.25, g.x) + 0.5 * step(0.25, g.y));
		c = mix(c, col2.rgb, max(step(g.x, 0.045), step(g.y, 0.05)) * 0.9);
	} else if (pattern == 2) {
		vec2 h = vec2((UV.x - 0.5) * mix(top * 1.12, size.x, UV.y), at.y);
		float m = length(h - vec2(0.0, 0.315)) - 0.15;
		m = min(m, min(paw(h - vec2(-0.13, 0.56)), min(paw(h - vec2(0.1, 0.65)), paw(h - vec2(-0.06, 0.78)))));
		c = mix(c, vec3(0.96, 0.88, 0.72), 1.0 - smoothstep(-0.002, 0.002, m));
		c = mix(c, col2.rgb, step(edge, 0.022));
	} else if (pattern == 3) {
		vec2 q = abs(at - vec2(size.x * 0.5, size.y * 0.42)) - vec2(0.1, 0.065);
		c = mix(c, col2.rgb, step(max(q.x, q.y), 0.0));
	} else {
		c = mix(c, col2.rgb, step(edge, 0.022));
	}
	c *= 1.0 + 0.1 * dip + 0.05 * (noise(at * 260.0) - 0.5); // folds and weave
	c *= FRONT_FACING ? 1.0 : 0.72;
	float n = noise(at * 16.0 + 7.0) * 0.7 + noise(at * 42.0) * 0.3;
	float e = mix(0.74, 0.55, blood);
	float wet = blood > 0.01 ? smoothstep(e, e + 0.04, n) * 0.93 : 0.0;
	ALBEDO = mix(mix(c, vec3(0.2, 0.005, 0.004), wet), flash.rgb, flash.a);
	EMISSION = flash.rgb * flash.a;
	ROUGHNESS = mix(0.92, 0.3, wet);
	SPECULAR = 0.25;
}
"""
static var _shader: Shader
static var _sheets := {}

var node := MeshInstance3D.new()
var _m := ShaderMaterial.new()
var _body: Node3D
var _pins: Array # where the chains start, on the body
var _side: float
var _length: float
var _flare: float # how much wider the hem is, to each side
var _bulge: Vector2
var _hips: float
var _leg: float # how thick the legs are
var _at: Array = [] # points of each chain in the world, and how fast they move
var _v: Array = []
var _shape := PackedVector3Array() # the same on the body, for the graphics card
var _clock := randf() * 9.0
var _due := 0.0
var _with: Array = [] # how fast the body moves where each chain hangs


## side: 1 hangs behind the body, -1 in front, 0 goes all around.
## pins: left and right corner; or front, right, back and left when it goes around.
func _init(body: Node3D, side: float, pins: Array, length: float, flare: float, hips: float, leg: float, look: Dictionary) -> void:
	_body = body
	_side = side
	_pins = pins
	_length = length
	_flare = flare
	_hips = hips
	_leg = leg
	_bulge = look.get("bulge", Vector2.ZERO)
	if not _shader:
		_shader = Shader.new()
		_shader.code = SHADER
	_m.shader = _shader
	_m.set_shader_parameter("ring", side == 0.0)
	_m.set_shader_parameter("side", side)
	for k in look:
		_m.set_shader_parameter(k, look[k])
	var top: float = absf(pins[1].x - pins[0].x)
	var wide := top + flare * 2.0 if side != 0.0 else 1.0
	_m.set_shader_parameter("top", top)
	_m.set_shader_parameter("size", Vector2(wide, length))
	node.mesh = _sheet(side)
	node.material_override = _m
	node.custom_aabb = AABB(Vector3(-1.2, -1.3, -1.2), Vector3(2.4, 2.6, 2.4))
	node.set_meta("cloth", true)
	body.add_child(node)
	_shape.resize(28)
	_hang()


## A flat grid; the shader puts it in place.
static func _sheet(side: float) -> ArrayMesh:
	if _sheets.has(side):
		return _sheets[side]
	var cols := 32 if side == 0.0 else 14
	var rows := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in rows + 1:
		for x in cols + 1:
			st.set_uv(Vector2(float(x) / cols, float(y) / rows))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(float(x) / cols, -float(y) / rows, 0))
	for y in rows:
		for x in cols:
			var a := y * (cols + 1) + x
			var b := a + cols + 1
			for i in ([a, a + 1, b, a + 1, b + 1, b] if side > 0.0 else [a, b, a + 1, a + 1, b, b + 1]):
				st.add_index(i)
	_sheets[side] = st.commit()
	return _sheets[side]


## Which way chain c faces, away from the body.
func _out(c: int) -> Vector3:
	return Vector3(0, 0, _side) if _side != 0.0 else [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][c]


## Straight down, before it has moved at all.
func _hang() -> void:
	_at.clear()
	_v.clear()
	_with.clear()
	var there := _body.global_transform if _body.is_inside_tree() else Transform3D.IDENTITY
	for c in _pins.size():
		var line := PackedVector3Array()
		for i in N:
			line.append(there * _rest(c, i))
		_at.append(line)
		var still := PackedVector3Array()
		still.resize(N)
		_v.append(still)
		_with.append(Vector3.ZERO)
	_show(there.affine_inverse())


func _rest(c: int, i: int) -> Vector3:
	var k := float(i) / (N - 1)
	var wide := Vector3(signf(_pins[c].x), 0, 0) if _side != 0.0 else _out(c)
	return _pins[c] + Vector3.DOWN * _length * k + wide * _flare * k


func _show(to_body: Transform3D) -> void:
	for c in _at.size():
		for i in N:
			_shape[c * N + i] = to_body * _at[c][i]
	_m.set_shader_parameter("pts", _shape)


## legs: hip, knee and ankle of both legs, as seen from the body. ground: how high the ground is.
func step(dt: float, legs: Array, ground: float) -> void:
	_due += dt
	if _due < 0.0155: # sixty times a second is plenty; in between it simply moves along with the body
		return
	dt = minf(_due, 0.034)
	_due = 0.0
	_clock += dt
	var there := _body.global_transform
	var to_body := there.affine_inverse()
	var grown := there.basis.y.length()
	if (there * (_pins[0] as Vector3)).distance_to(_at[0][0]) > 1.5 * grown: # put somewhere else
		_hang()
		return
	var low := (to_body.basis * Vector3.DOWN).normalized()
	var link := _length / (N - 1) * grown
	var soft := 1.0 - exp(-dt * (9.0 if _side != 0.0 else 16.0))
	for c in _at.size():
		var at: PackedVector3Array = _at[c]
		var v: PackedVector3Array = _v[c]
		var out := _out(c)
		var held := there * (_pins[c] as Vector3)
		_with[c] = _with[c].lerp(((held - at[0]) / dt).limit_length(12.0), 0.4)
		var with: Vector3 = _with[c]
		var rise := 0.08 + clampf((-with.y - 2.0) / 7.0, 0.0, 0.75) # it flies up only when you fall
		at[0] = held
		var away := (there.basis * out).normalized()
		var along := (there.basis * Vector3(out.z, 0, -out.x)).normalized()
		for i in range(1, N):
			var k := float(i) / (N - 1)
			var was := at[i]
			var push := v[i] * -1.8 # the air holds it back
			push.y = minf(push.y, GRAVITY * 0.8) - GRAVITY
			var going := minf(v[i].length(), 7.0)
			push += there.basis.z * sin(_clock * 11.0 - i * 1.1 + c * 0.5) * going * 0.9
			var p := was + (v[i] + push * dt) * dt
			p = at[i - 1] + (p - at[i - 1]).normalized() * link
			v[i] = ((p - was) / dt)# before the legs push it, or they would kick it up like a ball
			v[i] = with + (v[i] - with).limit_length(8.0)
			v[i] -= along * (v[i] - with).dot(along) * soft
			var on := to_body * p
			var above := to_body * at[i - 1]
			var rest := _rest(c, i)
			var least := _in_the_way(on.y, legs, c)
			if _side != 0.0:
				on.x += (rest.x - on.x) * soft
				least -= lerpf(_bulge.x, _bulge.y, k) * 0.7
			else:
				on += out * (rest.dot(out) - on.dot(out)) * soft * 0.6
				var across := Vector3(out.z, 0, -out.x)
				on -= across * on.dot(across) * soft
				least += 0.075
			var from := on - above
			if on.dot(out) < least: # lay it over the leg, as long as before
				var far := minf(least - above.dot(out), _length / (N - 1) * 0.95)
				var other := from - out * from.dot(out)
				other -= low * minf(other.dot(low) * 2.0, 0.0) # never folded upwards
				if other.length() < 0.001:
					other = low
				from = out * far + other.normalized() * sqrt(maxf(pow(_length / (N - 1), 2) - far * far, 0.0))
				on = above + from
				v[i] += away * maxf((with - v[i]).dot(away), 0.0) # it lies still there
			from = on - above
			var up := -from.dot(low) / (_length / (N - 1))
			if up > rise:
				var flat := from + low * from.dot(low) * -1.0
				on = above + (flat.normalized() * sqrt(1.0 - rise * rise) - low * rise) * _length / (N - 1)
				v[i] += Vector3.DOWN * maxf(v[i].y - with.y, 0.0)
			p = there * on
			p = at[i - 1] + (p - at[i - 1]).normalized() * link
			p.y = maxf(p.y, ground + 0.02)
			at[i] = p
		_at[c] = at
		_v[c] = v
	_show(to_body)


## How far hips and legs stick out towards chain c at this height.
func _in_the_way(y: float, legs: Array, c: int) -> float:
	var sideways := _side == 0.0 and c % 2 == 1
	var way := _side if _side != 0.0 else (-1.0 if c in [0, 3] else 1.0)
	var most := _hips * (1.05 if sideways else 0.74) + 0.012 if y > -0.12 else -9.0
	for k in legs.size():
		if _side != 0.0 and k != c: # each edge minds its own leg
			continue
		for j in 2:
			var a: Vector3 = legs[k][j]
			var b: Vector3 = legs[k][j + 1]
			if y <= a.y + 0.03 and y >= b.y - 0.03:
				var p := a.lerp(b, clampf((a.y - y) / maxf(a.y - b.y, 0.01), 0.0, 1.0))
				most = maxf(most, (p.x if sideways else p.z) * way + _leg)
	return most


## A place on the cloth, seen from the body: x across, from the middle; and which way it faces there.
func spot(i: int) -> Transform3D:
	var mid := (_shape[i] + _shape[N + i]) * 0.5
	var down := (_shape[i + 1] + _shape[N + i + 1] - _shape[i - 1] - _shape[N + i - 1]).normalized()
	var across := (_shape[N + i] - _shape[i]).normalized()
	var way := across.cross(-down).normalized()
	return Transform3D(Basis(-down.cross(way), -down, way).orthonormalized(), mid + way * lerpf(_bulge.x, _bulge.y, float(i) / (N - 1)))


func stain(blood: float) -> void:
	_m.set_shader_parameter("blood", blood)


func flash(col: Color) -> void:
	_m.set_shader_parameter("flash", col)
