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
var _spin := 0.0 # where a whirled weapon points
var _lead := Vector3.ZERO # where its chain is flung
var _smooth: Array = []
var _lean := Vector3.ZERO
var _last_at := Vector3.ZERO
# Arms and legs have an elbow or knee. A pose says where the hand or foot points
# (the limb's rotation) and how far it reaches; the joint follows from that.
const ARM := 0.56
const LEG := 0.8
const HIP := 0.85
const ANKLE := 0.05
var _bones := {} # limb -> {upper, lower, foot, length, fold}
var _reach := [ARM, ARM, LEG, LEG] # right arm, left arm, right leg, left leg
var _reach_now: Array = []
var _cloths: Array = [] # capes, skirts, flaps
var _portrait: Node3D # Lucy's face on her cloak
var _cape_a := 0.0
var _cape_b := 0.0
var _vy := 0.0
var _fall := 0.0
var _air := 0.0
var _was_grounded := true
var _kick := 0.0 # just pushed off the ground
var _dip := 0.0 # knees absorbing a landing
var _dip_v := 0.0
var _planted := 1.0
var _gait := 0.0
var _clock := randf() * 10.0
var _look := {}
# Running: one leg over a whole stride as [time, angle, reach], landing at 0, pushing off at 0.3.
# The other leg is half a stride later, so twice per stride both feet are in the air.
const RUN := [[0.0, 24.0, 0.76], [0.3, -34.0, 0.8], [0.42, -36.0, 0.62], [0.57, -10.0, 0.4], [0.72, 22.0, 0.42], [0.86, 36.0, 0.58]]
var _running := 0.0
# Skating: one leg over a whole stroke as [time, forward, outward, lifted]: glide on it, push it out
# to the side, lift it and bring it back. The other leg is half a stroke later.
const SKATE := [[0.0, 12.0, 0.0, 0.0], [0.45, 4.0, 7.0, 0.0], [0.74, -20.0, 36.0, 0.0], [0.88, -26.0, 20.0, 1.0], [1.0, 12.0, 0.0, 0.0]]
var on_ice := false # set by the fighter
var _skating := 0.0
var _bend_in := 0.0 # leaning into a turn
var _pushing := 0.0 # else just coasting on both feet
var _pace := 0.0
var _hips := 0.0 # height of the hips while running
var _hips_now := 0.0
var _swinging := [0.0, 0.0] # which foot is off the ground while running
var _movers: Array = [] # parts of hats, hair and wings that move: [node, how, side]
var _thick := 1.0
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


## `show`: a plain grey mannequin on which only this row of the workbench has its colours.
func setup(l: Dictionary, color: Color, show := "") -> void:
	for c in get_children():
		c.free()
	_points.clear()
	_links.clear()
	_trail_pts.clear()
	_smooth.clear()
	_reach_now.clear()
	_bones.clear()
	_movers.clear()
	_chain_head = null
	_meshes.clear()
	loadout = l
	team = color
	st = Gear.stats(l)
	var tier: int = l.armor
	var cloth := Gear.mat(color)
	var armor := Gear.mat(Gear.part(l, "armor").col, 0.85 if tier >= 2 else 0.0)
	_look = Wardrobe.clean(l.get("look"))
	var tone := Wardrobe.pick(_look, "skin")
	var skin := Gear.mat(tone.col, tone.get("metal", 0.0))
	var dark := Gear.mat(Color("352a24"))
	var suit := color # what the clothes are dyed in
	var grey := Gear.mat(Color("bdbab4"))
	if show:
		dark = Gear.mat(Color("a3a09a"))
		if show != "armor":
			armor = grey
		if show != "skin":
			skin = grey
		if show not in ["armor", "outfit", "color"]:
			suit = grey.albedo_color
			cloth = grey
	var bulk := 1.0 + tier * 0.06
	var body: Vector3 = Wardrobe.pick(_look, "body").shape
	var build: Vector3 = Wardrobe.pick(_look, "build").shape
	var wide := Vector3(0.26 * body.x * build.x, 0.19 * body.y * build.y, 0.2 * body.z * lerpf(1.0, build.y, 0.8)) * bulk # shoulders, waist, hips
	_thick = build.z
	_body = _pivot(self, Vector3(0, 0.85, 0))
	Gear.add(_body, Gear.cyl(wide.x, wide.y, 0.46, 14), Vector3(0, 0.33, 0), armor).scale.z = 0.62
	Gear.add(_body, Gear.ball(wide.x), Vector3(0, 0.55, 0), armor).scale = Vector3(1, 0.35, 0.62) # shoulders
	Gear.add(_body, Gear.cyl(wide.y, wide.z, 0.16, 14), Vector3(0, 0.02, 0), dark).scale.z = 0.72
	Gear.add(_body, Gear.cyl(wide.y + 0.015 * bulk, wide.y + 0.015 * bulk, 0.08, 24), Vector3(0, 0.08, 0), dark).scale.z = 0.86 if _look.build == 3 else 0.82
	var front := cloth if _look.outfit in [2, 3, 4] else armor
	if _look.body == 1:
		Gear.add(_body, Gear.ball(wide.x * 0.72), Vector3(0, 0.42, -wide.x * 0.3), front).scale = Vector3(1, 0.62, 0.62)
	if _look.build == 3: # a proud belly
		Gear.add(_body, Gear.ball(wide.y * 1.12), Vector3(0, 0.2, -0.03), front).scale = Vector3(1, 0.9, 0.86)
	_cloths.clear()
	_portrait = null
	Wardrobe.add_outfit(_body, _look, suit, wide, 0.72 if _look.build != 3 else 0.88, _cloths, 0.088 * _thick + 0.02)
	if _look.back in [0, 7]:
		_add_cape(wide, cloth.albedo_color if _look.back == 0 else suit)
	Wardrobe.add_back(_body, _look, color, wide.x * 0.62, _movers)
	_head = _pivot(_body, Vector3(0, 0.6, 0))
	Gear.add(_head, Gear.ball(0.17), Vector3(0, 0.17, 0), skin)
	Gear.add(_head, Gear.cyl(0.075, 0.085, 0.12), Vector3(0, -0.01, 0), skin) # neck
	var hat := Wardrobe.pick(_look, "hat")
	if not hat.has("face"):
		if show in ["", "face", "skin"]:
			Wardrobe.add_face(_head, _look)
		Wardrobe.add_beard(_head, _look, _movers)
		if show in ["", "hair", "hair_color"]:
			Wardrobe.add_hair(_head, _look, hat.has("covers"), _movers)
	if _look.hat > 0:
		Wardrobe.add_hat(_head, _look, color, _movers)
	elif tier == 0:
		Gear.add(_head, Gear.cyl(0.0, 0.19, 0.3), Vector3(0, 0.36, 0.03), cloth, Vector3(-12, 0, 0))
	elif tier == 1:
		Gear.add(_head, Gear.cyl(0.12, 0.19, 0.16), Vector3(0, 0.3, 0), armor)
	else:
		Gear.add(_head, Gear.cyl(0.08 if tier == 2 else 0.17, 0.2, 0.2), Vector3(0, 0.32, 0), armor)
		Gear.add(_head, Gear.box(0.04, 0.2, 0.04), Vector3(0, 0.2, -0.18), armor)
	if tier == 3 and _look.hat == 0:
		Gear.add(_head, Gear.cyl(0.2, 0.2, 0.16), Vector3(0, 0.07, 0), armor)
		Gear.add(_head, Gear.box(0.05, 0.22, 0.34), Vector3(0, 0.48, 0.04), cloth) # plume
	_arm_r = _limb(_body, Vector3(wide.x + 0.05 * bulk, 0.52, 0), armor, skin, ARM, tier)
	_arm_l = _limb(_body, Vector3(-wide.x - 0.05 * bulk, 0.52, 0), armor, skin, ARM, tier)
	var apart := 0.13 * lerpf(1.0, wide.z / (0.2 * bulk), 0.6)
	_leg_r = _limb(self, Vector3(apart, 0.85, 0), armor, armor, LEG, 0)
	_leg_l = _limb(self, Vector3(-apart, 0.85, 0), armor, armor, LEG, 0)
	for leg in [_leg_r, _leg_l]:
		Wardrobe.add_shoes(_bones[leg].lower, _bones[leg].foot, _look, suit, skin, grey if show and show not in ["color", "shoes"] else null, LEG * 0.5, _thick * 1.2, 1.0 if leg == _leg_r else -1.0)
	_grip = _pivot(_arm_r, Vector3(0, -0.56, 0))
	var weapon := Gear.build_weapon(l)
	_grip.add_child(weapon)
	_grip.visible = show in ["", "handle", "head", "material", "extra", "ranged"]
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
	shield.position = Vector3(0, -0.17, -0.12)
	shield.rotation_degrees.x = -80
	_bones[_arm_l].lower.add_child(shield)
	if not _skin_shader:
		_skin_shader = Shader.new()
		_skin_shader.code = SKIN
	_skin.shader = _skin_shader
	_merge(self)
	_find_meshes()


