class_name Gear
## Craftable parts, the stats they add up to, and the models built from them.
## A loadout is a Dictionary of slot name -> index into PARTS[slot].

const BUDGET := 100
const CHAIN_LINKS := 7
const CHAIN_LENGTH := 0.85
const SLOTS := ["handle", "head", "material", "extra", "offhand", "armor", "ranged"]
const SLOT_NAMES := {"handle": "Handle", "head": "Weapon head", "material": "Material",
	"extra": "Extra", "offhand": "Shield", "armor": "Armour", "ranged": "Side weapon"}

const PARTS := {
	"handle": [
		{"name": "Short grip", "cost": 5, "w": 0.3, "len": 0.3, "desc": "Light and quick, little reach"},
		{"name": "Long haft", "cost": 10, "w": 0.8, "len": 0.8, "desc": "Good reach, a bit heavier"},
		{"name": "Pole", "cost": 15, "w": 1.2, "len": 1.4, "desc": "Huge reach. Clumsy with a shield"},
	],
	"head": [
		{"name": "Straight blade", "cost": 20, "w": 1.0, "dmg": 17.0, "reach": 0.95, "arc": 110.0, "struct": 0.5, "knock": 1.0, "desc": "Reliable all-rounder"},
		{"name": "Scimitar", "cost": 20, "w": 0.8, "dmg": 15.0, "reach": 0.85, "arc": 160.0, "struct": 0.3, "knock": 0.8, "desc": "Fast, very wide slashes"},
		{"name": "Axe", "cost": 20, "w": 1.5, "dmg": 21.0, "reach": 0.5, "arc": 100.0, "struct": 1.0, "knock": 1.2, "desc": "Hits hard and is hard to stop. Chops wood and stone"},
		{"name": "Warhammer", "cost": 25, "w": 2.6, "dmg": 23.0, "reach": 0.5, "arc": 90.0, "struct": 2.6, "knock": 2.0, "desc": "Slow, but hard to stop. SMASHES WALLS and people"},
		{"name": "Morningstar", "cost": 22, "w": 1.9, "dmg": 22.0, "reach": 0.55, "arc": 100.0, "struct": 1.5, "knock": 1.4, "pierce": 0.2, "desc": "Spiky ball, hurts through armour"},
		{"name": "Lance tip", "cost": 15, "w": 0.5, "dmg": 18.0, "reach": 0.6, "arc": 45.0, "struct": 0.3, "knock": 1.0, "desc": "Long narrow thrusts"},
		# 6, 7 and 9 are side weapons (the "ranged" slot), never the main weapon
		{"name": "Bow", "side": true, "cost": 0, "w": 0.6, "dmg": 25.0, "draw": true, "ranged": 34.0, "windup": 0.45, "recover": 0.35, "struct": 0.2, "knock": 0.5, "desc": ""},
		{"name": "Crossbow", "side": true, "cost": 0, "w": 1.8, "dmg": 40.0, "draw": true, "ranged": 48.0, "windup": 0.7, "recover": 1.0, "struct": 0.4, "knock": 1.2, "desc": ""},
		{"name": "Katana", "cost": 26, "w": 1.0, "armor_weak": 1.43, "dmg": 17.0, "reach": 1.0, "arc": 125.0, "struct": 0.25, "knock": 0.7, "slide": 1.5, "two_hands": true, "desc": "Razor sharp, deadly out of a slide. Weak against armour, best without a shield"},
		{"name": "Throwing knives", "side": true, "cost": 0, "w": 0.3, "dmg": 18.0, "ranged": 24.0, "windup": 0.12, "recover": 0.35, "struct": 0.1, "knock": 0.4, "desc": ""},
		# saved gear and the network use these numbers: only ever add at the end. 10 is a side weapon too
		{"name": "Throwing stars", "side": true, "cost": 0, "w": 0.2, "dmg": 12.0, "ranged": 30.0, "windup": 0.08, "recover": 0.22, "struct": 0.1, "knock": 0.3, "desc": ""},
		{"name": "Nunchaku", "cost": 20, "w": 0.5, "dmg": 15.0, "reach": 0.55, "arc": 150.0, "struct": 0.5, "knock": 0.9, "guard": 0.25, "loose": true, "desc": "Two sticks on a cord. Whirls around shields"},
		{"name": "Sai", "cost": 18, "w": 0.4, "dmg": 15.0, "reach": 0.6, "arc": 95.0, "struct": 0.2, "knock": 0.6, "block": 0.8, "desc": "Quick stabs. The prongs catch blades: blocks well without a shield"},
		{"name": "Bo staff", "cost": 16, "w": 0.7, "dmg": 14.5, "reach": 0.8, "arc": 160.0, "struct": 0.7, "knock": 1.7, "two_hands": true, "desc": "Sweeps wide and knocks people back. Best without a shield"},
		{"name": "Naginata", "cost": 24, "w": 1.3, "dmg": 19.5, "reach": 0.7, "arc": 130.0, "struct": 0.4, "knock": 0.9, "two_hands": true, "desc": "A curved blade made for the pole: wide cuts from far away"},
	],
	"material": [
		{"name": "Wood", "cost": 0, "w": 0.6, "dmg": 0.7, "col": Color("8a5a33"), "metal": 0.0, "desc": "Free and light, but weak"},
		{"name": "Bronze", "cost": 8, "w": 1.15, "dmg": 0.9, "col": Color("c08a3e"), "metal": 0.8, "desc": "Cheap and heavy"},
		{"name": "Iron", "cost": 14, "w": 1.0, "dmg": 1.0, "col": Color("81868f"), "metal": 0.8, "desc": "Solid choice"},
		{"name": "Steel", "cost": 22, "w": 0.9, "dmg": 1.12, "col": Color("d3dde8"), "metal": 0.9, "desc": "Light and sharp, expensive"},
	],
	"extra": [
		{"name": "Nothing", "cost": 0, "w": 0.0, "desc": "Keep it simple"},
		{"name": "Spikes", "cost": 10, "w": 0.2, "dmg": 4.0, "desc": "More damage"},
		{"name": "Chain", "cost": 12, "w": 0.5, "dmg": 4.0, "reach": 0.85, "guard": 0.35, "knock": 1.5, "desc": "Hold attack to whirl it, let go to strike! Keeps people away, tangles whoever blocks it"},
		{"name": "Lead weight", "cost": 8, "w": 1.2, "dmg": 2.0, "struct": 1.5, "knock": 1.4, "desc": "Slower, better smashing and knockback"},
		{"name": "Leather grip", "cost": 8, "w": 0.0, "speed": 0.86, "desc": "Faster swings"},
	],
	"offhand": [
		{"name": "None", "cost": 0, "w": 0.0, "block": 0.55, "desc": "Block with your weapon"},
		{"name": "Buckler", "cost": 10, "w": 0.8, "block": 0.78, "desc": "Small, light shield"},
		{"name": "Kite shield", "cost": 18, "w": 2.2, "block": 0.94, "desc": "Stops nearly everything, heavy"},
	],
	"armor": [
		{"name": "Cloth", "cost": 0, "w": 0.0, "def": 0.0, "col": Color("b9a88a"), "desc": "No protection, very fast"},
		{"name": "Leather", "cost": 12, "w": 1.5, "def": 0.15, "col": Color("6e452a"), "desc": "Light protection"},
		{"name": "Chainmail", "cost": 22, "w": 3.5, "def": 0.28, "col": Color("737a85"), "desc": "Good protection"},
		{"name": "Plate", "cost": 34, "w": 6.0, "def": 0.42, "col": Color("c3ccd6"), "desc": "Walking fortress, slow"},
	],
	"ranged": [
		{"name": "None", "cost": 0, "w": 0.0, "head": -1, "ammo": 0, "desc": "Melee only"},
		{"name": "Throwing knives", "cost": 10, "w": 0.3, "head": 9, "ammo": 4, "desc": "4 quick knives, 18 damage each"},
		{"name": "Bow", "cost": 18, "w": 0.6, "head": 6, "ammo": 6, "desc": "6 arrows, 25 damage. Hold to draw, let go to shoot"},
		{"name": "Crossbow", "cost": 24, "w": 1.8, "head": 7, "ammo": 3, "desc": "3 bolts, 40 damage, slow. Hold to draw, let go to shoot"},
		{"name": "Throwing stars", "cost": 14, "w": 0.2, "head": 10, "ammo": 8, "desc": "8 very quick stars, 12 damage each"},
	],
}

