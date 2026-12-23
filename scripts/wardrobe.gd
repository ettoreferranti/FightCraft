class_name Wardrobe
## How a fighter looks: body, hair, clothes and silly hats. None of it changes the fight.
## A look is a Dictionary of row name -> index into ROWS, kept in loadout.look.

const ROWS := ["hat", "skin", "body", "build", "hair", "hair_color", "face", "beard", "outfit", "color", "shoes", "back"]
const ROW_NAMES := {"hat": "Hat", "skin": "Skin", "body": "Body", "build": "Build", "hair": "Hair",
	"hair_color": "Hair colour", "face": "Face", "beard": "Beard", "outfit": "Clothes", "color": "Second colour", "shoes": "Shoes", "back": "On the back"}
const FACE_ROWS := ["hat", "skin", "hair", "hair_color", "face", "beard"] # the workbench zooms in on these
const DEFAULT := {"hat": 0, "skin": 2, "body": 0, "build": 0, "hair": 1, "hair_color": 1, "face": 0, "beard": 0,
	"outfit": 0, "color": 0, "shoes": 0, "back": 0}

const SKATES := 8 # number of the ice skates

# "covers": hides the hair on top of the head
const OPTIONS := {
	"hat": [
		{"name": "Helmet", "covers": true, "desc": "Whatever comes with your armour"},
		{"name": "No hat", "desc": "Show off that hair"},
		{"name": "Chicken", "covers": true, "desc": "It thinks you are its nest"},
		{"name": "Cooking pot", "covers": true, "desc": "Dinner is cancelled"},
		{"name": "Jester's cap", "covers": true, "desc": "Two horns, two bells, no shame"},
		{"name": "Wizard hat", "covers": true, "desc": "Contains no actual magic"},
		{"name": "Panettone", "covers": true, "desc": "With raisins. Do not eat during the fight"},
		{"name": "Crown", "desc": "Says who?"},
		{"name": "Viking horns", "covers": true, "desc": "Real vikings never wore these"},
		{"name": "Pirate hat", "covers": true, "desc": "The sea is that way"},
		{"name": "Chef's hat", "covers": true, "desc": "Today: chopped knight"},
		{"name": "Top hat", "covers": true, "desc": "A duel, but make it elegant"},
		{"name": "Propeller cap", "covers": true, "desc": "Spins faster when you run"},
		{"name": "Rubber duck", "covers": true, "desc": "Quack"},
		{"name": "Cheese", "covers": true, "desc": "Comes with its own mouse"},
		{"name": "Pumpkin head", "covers": true, "face": true, "desc": "Two months late for Halloween"},
		{"name": "Candle", "covers": true, "desc": "A bright idea"},
		{"name": "Flower crown", "desc": "Fresh from the battlefield"},
		{"name": "Unicorn horn", "desc": "For decoration only"},
		{"name": "Lucy", "covers": true, "desc": "A toy poodle, fresh from her puppy cut. Wags when you run"},
	],
	"skin": [
		{"name": "Porcelain", "col": Color("f3d3bd")}, {"name": "Light", "col": Color("e6b896")},
		{"name": "Tan", "col": Color("d9a37c")}, {"name": "Olive", "col": Color("b98a5e")},
		{"name": "Brown", "col": Color("8d5a3a")}, {"name": "Dark brown", "col": Color("5a3524")},
		{"name": "Goblin green", "col": Color("6fa84a")}, {"name": "Ice blue", "col": Color("7fb4dd")},
		{"name": "Ghost white", "col": Color("eef3f6")}, {"name": "Golden statue", "col": Color("e8b93a"), "metal": 0.35},
	],
	# shoulders, waist, hips
	"body": [
		{"name": "Man", "shape": Vector3(1.0, 1.0, 1.0)},
		{"name": "Woman", "shape": Vector3(0.87, 0.82, 1.12)},
		{"name": "In between", "shape": Vector3(0.93, 0.91, 1.05)},
	],
	# shoulders, waist, arms and legs
	"build": [
		{"name": "Average", "shape": Vector3(1.0, 1.0, 1.0)},
		{"name": "Slim", "shape": Vector3(0.9, 0.84, 0.82)},
		{"name": "Muscular", "shape": Vector3(1.17, 1.06, 1.32)},
		{"name": "Round", "shape": Vector3(1.05, 1.3, 1.15)},
	],
	"hair": [{"name": "Bald"}, {"name": "Short"}, {"name": "Shoulder length"}, {"name": "Long"}, {"name": "Ponytail"},
		{"name": "Bun"}, {"name": "Two braids"}, {"name": "Mohawk"}, {"name": "Big curls"}, {"name": "Spiky"}],
	"hair_color": [
		{"name": "Black", "col": Color("1d1917")}, {"name": "Brown", "col": Color("54351f")}, {"name": "Chestnut", "col": Color("8a4a24")},
		{"name": "Ginger", "col": Color("cf6420")}, {"name": "Blond", "col": Color("e3bd62")}, {"name": "Grey", "col": Color("9b9b9b")},
		{"name": "White", "col": Color("f2f2f2")}, {"name": "Pink", "col": Color("f06bb0")}, {"name": "Blue", "col": Color("3a78e0")},
		{"name": "Green", "col": Color("3fae49")}, {"name": "Purple", "col": Color("8b45c9")},
	],
	"face": [{"name": "Calm"}, {"name": "Cheerful"}, {"name": "Angry"}, {"name": "Eye patch"}, {"name": "Glasses"},
		{"name": "Clown nose"}, {"name": "War paint"}, {"name": "Surprised"}],
	"beard": [{"name": "None"}, {"name": "Moustache"}, {"name": "Short beard"}, {"name": "Long beard"}, {"name": "Viking braids"}],
	"outfit": [{"name": "Tabard"}, {"name": "Kilt"}, {"name": "Long robe"}, {"name": "Striped jersey"}, {"name": "Jester's checks"},
		{"name": "Fur collar"}, {"name": "Cook's apron"}],
	"color": [
		{"name": "Leather", "col": Color("352a24")}, {"name": "White", "col": Color("f1eee6")}, {"name": "Black", "col": Color("17171c")},
		{"name": "Gold", "col": Color("e2b02e")}, {"name": "Pink", "col": Color("f079b8")}, {"name": "Turquoise", "col": Color("2bb8b0")},
		{"name": "Purple", "col": Color("7a3fb5")}, {"name": "Orange", "col": Color("ee7a1f")}, {"name": "Forest green", "col": Color("2f6b36")},
	],
	"shoes": [{"name": "Leather boots", "desc": "In your second colour"}, {"name": "Steel boots", "desc": "Clank, clank, clank"},
		{"name": "Fur boots", "desc": "Warm feet win fights"}, {"name": "Barefoot", "desc": "Mind the spikes"},
		{"name": "Sandals", "desc": "With socks, of course"}, {"name": "Trainers", "desc": "Do not make anybody faster"},
		{"name": "Rubber boots", "desc": "For puddles, and for after the duel"}, {"name": "Jester's shoes", "desc": "They ring at every step. Nearly"},
		{"name": "Ice skates", "desc": "Only for show, but what a show"}, {"name": "Clown shoes", "desc": "Size 62"},
		{"name": "Bunny slippers", "desc": "Fresh out of bed and into battle"}, {"name": "Duck feet", "desc": "Go well with the rubber duck"},
		{"name": "Lucy's paws", "desc": "Fluffy, and very quiet"}],
	"back": [{"name": "Cape"}, {"name": "Nothing"}, {"name": "Angel wings"}, {"name": "Dragon wings"}, {"name": "Turtle shell"},
		{"name": "Wind-up key"}, {"name": "Butterfly wings"}, {"name": "Lucy's cloak", "desc": "With her portrait and her paw prints"}],
}


## A complete look from whatever was saved or arrived over the network.
static func clean(l: Variant) -> Dictionary:
	var out := {}
	for r in ROWS:
		var i: Variant = l.get(r) if l is Dictionary else null
		out[r] = i if i is int and i >= 0 and i < OPTIONS[r].size() else DEFAULT[r]
	return out


static func random(only_unlocked := false) -> Dictionary:
	var out := {}
	for r in ROWS:
		out[r] = range(OPTIONS[r].size()).filter(func(i): return not only_unlocked or Glory.is_open(r, i)).pick_random()
	if randf() < 0.6: # mostly people, now and then a goblin
		out.skin = randi() % 6
	return out


static func pick(look: Dictionary, row: String) -> Dictionary:
	return OPTIONS[row][look[row]]