func _on_back(w: Node3D) -> void:
	w.position = Vector3(0.05, 0.3, 0.24 if _look.back in [0, 7] else 0.2)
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


## Christmas outfits: "hat" for players, "santa", "schmutzli" and "elf" for computer fighters.
func dress_up(costume: String) -> void:
	if costume == "schmutzli":
		_dress_schmutzli()
		return
	var red := Gear.mat(Color("c4161c"))
	var white := Gear.mat(Color("fbfbff"))
	var cloth := Gear.mat(Color("1f7a3a")) if costume == "elf" else red
	if costume in ["santa", "elf"]:
		for c in _head.get_children() + _body.get_children():
			if c is MeshInstance3D or c == _portrait:
				c.visible = false
		for m in _movers:
			m[0].visible = false
		_movers.clear()
		for c: Cloth in _cloths:
			c.node.free()
		_cloths.clear()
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
			var half: float = _bones[limb].length * 0.5
			Gear.add(_bones[limb].upper, Gear.cyl(0.11, 0.1, half + 0.04, 10), Vector3(0, -half * 0.5, 0), cloth)
			Gear.add(_bones[limb].lower, Gear.cyl(0.1, 0.09, half * 0.6, 10), Vector3(0, -half * 0.3, 0), cloth)
			Gear.add(_bones[limb].lower, Gear.cyl(0.11, 0.11, 0.07, 10), Vector3(0, -half * 0.62, 0), white)
	if costume == "santa":
		var beard := Gear.add(_head, Gear.ball(0.17), Vector3(0, 0.02, -0.12), white)
		beard.scale = Vector3(1.0, 1.25, 0.6)
		Gear.add(_head, Gear.box(0.2, 0.04, 0.06), Vector3(0, 0.1, -0.18), white)
		_candy_cane()
	if costume == "hat" and _look.hat > 0: # their own hat is festive enough
		return
	var up := 0.3 if costume in ["santa", "elf"] else 0.33
	Gear.add(_head, Gear.cyl(0.215, 0.215, 0.08, 16), Vector3(0, up - 0.02, 0), white)
	Gear.add(_head, Gear.cyl(0.07, 0.205, 0.26, 14), Vector3(0, up + 0.13, 0.02), cloth, Vector3(8, 0, 0))
	Gear.add(_head, Gear.cyl(0.02, 0.075, 0.24, 10), Vector3(0.07, up + 0.28, 0.08), cloth, Vector3(30, 0, -50))
	Gear.add(_head, Gear.ball(0.06), Vector3(0.17, up + 0.31, 0.14), white)
	scale = Vector3.ONE * {"santa": 1.12, "elf": 0.85}.get(costume, 1.0)
	_merge(self)
	_find_meshes()


## Santa's companion from Switzerland: a dark hooded robe, a grey beard, a sack and a birch switch.
func _dress_schmutzli() -> void:
	var was := team
	var l := loadout.duplicate()
	l.look = Wardrobe.DEFAULT.merged({"hat": 1, "hair": 0, "hair_color": 5, "face": 0, "beard": 3, "outfit": 2, "color": 2, "shoes": 2, "back": 1}, true)
	setup(l, Color("573c2b"))
	team = was
	var robe := Gear.mat(Color("573c2b"), 0.0, 1.0)
	var shade := Gear.mat(Color("34221a"), 0.0, 1.0)
	var rope := Gear.mat(Color("c9ae7c"), 0.0, 1.0)
	# the hood: open in front, with a thick rim and a tip that hangs down behind
	Gear.add(_head, Gear.ball(0.215), Vector3(0, 0.2, 0.055), robe).scale = Vector3(1.0, 1.1, 1.0)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.145
	rim.outer_radius = 0.21
	rim.rings = 24
	rim.ring_segments = 8
	Gear.add(_head, rim, Vector3(0, 0.19, -0.075), shade, Vector3(84, 0, 0)).scale = Vector3(1.0, 1.3, 1.12)
	Gear.add(_head, Gear.cyl(0.0, 0.13, 0.3, 12), Vector3(0, 0.33, 0.2), robe, Vector3(118, 0, 0))
	Gear.add(_body, Gear.cyl(0.12, 0.29, 0.14, 16), Vector3(0, 0.575, 0.05), robe).scale.z = 0.7 # over the shoulders
	Gear.add(_body, Gear.ball(0.295), Vector3(0, 0.55, 0), robe).scale = Vector3(1, 0.4, 0.68)
	for x in [-1.0, 1.0]: # bushy eyebrows
		Gear.add(_head, Gear.ball(0.03), Vector3(x * 0.062, 0.245, -0.15), Gear.mat(Color("9b9b9b"), 0.0, 1.0), Vector3(0, 0, x * 14)).scale = Vector3(1.5, 0.5, 0.7)
	for arm in [_arm_r, _arm_l]: # wide sleeves
		var half: float = _bones[arm].length * 0.5
		Gear.add(_bones[arm].upper, Gear.ball(0.135), Vector3(0, 0.0, 0), robe)
		Gear.add(_bones[arm].upper, Gear.cyl(0.115, 0.105, half + 0.04, 12), Vector3(0, -half * 0.5, 0), robe)
		Gear.add(_bones[arm].lower, Gear.cyl(0.1, 0.135, half * 0.75, 12), Vector3(0, -half * 0.36, 0), robe)
	# a rope for a belt, and the sack
	Gear.add(_head, Gear.cyl(0.095, 0.012, 0.36, 10), Vector3(0, -0.13, -0.185), Gear.mat(Color("a3a3a3"), 0.0, 1.0), Vector3(-6, 0, 0)).scale.z = 0.5 # the beard lies on the robe
	Gear.add(_body, Gear.cyl(0.235, 0.235, 0.045, 18), Vector3(0, 0.1, 0), rope).scale.z = 0.85
	Gear.add(_body, Gear.cyl(0.014, 0.018, 0.3, 6), Vector3(0.09, -0.06, -0.235), rope)
	var jute := Gear.mat(Color("a5875a"), 0.0, 1.0)
	Gear.add(_body, Gear.ball(0.25), Vector3(-0.04, 0.25, 0.34), jute).scale = Vector3(0.95, 1.1, 0.8)
	Gear.add(_body, Gear.cyl(0.09, 0.05, 0.12, 10), Vector3(-0.04, 0.56, 0.29), jute, Vector3(-15, 0, 0))
	Gear.add(_body, Gear.cyl(0.062, 0.062, 0.03, 10), Vector3(-0.04, 0.51, 0.3), rope)
	_switch()
	if _side_w and _side_l.head == 10:
		for c in _side_w.get_children():
			c.visible = false
		add_nut(_side_w, 0)
	scale = Vector3.ONE * 1.06
	_merge(self)
	_find_meshes()