const PRESETS := [
	{"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 1, "armor": 2, "ranged": 1},
	{"handle": 1, "head": 3, "material": 2, "extra": 0, "offhand": 0, "armor": 2, "ranged": 0},
	{"handle": 0, "head": 1, "material": 3, "extra": 4, "offhand": 1, "armor": 1, "ranged": 2},
	{"handle": 2, "head": 5, "material": 2, "extra": 0, "offhand": 0, "armor": 2, "ranged": 0},
	{"handle": 1, "head": 4, "material": 1, "extra": 1, "offhand": 1, "armor": 1, "ranged": 1},
	{"handle": 0, "head": 8, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 0},
	{"handle": 0, "head": 11, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 4},
	{"handle": 2, "head": 14, "material": 2, "extra": 0, "offhand": 0, "armor": 2, "ranged": 0},
	{"handle": 0, "head": 12, "material": 3, "extra": 4, "offhand": 0, "armor": 1, "ranged": 4},
	{"handle": 1, "head": 13, "material": 2, "extra": 0, "offhand": 0, "armor": 2, "ranged": 1},
]

## What the best computer fighters bring: the same parts as everybody, but no point of the budget wasted.
const MASTERS := [
	{"handle": 1, "head": 4, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 4},
	{"handle": 1, "head": 3, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 1},
	{"handle": 1, "head": 0, "material": 3, "extra": 1, "offhand": 0, "armor": 2, "ranged": 4},
	{"handle": 1, "head": 2, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 2},
	{"handle": 2, "head": 14, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 0},
	{"handle": 1, "head": 8, "material": 3, "extra": 4, "offhand": 0, "armor": 2, "ranged": 1},
	{"handle": 2, "head": 13, "material": 3, "extra": 1, "offhand": 0, "armor": 2, "ranged": 4},
	{"handle": 1, "head": 4, "material": 3, "extra": 1, "offhand": 0, "armor": 3, "ranged": 0},
]

## Santa's gear: big, strong and made to look like a candy cane by Rig.
const SCHMUTZLI := {"handle": 1, "head": 13, "material": 2, "extra": 1, "offhand": 0, "armor": 1, "ranged": 4} # a switch, and nuts to throw
const SANTA := {"handle": 1, "head": 3, "material": 2, "extra": 0, "offhand": 0, "armor": 2, "ranged": 0}


## Does the head hang loose, on a chain or a cord?
static func is_loose(l: Dictionary) -> bool:
	return l.extra == 2 or part(l, "head").has("loose")


static func loose_length(l: Dictionary) -> float:
	return CHAIN_LENGTH if l.extra == 2 else 0.42


static func part(loadout: Dictionary, slot: String) -> Dictionary:
	return PARTS[slot][loadout[slot]]


static func cost(loadout: Dictionary) -> int:
	var c := 0
	for s in SLOTS:
		c += int(part(loadout, s).cost)
	return c


## Rejects anything malformed or over budget (loadouts also arrive over the network).
static func is_valid(l: Variant) -> bool:
	if not l is Dictionary:
		return false
	for s in SLOTS:
		if not l.has(s) or not l[s] is int or l[s] < 0 or l[s] >= PARTS[s].size():
			return false
	return cost(l) <= BUDGET and not part(l, "head").has("side")


## Gear saved by older versions: bows and crossbows were main weapons then.
static func upgrade(l: Variant) -> Variant:
	if not l is Dictionary or l.has("ranged"):
		return l
	l = l.duplicate()
	l.ranged = 0
	if l.get("head") is int and l.head in [6, 7]:
		l.ranged = 2 if l.head == 6 else 3
		l.head = 0
	return l


## The side weapon as a loadout of its own (same armour and shield), or {} for none.
static func side_loadout(l: Dictionary) -> Dictionary:
	var ra := part(l, "ranged")
	if ra.head < 0:
		return {}
	return {"handle": 0, "head": ra.head, "material": l.material, "extra": 0, "offhand": l.offhand, "armor": l.armor, "ranged": 0}


static func weapon_name(l: Dictionary) -> String:
	var n: String = part(l, "material").name + " " + String(part(l, "head").name).to_lower()
	if l.extra > 0:
		n += " + " + String(part(l, "extra").name).to_lower()
	return n


static func stats(l: Dictionary) -> Dictionary:
	var ha := part(l, "handle")
	var he := part(l, "head")
	var ma := part(l, "material")
	var ex := part(l, "extra")
	var of := part(l, "offhand")
	var ar := part(l, "armor")
	var weapon_w: float = (ha.w + he.w + ex.w) * ma.w
	var total_w: float = weapon_w + of.w + ar.w + part(l, "ranged").w
	var ranged: float = he.get("ranged", 0.0)
	var slow: float = ex.get("speed", 1.0)
	if l.offhand > 0 and (l.handle == 2 or ranged > 0.0 or he.has("two_hands")):
		slow *= 1.25
	var dmg: float = he.dmg * ma.dmg + ex.get("dmg", 0.0)
	# how much weight is behind a blow, 0 to 1: heavy ones hit much harder and are hard to stop
	var heft := clampf((weapon_w - 1.5) / 1.6, 0.0, 1.0)
	if l.extra == 2:
		heft = maxf(heft, 0.65)
	if ranged > 0.0:
		heft = 0.0
	dmg *= 1.0 + 0.2 * heft
	var s := {}
	s.heft = heft
	s.tangle = l.extra == 2 and ranged <= 0.0 # wraps around whatever blocks it
	s.damage = dmg
	s.ranged = ranged * (1.0 + 0.1 * l.handle)
	s.draw = he.has("draw") # held back and let go
	s.reach = 0.75 + ha.len + he.get("reach", 0.0) + ex.get("reach", 0.0)
	s.arc = he.get("arc", 60.0)
	s.chain = is_loose(l) and ranged <= 0.0
	s.whirl = s.tangle # hold attack to whirl the head, let go to strike (see Fighter)
	s.tip = ha.len + he.get("reach", 0.3)
	var t := (0.34 + weapon_w * 0.13) * slow
	s.windup = he.get("windup", t * 0.45) * (slow if ranged > 0.0 else 1.0)
	s.active = 0.05 if ranged > 0.0 else t * 0.2
	s.recover = he.get("recover", t * 0.35) * (slow if ranged > 0.0 else 1.0)
	if s.chain and not s.whirl: # a slower, rounder swing that the loose head can follow
		s.active *= 2.4
		s.recover *= 0.9
		s.windup *= 0.8
	s.structure = dmg * he.struct * ex.get("struct", 1.0)
	s.knock = he.knock * ex.get("knock", 1.0)
	s.pierce = he.get("pierce", 0.0)
	s.slide = he.get("slide", 1.2) # damage of attacks out of a dodge
	s.guard = maxf(maxf(ex.get("guard", 0.0), he.get("guard", 0.0)), 0.4 * heft)
	s.armor_weak = he.get("armor_weak", 1.0) # armour stops this much more
	s.block = maxf(of.block, he.get("block", 0.0))
	s.def = ar.def
	s.weight = total_w
	s.speed = clampf(6.2 * (1.0 - total_w * 0.026), 3.6, 6.2)
	s.swing_cost = 8.0 + weapon_w * 3.0
	s.ammo = part(l, "ranged").ammo
	return s


## Stats while holding the side weapon: its own attack, the same body.
static func side_stats(l: Dictionary) -> Dictionary:
	var sl := side_loadout(l)
	if sl.is_empty():
		return {}
	var main := stats(l)
	var s := stats(sl)
	for k in ["speed", "weight", "def", "block", "ammo"]:
		s[k] = main[k]
	s.swing_cost = 6.0
	return s


# --- models ---------------------------------------------------------------

static func mat(col: Color, metal := 0.0, rough := 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal * 0.7
	m.roughness = 0.35 if metal > 0.0 else rough
	return m


static func add(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func cyl(r_top: float, r_bottom: float, h: float, sides := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


static func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 16
	s.rings = 8
	return s


## Weapon points along +Y with the grip at the origin, striking side towards -Z.
## With a chain, the head is a separate "Head" child that Rig swings on loose links.
static func build_weapon(l: Dictionary) -> Node3D:
	var root := Node3D.new()
	var whole := root
	var ma := part(l, "material")
	var metal := mat(ma.col, ma.metal)
	var wood := mat(Color("5b3a21"))
	var dark := mat(Color("2c2622"))
	var h: float = part(l, "handle").len
	if l.head == 6: # bow: curved limbs, held upright, shoots towards -Z
		for side in [-1.0, 1.0]:
			add(root, box(0.05, 0.4, 0.06), Vector3(0, side * 0.2, -0.04), metal, Vector3(side * 12, 0, 0))
			add(root, box(0.04, 0.4, 0.05), Vector3(0, side * 0.55, 0.06), metal, Vector3(side * 30, 0, 0))
		var cord := Node3D.new() # Rig pulls it back: see pull_bow
		cord.name = "Cord"
		root.add_child(cord)
		for side in [-1.0, 1.0]:
			var half := Node3D.new()
			half.name = "Up" if side > 0.0 else "Down"
			half.position = Vector3(0, side * 0.71, 0.16)
			cord.add_child(half)
			add(half, box(0.01, 0.71, 0.01), Vector3(0, side * -0.355, 0), mat(Color.WHITE))
		var arrow := Node3D.new()
		arrow.name = "Arrow"
		arrow.visible = false
		cord.add_child(arrow)
		add(arrow, cyl(0.012, 0.012, 0.8, 6), Vector3(0, 0, -0.4), wood, Vector3(90, 0, 0))
		add(arrow, cyl(0.0, 0.03, 0.08, 4), Vector3(0, 0, -0.82), dark, Vector3(-90, 0, 0))
		add(root, cyl(0.035, 0.035, 0.2), Vector3.ZERO, dark)
		_add_extra(root, l, Vector3(0, 0.3, -0.06))
		return root
	if l.head == 7: # crossbow: stock along -Z
		add(root, box(0.08, 0.09, 0.8), Vector3(0, 0.02, -0.25), wood)
		for side in [-1.0, 1.0]:
			add(root, box(0.42, 0.05, 0.06), Vector3(side * 0.2, 0.05, -0.54), metal, Vector3(0, side * -18, 0))
		add(root, box(0.02, 0.02, 0.5), Vector3(0, 0.09, -0.4), metal)
		_add_extra(root, l, Vector3(0, 0.0, -0.66))
		return root
	if l.head == 9: # throwing knife: short blade, ring pommel
		add(root, cyl(0.025, 0.025, 0.14), Vector3.ZERO, dark)
		add(root, box(0.1, 0.03, 0.04), Vector3(0, 0.08, 0), metal)
		add(root, box(0.015, 0.24, 0.06), Vector3(0, 0.21, 0), metal)
		add(root, cyl(0.0, 0.03, 0.06, 4), Vector3(0, 0.35, 0), metal).scale = Vector3(0.5, 1, 1)
		return root
	if l.head == 10: # throwing star: four points around a hole
		var hole := TorusMesh.new()
		hole.inner_radius = 0.022
		hole.outer_radius = 0.055
		add(root, hole, Vector3.ZERO, metal, Vector3(0, 0, 90)).scale.y = 0.5
		for i in 4:
			var out := Vector3.UP.rotated(Vector3.RIGHT, i * PI * 0.5)
			add(root, cyl(0.0, 0.05, 0.13, 4), out * 0.1, metal, Vector3(i * 90, 0, 0)).scale = Vector3(0.25, 1, 1)
		return root
	add(root, cyl(0.03, 0.035, h + 0.25), Vector3(0, h * 0.5 - 0.12, 0), wood)
	add(root, ball(0.05), Vector3(0, -0.25, 0), metal)
	if l.extra == 4:
		add(root, cyl(0.045, 0.045, 0.22), Vector3.ZERO, mat(Color("a0522d")))
	var y := h
	if is_loose(l):
		for i in CHAIN_LINKS:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.03
			ring.outer_radius = 0.055
			ring.rings = 10
			ring.ring_segments = 6
			var link := Node3D.new()
			link.name = "Link%d" % i
			root.add_child(link)
			add(link, ring, Vector3.ZERO, mat(Color("8b8f96"), 0.8), Vector3(90, 90 * (i % 2), 0)).scale = Vector3(1, 1, 1.3)
		var head := Node3D.new()
		head.name = "Head"
		root.add_child(head)
		root = head
		y = 0.0
	var tip := Vector3(0, y + 0.15, 0)
	match int(l.head):
		0:
			add(root, box(0.3, 0.05, 0.08), Vector3(0, y, 0), metal)
			add(root, box(0.025, 0.85, 0.1), Vector3(0, y + 0.43, 0), metal)
			add(root, cyl(0.0, 0.065, 0.15, 4), Vector3(0, y + 0.92, 0), metal).scale = Vector3(0.3, 1, 1)
		1:
			add(root, box(0.2, 0.05, 0.08), Vector3(0, y, 0), metal)
			for i in 5:
				var a := i / 4.0
				add(root, box(0.02, 0.22, 0.09 + 0.05 * sin(a * PI)), Vector3(0, y + 0.1 + a * 0.68, 0.22 * a * a), metal, Vector3(a * 34, 0, 0))
		2:
			add(root, box(0.07, 0.16, 0.12), Vector3(0, y + 0.1, 0), metal)
			add(root, box(0.035, 0.26, 0.18), Vector3(0, y + 0.1, -0.14), metal)
			add(root, box(0.02, 0.44, 0.1), Vector3(0, y + 0.1, -0.26), metal)
		3:
			add(root, box(0.2, 0.22, 0.46), Vector3(0, y + 0.12, 0), metal)
			add(root, box(0.25, 0.27, 0.08), Vector3(0, y + 0.12, -0.23), metal)
			add(root, box(0.25, 0.27, 0.08), Vector3(0, y + 0.12, 0.23), metal)
		4:
			add(root, ball(0.15), tip, metal)
			for d in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
					Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)]:
				_spike(root, tip + d.normalized() * 0.18, d, metal, 0.13)
		5:
			add(root, cyl(0.03, 0.06, 0.1), Vector3(0, y, 0), metal)
			add(root, cyl(0.0, 0.08, 0.5, 4), Vector3(0, y + 0.28, 0), metal)
		8: # katana: round guard, long slim blade that curves away from its edge
			add(root, cyl(0.1, 0.1, 0.025, 16), Vector3(0, y, 0), mat(Color("c9a040"), 1.0))
			add(root, cyl(0.035, 0.035, 0.06), Vector3(0, y + 0.04, 0), mat(Color("c9a040"), 1.0))
			var edge := mat(Color("f4f8ff"), 0.6)
			for i in 8:
				var a := (i + 0.5) / 8.0
				var lean := Vector3(a * 18, 0, 0)
				var at := Vector3(0, y + 0.05 + a * 0.96, 0.15 * a * a)
				add(root, box(0.022, 0.135, 0.045), at, metal, lean)
				add(root, box(0.01, 0.135, 0.02), at + Vector3(0, 0, -0.03), edge, lean)
			add(root, cyl(0.0, 0.035, 0.12, 4), Vector3(0, y + 1.06, 0.165), edge, Vector3(8, 0, 0)).scale = Vector3(0.35, 1, 1)
			if l.extra != 2: # wrapped grip
				add(root, cyl(0.04, 0.04, 0.5), Vector3(0, y - 0.28, 0), mat(Color("17171c")))
				for i in 5:
					for x in [-1.0, 1.0]:
						add(root, box(0.01, 0.05, 0.05), Vector3(x * 0.036, y - 0.09 - i * 0.09, 0), mat(Color("efe9dc")), Vector3(45, 0, 0))
		11: # nunchaku: the second stick
			add(root, cyl(0.036, 0.03, 0.36), Vector3(0, 0.02, 0), wood)
			for end in [-0.15, 0.19]:
				add(root, cyl(0.041, 0.041, 0.045), Vector3(0, end, 0), metal)
		12: # sai: a long prong and two short curved ones
			add(root, cyl(0.045, 0.045, 0.05), Vector3(0, y, 0), metal)
			add(root, cyl(0.008, 0.024, 0.56, 8), Vector3(0, y + 0.29, 0), metal)
			for z in [-1.0, 1.0]:
				add(root, cyl(0.016, 0.018, 0.12, 6), Vector3(0, y + 0.03, z * 0.055), metal, Vector3(z * 70, 0, 0))
				add(root, cyl(0.004, 0.016, 0.2, 6), Vector3(0, y + 0.14, z * 0.115), metal, Vector3(z * 6, 0, 0))
		13: # bo: one long staff, as far behind the hand as it can be without digging into the ground
			add(root, cyl(0.03, 0.032, 1.25), Vector3(0, y + 0.175, 0), wood)
			for end in [y + 0.78, -0.42]:
				add(root, cyl(0.037, 0.037, 0.12), Vector3(0, end, 0), metal)
			add(root, cyl(0.03, 0.03, 0.2), Vector3(0, -0.32, 0), wood)
		14: # naginata: round guard and a blade that curves back
			add(root, cyl(0.075, 0.075, 0.025, 16), Vector3(0, y, 0), mat(Color("c9a040"), 1.0))
			add(root, cyl(0.036, 0.036, 0.1), Vector3(0, y - 0.07, 0), mat(Color("a3211f")))
			var sharp := mat(Color("f4f8ff"), 0.6)
			for i in 6:
				var a := (i + 0.5) / 6.0
				var lean := Vector3(a * 30, 0, 0)
				var at := Vector3(0, y + 0.03 + a * 0.6, 0.17 * a * a)
				add(root, box(0.024, 0.125, 0.06 + 0.03 * sin(a * PI)), at, metal, lean)
				add(root, box(0.01, 0.125, 0.025), at + Vector3(0, 0, -0.045 - 0.012 * sin(a * PI)), sharp, lean)
			add(root, cyl(0.0, 0.045, 0.14, 4), Vector3(0, y + 0.68, 0.19), sharp, Vector3(20, 0, 0)).scale = Vector3(0.3, 1, 1)
	_add_extra(root, l, tip)
	return whole


## Draws the string of a bow back, 0 to 1, with an arrow on it.
static func pull_bow(w: Node3D, pull: float) -> void:
	var back := pull * 0.42
	for side in [-1.0, 1.0]:
		var half: Node3D = w.get_node("Cord/Up" if side > 0.0 else "Cord/Down")
		half.rotation.x = -side * atan2(back, 0.71)
		half.scale.y = sqrt(back * back + 0.71 * 0.71) / 0.71
	var arrow: Node3D = w.get_node("Cord/Arrow")
	arrow.visible = pull > 0.02
	arrow.position.z = 0.16 + back


static func _add_extra(root: Node3D, l: Dictionary, at: Vector3) -> void:
	if l.extra == 1:
		var m := mat(Color("d8d8d8"), 0.8)
		for d in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
			_spike(root, at + d * 0.12, d, m, 0.18)
	elif l.extra == 3:
		add(root, cyl(0.1, 0.1, 0.12), at + Vector3(0, -0.22, 0), mat(Color("3d4148"), 0.5))


static func _spike(root: Node3D, pos: Vector3, dir: Vector3, m: Material, length: float) -> void:
	var s := add(root, cyl(0.0, 0.035, length, 5), pos, m)
	s.quaternion = Quaternion(Vector3.UP, dir.normalized())


## Shield faces -Z.
static func build_shield(l: Dictionary, team: Color) -> Node3D:
	var root := Node3D.new()
	var rim := mat(part(l, "material").col, part(l, "material").metal)
	var face := mat(team)
	if l.offhand == 1:
		add(root, cyl(0.27, 0.27, 0.05, 24), Vector3.ZERO, rim, Vector3(90, 0, 0))
		add(root, cyl(0.22, 0.22, 0.07, 24), Vector3.ZERO, face, Vector3(90, 0, 0))
		add(root, ball(0.08), Vector3(0, 0, -0.04), rim)
	elif l.offhand == 2:
		add(root, box(0.6, 0.6, 0.05), Vector3(0, 0.15, 0), rim)
		add(root, box(0.52, 0.52, 0.07), Vector3(0, 0.15, 0), face)
		var p := PrismMesh.new()
		p.size = Vector3(0.6, 0.5, 0.05)
		add(root, p, Vector3(0, -0.4, 0), rim, Vector3(180, 0, 0))
		var q := PrismMesh.new()
		q.size = Vector3(0.5, 0.42, 0.07)
		add(root, q, Vector3(0, -0.35, 0), face, Vector3(180, 0, 0))
		add(root, box(0.08, 0.5, 0.09), Vector3(0, 0.12, 0), rim)
		add(root, box(0.4, 0.08, 0.09), Vector3(0, 0.18, 0), rim)
	return root