static func _pivot(parent: Node3D, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	parent.add_child(n)
	return n


static func _dome(r: float) -> SphereMesh:
	var s := Gear.ball(r)
	s.is_hemisphere = true
	s.height = r
	return s


## A small thing stuck on the face, at x, y from the middle of the head.
static func _on_face(head: Node3D, mesh: Mesh, x: float, y: float, m: Material, roll := 0.0, out := 0.0) -> MeshInstance3D:
	var z := -sqrt(maxf(0.17 * 0.17 - x * x - y * y, 0.0)) - out
	var mi := Gear.add(head, mesh, Vector3(x, 0.17 + y, z), m)
	mi.rotation_degrees = Vector3(0, rad_to_deg(asin(clampf(-x / 0.17, -1, 1))) * -1.0, roll)
	return mi


static func add_face(head: Node3D, look: Dictionary) -> void:
	var dark := Gear.mat(Color("2a201c"))
	var hair := Gear.mat(pick(look, "hair_color").col)
	var face: int = look.face
	for x in [-0.06, 0.06]:
		if face == 3 and x > 0:
			continue
		Gear.add(head, Gear.ball(0.034 if face == 7 else 0.025), Vector3(x, 0.19, -0.155), dark)
		var tilt: float = {1: 8.0, 2: -24.0, 7: 6.0}.get(face, 0.0) * signf(x)
		_on_face(head, Gear.box(0.062, 0.014, 0.02), x, 0.085 if face == 7 else (0.06 if face == 2 else 0.068), hair, -tilt, 0.004)
	_on_face(head, Gear.ball(0.045 if face == 5 else 0.024), 0, -0.012, Gear.mat(Color("e0242a")) if face == 5 else Gear.mat(pick(look, "skin").col.darkened(0.08)), 0, 0.006)
	match face:
		1:
			for i in 5:
				var a := (i - 2) * 0.026
				_on_face(head, Gear.box(0.03, 0.014, 0.012), a, -0.088 + a * a * 9.0, dark, a * 900.0)
		2:
			_on_face(head, Gear.box(0.08, 0.014, 0.012), 0, -0.085, dark)
		3:
			_on_face(head, Gear.cyl(0.036, 0.036, 0.012), 0.06, 0.022, dark, 0, 0.006).rotation_degrees = Vector3(90, -20, 0)
			Gear.add(head, Gear.cyl(0.173, 0.173, 0.014, 20), Vector3(0, 0.21, 0), dark, Vector3(0, 0, -12))
		4:
			var gold := Gear.mat(Color("d9b64a"), 1.0)
			for x in [-0.062, 0.062]:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.036
				ring.outer_radius = 0.046
				ring.rings = 16
				ring.ring_segments = 6
				Gear.add(head, ring, Vector3(x, 0.19, -0.19), gold, Vector3(90, 0, 0))
				Gear.add(head, Gear.box(0.01, 0.01, 0.16), Vector3(signf(x) * 0.125, 0.19, -0.11), gold, Vector3(0, signf(x) * -25, 0))
			Gear.add(head, Gear.box(0.04, 0.01, 0.01), Vector3(0, 0.195, -0.19), gold)
		6:
			var paint := Gear.mat(pick(look, "color").col if look.color > 0 else Color("2456b8"))
			for x in [-1.0, 1.0]:
				for k in 2:
					_on_face(head, Gear.box(0.055, 0.014, 0.01), x * 0.085, -0.025 - k * 0.03, paint, x * 12.0, 0.002)
		7:
			_on_face(head, Gear.ball(0.024), 0, -0.085, dark)


## `rig` gets the parts that swing or spin: [node, what it does, side].
static func add_hair(head: Node3D, look: Dictionary, covered: bool, movers: Array) -> void:
	var m := Gear.mat(pick(look, "hair_color").col, 0.0, 0.95)
	var kind: int = look.hair
	if kind in [1, 2, 3, 4, 5, 6] and not covered:
		Gear.add(head, _dome(0.186), Vector3(0, 0.17, 0.004), m, Vector3(24, 0, 0))
	if kind != 0 and kind != 7: # the back of the head shows under any hat
		Gear.add(head, Gear.ball(0.165), Vector3(0, 0.15, 0.032), m)
	match kind:
		2:
			Gear.add(head, Gear.ball(0.17), Vector3(0, 0.05, 0.075), m).scale = Vector3(1.1, 1.05, 0.65)
		3:
			Gear.add(head, Gear.ball(0.17), Vector3(0, 0.06, 0.08), m).scale = Vector3(1.1, 1.1, 0.65)
			var fall := _pivot(head, Vector3(0, 0.06, 0.15))
			Gear.add(fall, Gear.cyl(0.15, 0.07, 0.42, 12), Vector3(0, -0.2, 0.07), m).scale.z = 0.4
			movers.append([fall, "dangle", 0.5])
		4:
			var tail := _pivot(head, Vector3(0, 0.24, 0.17))
			Gear.add(tail, Gear.ball(0.05), Vector3(0, 0, 0.01), Gear.mat(pick(look, "color").col))
			Gear.add(tail, Gear.ball(0.075), Vector3(0, -0.08, 0.06), m).scale = Vector3(0.9, 1.5, 0.9)
			Gear.add(tail, Gear.cyl(0.062, 0.01, 0.3, 10), Vector3(0, -0.27, 0.08), m)
			movers.append([tail, "dangle", 0.9])
		5:
			Gear.add(head, Gear.ball(0.085), Vector3(0, 0.3 if covered else 0.38, 0.17 if covered else 0.07), m)
		6:
			for x in [-1.0, 1.0]:
				var braid := _pivot(head, Vector3(x * 0.165, 0.12, 0.02), Vector3(0, 0, x * 14))
				for i in 6:
					Gear.add(braid, Gear.ball(0.044 - i * 0.003), Vector3(0, -0.055 * i, 0), m)
				Gear.add(braid, Gear.cyl(0.03, 0.03, 0.025), Vector3(0, -0.32, 0), Gear.mat(pick(look, "color").col))
				Gear.add(braid, Gear.cyl(0.02, 0.035, 0.06), Vector3(0, -0.36, 0), m)
				movers.append([braid, "dangle", 0.8])
		7:
			if not covered:
				for i in 7:
					var a := deg_to_rad(-38.0 + i * 27.0)
					Gear.add(head, Gear.cyl(0.012, 0.05, 0.17, 8), Vector3(0, 0.17 + cos(a) * 0.22, sin(a) * 0.22), m, Vector3(rad_to_deg(a), 0, 0)).scale.x = 0.5
		8:
			if not covered:
				Gear.add(head, Gear.ball(0.25), Vector3(0, 0.31, 0.085), m)
				for i in 9:
					var a := i * TAU / 9.0
					Gear.add(head, Gear.ball(0.09), Vector3(cos(a) * 0.2, 0.33 + sin(i * 2.4) * 0.06, 0.1 + sin(a) * 0.18), m)
			else:
				for x in [-1.0, 1.0]:
					Gear.add(head, Gear.ball(0.11), Vector3(x * 0.15, 0.15, 0.07), m)
				Gear.add(head, Gear.ball(0.13), Vector3(0, 0.13, 0.13), m)
		9:
			if not covered:
				Gear.add(head, _dome(0.18), Vector3(0, 0.17, 0.004), m, Vector3(24, 0, 0))
				for i in 14:
					var a := i * 2.4
					var out := 0.25 + 0.65 * i / 13.0
					var d := Vector3(cos(a) * out, 1.0 - out * 0.45, sin(a) * out * 0.8 + 0.3).normalized()
					Gear._spike(head, Vector3(0, 0.17, 0) + d * 0.22, d, m, 0.16)


static func add_beard(head: Node3D, look: Dictionary, movers: Array) -> void:
	var m := Gear.mat(pick(look, "hair_color").col.lightened(0.04), 0.0, 0.95)
	var kind: int = look.beard
	if kind == 0:
		return
	for x in [-1.0, 1.0]:
		var half := _on_face(head, Gear.ball(0.03), x * 0.04, -0.05, m, x * -20.0, 0.008)
		half.scale = Vector3(1.7, 0.62, 0.7)
		if kind == 1:
			_on_face(head, Gear.ball(0.016), x * 0.092, -0.035, m, 0, 0.006)
	if kind >= 2:
		Gear.add(head, Gear.ball(0.15), Vector3(0, 0.055, -0.055), m).scale = Vector3(0.98, 0.72, 0.85)
	if kind >= 3:
		var low := _pivot(head, Vector3(0, 0.02, -0.12))
		if kind == 3:
			Gear.add(low, Gear.cyl(0.1, 0.012, 0.34, 10), Vector3(0, -0.15, -0.05), m).scale.z = 0.55
		else:
			var gold := Gear.mat(Color("dcae3b"), 1.0)
			for x in [-1.0, 1.0]:
				for i in 5:
					Gear.add(low, Gear.ball(0.036 - i * 0.003), Vector3(x * (0.05 + i * 0.004), -0.03 - 0.05 * i, -0.05), m)
				Gear.add(low, Gear.cyl(0.03, 0.03, 0.03), Vector3(x * 0.065, -0.22, -0.05), gold)
		movers.append([low, "dangle", 0.15])


## Hats that come instead of the helmet. The top of the head is at y 0.34.
static func add_hat(head: Node3D, look: Dictionary, team: Color, movers: Array) -> void:
	var cloth := Gear.mat(team)
	var second := Gear.mat(pick(look, "color").col if look.color > 0 else team.lightened(0.75))
	var white := Gear.mat(Color("fbfaf4"))
	var black := Gear.mat(Color("1b1b1f"))
	var gold := Gear.mat(Color("e6b93a"), 1.0)
	var steel := Gear.mat(Color("8d949d"), 0.9)
	var h := _pivot(head, Vector3(0, 0.27, 0.01), Vector3(5, 0, 0)) # the brim
	match int(look.hat):
		2: # chicken
			var straw := Gear.mat(Color("d8b45a"))
			Gear.add(h, Gear.cyl(0.24, 0.17, 0.08, 14), Vector3(0, 0.03, 0), straw)
			var bird := _pivot(h, Vector3(0, 0.07, 0.02))
			Gear.add(bird, Gear.ball(0.16), Vector3(0, 0.11, 0.0), white).scale = Vector3(0.95, 0.85, 1.2)
			Gear.add(bird, Gear.ball(0.08), Vector3(0, 0.27, -0.13), white)
			Gear.add(bird, Gear.cyl(0.055, 0.085, 0.14), Vector3(0, 0.2, -0.11), white, Vector3(-15, 0, 0))
			Gear.add(bird, Gear.cyl(0.0, 0.03, 0.08, 6), Vector3(0, 0.265, -0.235), Gear.mat(Color("f0951e")), Vector3(-90, 0, 0))
			var red := Gear.mat(Color("d8201f"))
			for i in 3:
				Gear.add(bird, Gear.ball(0.028), Vector3(0, 0.345 + 0.012 * (1 - absi(i - 1)), -0.17 + i * 0.04), red)
			Gear.add(bird, Gear.ball(0.024), Vector3(0, 0.215, -0.205), red).scale.y = 1.6
			for x in [-1.0, 1.0]:
				Gear.add(bird, Gear.ball(0.014), Vector3(x * 0.055, 0.29, -0.185), black)
				var wing := _pivot(bird, Vector3(x * 0.13, 0.16, 0.0))
				Gear.add(wing, Gear.ball(0.1), Vector3(x * 0.03, -0.04, 0.03), white).scale = Vector3(0.35, 0.75, 1.2)
				movers.append([wing, "flap", x])
			for i in 3:
				Gear.add(bird, Gear.cyl(0.03, 0.045, 0.2, 6), Vector3((i - 1) * 0.05, 0.22, 0.2), white, Vector3(38, 0, (1 - i) * 14)).scale.z = 0.4
			movers.append([bird, "bob", 1.0])
		3: # cooking pot, upside down
			Gear.add(h, Gear.cyl(0.19, 0.205, 0.24, 18), Vector3(0, 0.09, 0), steel)
			Gear.add(h, Gear.cyl(0.215, 0.215, 0.025, 18), Vector3(0, -0.03, 0), steel)
			Gear.add(h, Gear.box(0.045, 0.03, 0.4), Vector3(0, 0.03, 0.38), Gear.mat(Color("40281a")), Vector3(-8, 0, 0))
			Gear.add(h, Gear.ball(0.05), Vector3(0.08, 0.2, -0.08), Gear.mat(Color("70767e"), 0.9)).scale.y = 0.4 # a dent
		4: # jester
			Gear.add(h, _dome(0.195), Vector3(0, -0.02, 0), cloth)
			Gear.add(h, Gear.cyl(0.2, 0.2, 0.05, 16), Vector3(0, -0.01, 0), second)
			for x in [-1.0, 1.0]:
				var horn := _pivot(h, Vector3(x * 0.07, 0.1, 0), Vector3(0, 0, x * -38))
				var c := cloth if x < 0 else second
				Gear.add(horn, Gear.cyl(0.07, 0.11, 0.18), Vector3(0, 0.07, 0), c)
				Gear.add(horn, Gear.ball(0.07), Vector3(0, 0.16, 0), c)
				Gear.add(horn, Gear.cyl(0.02, 0.07, 0.22), Vector3(x * 0.09, 0.18, 0), c, Vector3(0, 0, x * -105))
				Gear.add(horn, Gear.ball(0.045), Vector3(x * 0.2, 0.14, 0), gold)
				movers.append([horn, "sway", x])
		5: # wizard
			Gear.add(h, Gear.cyl(0.33, 0.35, 0.02, 24), Vector3(0, 0, 0), cloth)
			Gear.add(h, Gear.cyl(0.2, 0.205, 0.05, 18), Vector3(0, 0.03, 0), second)
			Gear.add(h, Gear.cyl(0.11, 0.195, 0.24, 16), Vector3(0, 0.16, 0), cloth)
			Gear.add(h, Gear.cyl(0.05, 0.11, 0.2, 14), Vector3(0, 0.36, 0.03), cloth, Vector3(16, 0, 0))
			Gear.add(h, Gear.cyl(0.0, 0.052, 0.2, 12), Vector3(0.02, 0.51, 0.11), cloth, Vector3(42, 0, -10))
			for i in 7:
				var a := i * 2.4
				var y := 0.1 + i * 0.04
				var r := lerpf(0.185, 0.08, i / 7.0)
				Gear.add(h, Gear.box(0.035, 0.035, 0.035), Vector3(cos(a) * r, y, sin(a) * r), gold, Vector3(45, rad_to_deg(a), 45))
		6: # panettone
			var paper := Gear.mat(Color("8a5a2c"))
			Gear.add(h, Gear.cyl(0.21, 0.19, 0.2, 20), Vector3(0, 0.07, 0), paper)
			for i in 10:
				var a := i * TAU / 10.0
				Gear.add(h, Gear.box(0.03, 0.2, 0.012), Vector3(sin(a) * 0.201, 0.07, cos(a) * 0.201), Gear.mat(Color("d8b06a")), Vector3(0, rad_to_deg(a), 0))
			Gear.add(h, Gear.ball(0.235), Vector3(0, 0.2, 0), Gear.mat(Color("a9652a"))).scale.y = 0.72
			for i in 16:
				var a := i * 2.4
				var out := sqrt(i / 16.0) * 0.9
				var p := Vector3(cos(a) * out, sqrt(1.0 - out * out), sin(a) * out)
				Gear.add(h, Gear.ball(0.022), Vector3(0, 0.2, 0) + p * Vector3(0.235, 0.17, 0.235), Gear.mat([Color("3a1c12"), Color("ef8a1d"), Color("5aa83a"), Color("fff6e2")][i % 4]))
		7: # crown
			var top := 0.02 if look.hair != 0 else -0.01
			Gear.add(h, Gear.cyl(0.2, 0.19, 0.08, 20), Vector3(0, top, 0), gold)
			for i in 8:
				var a := i * TAU / 8.0
				var d := Vector3(sin(a), 0, -cos(a))
				Gear.add(h, Gear.cyl(0.0, 0.042, 0.12, 4), d * 0.185 + Vector3(0, top + 0.09, 0), gold)
				Gear.add(h, Gear.ball(0.022), d * 0.2 + Vector3(0, top, 0), Gear.mat([team, Color("2fbf71")][i % 2], 0.4))
		8: # viking
			Gear.add(h, _dome(0.2), Vector3(0, -0.02, 0), steel).scale.y = 1.1
			Gear.add(h, Gear.cyl(0.208, 0.208, 0.045, 18), Vector3(0, -0.01, 0), gold)
			Gear.add(h, _dome(0.21), Vector3(0, -0.02, 0), gold).scale = Vector3(0.12, 1.1, 1)
			var bone := Gear.mat(Color("efe3c4"))
			for x in [-1.0, 1.0]:
				Gear.add(h, Gear.cyl(0.05, 0.065, 0.14), Vector3(x * 0.24, 0.06, 0), bone, Vector3(0, 0, x * -70))
				Gear.add(h, Gear.cyl(0.032, 0.05, 0.14), Vector3(x * 0.325, 0.13, 0), bone, Vector3(0, 0, x * -28))
				Gear.add(h, Gear.cyl(0.0, 0.033, 0.16), Vector3(x * 0.335, 0.27, 0), bone, Vector3(0, 0, x * 14))
		9: # pirate
			Gear.add(h, _dome(0.195), Vector3(0, 0, 0), black)
			Gear.add(h, Gear.cyl(0.27, 0.2, 0.03, 20), Vector3(0, 0, 0), black)
			for i in 3: # the turned up brim
				var a := i * TAU / 3.0
				Gear.add(h, Gear.box(0.42, 0.18, 0.02), Vector3(sin(a) * 0.2, 0.09, -cos(a) * 0.2), black, Vector3(16, -rad_to_deg(a), 0))
				Gear.add(h, Gear.box(0.43, 0.022, 0.026), Vector3(sin(a) * 0.226, 0.178, -cos(a) * 0.226), gold, Vector3(16, -rad_to_deg(a), 0))
			Gear.add(h, Gear.ball(0.045), Vector3(0, 0.105, -0.218), white).scale.z = 0.5
			Gear.add(h, Gear.box(0.045, 0.035, 0.03), Vector3(0, 0.062, -0.21), white)
			for x in [-1.0, 1.0]:
				Gear.add(h, Gear.ball(0.012), Vector3(x * 0.017, 0.105, -0.24), black)
				Gear.add(h, Gear.box(0.15, 0.014, 0.014), Vector3(0, 0.05, -0.213), white, Vector3(0, 0, x * 25))
		10: # chef
			Gear.add(h, Gear.cyl(0.195, 0.19, 0.18, 20), Vector3(0, 0.06, 0), white)
			Gear.add(h, Gear.ball(0.17), Vector3(0, 0.24, 0), white)
			for i in 7:
				var a := i * TAU / 7.0
				Gear.add(h, Gear.ball(0.115), Vector3(cos(a) * 0.15, 0.22, sin(a) * 0.15), white)
		11: # top hat
			Gear.add(h, Gear.cyl(0.3, 0.3, 0.02, 24), Vector3.ZERO, black)
			Gear.add(h, Gear.cyl(0.21, 0.18, 0.36, 20), Vector3(0, 0.18, 0), black)
			Gear.add(h, Gear.cyl(0.19, 0.187, 0.06, 20), Vector3(0, 0.045, 0), Gear.mat(team))
		12: # propeller cap
			Gear.add(h, _dome(0.198), Vector3(0, -0.02, 0), cloth)
			for i in 3:
				Gear.add(h, _dome(0.203), Vector3(0, -0.02, 0), second, Vector3(0, i * 60, 0)).scale.x = 0.14
			Gear.add(h, Gear.cyl(0.14, 0.14, 0.015, 16), Vector3(0, -0.01, -0.17), second)
			Gear.add(h, Gear.cyl(0.012, 0.012, 0.1), Vector3(0, 0.22, 0), steel)
			var prop := _pivot(h, Vector3(0, 0.27, 0))
			Gear.add(prop, Gear.ball(0.025), Vector3.ZERO, gold)
			for x in [-1.0, 1.0]:
				Gear.add(prop, Gear.box(0.2, 0.012, 0.065), Vector3(x * 0.11, 0, 0), Gear.mat(Color("e0242a") if x < 0 else Color("2f7de0")), Vector3(x * 18, 0, 0))
			movers.append([prop, "spin", 1.0])
		13: # rubber duck
			var yellow := Gear.mat(Color("ffd21f"), 0.0, 0.3)
			var duck := _pivot(h, Vector3(0, 0.05, 0.02))
			Gear.add(duck, Gear.ball(0.19), Vector3(0, 0.07, 0.01), yellow).scale = Vector3(0.95, 0.68, 1.15)
			Gear.add(duck, Gear.ball(0.115), Vector3(0, 0.27, -0.07), yellow)
			Gear.add(duck, Gear.cyl(0.0, 0.07, 0.13), Vector3(0, 0.15, 0.2), yellow, Vector3(40, 0, 0))
			Gear.add(duck, Gear.ball(0.05), Vector3(0, 0.25, -0.185), Gear.mat(Color("f07818"))).scale = Vector3(1.1, 0.4, 1.0)
			for x in [-1.0, 1.0]:
				Gear.add(duck, Gear.ball(0.02), Vector3(x * 0.055, 0.31, -0.16), black)
				Gear.add(duck, Gear.ball(0.09), Vector3(x * 0.155, 0.08, 0.03), yellow).scale = Vector3(0.4, 0.7, 1.2)
			movers.append([duck, "bob", 0.6])
		14: # cheese with a mouse
			var cheese := Gear.mat(Color("f3c53c"))
			var hole := Gear.mat(Color("c8941f"))
			Gear.add(h, Gear.cyl(0.25, 0.25, 0.14, 24), Vector3(0, 0.06, 0), cheese)
			for i in 9:
				var a := i * 0.75
				Gear.add(h, Gear.ball(0.022 + 0.012 * (i % 3)), Vector3(cos(a) * 0.243, 0.06 + 0.03 * sin(i * 2.0), sin(a) * 0.243), hole)
			var grey := Gear.mat(Color("8f8f98"))
			var pink := Gear.mat(Color("f0a0a8"))
			var mouse := _pivot(h, Vector3(0.05, 0.13, -0.05), Vector3(0, 20, 0))
			Gear.add(mouse, Gear.ball(0.06), Vector3(0, 0.045, 0.02), grey).scale = Vector3(0.9, 0.9, 1.3)
			Gear.add(mouse, Gear.ball(0.042), Vector3(0, 0.075, -0.07), grey)
			Gear.add(mouse, Gear.ball(0.012), Vector3(0, 0.07, -0.113), pink)
			Gear.add(mouse, Gear.cyl(0.004, 0.009, 0.16, 6), Vector3(0.02, 0.02, 0.14), pink, Vector3(80, 15, 0))
			for x in [-1.0, 1.0]:
				Gear.add(mouse, Gear.ball(0.028), Vector3(x * 0.036, 0.115, -0.055), pink).scale.z = 0.35
				Gear.add(mouse, Gear.ball(0.008), Vector3(x * 0.02, 0.088, -0.107), black)
			movers.append([mouse, "bob", 0.5])
		15: # pumpkin over the whole head
			var orange := Gear.mat(Color("ef7a14"))
			for i in 9:
				var a := i * TAU / 9.0
				Gear.add(h, Gear.ball(0.15), Vector3(sin(a) * 0.12, -0.09, -cos(a) * 0.12), orange).scale = Vector3(0.75, 1.35, 0.75)
			Gear.add(h, Gear.cyl(0.02, 0.035, 0.12, 6), Vector3(0.01, 0.14, 0), Gear.mat(Color("4c7a2c")), Vector3(0, 0, -14))
			var glow := Gear.mat(Color("ffe06a"))
			glow.emission_enabled = true
			glow.emission = Color("ffb52e")
			for x in [-1.0, 1.0]:
				Gear.add(h, Gear.cyl(0.0, 0.05, 0.06, 3), Vector3(x * 0.075, -0.05, -0.225), glow, Vector3(0, 0, 0)).scale.z = 0.5
			for i in 5:
				Gear.add(h, Gear.box(0.036, 0.03, 0.03), Vector3((i - 2) * 0.036, -0.155 + absi(i - 2) * 0.014 + (i % 2) * 0.014, -0.232 + absi(i - 2) * 0.012), glow)
		16: # candle
			Gear.add(h, Gear.cyl(0.24, 0.2, 0.025, 20), Vector3(0, 0.05, 0), gold)
			Gear.add(h, _dome(0.19), Vector3(0, -0.02, 0), gold)
			Gear.add(h, Gear.cyl(0.075, 0.08, 0.26, 14), Vector3(0, 0.18, 0), white)
			for i in 4:
				Gear.add(h, Gear.ball(0.024), Vector3(cos(i * 1.7) * 0.075, 0.26 - i * 0.03, sin(i * 1.7) * 0.075), white).scale.y = 2.2
			var fire := Gear.mat(Color("ffd24a"))
			fire.emission_enabled = true
			fire.emission = Color("ff9a1f")
			fire.emission_energy_multiplier = 2.5
			var flame := _pivot(h, Vector3(0, 0.32, 0))
			Gear.add(flame, Gear.ball(0.034), Vector3(0, 0.035, 0), fire)
			Gear.add(flame, Gear.cyl(0.0, 0.032, 0.1, 10), Vector3(0, 0.09, 0), fire)
			movers.append([flame, "flicker", 1.0])
		17: # flower crown
			var leaf := Gear.mat(Color("3f8f3a"))
			for i in 10:
				var a := i * TAU / 10.0
				var at := Vector3(sin(a) * 0.19, 0.0, -cos(a) * 0.19)
				Gear.add(h, Gear.ball(0.045), at, leaf).scale.y = 0.6
				var col := Gear.mat([Color("f4f4f4"), Color("f06bb0"), Color("ffcf3a"), team.lightened(0.2)][i % 4])
				for k in 4:
					var b := k * TAU / 4.0 + 0.4
					var side := Vector3(cos(a), 0, sin(a))
					Gear.add(h, Gear.ball(0.023), at * 1.13 + side * cos(b) * 0.026 + Vector3.UP * sin(b) * 0.026, col)
				Gear.add(h, Gear.ball(0.015), at * 1.22, gold if i % 4 != 2 else white)
		18: # unicorn
			for i in 6:
				Gear.add(h, Gear.cyl(0.034 - (i + 1) * 0.0053, 0.036 - i * 0.0053, 0.062, 10), Vector3(0, 0.02 + i * 0.053, -0.17 - i * 0.026), [white, Gear.mat(Color("f5a6d6"))][i % 2], Vector3(-26, 0, 0))
			for x in [-1.0, 1.0]:
				Gear.add(h, Gear.cyl(0.0, 0.045, 0.13, 8), Vector3(x * 0.12, 0.09, -0.01), white, Vector3(0, 0, x * -18)).scale.z = 0.6
		19: # Lucy the toy poodle, lying on top with her front paws over the edge
			var fur := Gear.mat(LUCY, 0.0, 1.0)
			Gear.add(h, _dome(0.19), Vector3(0, -0.02, 0), cloth) # her cushion
			Gear.add(h, Gear.cyl(0.2, 0.2, 0.035, 18), Vector3(0, -0.01, 0), second)
			var dog := _pivot(h, Vector3(0, 0.14, 0.02))
			_curls(dog, Vector3(0, 0.07, 0.05), Vector3(0.12, 0.105, 0.17), 46, fur)
			for x in [-1.0, 1.0]: # legs as fluffy as the rest, all the way down
				_curls(dog, Vector3(x * 0.075, -0.01, -0.13), Vector3(0.042, 0.042, 0.085), 14, fur)
				_curls(dog, Vector3(x * 0.075, -0.065, -0.2), Vector3(0.04, 0.05, 0.04), 12, fur)
				_curls(dog, Vector3(x * 0.115, 0.0, 0.12), Vector3(0.05, 0.05, 0.085), 14, fur)
			Gear.add(dog, Gear.cyl(0.082, 0.088, 0.03, 16), Vector3(0, 0.155, -0.09), cloth, Vector3(-24, 0, 0)) # collar
			var face := _pivot(dog, Vector3(0, 0.25, -0.12))
			_poodle(face)
			movers.append([face, "tilt", 1.0])
			var tail := _pivot(dog, Vector3(0, 0.13, 0.2), Vector3(24, 0, 0))
			_curls(tail, Vector3(0, 0.05, 0), Vector3(0.034, 0.075, 0.034), 14, fur)
			movers.append([tail, "wag", 1.0])


const LUCY := Color("c98d55") # apricot


## A puppy cut: curls of one length all over, no pompoms and nothing shaved.
static func _curls(parent: Node3D, at: Vector3, size: Vector3, count: int, fur: Material) -> void:
	Gear.add(parent, Gear.ball(1.0), at, fur).scale = size * 1.06
	var curl := Gear.ball(0.0125)
	curl.radial_segments = 6
	curl.rings = 3
	count = int(count * 3.6)
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var out := sqrt(1.0 - y * y)
		var lift := 1.05 + 0.05 * sin(i * 7.3) # a little uneven, like real wool
		Gear.add(parent, curl, at + Vector3(cos(i * 2.39996) * out, y, sin(i * 2.39996) * out) * size * lift, fur).scale = Vector3.ONE * (1.0 + 0.25 * sin(i * 3.1))


## Lucy's head: round like a teddy bear, looking towards -Z.
static func _poodle(head: Node3D) -> void:
	var fur := Gear.mat(LUCY, 0.0, 1.0)
	var ears := Gear.mat(LUCY.darkened(0.16), 0.0, 1.0)
	var light := Gear.mat(LUCY.lightened(0.22), 0.0, 1.0)
	var black := Gear.mat(Color("17130f"), 0.0, 0.25)
	_curls(head, Vector3.ZERO, Vector3(0.12, 0.115, 0.11), 50, fur)
	_curls(head, Vector3(0, -0.035, -0.095), Vector3(0.056, 0.044, 0.048), 18, light) # short round muzzle
	Gear.add(head, Gear.ball(0.021), Vector3(0, -0.012, -0.16), black).scale = Vector3(1.2, 0.85, 0.8)
	Gear.add(head, Gear.ball(0.018), Vector3(0, -0.078, -0.138), Gear.mat(Color("ee8a94"))).scale = Vector3(0.9, 1.3, 0.45)
	for x in [-1.0, 1.0]:
		Gear.add(head, Gear.ball(0.021), Vector3(x * 0.05, 0.022, -0.122), black)
		Gear.add(head, Gear.ball(0.006), Vector3(x * 0.05 - 0.006, 0.031, -0.141), Gear.mat(Color.WHITE))
		_curls(head, Vector3(x * 0.128, -0.03, 0.0), Vector3(0.036, 0.09, 0.055), 22, ears)


## Sewn onto the cape, so it swings with it: her portrait above, her paw prints below.
static func add_lucy(at: Node3D) -> void:
	var face := _pivot(at, Vector3(0, 0, 0.012), Vector3(0, 180, 0))
	face.scale = Vector3(0.86, 0.86, 0.36)
	_poodle(face)


## How far the front (or back) of the body sticks out at this place.
static func _torso(x: float, y: float, r: Vector3, look: Dictionary, front: bool) -> float:
	var round_ := func(a: float, b: float) -> float: return sqrt(maxf(0.0, 1.0 - a * a - b * b))
	var g := lerpf(r.y, r.x, clampf((y - 0.1) / 0.46, 0.0, 1.0))
	var z: float = 0.62 * g * round_.call(x / g, 0.0) if y < 0.56 else 0.0
	z = maxf(z, 0.62 * r.x * round_.call(x / r.x, (y - 0.55) / (0.35 * r.x)))
	if y < 0.12:
		z = maxf(z, 0.72 * r.y * round_.call(x / r.y, 0.0))
	if look.body == 1 and front:
		var b := r.x * 0.72
		z = maxf(z, r.x * 0.3 + 0.62 * b * round_.call(x / b, (y - 0.42) / (0.62 * b)))
	if look.build == 3:
		var b := r.y * 1.12
		z = maxf(z, (0.03 if front else -0.03) + 0.86 * b * round_.call(x / b, (y - 0.2) / (0.9 * b)))
	return z


## Cloth lying on the chest or the back, from the shoulders down to the belt.
static func _panel(body: Node3D, r: Vector3, look: Dictionary, front: bool, wide: float, top: float, bottom: float, m: Material, out := 0.013) -> void:
	var side := -1.0 if front else 1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 12
	var rows := 14
	var before := []
	for c in cols + 1:
		before.append(0.0)
	for k in rows + 1:
		var y := lerpf(top, bottom, float(k) / rows)
		for c in cols + 1:
			var u := float(clampi(c, 1, cols - 1) - 1) / (cols - 2)
			var x := (u - 0.5) * wide * lerpf(0.94, 1.0, float(k) / rows)
			var z := _torso(x, y, r, look, front)
			z = maxf(z, before[c] - 0.3 * (top - bottom) / rows) # it hangs, and does not cling below a belly
			before[c] = z
			z += out + 0.004 * sin(u * 17.0 + 0.6) * float(k) / rows
			if c in [0, cols]: # turned in at the edges
				z -= out + 0.02
			st.add_vertex(Vector3(x, y, z * side))
	for k in rows:
		for c in cols:
			var a := k * (cols + 1) + c
			var b := a + cols + 1
			for i in ([a, b, a + 1, a + 1, b, b + 1] if front else [a, a + 1, b, a + 1, b + 1, b]):
				st.add_index(i)
	st.generate_normals()
	Gear.add(body, st.commit(), Vector3.ZERO, m)


## A smooth shape through a row of rounded outlines, for shoes. Each one: [how far back, half width, bottom, top].
static func _loft(rows: Array, m: Material, parent: Node3D, flat := 0.55) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 16
	var all := [[rows[0][0], 0.001, (rows[0][2] + rows[0][3]) * 0.5, (rows[0][2] + rows[0][3]) * 0.5 + 0.001]] + rows
	var last: Array = rows[-1]
	all.append([last[0], 0.001, (last[2] + last[3]) * 0.5, (last[2] + last[3]) * 0.5 + 0.001])
	for o in all:
		for i in sides:
			var a := i * TAU / sides
			var up := sin(a)
			var x: float = signf(cos(a)) * pow(absf(cos(a)), 0.8) * o[1]
			var y: float = lerpf(o[2], o[3], 0.5 + 0.5 * (signf(up) * pow(absf(up), flat) if up < 0.0 else up)) # flat below, round above
			st.add_vertex(Vector3(x, y, o[0]))
	for k in all.size() - 1:
		for i in sides:
			var a := k * sides + i
			var b := k * sides + (i + 1) % sides
			for v in [a, b, a + sides, b, b + sides, a + sides]:
				st.add_index(v)
	st.generate_normals()
	return Gear.add(parent, st.commit(), Vector3.ZERO, m)


## low: the shin, from the knee down. foot: turns around the ankle, 5 cm above the ground, toes towards -Z.
static func add_shoes(low: Node3D, foot: Node3D, look: Dictionary, team: Color, skin: Material, grey: Material, shin: float, thick: float, side: float) -> void:
	var col: Color = pick(look, "color").col
	var mat := func(c: Color, metal := 0.0, rough := 0.75) -> Material: return grey if grey else Gear.mat(c, metal, rough)
	var main: Material = mat.call(col)
	var dark: Material = mat.call(Color("241c18"))
	var kind := int(look.shoes)
	# the usual foot: heel, instep, ball, toes
	var last := func(w: float, l: float, puff: float) -> Array:
		return [[0.078, 0.03 * w, -0.034, 0.02], [0.066, 0.041 * w, -0.036, 0.035], [0.03, 0.045 * w, -0.036, 0.045 + puff], [-0.02, 0.044 * w, -0.036, 0.034 + puff],
			[-0.065 * l, 0.049 * w, -0.036, 0.014 + puff], [-0.11 * l, 0.052 * w, -0.036, 0.0 + puff], [-0.148 * l, 0.045 * w, -0.034, -0.008 + puff], [-0.17 * l, 0.028 * w, -0.031, -0.015 + puff * 0.7]]
	var sole := func(w: float, l: float, m: Material, h := 0.016) -> void:
		_loft([[0.084, 0.034 * w, -0.05, -0.05 + h], [0.06, 0.046 * w, -0.05, -0.05 + h], [-0.01, 0.043 * w, -0.05, -0.05 + h], [-0.1 * l, 0.057 * w, -0.05, -0.05 + h],
			[-0.15 * l, 0.05 * w, -0.049, -0.049 + h], [-0.178 * l, 0.03 * w, -0.046, -0.046 + h]], m, foot, 0.3)
	# around the leg, from a height above the ankle down to it
	var shaft := func(h: float, top: float, bottom: float, m: Material) -> void:
		Gear.add(low, Gear.cyl(top * thick, bottom * thick, h, 16), Vector3(0, -shin + h * 0.5, 0), m)
	var cuff := func(h: float, r: float, tall: float, m: Material) -> void:
		var ring := TorusMesh.new()
		ring.inner_radius = r * thick - tall * 0.5
		ring.outer_radius = r * thick + tall * 0.5
		ring.rings = 18
		ring.ring_segments = 8
		Gear.add(low, ring, Vector3(0, -shin + h, 0), m)
	match kind:
		0: # leather boots with a turned-down top
			_loft(last.call(1.0, 1.0, 0.004), main, foot)
			sole.call(1.0, 1.0, dark)
			Gear.add(foot, Gear.box(0.07, 0.012, 0.045), Vector3(0, -0.044, 0.055), dark)
			Gear.add(foot, Gear.ball(0.056), Vector3(0, 0.01, 0.01), main)
			shaft.call(0.24, 0.07, 0.054, main)
			var top: Material = mat.call(col.lightened(0.14))
			Gear.add(low, Gear.cyl(0.078 * thick, 0.082 * thick, 0.05, 16), Vector3(0, -shin + 0.225, 0), top)
			Gear.add(low, Gear.cyl(0.062 * thick, 0.06 * thick, 0.018, 16), Vector3(0, -shin + 0.05, 0), dark)
			Gear.add(low, Gear.box(0.024, 0.026, 0.012), Vector3(side * 0.06 * thick, -shin + 0.05, -0.02), mat.call(Color("d6a63a"), 1.0), Vector3(0, 80, 0))
		1: # steel: plates over the foot
			var steel: Material = mat.call(Color("a9b1bc"), 0.85)
			_loft(last.call(1.04, 1.06, 0.002), steel, foot)
			sole.call(1.0, 1.06, dark)
			for i in 4:
				Gear.add(foot, Gear.cyl(0.052 - i * 0.001, 0.056, 0.02, 14), Vector3(0, -0.018 - i * 0.007, -0.025 - i * 0.034), steel, Vector3(-72, 0, 0)).scale = Vector3(0.96, 1, 0.62 - i * 0.07)
			Gear.add(foot, Gear.ball(0.058), Vector3(0, 0.012, 0.01), steel)
			shaft.call(0.3, 0.076, 0.054, steel)
			cuff.call(0.3, 0.074, 0.016, mat.call(col if look.color > 0 else team))
			Gear.add(low, Gear.box(0.014, 0.24, 0.014), Vector3(0, -shin + 0.16, -0.066 * thick), steel, Vector3(-3, 0, 0))
		2: # fur
			_loft(last.call(1.08, 0.98, 0.012), mat.call(Color("6b4a30")), foot)
			sole.call(1.05, 1.0, dark)
			Gear.add(foot, Gear.ball(0.06), Vector3(0, 0.012, 0.01), mat.call(Color("6b4a30")))
			shaft.call(0.22, 0.074, 0.06, mat.call(Color("6b4a30")))
			var fur: Material = mat.call(col if look.color > 0 else Color("cdb797"), 0.0, 1.0)
			for i in 9:
				var a := i * TAU / 9.0
				Gear.add(low, Gear.ball(0.034), Vector3(sin(a) * 0.066 * thick, -shin + 0.215 + 0.006 * (i % 2), cos(a) * 0.066 * thick), fur)
			for h in [0.06, 0.12]: # laced around the leg
				cuff.call(h, 0.064 + h * 0.03, 0.01, fur)
		3, 4:
			var flesh: Material = skin
			_loft([[0.07, 0.028, -0.048, 0.015], [0.055, 0.036, -0.05, 0.03], [0.02, 0.037, -0.05, 0.04], [-0.03, 0.038, -0.05, 0.026], [-0.08, 0.046, -0.05, 0.0], [-0.115, 0.047, -0.05, -0.014], [-0.13, 0.042, -0.048, -0.02]], flesh if kind == 3 else mat.call(Color("f1eee6")), foot)
			Gear.add(foot, Gear.ball(0.05), Vector3(0, 0.01, 0.01), flesh if kind == 3 else mat.call(Color("f1eee6")))
			for i in 5: # the big toe is on the inside
				var x := side * (0.034 - i * 0.0165) * -1.0
				var big := 0.0145 if i == 0 else 0.0105 - i * 0.0006
				Gear.add(foot, Gear.ball(big), Vector3(x, -0.05 + big, -0.139 + i * i * 0.0022), flesh if kind == 3 else mat.call(Color("f1eee6"))).scale = Vector3(1, 0.9, 1.6)
			if kind == 3:
				shaft.call(0.3, 0.066, 0.047, flesh)
			else: # and the socks go under them
				shaft.call(0.2, 0.066, 0.05, mat.call(Color("f1eee6")))
				for h in [0.165, 0.185]:
					cuff.call(h, 0.062, 0.012, mat.call(team))
				sole.call(1.02, 0.94, dark, 0.012)
				for z in [0.0, -0.075]:
					Gear.add(foot, Gear.cyl(0.05, 0.053, 0.022, 16), Vector3(0, -0.028 if z < 0.0 else -0.012, z), main, Vector3(-80 if z < 0.0 else -65, 0, 0)).scale = Vector3(1, 1, 0.62 if z < 0.0 else 0.95)
				cuff.call(0.02, 0.05, 0.014, main)
		5: # trainers
			var white: Material = mat.call(Color("f4f4f2"))
			var bright: Material = mat.call(col if look.color > 0 else team)
			_loft(last.call(1.05, 1.04, 0.006), white, foot)
			sole.call(1.12, 1.06, white, 0.026)
			_loft([[0.09, 0.03, -0.034, -0.028], [0.05, 0.053, -0.034, -0.028], [-0.02, 0.05, -0.034, -0.028], [-0.1, 0.066, -0.034, -0.028], [-0.155, 0.057, -0.033, -0.027], [-0.19, 0.03, -0.031, -0.026]], bright, foot, 0.3)
			for x in [-1.0, 1.0]:
				for i in 3:
					Gear.add(foot, Gear.box(0.006, 0.05, 0.01), Vector3(x * 0.0455, -0.004, 0.012 - i * 0.02), bright, Vector3(28, 0, x * 14))
			for i in 4:
				Gear.add(foot, Gear.box(0.04, 0.006, 0.007), Vector3(0, 0.043 - i * 0.0095, -0.022 - i * 0.019), dark, Vector3(28, 0, 0))
			shaft.call(0.085, 0.058, 0.055, bright)
			cuff.call(0.085, 0.053, 0.016, white)
		6: # rubber boots
			var rubber: Material = mat.call(col if look.color > 0 else Color("f0c419"), 0.0, 0.28)
			_loft(last.call(1.12, 1.03, 0.014), rubber, foot)
			sole.call(1.12, 1.06, mat.call(Color("f4f1e8")), 0.018)
			Gear.add(foot, Gear.ball(0.062), Vector3(0, 0.01, 0.01), rubber)
			shaft.call(0.27, 0.084, 0.062, rubber)
			cuff.call(0.27, 0.081, 0.018, mat.call(Color("f4f1e8")))
		7: # one of each colour, with a curl and a bell
			var cloth: Material = mat.call(team if side > 0.0 else (col if look.color > 0 else team.lightened(0.6)))
			_loft(last.call(1.0, 1.0, 0.004), cloth, foot)
			sole.call(0.98, 1.0, dark, 0.012)
			for i in 7:
				var a := i * 0.42
				Gear.add(foot, Gear.ball(0.03 - i * 0.0026), Vector3(0, -0.018 + 0.05 * (1.0 - cos(a)), -0.155 - 0.05 * sin(a)), cloth)
			Gear.add(foot, Gear.ball(0.021), Vector3(0, 0.07, -0.145), mat.call(Color("f2c84b"), 0.8))
			Gear.add(foot, Gear.ball(0.054), Vector3(0, 0.01, 0.01), cloth)
			shaft.call(0.12, 0.062, 0.054, cloth)
			for i in 6:
				var a := i * TAU / 6.0
				Gear.add(low, Gear.cyl(0.036, 0.0, 0.06, 4), Vector3(sin(a) * 0.066 * thick, -shin + 0.105, cos(a) * 0.066 * thick), mat.call(Color("f2c84b")), Vector3(0, rad_to_deg(a), 0)).scale.z = 0.4
		8: # ice skates
			foot = _pivot(foot, Vector3(0, 0.027, 0)) # room for the blade
			var white: Material = mat.call(col if look.color > 0 else Color("f4f6fa"), 0.0, 0.45)
			_loft(last.call(0.96, 0.98, 0.006), white, foot)
			_loft([[0.083, 0.033, -0.05, -0.036], [0.05, 0.044, -0.05, -0.036], [-0.01, 0.041, -0.05, -0.036], [-0.1, 0.054, -0.05, -0.036], [-0.172, 0.029, -0.046, -0.033]], dark, foot, 0.3)
			var steel: Material = mat.call(Color("cfd8e2"), 0.95)
			Gear.add(foot, Gear.box(0.007, 0.022, 0.25), Vector3(0, -0.066, -0.045), steel)
			Gear.add(foot, Gear.cyl(0.011, 0.011, 0.007, 10), Vector3(0, -0.066, -0.17), steel, Vector3(0, 0, 90))
			Gear.add(foot, Gear.ball(0.055), Vector3(0, 0.01, 0.01), white)
			shaft.call(0.18, 0.066, 0.053, white)
			cuff.call(0.18, 0.062, 0.016, mat.call(team))
			for i in 5:
				Gear.add(low, Gear.box(0.036, 0.005, 0.008), Vector3(0, -shin + 0.05 + i * 0.026, -0.058 * thick - i * 0.001), dark)
			for i in 3:
				Gear.add(foot, Gear.box(0.036, 0.006, 0.007), Vector3(0, 0.044 - i * 0.01, -0.02 - i * 0.02), dark, Vector3(28, 0, 0))
		9: # clown shoes
			var red: Material = mat.call(col if look.color > 0 else Color("d8232a"), 0.0, 0.35)
			var yellow: Material = mat.call(Color("f5c518"), 0.0, 0.35)
			_loft([[0.08, 0.034, -0.034, 0.025], [0.05, 0.048, -0.036, 0.045], [-0.01, 0.05, -0.036, 0.045], [-0.07, 0.058, -0.036, 0.022], [-0.12, 0.074, -0.036, 0.018]], red, foot)
			_loft([[-0.11, 0.07, -0.036, 0.015], [-0.15, 0.086, -0.036, 0.036], [-0.2, 0.092, -0.036, 0.04], [-0.245, 0.078, -0.036, 0.024], [-0.27, 0.045, -0.034, -0.002]], yellow, foot)
			_loft([[0.09, 0.036, -0.05, -0.03], [0.05, 0.052, -0.05, -0.03], [-0.05, 0.056, -0.05, -0.03], [-0.15, 0.09, -0.05, -0.03], [-0.21, 0.096, -0.05, -0.03], [-0.28, 0.048, -0.048, -0.03]], dark, foot, 0.3)
			for x in [-1.0, 1.0]:
				Gear.add(foot, Gear.ball(0.026), Vector3(x * 0.026, 0.05, -0.035), yellow, Vector3(0, 0, x * 20)).scale = Vector3(1.2, 0.7, 0.5)
			Gear.add(foot, Gear.ball(0.055), Vector3(0, 0.01, 0.01), red)
			shaft.call(0.14, 0.062, 0.054, mat.call(Color("f4f4f2")))
			for h in [0.05, 0.085, 0.12]:
				cuff.call(h, 0.055, 0.016, red)
		10: # bunny slippers
			var pink: Material = mat.call(col if look.color > 0 else Color("f4a9c4"), 0.0, 1.0)
			var white: Material = mat.call(Color("fff6f8"), 0.0, 1.0)
			_loft([[0.082, 0.036, -0.046, 0.01], [0.05, 0.053, -0.05, 0.03], [-0.02, 0.056, -0.05, 0.045], [-0.08, 0.066, -0.05, 0.046], [-0.13, 0.066, -0.05, 0.036], [-0.17, 0.052, -0.048, 0.014], [-0.188, 0.026, -0.042, -0.01]], pink, foot)
			for x in [-1.0, 1.0]:
				Gear.add(foot, Gear.ball(0.02), Vector3(x * 0.026, 0.085, -0.055), pink, Vector3(35, 0, -x * 14)).scale = Vector3(0.95, 3.0, 0.6)
				Gear.add(foot, Gear.ball(0.013), Vector3(x * 0.027, 0.086, -0.065), white, Vector3(35, 0, -x * 14)).scale = Vector3(0.9, 3.2, 0.5)
				Gear.add(foot, Gear.ball(0.0085), Vector3(x * 0.026, 0.022, -0.157), mat.call(Color("17171c")))
				Gear.add(foot, Gear.ball(0.016), Vector3(x * 0.013, -0.012, -0.178), white)
			Gear.add(foot, Gear.ball(0.009), Vector3(0, 0.004, -0.186), mat.call(Color("e0457b")))
			Gear.add(foot, Gear.ball(0.03), Vector3(0, 0.0, 0.092), white)
			shaft.call(0.3, 0.066, 0.047, skin)
		11: # duck feet
			var orange: Material = mat.call(Color("f28c1e"), 0.0, 0.5)
			for i in 3:
				var a := (i - 1) * 0.42
				Gear.add(foot, Gear.ball(0.5), Vector3(sin(a) * 0.09, -0.034, -cos(a) * 0.1 + 0.01), orange, Vector3(0, -rad_to_deg(a), 0)).scale = Vector3(0.036, 0.034, 0.26)
				Gear.add(foot, Gear.cyl(0.0, 0.009, 0.03, 6), Vector3(sin(a) * 0.215, -0.036, -cos(a) * 0.225 + 0.01), dark, Vector3(-90, -rad_to_deg(a), 0))
			for i in 2:
				var a := (i - 0.5) * 0.42
				Gear.add(foot, Gear.cyl(0.062, 0.0, 0.19, 3), Vector3(sin(a) * 0.1, -0.041, -cos(a) * 0.1), orange, Vector3(-90, -rad_to_deg(a), 0)).scale = Vector3(0.85, 1, 0.12)
			Gear.add(foot, Gear.ball(0.034), Vector3(0, -0.02, 0.02), orange)
			shaft.call(0.2, 0.034, 0.028, orange)
			for h in [0.05, 0.09, 0.13]:
				cuff.call(h, 0.03, 0.008, orange)
			for i in 9:
				var a := i * TAU / 9.0
				Gear.add(low, Gear.ball(0.034), Vector3(sin(a) * 0.045 * thick, -shin + 0.2, cos(a) * 0.045 * thick), mat.call(Color("fbfbf8")))
		12: # a poodle's paws
			var fur: Material = mat.call(Color("d9a066"), 0.0, 1.0)
			_loft([[0.06, 0.036, -0.048, 0.02], [0.0, 0.05, -0.05, 0.03], [-0.07, 0.058, -0.05, 0.014], [-0.11, 0.05, -0.05, -0.004]], fur, foot)
			for i in 4:
				var x := (i - 1.5) * 0.029
				Gear.add(foot, Gear.ball(0.02), Vector3(x, -0.03, -0.115 + absf(x) * 0.35), fur).scale = Vector3(0.9, 1, 1.4)
				Gear.add(foot, Gear.cyl(0.0, 0.005, 0.018, 6), Vector3(x, -0.034, -0.146 + absf(x) * 0.35), dark, Vector3(-100, 0, 0))
			if grey:
				shaft.call(0.22, 0.075, 0.06, fur)
			else:
				_curls(foot, Vector3(0, 0.0, -0.01), Vector3(0.05, 0.045, 0.075), 26, fur)
				_curls(low, Vector3(0, -shin + 0.12, 0), Vector3(0.072 * thick, 0.11, 0.072 * thick), 46, fur)


## Clothes on the torso; what hangs below the belt is real cloth and goes into `cloths`. r: x shoulders, y waist, z hips (radii); depth: how flat the body is.
static func add_outfit(body: Node3D, look: Dictionary, team: Color, r: Vector3, depth: float, cloths: Array, leg: float) -> void:
	var cloth := Gear.mat(team)
	var col: Color = pick(look, "color").col
	var second := Gear.mat(col)
	var bright := Gear.mat(col if look.color > 0 else team.lightened(0.7)) # leather would hardly show
	var wrap := func(top: float, bottom: float, h: float, y: float, m: Material):
		Gear.add(body, Gear.cyl(top, bottom, h, 18), Vector3(0, y, 0), m).scale.z = depth + 0.06
	# front and back, over the shoulders and under the belt
	var tabard := func(length: float) -> void:
		var wide := r.x * 1.25
		for front in [true, false]:
			var side := -1.0 if front else 1.0
			_panel(body, r, look, front, wide, 0.555 + 0.35 * r.x * 0.93, 0.07, cloth)
			if length > 0.0:
				var z := _torso(0.5 * wide, 0.08, r, look, front) + 0.006
				var middle := _torso(0.0, 0.08, r, look, front) + 0.009
				cloths.append(Cloth.new(body, side, [Vector3(-wide * 0.5, 0.08, z * side), Vector3(wide * 0.5, 0.08, z * side)], length, 0.02, r.z, leg,
					{"col": team, "col2": bright.albedo_color, "bulge": Vector2(middle - z, 0.02), "fold": 0.011, "folds": 1.6}))
	var skirt := func(length: float, flare: float, extra: Dictionary) -> void:
		var out := r.z + 0.012
		cloths.append(Cloth.new(body, 0.0, [Vector3(0, 0.07, -out * depth), Vector3(out, 0.07, 0), Vector3(0, 0.07, out * depth), Vector3(-out, 0.07, 0)],
			length, flare, r.z, leg, {"col": team, "col2": bright.albedo_color}.merged(extra)))
	# the torso narrows from the shoulders (y 0.56) to the waist (y 0.1)
	var girth := func(y: float) -> float: return lerpf(r.y, r.x, clampf((y - 0.1) / 0.46, 0.0, 1.0)) + 0.012
	match int(look.outfit):
		0:
			tabard.call(0.46)
		1:
			tabard.call(0.0)
			skirt.call(0.42, 0.1, {"pattern": Cloth.TARTAN, "fold": 0.05, "folds": 20.0})
		2:
			tabard.call(0.0)
			Gear.add(body, Gear.cyl(girth.call(0.52), girth.call(0.08), 0.46, 24), Vector3(0, 0.31, 0), cloth).scale.z = 0.66
			skirt.call(0.72, 0.13, {"fold": 0.07, "folds": 9.0})
			_panel(body, r, look, true, 0.07, 0.6, 0.07, bright, 0.022)
		3:
			for i in 6:
				var y := 0.13 + i * 0.075
				wrap.call(girth.call(y + 0.037), girth.call(y - 0.037), 0.075, y, [cloth, bright][i % 2])
			wrap.call(r.z + 0.012, r.z + 0.02, 0.16, -0.01, cloth)
		4:
			for i in 8:
				for k in 3:
					var a := (i + 0.5) * TAU / 8.0
					var y := 0.16 + k * 0.13
					var g: float = girth.call(y)
					Gear.add(body, Gear.box(g * 0.8, 0.13, 0.02), Vector3(sin(a) * g * 0.94, y, cos(a) * g * 0.94 * (depth + 0.04)), [cloth, bright][(i + k) % 2], Vector3(0, rad_to_deg(atan2(sin(a) * (depth + 0.04), cos(a))), 0))
			for i in 8:
				var a := (i + 0.5) * TAU / 8.0
				Gear.add(body, Gear.cyl(0.075, 0.0, 0.2, 3), Vector3(sin(a) * (r.z + 0.03), -0.05, cos(a) * (r.z + 0.03) * depth), [bright, cloth][i % 2], Vector3(0, rad_to_deg(a), 0)).scale.z = 0.5
		5:
			tabard.call(0.4)
			var fur := Gear.mat(Color("8b6b4c") if look.color == 0 else col, 0.0, 1.0)
			for i in 12:
				var a := i * TAU / 12.0
				Gear.add(body, Gear.ball(0.095), Vector3(sin(a) * (r.x - 0.03), 0.58 - 0.03 * absf(cos(a)), cos(a) * r.x * (depth + 0.05)), fur)
		6:
			tabard.call(0.0)
			var linen := Gear.mat(Color("f4f1e8"))
			_panel(body, r, look, true, r.x * 1.05, 0.5, 0.07, linen, 0.024)
			var z := _torso(r.z * 0.8, 0.08, r, look, true) + 0.008
			cloths.append(Cloth.new(body, -1.0, [Vector3(-r.z * 0.8, 0.08, -z), Vector3(r.z * 0.8, 0.08, -z)], 0.55, 0.05, r.z, leg,
				{"col": linen.albedo_color, "col2": bright.albedo_color, "pattern": Cloth.APRON, "bulge": Vector2(_torso(0, 0.08, r, look, true) + 0.012 - z, 0.03), "fold": 0.01, "folds": 1.8}))
			for p in [Vector2(-0.08, 0.3), Vector2(0.05, 0.42), Vector2(0.09, 0.27)]: # tomato sauce, honestly
				Gear.add(body, Gear.ball(0.02), Vector3(p.x, p.y, -_torso(p.x, p.y, r, look, true) - 0.024), Gear.mat(Color("c43a1e"))).scale.z = 0.3
	if look.color > 0: # a sash, so that the second colour always shows
		wrap.call(r.y + 0.035, r.y + 0.035, 0.035, 0.125, second)


static func add_back(body: Node3D, look: Dictionary, team: Color, z: float, movers: Array) -> void:
	var white := Gear.mat(Color("fbfbf8"))
	match int(look.back):
		2:
			for x in [-1.0, 1.0]:
				var wing := _pivot(body, Vector3(x * 0.08, 0.42, z))
				for i in 6: # feathers, longest at the top
					var length := 0.52 - i * 0.055
					Gear.add(wing, Gear.ball(0.5), Vector3(x * (0.1 + length * 0.4), 0.2 - i * 0.085, 0.03 + i * 0.008), white, Vector3(0, 0, x * (38 - i * 17))).scale = Vector3(length, 0.1, 0.045)
				movers.append([wing, "wing", x])
		3:
			var hide := Gear.mat(team.darkened(0.25))
			var bone := Gear.mat(Color("2a2024"))
			for x in [-1.0, 1.0]:
				var wing := _pivot(body, Vector3(x * 0.08, 0.42, z))
				for i in 4:
					var a := deg_to_rad(52.0 - i * 32.0)
					var d := Vector3(x * cos(a), sin(a), 0)
					var length := 0.62 - i * 0.07
					var rod := Gear.add(wing, Gear.cyl(0.008, 0.02, length, 6), d * length * 0.5 + Vector3(0, 0, 0.03), bone)
					rod.quaternion = Quaternion(Vector3.UP, d)
					if i < 3: # skin between two fingers
						var b := deg_to_rad(52.0 - i * 32.0 - 16.0)
						var e := Vector3(x * cos(b), sin(b), 0)
						var web := Gear.add(wing, Gear.cyl(0.155, 0.0, length * 0.84, 3), e * length * 0.42 + Vector3(0, 0, 0.03), hide)
						web.quaternion = Quaternion(Vector3.UP, e)
						web.scale = Vector3(1, 1, 0.08)
				movers.append([wing, "wing", x])
		4:
			var shell := Gear.add(body, Gear.ball(0.3), Vector3(0, 0.28, z + 0.0), Gear.mat(Color("4d7a35")))
			shell.scale = Vector3(0.95, 1.12, 0.62)
			var plate := Gear.mat(Color("7fa84a"))
			for p in [Vector2(0, 0.0), Vector2(0, 0.17), Vector2(0, -0.17), Vector2(0.15, 0.09), Vector2(-0.15, 0.09), Vector2(0.15, -0.09), Vector2(-0.15, -0.09)]:
				var out: float = 0.186 * sqrt(maxf(1.0 - pow(p.x / 0.285, 2) - pow(p.y / 0.336, 2), 0.0))
				Gear.add(body, Gear.cyl(0.05, 0.075, 0.03, 6), Vector3(p.x, 0.28 + p.y, z + out), plate, Vector3(90 - p.y * 160, p.x * 200, 0))
			Gear.add(body, Gear.cyl(0.3, 0.3, 0.05, 20), Vector3(0, 0.28, z), Gear.mat(Color("e6d28c")), Vector3(90, 0, 0)).scale = Vector3(0.98, 1, 1.15)
		5:
			var brass := Gear.mat(Color("d6a63a"), 1.0)
			var key := _pivot(body, Vector3(0, 0.34, z))
			Gear.add(key, Gear.cyl(0.025, 0.025, 0.24), Vector3(0, 0, 0.1), brass, Vector3(90, 0, 0))
			for x in [-1.0, 1.0]:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.055
				ring.outer_radius = 0.1
				ring.rings = 18
				ring.ring_segments = 8
				Gear.add(key, ring, Vector3(x * 0.1, 0, 0.23), brass, Vector3(90, 0, 0))
			movers.append([key, "wind", 1.0])
		6:
			var main := Gear.mat(pick(look, "color").col if look.color > 0 else Color("ee7a1f"))
			var dots := Gear.mat(team.lightened(0.3))
			for x in [-1.0, 1.0]:
				var wing := _pivot(body, Vector3(x * 0.05, 0.36, z + 0.02))
				Gear.add(wing, Gear.ball(0.5), Vector3(x * 0.27, 0.17, 0.02), main, Vector3(0, 0, x * 32)).scale = Vector3(0.52, 0.36, 0.03)
				Gear.add(wing, Gear.ball(0.5), Vector3(x * 0.2, -0.14, 0.02), main, Vector3(0, 0, x * -40)).scale = Vector3(0.38, 0.27, 0.03)
				Gear.add(wing, Gear.ball(0.5), Vector3(x * 0.35, 0.22, 0.02), dots).scale = Vector3(0.15, 0.15, 0.045)
				Gear.add(wing, Gear.ball(0.5), Vector3(x * 0.24, -0.17, 0.02), dots).scale = Vector3(0.11, 0.11, 0.045)
				movers.append([wing, "wing", x])