## What Schmutzli throws: walnuts and mandarins.
static func add_nut(to: Node3D, i: int) -> void:
	if i % 2 == 0:
		Gear.add(to, Gear.ball(0.075), Vector3.ZERO, Gear.mat(Color("b07a44"), 0.0, 1.0)).scale = Vector3(0.9, 0.9, 1.15)
		Gear.add(to, Gear.cyl(0.078, 0.078, 0.012, 12), Vector3.ZERO, Gear.mat(Color("7c5230"), 0.0, 1.0), Vector3(0, 0, 90)).scale.z = 1.12
	else:
		Gear.add(to, Gear.ball(0.09), Vector3.ZERO, Gear.mat(Color("f08a1c"))).scale = Vector3(1.0, 0.85, 1.0)
		Gear.add(to, Gear.ball(0.02), Vector3(0, 0.075, 0), Gear.mat(Color("3f7d32"))).scale = Vector3(1.6, 0.5, 1.0)


## A bundle of birch twigs on a stick.
func _switch() -> void:
	if st.chain or st.ranged > 0.0:
		return
	for c in _main_w.get_children():
		c.visible = false
	var bark := [Gear.mat(Color("6b4a30"), 0.0, 1.0), Gear.mat(Color("8a6543"), 0.0, 1.0), Gear.mat(Color("4d3524"), 0.0, 1.0)]
	var top: float = st.tip
	var tied := top - 0.72 # where the twigs begin
	Gear.add(_grip, Gear.cyl(0.032, 0.036, tied + 0.45, 8), Vector3(0, (tied - 0.45) * 0.5, 0), bark[0])
	for i in 18:
		var a := i * 2.4
		var out := 3.0 + (i % 6) * 2.2 # degrees they stand away from the stick
		var long := 0.72 - (i % 4) * 0.07
		var foot := Vector3(cos(a), 0, sin(a)) * 0.025 + Vector3.UP * (tied - 0.06)
		var way := Vector3.UP.rotated(Vector3(sin(a), 0, -cos(a)), deg_to_rad(out))
		var twig := Gear.add(_grip, Gear.cyl(0.005, 0.012, long, 5), foot + way * long * 0.5, bark[i % 3])
		twig.basis = Basis(Quaternion(Vector3.UP, way))
	for y in [0.0, 0.05, 0.1]:
		Gear.add(_grip, Gear.cyl(0.05, 0.048, 0.022, 10), Vector3(0, tied + y - 0.02, 0), Gear.mat(Color("b3242a")))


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
	var half := length * 0.5
	var leg := length > 0.7
	var thick := (1.2 if leg else 1.0) * _thick
	var up := _pivot(n, Vector3.ZERO)
	Gear.add(up, Gear.ball(0.08 * thick), Vector3.ZERO, upper)
	Gear.add(up, Gear.cyl(0.078 * thick, 0.06 * thick, half, 10), Vector3(0, -half * 0.5, 0), upper)
	var low := _pivot(up, Vector3(0, -half, 0))
	Gear.add(low, Gear.ball(0.064 * thick), Vector3.ZERO, upper)
	Gear.add(low, Gear.cyl(0.06 * thick, 0.045 * thick, half, 10), Vector3(0, -half * 0.5, 0), lower)
	if pad >= 2:
		Gear.add(up, Gear.ball(0.13), Vector3(0, 0.02, 0), upper)
	var foot: Node3D = null
	if leg:
		foot = _pivot(low, Vector3(0, -half, 0))
	else:
		Gear.add(low, Gear.ball(0.062), Vector3(0, -half, 0), lower)
	_bones[n] = {"upper": up, "lower": low, "foot": foot, "length": length, "fold": 1.0 if leg else -1.0}
	return n


## Bends the elbow or knee so that the hand or foot is `reach` away from the shoulder or hip.
func _bend(limb: Node3D, reach: float) -> void:
	var bone: Dictionary = _bones[limb]
	var a := acos(clampf(reach / bone.length, 0.2, 1.0)) * float(bone.fold)
	bone.upper.rotation.x = a
	bone.lower.rotation.x = -2.0 * a
	if bone.foot: # soles stay flat on the ground, toes hang down in the air
		var flat := clampf(-(limb.rotation.x - a) + _body_tilt(), -1.1, 1.1)
		bone.foot.rotation.x = lerpf(-0.5, flat, _planted * (1.0 - float(_swinging[0 if limb == _leg_r else 1]) * _running))


func _body_tilt() -> float:
	return -rotation.x


## Joins all small shapes that move together into one, so that there is far less to draw.
func _merge(parent: Node3D) -> void:
	var groups := {} # how shiny it is -> shapes
	for c in parent.get_children():
		if c == _trail or c.has_meta("cloth"):
			continue
		if c is MeshInstance3D:
			if not c.visible:
				c.free()
				continue
			var m: StandardMaterial3D = c.material_override
			var key := [m.metallic, m.roughness, m.emission if m.emission_enabled else Color.BLACK]
			groups.get_or_add(key, []).append(c)
		elif c is Node3D:
			_merge(c)
	for key in groups:
		var shapes: Array = groups[key]
		if shapes.size() < 2:
			continue
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var order := PackedInt32Array()
		for s: MeshInstance3D in shapes:
			var first := points.size()
			for k in s.mesh.get_surface_count():
				var a := s.mesh.surface_get_arrays(k)
				first = points.size()
				points.append_array(s.transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
				normals.append_array(Transform3D(s.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
				var c := PackedColorArray()
				c.resize(a[Mesh.ARRAY_VERTEX].size())
				var m: StandardMaterial3D = s.material_override
				c.fill(m.albedo_color)
				if m.vertex_color_use_as_albedo: # merged once already
					c = a[Mesh.ARRAY_COLOR]
				colors.append_array(c)
				for i in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
					order.append(first + i)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: StandardMaterial3D = shapes[0].material_override.duplicate()
		mat.albedo_color = Color.WHITE
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		Gear.add(parent, mesh, Vector3.ZERO, mat)
		for s in shapes:
			s.free()


func _find_meshes() -> void:
	_meshes = find_children("*", "MeshInstance3D", true, false)
	_meshes.erase(_trail)
	_cover()


func _cover() -> void:
	for m in _meshes:
		if m.has_meta("cloth"): # has its own
			continue
		m.material_overlay = _skin if _flash > 0.0 or _blood > 0.0 else null


## Covers the whole figure in one colour, for things that are still locked.
func shade(col: Color) -> void:
	_skin.set_shader_parameter("flash", col)
	for m in _meshes:
		m.material_overlay = null if m.has_meta("cloth") else _skin
	for c: Cloth in _cloths:
		c.flash(col)


func flash(col: Color) -> void:
	_flash = 1.0
	_flash_col = col
	_cover()


## Sliding sideways on the ice, so hard that it sprays.
func scraping() -> bool:
	var local := global_basis.inverse() * _lean
	return _skating > 0.5 and absf(local.x) > 2.2 and absf(local.x) > absf(local.z) * 1.2


## 0 to 1.
func skating() -> float:
	return _skating


## Everything on it grows too: hair, hats, beards.
func big_head() -> void:
	_head.scale = Vector3.ONE * 2.3


## How much blood covers the body, 0 to 1.
func bloody(amount: float) -> void:
	if absf(amount - _blood) < 0.005:
		return
	_blood = amount
	_skin.set_shader_parameter("blood", amount)
	for c: Cloth in _cloths:
		c.stain(amount)
	_cover()


## weapon_angle is in body space: 90 = straight up... 0 = forward, negative = down.
func _aim_weapon(arm_deg: float, weapon_angle: float) -> void:
	_arm_r.rotation_degrees.x = arm_deg
	# all three angles: what is left over from the frame before may describe the same pose the other way round, and then it flips
	_grip.rotation_degrees = Vector3(weapon_angle - 90.0 - arm_deg, 0, 0)


func strides() -> int:
	return int(_walk / PI + 0.5) # a foot lands when it is furthest ahead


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
	_momentum(dt, grounded, state)
	if _hold <= 0.0:
		for i in _smooth.size(): # targets are set from scratch, then eased towards
			_joints[i].quaternion = _smooth[i]
		_crouch = lerpf(_crouch, 1.0 if sneak else 0.0, 1.0 - exp(-dt * 14.0))
		_set_pose(state, t, heavy, speed, grounded, pitch, dt, dir, slide)
		if state != Fighter.DEAD:
			_recoil()
		var quick := 45.0 if state == Fighter.ATTACK else lerpf(20.0, 40.0, _running)
		var w := 1.0 - exp(-dt * quick)
		var eased := []
		for i in _joints.size():
			var goal: Quaternion = _joints[i].quaternion.normalized()
			eased.append(_smooth[i].slerp(goal, w).normalized() if _smooth else goal)
			_joints[i].quaternion = eased[i]
		_smooth = eased
		if _reach_now.is_empty():
			_reach_now = _reach.duplicate()
		for i in 4:
			_reach_now[i] = lerpf(_reach_now[i], _reach[i], w)
		_hips_now = lerpf(_hips_now, _hips, w)
		_stand(state, t)
		_sway(dt, state)
		var limbs := [_arm_r, _arm_l, _leg_r, _leg_l]
		for i in 4:
			_bend(limbs[i], _reach_now[i])
		_grip.position.y = -_reach_now[0]
	_hang_cloth(dt)
	_lead_chain(state, t, heavy, dir, dt)
	_swing_chain(dt)
	_draw_trail(state, t, heavy)
	if holding_side and loadout.head == 6 and state != Fighter.ATTACK:
		Gear.pull_bow(_side_w, 0.0)


## Which way the chain is flung while whirling and striking (zero: it swings freely).
func _lead_chain(state: int, t: float, heavy: bool, dir: int, dt: float) -> void:
	_lead = Vector3.ZERO
	if state != Fighter.ATTACK or dir not in [Fighter.WHIRL, Fighter.LASH]:
		return
	if dir == Fighter.WHIRL:
		_spin += dt * lerpf(7.0, 13.0, smoothstep(0.0, 1.0, t))
		_lead = Vector3(sin(_spin - 0.45), -0.4, cos(_spin - 0.45)).normalized()
		return
	var k := Fighter.heavy_time(st, heavy)
	if t < (Fighter.LASH_T[0] + Fighter.LASH_T[1]) * k + 0.05:
		var turn := lerpf(2.6, -0.12, ease(clampf(t / (Fighter.LASH_T[0] * k), 0, 1), 2.0))
		_lead = Vector3(0, sin(turn), -cos(turn))


func _hang_cloth(dt: float) -> void:
	if _cloths.is_empty() or not is_inside_tree() or dt <= 0.0:
		return
	var from := _body.global_transform.affine_inverse()
	var legs := []
	for leg in [_leg_l, _leg_r]:
		legs.append([from * leg.global_position, from * _bones[leg].lower.global_position, from * _bones[leg].foot.global_position])
	var ground: float = get_parent_node_3d().global_position.y if get_parent_node_3d() is Fighter else global_position.y - position.y - 9.0
	for c: Cloth in _cloths:
		c.step(dt, legs, ground)
	if _portrait:
		_portrait.transform = _cloths[-1].spot(2)


func _add_cape(wide: Vector3, col: Color) -> void:
	var x := wide.x * 0.92
	var back := Wardrobe._torso(0.0, 0.5, wide, _look, false) + 0.03
	var look := {"col": col, "col2": col.darkened(0.25), "bulge": Vector2(back - 0.02, 0.07), "fold": 0.028, "folds": 2.6}
	if _look.back == 7:
		look.merge({"col2": col.lightened(0.55), "pattern": Cloth.LUCY, "fold": 0.01, "folds": 1.7}, true)
	var over: float = {1: 0.05, 2: 0.09}.get(_look.outfit, 0.0) # outside the skirt
	_cloths.append(Cloth.new(_body, 1.0, [Vector3(-x, 0.575, 0.02), Vector3(x, 0.575, 0.02)], 0.96, 0.09, wide.z + over, 0.088 * _thick + 0.02 + over, look))
	var collar := TorusMesh.new()
	collar.inner_radius = 0.085
	collar.outer_radius = 0.145
	collar.rings = 20
	collar.ring_segments = 8
	Gear.add(_body, collar, Vector3(0, 0.61, 0.015), Gear.mat(col.darkened(0.12), 0.0, 0.92), Vector3(8, 0, 0)).scale = Vector3(1.15, 0.8, 1.0)
	Gear.add(_body, Gear.ball(0.026), Vector3(0, 0.6, -0.128), Gear.mat(Color("d6a63a"), 1.0)).scale.z = 0.5
	if _look.back == 7:
		_portrait = _pivot(_body, Vector3.ZERO)
		Wardrobe.add_lucy(_portrait)


## The hips sit as high as the straighter leg allows, so a foot is always on the ground
## and every step, crouch and landing moves the whole body.
func _stand(state: int, t: float) -> void:
	var hips := -9.0
	for i in 2:
		var leg: Node3D = [_leg_r, _leg_l][i]
		hips = maxf(hips, -(leg.quaternion * Vector3.DOWN).y * _reach_now[2 + i])
	if state == Fighter.IDLE:
		hips = lerpf(hips, _hips_now, _running)
	var y := lerpf(-0.24 * _kick, hips + ANKLE - HIP, _planted)
	if state == Fighter.DEAD:
		y = lerpf(y, 0.15, ease(clampf(t * 2.2, 0, 1), 2.0))
	position.y = y


## What the body does because of how it moves: pushing off, falling, landing, flying cloth.
func _momentum(dt: float, grounded: bool, state: int) -> void:
	_clock += dt
	if not is_inside_tree() or dt <= 0.0:
		return
	var v := (global_position - _last_at) / dt
	_last_at = global_position
	if v.length() > 25.0:
		v = Vector3.ZERO
	var pull := (global_basis.inverse() * (v - _lean)).x * 7.0 # how hard it is pulled to its right
	_bend_in = lerpf(_bend_in, clampf(pull * 0.055, -0.42, 0.42), 1.0 - exp(-dt * 9.0))
	_lean = _lean.lerp(v, 1.0 - exp(-dt * 7.0))
	_vy = lerpf(_vy, v.y, 1.0 - exp(-dt * 25.0))
	if grounded:
		if not _was_grounded and _air > 0.12:
			_dip_v += clampf(-_fall, 2.0, 13.0) * 0.75
		_air = 0.0
		_fall = 0.0
	else:
		if _was_grounded and v.y > 2.0:
			_kick = 1.0
		_air += dt
		_fall = minf(_fall, _vy)
	_was_grounded = grounded
	_kick *= exp(-dt * 13.0)
	var firm := grounded and state != Fighter.CLIMB
	_planted = lerpf(_planted, 1.0 if firm else 0.0, 1.0 - exp(-dt * (30.0 if firm else 18.0)))
	var left := minf(dt, 0.05)
	while left > 0.0:
		var h := minf(left, 0.008)
		_dip_v += (-_dip * 170.0 - _dip_v * 19.0) * h
		_dip = clampf(_dip + _dip_v * h, -0.03, 0.34)
		left -= h
	# long hair trails behind, its end a moment later
	var local := global_basis.inverse() * _lean
	var blow := clampf(-local.z * 0.13, -0.05, 0.95) + clampf(-_vy * 0.13, -0.15, 1.3)
	blow += sin(_clock * 9.0) * 0.05 * clampf(_lean.length() / 4.0, 0.15, 1.0)
	_cape_a = lerpf(_cape_a, -blow - 0.1, 1.0 - exp(-dt * 9.0))
	_cape_b = lerpf(_cape_b, _cape_a, 1.0 - exp(-dt * 6.0))
	_move_parts(dt)


## Hair and beards swing, wings flap, propellers spin.
func _move_parts(dt: float) -> void:
	var going := clampf(_lean.length() / 6.0, 0.0, 1.3)
	var flying := clampf(_air * 6.0, 0.0, 1.0)
	for m in _movers:
		var n: Node3D = m[0]
		var side: float = m[2]
		match m[1]:
			"dangle":
				n.rotation.x = clampf(_cape_b - _cape_a * 0.4 + 0.05, -1.4, 0.3) * side + sin(_clock * 8.0) * 0.06 * going
			"sway":
				n.rotation.x = sin(_clock * 9.0 + side) * 0.16 * going + _vy * -0.03
			"flap":
				n.rotation.z = side * (0.1 + flying * (0.9 + 0.7 * sin(_clock * 42.0)))
			"wing":
				n.rotation.y = -side * (0.35 + 0.1 * sin(_clock * 2.2) + going * 0.25 + flying * 0.55 * sin(_clock * 24.0))
			"wag": # happier the faster you go
				n.rotation.z = sin(_clock * (7.0 + 9.0 * going)) * (0.35 + 0.3 * going)
			"tilt": # now and then she tilts her head
				n.rotation.z = smoothstep(0.3, 0.7, sin(_clock * 0.9)) * 0.35
				n.rotation.y = sin(_clock * 0.53) * 0.3
			"spin":
				n.rotation.y = fmod(n.rotation.y + dt * (2.5 + going * 22.0 + flying * 14.0), TAU)
			"wind":
				n.rotation.z = fmod(n.rotation.z + dt * (0.7 + going * 5.0), TAU)
			"bob":
				n.position.y = n.get_meta("rest", n.position.y) if n.has_meta("rest") else n.position.y
				if not n.has_meta("rest"):
					n.set_meta("rest", n.position.y)
				n.position.y += side * (absf(sin(_walk)) * 0.035 * minf(going, 1.0) + clampf(-_vy * 0.022, 0.0, 0.12))
				n.rotation.z = sin(_clock * 1.7) * 0.05 + sin(_walk) * 0.09 * going
			"flicker":
				n.scale = Vector3(1, 1.0 + 0.18 * sin(_clock * 17.0) + 0.1 * sin(_clock * 31.0), 1)
				n.rotation.x = -_cape_a * 0.4


func _recoil() -> void:
	_body.rotation += _jolt
	_head.rotation.x += (_jolt.x - _whip.x) * -1.2
	_head.rotation.z = (_jolt.z - _whip.z) * -1.2
	_arm_l.rotation.x -= _whip.x * 1.5
	_arm_l.rotation.z -= absf(_whip.x) * 1.2
	_arm_r.rotation.z += absf(_whip.x) * 0.8
	for i in [2, 3]: # knees give way
		_reach[i] -= minf(_jolt.length() * 0.18, 0.12)


## Lean into acceleration and turns, so running has some weight.
func _sway(dt: float, state: int) -> void:
	if not is_inside_tree() or dt <= 0.0:
		return
	if state != Fighter.DEAD:
		var local := global_basis.inverse() * _lean
		rotation.x += clampf(local.z * 0.022, -0.2, 0.2)
		rotation.z += clampf(-local.x * 0.03, -0.22, 0.22) * (1.0 - _skating) - _bend_in * _skating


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
	if _lead != Vector3.ZERO and _points: # led by the hand, not left to itself
		var from := _chain_anchor()
		var link := Gear.loose_length(loadout) / Gear.CHAIN_LINKS
		_before = _points.duplicate()
		for i in _points.size():
			_points[i] = _points[i].lerp(from + global_basis.orthonormalized() * _lead * link * i, 1.0 - exp(-dt * 40.0)) if i > 0 else from
		for i in range(1, _points.size()): # links do not stretch
			_points[i] = _points[i - 1] + (_points[i] - _points[i - 1]).normalized() * link
		var pace := clampf(1.0 / 240.0 / maxf(dt, 0.001), 0.0, 1.0) # what it needs to fly on by itself
		for i in _points.size():
			_before[i] = _points[i].lerp(_before[i], pace)
		for i in Gear.CHAIN_LINKS:
			_along(_links[i], (_points[i] + _points[i + 1]) * 0.5, _points[i + 1] - _points[i])
		_along(_chain_head, _points[-1], _points[-1] - _points[-2])
		return
	var n := Gear.CHAIN_LINKS
	var seg := Gear.loose_length(loadout) / n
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
	if _lead != Vector3.ZERO and _points:
		_trail_pts.append([_points[-1], _points[-1] + (_points[-1] - _points[-2]).normalized() * maxf(0.25, Gear.part(loadout, "head").get("reach", 0.3))])
	elif state == Fighter.ATTACK and st.ranged <= 0.0 and t > st.windup * k * 0.85 and t < (st.windup + st.active) * k + 0.08:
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
		for c: Cloth in _cloths:
			c.flash(Color(_flash_col, maxf(_flash, 0.0) * 0.7))
		if _flash <= 0.0:
			_cover()
	var skate := smoothstep(0.4, 1.8, speed) * (1.0 - _crouch) if on_ice and grounded else 0.0
	_skating = lerpf(_skating, skate, 1.0 - exp(-dt * 8.0))
	if dt > 0.0: # whoever gets slower is not pushing
		_pushing = lerpf(_pushing, 0.0 if speed < _pace - 0.4 * dt else 1.0, 1.0 - exp(-dt * 7.0))
		_pace = lerpf(_pace, speed, 1.0 - exp(-dt * 20.0))
	var sprint := smoothstep(1.06, 1.25, speed / maxf(st.speed, 1.0)) * (1.0 - _crouch) * (1.0 - skate)
	_running = lerpf(_running, sprint, 1.0 - exp(-dt * 9.0))
	# runners take longer steps, skaters much longer ones
	_walk += dt * lerpf(speed * lerpf(2.3, 1.5, _running), (3.2 + 0.45 * speed) * _pushing, _skating)
	_gait = lerpf(_gait, clampf(speed / 5.0, 0.0, 1.3), 1.0 - exp(-dt * 12.0))
	var run := minf(_gait, 1.0)
	var fast := _running
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	# breathing and shifting weight, most visible when standing still
	var calm := 1.0 - run
	var breath := sin(_clock * 2.1)
	var idle := sin(_clock * 0.8)
	_body.rotation_degrees = Vector3(-3 - 7 * run - 13 * fast + breath * 1.2 * calm, sin(_walk) * -(9 + 7 * fast) * run + idle * 3 * calm, cos(_walk) * 2.5 * run + idle * 1.5 * calm)
	_head.rotation_degrees = Vector3(3 + 5 * run + 9 * fast + 26 * _crouch, -_body.rotation_degrees.y * 0.8, 0)
	_legs_walk(run, fast)
	var swing := sin(_walk) * run
	_reach[0] = lerpf(0.5, 0.45, run)
	_reach[1] = lerpf(lerpf(0.5, 0.42, run), 0.38, fast) # elbows bent, fists pumping
	_arm_l.rotation_degrees = Vector3(lerpf(22, 28, run) + swing * (34 + 22 * fast) + breath * 1.5 * calm, 0, -9 - 3 * run)
	_arm_r.rotation_degrees = Vector3(0, 0, 9)
	_aim_weapon(36 - swing * (20 + 14 * fast) + breath * 1.5 * calm, 55 - swing * 6)
	if st.ranged > 0.0:
		_aim_weapon(50, 60)
	if _skating > 0.01:
		_skate(speed)
	if _crouch > 0.01:
		_body.rotation_degrees.x -= 34 * _crouch
	if _dip > 0.0: # landing: fold at the hips, arms drop
		_body.rotation_degrees.x -= _dip * 95
		_head.rotation_degrees.x += _dip * 60
		_arm_l.rotation_degrees.z -= _dip * 90
		_arm_l.rotation_degrees.x -= _dip * 60
	if not grounded and state != Fighter.CLIMB:
		_pose_air()
	match state:
		Fighter.ATTACK:
			_pose_attack(t, heavy, pitch, dir, slide)
		Fighter.BLOCK:
			_brace(0.09, 1.0)
			_body.rotation_degrees.y = 18 if loadout.offhand > 0 else -10
			_head.rotation_degrees.y = -_body.rotation_degrees.y
			if loadout.offhand > 0:
				_reach[1] = 0.46
				_arm_l.rotation_degrees = Vector3(80, -20, 12)
			else:
				# close in front of the chest, head up and leaning across, both hands on anything long
				_arm_r.rotation_degrees.z = -24
				_aim_weapon(58, 80)
				_grip.rotation_degrees.z = 46
				_reach[0] = 0.4
				if not st.chain:
					_arm_l.rotation_degrees = Vector3(72, 0, 42)
					_reach[1] = 0.46
		Fighter.DODGE: # low on one bent leg, the other stretched out ahead
			_body.rotation_degrees = Vector3(-34, 14, 0)
			_head.rotation_degrees.x = 22
			_leg_r.rotation_degrees = Vector3(66, 0, 4)
			_leg_l.rotation_degrees = Vector3(-28, 0, -8)
			_reach[2] = 0.78
			_reach[3] = 0.36
			_arm_l.rotation_degrees = Vector3(-35, 0, -38)
		Fighter.STUN:
			# the recoil does most of it; only a long stun (broken guard) looks dizzy
			var dizzy := clampf((t - 0.3) * 4.0, 0.0, 1.0)
			_body.rotation_degrees = Vector3(6 + 12 * dizzy, sin(t * 9) * 10 * dizzy, sin(t * 7) * 6 * dizzy)
			_brace(0.05 + 0.08 * dizzy, 1.0)
			_arm_l.rotation_degrees.x = lerpf(20, -20, dizzy)
			_aim_weapon(lerpf(30, -10, dizzy), lerpf(40, 5, dizzy))
		Fighter.CLIMB: # hang, pull up, one knee over the edge
			var k := clampf(t / 0.45, 0.0, 1.0)
			var pull := smoothstep(0.1, 0.65, k)
			_arm_l.rotation_degrees = Vector3(lerpf(172, 25, pull), 0, -6)
			_aim_weapon(lerpf(168, 30, pull), 120)
			_reach[0] = lerpf(ARM, 0.4, sin(pull * PI))
			_reach[1] = _reach[0]
			_body.rotation_degrees = Vector3(lerpf(4, -38, sin(clampf(pull * 1.1, 0, 1) * PI)), 0, 0)
			_leg_r.rotation_degrees = Vector3(lerpf(5, 88, smoothstep(0.25, 0.6, k)) * (1.0 - smoothstep(0.75, 1.0, k)), 0, 6)
			_leg_l.rotation_degrees = Vector3(-14, 0, -4)
			_reach[2] = lerpf(0.76, 0.42, smoothstep(0.2, 0.6, k) * (1.0 - smoothstep(0.75, 1.0, k)))
			_reach[3] = 0.72
		Fighter.DEAD: # the knees give in first, then everything goes limp
			var f := ease(clampf(t * 2.2, 0, 1), 2.0)
			var limp := clampf(t * 5.0, 0, 1)
			rotation_degrees.x = 88 * f
			_body.rotation_degrees = Vector3(lerpf(-22 * limp, 2, f), 6 * f, 0)
			_head.rotation_degrees = Vector3(lerpf(25 * limp, -8, f), 28 * f, 0)
			_leg_r.rotation_degrees = Vector3(lerpf(20, 10, f), 0, 9 * f)
			_leg_l.rotation_degrees = Vector3(lerpf(12, -2, f), 0, -13 * f)
			_reach[2] = lerpf(lerpf(0.78, 0.5, limp), 0.68, f)
			_reach[3] = lerpf(lerpf(0.78, 0.5, limp), 0.77, f)
			_reach[0] = 0.52
			_reach[1] = 0.5
			_arm_l.rotation_degrees = Vector3(10, 0, -25 - 50 * f)
			_arm_r.rotation_degrees.z = 9 + 45 * f
	if (Gear.part(loadout, "head").has("two_hands") or (state == Fighter.ATTACK and dir == Fighter.PLUNGE)) and loadout.offhand == 0 and not st.chain and state in [Fighter.IDLE, Fighter.ATTACK]:
		_arm_r.rotation_degrees.z = -22 # both hands on the grip
		_arm_l.rotation_degrees = Vector3(_arm_r.rotation_degrees.x - 6, 0, 34)
		_reach[1] = _reach[0]


## A foot swings forward with a bent knee, then carries the body backwards over the ground.
## The steps go where the body moves, also sideways and backwards.
func _legs_walk(run: float, fast: float) -> void:
	var local := (global_basis.inverse() * _lean if is_inside_tree() else Vector3.ZERO) * Vector3(1, 0, 1)
	var way := local.normalized() if local.length() > 0.6 else Vector3.FORWARD
	var stride := (34.0 + 10.0 * fast) * run * lerpf(1.0, 0.8, _crouch)
	var low := lerpf(0.785, 0.56, _crouch) - _dip
	for i in 2:
		var leg: Node3D = [_leg_r, _leg_l][i]
		var out := 1.0 if i == 0 else -1.0
		var phase := _walk + (0.0 if i == 0 else PI)
		var a := sin(phase) * stride
		var lift := maxf(cos(phase), 0.0) * run * (0.26 + 0.12 * fast)
		var ready := out * -11.0 * (1.0 - run) + 5.0 * run # standing: one foot ahead of the other
		leg.rotation_degrees = Vector3(a * -way.z + ready + 16.0 * _crouch + _dip * 45.0, 0, a * way.x * 0.7 + out * lerpf(6.0, 1.5, run))
		_reach[2 + i] = maxf(low - lift, 0.3)
		if fast > 0.01:
			_leg_run(i, leg, way, fast)


## Low and leaning forward, the weight going from one leg to the other, arms swinging across.
func _skate(speed: float) -> void:
	var local := (global_basis.inverse() * _lean if is_inside_tree() else Vector3.FORWARD) * Vector3(1, 0, 1)
	var ahead := -local.normalized().z if local.length() > 0.6 else 1.0
	var low := 0.7 - 0.03 * smoothstep(3.0, 7.0, speed) - _dip # height of the hips
	for i in 2:
		var leg: Node3D = [_leg_r, _leg_l][i]
		var out := 1.0 if i == 0 else -1.0
		var t := fposmod(_walk / TAU + 0.5 * i, 1.0)
		var k := 0
		while SKATE[k + 1][0] < t:
			k += 1
		var w := smoothstep(SKATE[k][0], SKATE[k + 1][0], t)
		var at := []
		for what in [1, 2, 3]:
			at.append(lerpf(SKATE[k][what], SKATE[k + 1][what], w))
		# coasting: both feet down, one a little ahead
		var fore := lerpf(out * 9.0, at[0], _pushing) * ahead
		var side := lerpf(7.0, at[1], _pushing)
		var lift: float = at[2] * _pushing
		var goal := Vector3(fore, -out * lerpf(8.0, 10.0 + side * 0.6, _pushing), out * side)
		leg.rotation_degrees = leg.rotation_degrees.lerp(goal, _skating)
		var down := cos(deg_to_rad(fore)) * cos(deg_to_rad(side))
		_reach[2 + i] = lerpf(_reach[2 + i], clampf(low / down, 0.3, LEG) - 0.2 * lift, _skating)
	var sway := cos(_walk - 0.9) * _pushing * _skating # 1: all weight on the right leg
	position.x = 0.09 * sway
	rotation.z -= 0.09 * sway
	_body.rotation_degrees = _body.rotation_degrees.lerp(Vector3(-20 - 6 * smoothstep(3.0, 7.0, speed), 13 * sway, 4 * sway), _skating)
	_head.rotation_degrees = _head.rotation_degrees.lerp(Vector3(16, -10 * sway, 0), _skating)
	_reach[1] = lerpf(_reach[1], 0.5, _skating)
	_arm_l.rotation_degrees = _arm_l.rotation_degrees.lerp(Vector3(8 + 34 * sway, 0, -24 - 12 * absf(sway)), _skating)


func _leg_run(i: int, leg: Node3D, way: Vector3, fast: float) -> void:
	var t := fposmod(_walk / TAU - 0.25 + 0.5 * i, 1.0)
	var k := RUN.size() - 1
	while RUN[k][0] > t:
		k -= 1
	var at := func(n: int, what: int) -> float: # keys before the first and after the last wrap around
		return RUN[posmod(n, RUN.size())][what] + (floorf(n / float(RUN.size())) if what == 0 else 0.0)
	var from: float = at.call(k, 0)
	var w: float = (t - from) / (at.call(k + 1, 0) - from)
	var out := []
	for what in [1, 2]:
		out.append(cubic_interpolate_in_time(at.call(k, what), at.call(k + 1, what), at.call(k - 1, what), at.call(k + 2, what), w,
			at.call(k + 1, 0) - from, at.call(k - 1, 0) - from, at.call(k + 2, 0) - from))
	var angle: float = out[0]
	var reach: float = out[1]
	# half a stride: 0 to 0.6 on one foot, sinking and pushing, then a leap
	var half := fposmod(t * 2.0, 1.0)
	if i == 0:
		_hips = 0.7 - 0.05 * sin(half / 0.6 * PI) if half < 0.6 else 0.7 + 0.13 * sin((half - 0.6) / 0.4 * PI)
		_hips -= _dip
	_swinging[i] = 1.0 if t > 0.27 and t < 0.97 else 0.0
	if t < 0.3: # this foot carries the body and stays on the ground
		reach = minf(_hips / cos(deg_to_rad(angle)), LEG)
	leg.rotation_degrees = leg.rotation_degrees.lerp(Vector3(angle * -way.z, 0, angle * way.x * 0.7), fast)
	_reach[2 + i] = lerpf(_reach[2 + i], reach, fast)


## Feet apart and knees bent, ready to take or give a blow.
func _brace(sink: float, weight: float) -> void:
	var still := weight * (1.0 - minf(_gait * 1.3, 0.85))
	for i in 2:
		var leg: Node3D = [_leg_r, _leg_l][i]
		var out := 1.0 if i == 0 else -1.0
		leg.rotation_degrees = leg.rotation_degrees.lerp(Vector3(-out * 20.0 + 3.0, 0, out * 9.0), still)
		_reach[2 + i] -= sink * weight


## In the air: stretch from the push, draw the knees up, then reach for the ground.
func _pose_air() -> void:
	var off := smoothstep(0.02, 0.1, _air)
	var up := smoothstep(1.0, 5.5, _vy)
	var down := smoothstep(0.5, -5.5, _vy)
	var top := clampf(1.0 - up - down, 0.0, 1.0)
	var lead := 1.0 if sin(_walk) >= 0.0 else -1.0 # the leg that was ahead leads the jump
	var a: Node3D = _leg_r if lead > 0.0 else _leg_l
	var b: Node3D = _leg_l if lead > 0.0 else _leg_r
	var ia := 2 if lead > 0.0 else 3
	var flail := sin(_air * 11.0) * down
	a.rotation_degrees = a.rotation_degrees.lerp(Vector3(26 * up + 62 * top + (26 + flail * 9) * down, 0, 4 * lead), off)
	b.rotation_degrees = b.rotation_degrees.lerp(Vector3(-26 * up + 8 * top + (2 - flail * 9) * down, 0, -5 * lead), off)
	_reach[ia] = lerpf(_reach[ia], 0.7 * up + 0.46 * top + 0.7 * down, off)
	_reach[5 - ia] = lerpf(_reach[5 - ia], 0.8 * up + 0.5 * top + 0.75 * down, off)
	_body.rotation_degrees.x += (-8 * up - 16 * top - 5 * down) * off
	_head.rotation_degrees.x += (12 * up + 8 * top - 12 * down) * off
	# arms swing up with the push and spread out for balance on the way down
	_arm_l.rotation_degrees = _arm_l.rotation_degrees.lerp(Vector3(118 * up + 62 * top + 48 * down, 0, -12 * up - 32 * top - (62 + flail * 10) * down), off)
	_reach[1] = lerpf(_reach[1], 0.5, off)
	if st.ranged <= 0.0:
		_aim_weapon(lerpf(_arm_r.rotation_degrees.x, 74 * up + 52 * top + 40 * down, off), lerpf(55, 82 * up + 62 * top + 48 * down, off))
	_arm_r.rotation_degrees.z = lerpf(9, 12 * up + 22 * top + 42 * down, off)


## The arm up high, the haft going round, the chain trailing behind it.
func _pose_whirl(t: float) -> void:
	var up := smoothstep(0.0, 0.2, t)
	_brace(0.05, 1.0)
	_reach[0] = 0.5
	_arm_r.rotation_degrees = Vector3(lerpf(60, 168, up), 0, 8)
	_arm_l.rotation_degrees = Vector3(35, 0, -38)
	_body.rotation_degrees = Vector3(-4 + cos(_spin) * 4, sin(_spin) * 9, 0)
	_head.rotation_degrees.y = -_body.rotation_degrees.y
	var way := Vector3(sin(_spin), 0.05, cos(_spin)).normalized()
	_grip.quaternion = (_body.quaternion * _arm_r.quaternion).inverse() * Quaternion(Vector3.UP, way)


## From behind the head straight out to the front.
func _pose_lash(t: float, k: float) -> void:
	var a := ease(clampf(t / (Fighter.LASH_T[0] * k), 0, 1), 1.6)
	var c := smoothstep(0.3, 1.0, clampf((t / k - Fighter.LASH_T[0] - Fighter.LASH_T[1]) / Fighter.LASH_T[2], 0, 1))
	_brace(0.09, 1.0)
	_reach[0] = lerpf(lerpf(0.45, ARM, a), 0.5, c)
	_body.rotation_degrees = Vector3(lerpf(10, -24, a) * (1 - c), lerpf(-25, 22, a) * (1 - c), 0)
	_head.rotation_degrees.y = -_body.rotation_degrees.y * 0.75
	_leg_l.rotation_degrees.x += 14.0 * a * (1 - c)
	_aim_weapon(lerpf(lerpf(165, 96, a), 38, c), lerpf(lerpf(170, 2, a), 55, c))


func _pose_attack(t: float, heavy: bool, pitch: float, dir: int, slide: bool) -> void:
	if dir == Fighter.WHIRL:
		_pose_whirl(t)
		return
	if dir == Fighter.LASH:
		_pose_lash(t, Fighter.heavy_time(st, heavy))
		return
	var k := Fighter.heavy_time(st, heavy)
	var wind: float = st.windup * k
	var act: float = st.active * k
	var rec: float = st.recover * k
	var a := ease(clampf(t / wind, 0, 1), 0.5) # 0..1 raising
	var b := clampf((t - wind) / act, 0, 1) # 0..1 striking
	var c := smoothstep(0.35, 1.0, clampf((t - wind - act) / rec, 0, 1)) # 0..1 returning
	if st.ranged > 0.0:
		var aim := 90.0 + rad_to_deg(pitch)
		if st.draw and loadout.head == 6:
			Gear.pull_bow(_side_w, a if b <= 0.0 else 0.0)
			_reach[1] = lerpf(ARM, 0.34, a * (1.0 - b)) # the elbow goes back with the string
		_body.rotation_degrees.y = 0
		_aim_weapon(lerpf(50, aim, a * (1 - c)), lerpf(60, 90 + rad_to_deg(pitch), a * (1 - c)))
		_arm_l.rotation_degrees = Vector3(aim - 10, 0, lerpf(10, 45, a) * (1 - b))
		return
	_arm_r.position.z = 0.0
	var big := 1.25 if heavy else 1.0
	# sink and load the back leg, then push off it into the blow
	var ground := _planted
	_brace(0.07 * ground, ground)
	_reach[0] = lerpf(lerpf(0.5, 0.45, a), ARM, minf(b * 2.0, 1.0))
	_reach[0] = lerpf(_reach[0], 0.5, c)
	if st.chain: # a straight arm keeps the head flying
		_reach[0] = ARM
	var step := (lerpf(-0.35, 1.0, b) * a) * (1.0 - c) * big * ground
	var front := _leg_l if dir != Fighter.FROM_LEFT else _leg_r
	var back := _leg_r if dir != Fighter.FROM_LEFT else _leg_l
	front.rotation_degrees.x += 17.0 * step
	back.rotation_degrees.x -= 15.0 * step
	_reach[3 if front == _leg_l else 2] -= 0.1 * maxf(step, 0.0)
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
		Fighter.PLUNGE: # raised high while falling, then driven into whatever is below
			var low := -rad_to_deg(asin(clampf(0.95 / maxf(st.tip, 0.95), 0.0, 1.0))) # do not dig into the ground
			var down := lerpf(-88.0, low, _planted)
			var stab: bool = loadout.head in [0, 1, 5, 8, 12, 13, 14] and not st.chain # points stab, heavy heads smash
			_body.rotation_degrees.x = lerpf(lerpf(0, 14, a), -42 * big, b) * (1 - c)
			_reach[0] = lerpf(lerpf(0.5, 0.42, a), ARM, b)
			_aim_weapon(lerpf(lerpf(lerpf(38, 150 if stab else 175, a), 48, b), 38, c),
				lerpf(lerpf(lerpf(55, -80 if stab else 140, a), down, b), 55, c))
			_arm_l.rotation_degrees = Vector3(lerpf(lerpf(30, 140, a), 30, b), 0, lerpf(-30, -12, b))
			_head.rotation_degrees.x = -28 * a * (1 - c) # eyes on whoever is below
		Fighter.RISE:
			_body.rotation_degrees.x = lerpf(lerpf(0, -30, a), 18, b) * (1 - c)
			_body.rotation_degrees.y = lerpf(lerpf(0, -40, a), 20, b) * (1 - c)
			_aim_weapon(lerpf(lerpf(lerpf(38, -35, a), 150, b), 38, c), lerpf(lerpf(lerpf(55, -75, a), 100, b), 55, c))
		_: # sideways, with a slight diagonal so it does not look like a door hinge
			var side := 1.0 if dir == Fighter.FROM_RIGHT else -1.0
			_body.rotation_degrees.y = side * lerpf(lerpf(0, -80, a), 75, b) * big * (1 - c)
			_body.rotation_degrees.z = side * lerpf(lerpf(0, 12, a), -10, b) * (1 - c)
			_aim_weapon(lerpf(lerpf(38, 92, a), 38, c), lerpf(lerpf(55, lerpf(28, -8, b), a), 55, c))
	_head.rotation_degrees.y = -_body.rotation_degrees.y * 0.75 # eyes on the enemy
	if slide and c < 0.9: # low lunge out of the dodge
		_leg_r.rotation_degrees.x = 65 * (1 - c)
		_leg_l.rotation_degrees.x = -35 * (1 - c)
		_reach[2] = lerpf(0.78, _reach[2], c)
		_reach[3] = lerpf(0.4, _reach[3], c)
