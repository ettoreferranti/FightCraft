class_name Icons
extends Node
## Small pictures for the menus, taken of the real models, one per frame.
## Icons.of("hat:3") returns a texture at once; the picture appears in it when it is ready.
## Keys: "<workbench row>:<choice>", "weather:<look>", "twist:<choice>", "bot:<level>", "fighter:<colour>:<n>" or a name in _thing().

const SIZE := 176
static var _ready_made := {} # key -> ImageTexture
static var _wanted: Array = [] # asked for by a menu
static var _later: Array = [] # drawn when there is nothing else to do
static var _people := {} # key -> [loadout, colour, costume]
var _view := SubViewport.new()
var _cam := Camera3D.new()
var _busy := false


static func of(key: String) -> Texture2D:
	if not _ready_made.has(key):
		_ready_made[key] = ImageTexture.create_from_image(Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8))
		_wanted.append(key)
	return _ready_made[key]


## The portrait of one player.
static func fighter(loadout: Dictionary, color: int, costume := "") -> Texture2D:
	var key := "fighter:%d:%d" % [color, hash([loadout, costume])]
	_people[key] = [loadout.duplicate(true), color, costume]
	return of(key)


static func waiting() -> bool:
	return not _wanted.is_empty()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view.size = Vector2i(SIZE, SIZE)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.rotation_degrees.y = 180
	_view.add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 150, 0)
	sun.light_energy = 1.5
	_view.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0, 0, 0, 0)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("c4cde2")
	we.environment.ambient_light_energy = 0.9
	_view.add_child(we)
	for row in Gear.SLOTS:
		for i in Gear.PARTS[row].size():
			if not Gear.PARTS[row][i].has("side"):
				_later.append("%s:%d" % [row, i])
	for row in Wardrobe.ROWS:
		for i in Wardrobe.OPTIONS[row].size():
			_later.append("%s:%d" % [row, i])


func _process(_dt: float) -> void:
	if _busy or DisplayServer.get_name() == "headless" or (Game.phase == "fight" and not get_tree().paused and _wanted.is_empty()):
		return
	while _wanted.is_empty() and _later:
		of(_later.pop_front())
	if _wanted:
		_draw(_wanted.pop_front())


func _draw(key: String) -> void:
	_busy = true
	var stage := Node3D.new()
	_view.add_child(stage)
	_look_at(0.0, 1.0)
	_build(stage, key)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	if img and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
		_ready_made[key].update(img)
	stage.queue_free()
	_busy = false


## What the camera sees: the middle's height and how many metres fit.
func _look_at(middle: float, metres: float) -> void:
	_cam.position = Vector3(0, middle, -6)
	_cam.size = metres


func _build(stage: Node3D, key: String) -> void:
	var part := key.split(":")
	var row := part[0]
	var i := int(part[1]) if part.size() > 1 else 0
	if row in Wardrobe.ROWS:
		_looks(stage, row, i)
	elif row in Gear.SLOTS:
		_gear(stage, row, i)
	elif row == "fighter":
		var who: Array = _people[key]
		var r := _person(stage, who[0], who[1], 0.45)
		if who[2]:
			r.dress_up(who[2])
			_settle(r, 0.45)
		_look_at(1.2, 1.9)
	elif row == "bot":
		_bot(stage, i)
	elif row == "weather":
		_weather(stage, part[1])
	elif row == "twist":
		_twist(stage, part[1])
	else:
		_thing(stage, row)


func _person(stage: Node3D, loadout: Dictionary, color: int, turn: float) -> Rig:
	var r := Rig.new()
	stage.add_child(r)
	r.setup(loadout, Game.COLORS[color])
	_settle(r, turn)
	return r


func _settle(r: Rig, turn: float) -> void:
	for k in 25:
		r.pose(Fighter.IDLE, 0, false, 0, true, 0, 0.02)
	r.rotation.y = turn


func _looks(stage: Node3D, row: String, i: int) -> void:
	if row == "color":
		Gear.add(stage, Gear.ball(0.36), Vector3.ZERO, Gear.mat(Wardrobe.OPTIONS.color[i].col))
		return
	var l: Dictionary = {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0}
	l.look = Wardrobe.DEFAULT.duplicate()
	l.look.hat = 1
	l.look.back = 1
	l.look[row] = i
	if row == "hair_color":
		l.look.hair = 3
	if row == "hat" and i == 0:
		l.armor = 2
	var turn := 0.35
	if row == "hat":
		_look_at(1.76, 0.95)
	elif row in Wardrobe.FACE_ROWS:
		_look_at(1.6 if row in ["hair", "hair_color", "beard"] else 1.63, 0.8 if row in ["hair", "hair_color", "beard"] else 0.6)
	elif row == "back":
		turn = PI + 0.45
		_look_at(1.25, 1.75)
	elif row == "shoes":
		turn = 0.7
		_look_at(0.2, 0.75)
	elif row == "outfit":
		_look_at(0.98, 1.6)
	else:
		_look_at(1.15, 1.6)
	if row in ["face", "beard"]:
		turn = 0.15
	var r := _person(stage, l, 1 if row == "outfit" else 0, turn)
	r._grip.visible = false


## A weapon lying across the picture, seen from its flat side.
func _weapon(stage: Node3D, l: Dictionary, middle: float, lean := -42.0, at := Vector3.ZERO) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.z = lean
	stage.add_child(holder)
	var w := Gear.build_weapon(l)
	w.rotation_degrees.y = 68
	w.position.y = -middle
	holder.add_child(w)
	if Gear.is_loose(l): # lay the loose chain out
		var link := Gear.loose_length(l) / Gear.CHAIN_LINKS * 0.9
		var from: float = Gear.part(l, "handle").len
		for k in Gear.CHAIN_LINKS:
			w.get_node("Link%d" % k).position.y = from + (k + 0.5) * link
		w.get_node("Head").position.y = from + Gear.CHAIN_LINKS * link
	return holder


func _gear(stage: Node3D, row: String, i: int) -> void:
	var l := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0}
	l[row] = i
	match row:
		"handle":
			_weapon(stage, l, 0.95 * [0.45, 0.7, 1.0][i])
			_look_at(0, 2.0)
		"head":
			if i == 14: # a naginata belongs on a pole
				l.handle = 1
			_weapon(stage, l, {0: 0.5, 1: 0.5, 8: 0.5, 11: 0.35, 12: 0.28, 13: 0.32, 14: 0.75}.get(i, 0.22))
			_look_at(0, {0: 1.35, 1: 1.35, 8: 1.5, 11: 1.0, 12: 1.0, 13: 1.6, 14: 1.35}.get(i, 0.95))
		"material":
			_weapon(stage, l, 0.5)
			_look_at(0, 1.3)
		"extra":
			if i == 0:
				_none(stage)
				return
			l.head = 4 if i in [2, 3] else 0
			_weapon(stage, l, {1: 0.5, 2: 0.45, 3: 0.2, 4: 0.12}[i])
			_look_at(0, {1: 1.1, 2: 1.5, 3: 0.95, 4: 0.7}[i])
		"offhand":
			if i == 0:
				_none(stage)
				return
			var s := Gear.build_shield(l, Game.COLORS[1])
			s.rotation_degrees.y = 22
			stage.add_child(s)
			_look_at(-0.07 if i == 2 else 0.0, 1.25 if i == 2 else 0.7)
		"armor":
			l.look = Wardrobe.DEFAULT.duplicate()
			var r := _person(stage, l, 1, 0.4)
			r._grip.visible = false
			_look_at(1.32, 1.45)
		"ranged":
			if i == 0:
				_none(stage)
				return
			l.head = Gear.PARTS.ranged[i].head
			l.ranged = 0
			if i == 1:
				for k in 3:
					_weapon(stage, l, 0.13, -42.0 + (k - 1) * 28.0, Vector3((1 - k) * 0.12, 0, k * 0.05))
				_look_at(0, 0.62)
			elif i == 4:
				for k in 3:
					var star := _weapon(stage, l, 0.0, k * 25.0, Vector3([0.17, -0.17, 0.0][k], [-0.1, -0.1, 0.17][k], k * 0.05))
					star.get_child(0).rotation_degrees.y = 90
				_look_at(0, 0.72)
			elif i == 2:
				_weapon(stage, l, 0.0, -30.0)
				_look_at(0, 1.5)
			else:
				var w := Gear.build_weapon(l)
				w.rotation_degrees = Vector3(70, 0, 0)
				var turned := Node3D.new()
				turned.rotation_degrees.z = -32
				stage.add_child(turned)
				turned.add_child(w)
				w.position = Vector3(0, -0.24, 0)
				_look_at(0, 1.1)


func _none(stage: Node3D) -> void:
	var m := Gear.mat(Color("9a8f84"))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.24
	ring.outer_radius = 0.31
	Gear.add(stage, ring, Vector3.ZERO, m, Vector3(90, 0, 0))
	Gear.add(stage, Gear.box(0.52, 0.07, 0.06), Vector3.ZERO, m, Vector3(0, 0, 45))


func _bot(stage: Node3D, i: int) -> void:
	var l: Dictionary = [
		{"handle": 0, "head": 0, "material": 0, "extra": 0, "offhand": 0, "armor": 0, "ranged": 0},
		{"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 1, "armor": 2, "ranged": 0},
		{"handle": 1, "head": 3, "material": 2, "extra": 0, "offhand": 0, "armor": 3, "ranged": 0},
		{"handle": 0, "head": 8, "material": 3, "extra": 0, "offhand": 0, "armor": 3, "ranged": 0}][i].duplicate()
	l.look = Wardrobe.DEFAULT.merged([{"hat": 13, "face": 1}, {}, {"hat": 8, "face": 2, "beard": 4}, {"hat": 7, "face": 2, "back": 3, "skin": 9}][i], true)
	_person(stage, l, [2, 1, 0, 3][i], 0.4)
	_look_at(1.18, 2.0)


func _cloud(stage: Node3D, col: Color, y: float) -> void:
	for b in [[-0.22, 0.0, 0.15], [0.0, 0.08, 0.21], [0.22, 0.0, 0.16], [0.05, -0.05, 0.16]]:
		Gear.add(stage, Gear.ball(b[2]), Vector3(b[0], y + b[1], 0), Gear.mat(col))


func _sun(stage: Node3D, y: float) -> void:
	var m := Looks.glow(Color("ffcf3a"))
	Gear.add(stage, Gear.ball(0.2), Vector3(0, y, 0.3), m)
	for k in 10:
		var a := k * TAU / 10.0
		Gear.add(stage, Gear.box(0.04, 0.12, 0.03), Vector3(sin(a) * 0.32, y + cos(a) * 0.32, 0.3), m, Vector3(0, 0, -rad_to_deg(a)))


func _weather(stage: Node3D, look: String) -> void:
	match look:
		"sun":
			_sun(stage, 0.0)
		"sunrise":
			_sun(stage, -0.08)
			Gear.add(stage, Gear.box(0.95, 0.3, 0.2), Vector3(0, -0.26, -0.2), Gear.mat(Color("c86a3a")))
			Gear.add(stage, Gear.box(0.95, 0.04, 0.22), Vector3(0, -0.1, -0.2), Gear.mat(Color("ffb066")))
		"rain":
			_cloud(stage, Color("8c97a8"), 0.16)
			for k in 7:
				Gear.add(stage, Gear.box(0.025, 0.14, 0.025), Vector3(-0.3 + k * 0.1, -0.16 - 0.13 * (k % 2), 0), Looks.glow(Color("6db4ff")), Vector3(0, 0, 14))
		"snow":
			var m := Looks.glow(Color("eaf5ff"))
			for k in 6:
				var a := k * TAU / 6.0
				var out := Vector3(sin(a), cos(a), 0)
				Gear.add(stage, Gear.box(0.045, 0.4, 0.04), out * 0.2, m, Vector3(0, 0, -rad_to_deg(a)))
				for side in [-1.0, 1.0]:
					Gear.add(stage, Gear.box(0.035, 0.14, 0.04), out * 0.28 + out.rotated(Vector3.BACK, side * 0.9) * 0.06, m, Vector3(0, 0, -rad_to_deg(a) + side * 50.0))
		"ice":
			var clear := Gear.mat(Color("9fdcf7"), 0.5)
			clear.roughness = 0.05
			Gear.add(stage, Gear.box(0.5, 0.5, 0.5), Vector3(0, -0.02, 0), clear, Vector3(24, 38, 0))
			for k in 3:
				Gear.add(stage, Gear.box(0.02, [0.24, 0.16, 0.12][k], 0.02), Vector3([-0.12, -0.04, 0.14][k], [0.0, -0.1, 0.05][k], -0.42), Looks.glow(Color.WHITE), Vector3(0, 0, [35, -40, 20][k]))
		"fog":
			for k in 4:
				var bar := CapsuleMesh.new()
				bar.radius = 0.055
				bar.height = [0.6, 0.8, 0.7, 0.5][k]
				Gear.add(stage, bar, Vector3([0.06, -0.04, 0.07, -0.05][k], 0.26 - k * 0.17, 0), Gear.mat(Color("cfd5dc")), Vector3(0, 0, 90))
		"garden":
			var red := Gear.mat(Color("d0392a"))
			for x in [-0.26, 0.26]:
				Gear.add(stage, Gear.box(0.075, 0.74, 0.075), Vector3(x, -0.07, 0), red)
			Gear.add(stage, Gear.box(0.9, 0.075, 0.1), Vector3(0, 0.3, 0), red)
			Gear.add(stage, Gear.box(0.98, 0.045, 0.13), Vector3(0, 0.36, 0), Gear.mat(Color("2b2524")))
			Gear.add(stage, Gear.box(0.64, 0.055, 0.06), Vector3(0, 0.14, 0), red)
		"christmas":
			Gear.add(stage, Gear.cyl(0.06, 0.06, 0.16), Vector3(0, -0.38, 0), Gear.mat(Color("5b3a21")))
			for k in 3:
				Gear.add(stage, Gear.cyl(0.02, 0.34 - k * 0.08, 0.32), Vector3(0, -0.18 + k * 0.19, 0), Gear.mat(Color("2f8a45")))
			for k in 7:
				Gear.add(stage, Gear.ball(0.035), Vector3([-0.2, 0.0, 0.2, -0.12, 0.13, -0.05, 0.06][k], [-0.24, -0.22, -0.24, -0.06, -0.05, 0.12, 0.16][k], -0.3 + k * 0.03), Looks.glow(Arena.BULBS[k % 5]))
			Gear.add(stage, Gear.ball(0.065), Vector3(0, 0.38, 0), Looks.glow(Color("ffd75e")))
		_:
			_dice(stage)


func _twist(stage: Node3D, what: String) -> void:
	match what:
		"moon":
			Gear.add(stage, Gear.ball(0.37), Vector3.ZERO, Gear.mat(Color("d9dbe3")))
			for c in [[0.13, 0.12, 0.1], [-0.15, 0.05, 0.075], [0.03, -0.17, 0.09], [-0.09, 0.23, 0.05], [0.21, -0.1, 0.05]]:
				var at := Vector3(c[0], c[1], 0)
				at.z = -sqrt(0.137 - at.length_squared())
				var hole := Gear.add(stage, Gear.cyl(c[2], c[2], 0.02, 18), at, Gear.mat(Color("a4a8b6")))
				hole.basis = Basis(Quaternion(Vector3.UP, at.normalized()))
		"heads":
			var r := _person(stage, {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0, "look": Wardrobe.DEFAULT.duplicate()}, 1, 0.3)
			r.big_head()
			_look_at(1.3, 2.3)
		"hammers":
			_weapon(stage, {"handle": 1, "head": 3, "material": 3, "extra": 0}, 0.5, 30.0, Vector3.ZERO)
		"glass": # a pane with a star of cracks
			var pane := Gear.mat(Color("a8dcea"), 0.2)
			Gear.add(stage, Gear.box(0.66, 0.66, 0.05), Vector3.ZERO, pane, Vector3(0, 0, 8))
			for k in 7:
				var a := k * 0.93
				var long := 0.2 + k % 3 * 0.06
				Gear.add(stage, Gear.box(0.022, long, 0.02), Vector3(sin(a), cos(a), 0) * long * 0.5 + Vector3(0.05, 0.03, -0.04), Looks.glow(Color("24414c")), Vector3(0, 0, -rad_to_deg(a)))
		"bouncy": # a spring
			var steel := Gear.mat(Color("ff7fc4"))
			for k in 6:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.17
				ring.outer_radius = 0.23
				Gear.add(stage, ring, Vector3(0, -0.3 + k * 0.11, 0), steel, Vector3(12, 0, 12))
			Gear.add(stage, Gear.cyl(0.27, 0.27, 0.06), Vector3(0, -0.38, 0), Gear.mat(Color("8f9399"), 0.6))
			Gear.add(stage, Gear.cyl(0.27, 0.27, 0.06), Vector3(0, 0.35, 0), Gear.mat(Color("8f9399"), 0.6))
		"never":
			var grey := Looks.glow(Color("c4574a"))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.27
			ring.outer_radius = 0.35
			Gear.add(stage, ring, Vector3.ZERO, grey, Vector3(90, 0, 0))
			Gear.add(stage, Gear.box(0.07, 0.6, 0.05), Vector3.ZERO, grey, Vector3(0, 0, 45))
		"always":
			for k in 5:
				var a := k * TAU / 5.0
				Gear.add(stage, Gear.cyl(0.0, 0.13, 0.32, 4), Vector3(sin(a), cos(a), 0) * 0.23, Gear.mat(Color("ffd75e")), Vector3(0, 0, -rad_to_deg(a)))
			Gear.add(stage, Gear.ball(0.15), Vector3.ZERO, Gear.mat(Color("ffd75e")))
		_:
			_dice(stage)


func _dice(stage: Node3D) -> void:
	var turned := Node3D.new()
	turned.rotation_degrees = Vector3(-24, 32, 0)
	stage.add_child(turned)
	Gear.add(turned, Gear.box(0.52, 0.52, 0.52), Vector3.ZERO, Gear.mat(Color("d9a520")))
	for k in 4:
		var l := Label3D.new()
		l.text = "?"
		l.font_size = 120
		l.pixel_size = 0.004
		l.modulate = Color("2a1c10")
		l.outline_size = 0
		var face: Vector3 = [Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT, Vector3.UP][k]
		l.position = face * 0.265
		l.rotation_degrees = [Vector3(0, 180, 0), Vector3(0, -90, 0), Vector3(0, 90, 0), Vector3(-90, 180, 0)][k]
		turned.add_child(l)


## A small keyboard of three rows; some keys are lit.
func _keycaps(stage: Node3D, at: Vector3, wide: int, lit: Array) -> void:
	Gear.add(stage, Gear.box(wide * 0.13 + 0.05, 0.46, 0.05), at, Gear.mat(Color("2b2f36")))
	for y in 3:
		for x in wide:
			var on := Vector2i(x, y) in lit
			if y == 2 and x > 0:
				continue
			var space := y == 2
			Gear.add(stage, Gear.box(0.11 if not space else 0.4, 0.11, 0.06), at + Vector3(((wide - 1) * 0.5 - x) * 0.13 if not space else 0.0, 0.14 - y * 0.14, -0.05),
				Gear.mat(Color("ffcf4a") if on or space else Color("d9dde3")))


## Some bars going up, for "how much" settings.
func _bars(stage: Node3D, lit: int, of_all: int, col: Color) -> void:
	for k in of_all:
		var h := 0.18 + 0.55 * (k + 1) / of_all
		Gear.add(stage, Gear.box(0.13, h, 0.1), Vector3((of_all - 1) * 0.095 - k * 0.19, -0.36 + h * 0.5, 0), Gear.mat(col if k < lit else Color("4b433c")))


func _thing(stage: Node3D, what: String) -> void:
	var gold := Gear.mat(Color("f0b92e"), 0.6)
	var stone := Gear.mat(Color("9b9894"))
	var wood := Gear.mat(Color("7c5230"))
	var iron := Gear.mat(Color("aab2bd"), 0.6)
	match what:
		"fight":
			for side in [-1.0, 1.0]:
				_weapon(stage, {"handle": 0, "head": 0, "material": 3, "extra": 0}, 0.48, side * 42.0, Vector3(0, 0, side * 0.1))
			_look_at(0, 1.3)
		"host", "same_arena": # a castle
			for x in [-0.27, 0.27]:
				Gear.add(stage, Gear.box(0.2, 0.66, 0.2), Vector3(x, -0.06, 0), stone)
				Gear.add(stage, Gear.cyl(0.0, 0.17, 0.2, 4), Vector3(x, 0.36, 0), Gear.mat(Game.COLORS[0]), Vector3(0, 45, 0))
			Gear.add(stage, Gear.box(0.4, 0.44, 0.14), Vector3(0, -0.17, 0), stone)
			for x in [-0.12, 0.0, 0.12]:
				Gear.add(stage, Gear.box(0.07, 0.09, 0.14), Vector3(x, 0.09, 0), stone)
			Gear.add(stage, Gear.box(0.17, 0.26, 0.05), Vector3(0, -0.26, -0.08), Gear.mat(Color("3a2616")))
		"join":
			for k in 2:
				var l: Dictionary = Gear.PRESETS[k].merged({"look": Wardrobe.DEFAULT})
				var r := _person(stage, l, 1 - k, 0.35 - k * 0.7)
				r.position.x = 0.38 - k * 0.76
			_look_at(1.12, 1.9)
		"alone", "teams":
			for k in 4: # each a colour of their own, or two and two
				var l: Dictionary = Gear.PRESETS[0].merged({"offhand": 0, "ranged": 0, "look": Wardrobe.DEFAULT}, true)
				var r := _person(stage, l, k if what == "alone" else k / 2, 0.0)
				r._grip.visible = false
				r.position.x = [1.05, 0.38, -0.38, -1.05][k] if what == "teams" else 1.05 - k * 0.7
				r.position.z = 0.4 if k in [1, 2] and what == "alone" else 0.0
			_look_at(1.0, 2.75)
		"crown":
			var c := Crown.model()
			c.position.y = 0.3
			c.rotation = Vector3(-0.25, 0.3, 0.12)
			stage.add_child(c)
			_look_at(0.36, 0.72)
		"castle":
			var mats := {"stone": Gear.mat(Color("a9a5ae")), "wood": Gear.mat(Color("94663c")), "dark": Gear.mat(Color("4a3322"))}
			var keep := Node3D.new()
			stage.add_child(keep)
			for p in [["tower", Vector3(-2.0, 0, 0)], ["tower", Vector3(2.0, 0, 0)], ["gate", Vector3.ZERO]]:
				var n := Castle.model(p[0], func(m): return mats[m])
				n.position = p[1]
				keep.add_child(n)
			keep.scale = Vector3.ONE * 0.36
			keep.rotation = Vector3(-0.2, 0.35, 0)
			_look_at(0.72, 2.3)
		"boss": # Santa, and somebody small in front of him
			var santa := _person(stage, Gear.SANTA, 0, 0.35)
			santa.dress_up("santa")
			_settle(santa, 0.35)
			santa.position.z = 1.5
			var small := _person(stage, Gear.PRESETS[0].merged({"ranged": 0, "look": Wardrobe.DEFAULT}, true), 1, PI + 0.5)
			small.scale = Vector3.ONE * 0.42
			small.position = Vector3(0.62, 0.05, -0.5)
			_look_at(1.05, 2.3)
		"boss_dragon", "boss_surprise":
			var turn := Node3D.new()
			turn.rotation.y = 0.75
			turn.position = Vector3(-0.5, 0, 3.0)
			stage.add_child(turn)
			var d := DragonBody.new()
			turn.add_child(d)
			d.goal.jaw = 0.6
			for k in 60:
				d.pose(0.03)
			d.scale = Vector3.ONE * 0.52
			if what == "boss_dragon":
				var small := _person(stage, Gear.PRESETS[0].merged({"ranged": 0, "look": Wardrobe.DEFAULT}, true), 1, PI + 0.5)
				small.scale = Vector3.ONE * 0.42
				small.position = Vector3(1.0, 0.0, -0.5)
			else:
				var santa := _person(stage, Gear.SANTA, 0, 0.35)
				santa.dress_up("santa")
				_settle(santa, 0.2)
				santa.scale = Vector3.ONE * 0.85
				santa.position = Vector3(0.75, 0, -1.5)
			_look_at(1.0, 2.7)
		"small_arena", "big_arena": # walls from above, with room for few or many
			var turned := Node3D.new()
			turned.rotation_degrees.x = -48
			stage.add_child(turned)
			var wall := Gear.mat(Color("a8a29a"))
			var r := 0.24 if what == "small_arena" else 0.4
			Gear.add(turned, Gear.box(r * 2, 0.04, r * 2), Vector3.ZERO, Gear.mat(Color("7fae57")))
			for side in [-1.0, 1.0]:
				Gear.add(turned, Gear.box(r * 2, 0.12, 0.05), Vector3(0, 0.05, side * r), wall)
				Gear.add(turned, Gear.box(0.05, 0.12, r * 2), Vector3(side * r, 0.05, 0), wall)
				for z in [-1.0, 1.0]:
					Gear.add(turned, Gear.box(0.11, 0.22, 0.11), Vector3(side * r, 0.1, z * r), wall)
			var n := 2 if what == "small_arena" else 8
			for k in n:
				var a := (k + 0.25) * TAU / n
				Gear.add(turned, Gear.ball(0.055), Vector3(cos(a), 0.18, sin(a)) * Vector3(r * 0.6, 0.4, r * 0.6), Gear.mat(Game.COLORS[k]))
		"road": # a cup
			Gear.add(stage, Gear.cyl(0.27, 0.13, 0.36, 20), Vector3(0, 0.16, 0), gold)
			Gear.add(stage, Gear.cyl(0.045, 0.06, 0.2, 12), Vector3(0, -0.1, 0), gold)
			Gear.add(stage, Gear.cyl(0.17, 0.2, 0.08, 20), Vector3(0, -0.22, 0), gold)
			Gear.add(stage, Gear.box(0.44, 0.14, 0.3), Vector3(0, -0.33, 0), Gear.mat(Color("3a2616")))
			for side in [-1.0, 1.0]:
				var t := TorusMesh.new()
				t.inner_radius = 0.075
				t.outer_radius = 0.115
				Gear.add(stage, t, Vector3(side * 0.28, 0.18, 0), gold, Vector3(90, 0, 0))
		"settings": # a cogwheel
			var ring := TorusMesh.new()
			ring.inner_radius = 0.12
			ring.outer_radius = 0.31
			Gear.add(stage, ring, Vector3.ZERO, iron, Vector3(90, 0, 0))
			for k in 8:
				var a := k * TAU / 8.0
				Gear.add(stage, Gear.box(0.12, 0.13, 0.13), Vector3(sin(a), cos(a), 0) * 0.34, iron, Vector3(0, 0, -rad_to_deg(a)))
		"quit": # an open door
			Gear.add(stage, Gear.box(0.56, 0.84, 0.06), Vector3(0, 0, 0.1), Gear.mat(Color("ffd98a")))
			for x in [-0.28, 0.28]:
				Gear.add(stage, Gear.box(0.07, 0.88, 0.1), Vector3(x, 0, 0), wood)
			Gear.add(stage, Gear.box(0.62, 0.07, 0.1), Vector3(0, 0.42, 0), wood)
			Gear.add(stage, Gear.box(0.38, 0.8, 0.05), Vector3(0.13, 0, -0.14), Gear.mat(Color("8f5f38")), Vector3(0, 35, 0))
			Gear.add(stage, Gear.ball(0.035), Vector3(0.0, 0.0, -0.28), gold)
		"return": # an arrow to the left (+X is left in these pictures)
			Gear.add(stage, Gear.box(0.4, 0.15, 0.1), Vector3(-0.12, 0, 0), gold)
			var p := PrismMesh.new()
			p.size = Vector3(0.46, 0.3, 0.1)
			Gear.add(stage, p, Vector3(0.22, 0, 0), gold, Vector3(0, 0, -90))
		"dev_kbm": # a keyboard with W, A, S and D lit, and a mouse
			_look_at(0, 1.15)
			_keycaps(stage, Vector3(0.14, 0.02, 0), 5, [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)])
			var m := Gear.mat(Color("d9dde3"))
			Gear.add(stage, Gear.ball(0.13), Vector3(-0.42, 0, 0), m).scale = Vector3(0.85, 1.35, 0.6)
			Gear.add(stage, Gear.box(0.012, 0.15, 0.03), Vector3(-0.42, 0.1, -0.075), Gear.mat(Color("2b2f36")))
			Gear.add(stage, Gear.cyl(0.02, 0.02, 0.05), Vector3(-0.42, 0.08, -0.09), gold)
		"dev_keys": # the four arrow keys
			for k in 4:
				var at: Vector3 = [Vector3(0, 0.15, 0), Vector3(0.3, -0.15, 0), Vector3(0, -0.15, 0), Vector3(-0.3, -0.15, 0)][k]
				Gear.add(stage, Gear.box(0.27, 0.27, 0.1), at, Gear.mat(Color("d9dde3")))
				var p := PrismMesh.new()
				p.size = Vector3(0.14, 0.12, 0.03)
				Gear.add(stage, p, at + Vector3(0, 0, -0.06), Gear.mat(Color("2b2f36")), Vector3(0, 0, [0, -90, 180, 90][k]))
		"dev_pad":
			var body := Gear.mat(Color("d9dde3"))
			var dark := Gear.mat(Color("2b2f36"))
			Gear.add(stage, Gear.box(0.5, 0.3, 0.12), Vector3(0, 0.06, 0), body)
			for side in [-1.0, 1.0]:
				Gear.add(stage, Gear.ball(0.19), Vector3(side * 0.26, 0.04, 0), body).scale.z = 0.4
				var grip := CapsuleMesh.new()
				grip.radius = 0.1
				grip.height = 0.42
				Gear.add(stage, grip, Vector3(side * 0.33, -0.13, 0), body, Vector3(0, 0, side * 16))
				Gear.add(stage, Gear.cyl(0.065, 0.065, 0.06, 20), Vector3(side * 0.12, -0.03, -0.1), dark, Vector3(90, 0, 0))
			for r in [Vector3(0.14, 0.045, 0.05), Vector3(0.045, 0.14, 0.05)]:
				Gear.add(stage, Gear.box(r.x, r.y, r.z), Vector3(0.27, 0.1, -0.1), dark)
			for k in 4: # Y, B, A, X
				var a := k * TAU / 4.0
				Gear.add(stage, Gear.ball(0.032), Vector3(-0.27 - sin(a) * 0.07, 0.1 + cos(a) * 0.07, -0.1), Looks.glow([Color("ffc93a"), Color("ff5a4a"), Color("5fd45a"), Color("4a9dff")][k]))
		"sound0", "sound1", "sound2", "sound3": _bars(stage, int(what.right(1)), 3, gold.albedo_color)
		"mouse0", "mouse1", "mouse2", "mouse3": _bars(stage, int(what.right(1)) + 1, 4, Color("6db4ff"))
		"health0", "health1", "health2", "health3":
			var k := 0.62 + 0.19 * int(what.right(1))
			var red := Gear.mat(Color("d8303a"))
			for side in [-1, 1]:
				Gear.add(stage, Gear.ball(0.17 * k), Vector3(0.125 * side, 0.12, 0) * k, red)
			Gear.add(stage, Gear.cyl(0.262, 0.0, 0.4, 24), Vector3(0, -0.14, 0) * k, red).scale = Vector3(k, k, k * 0.6)
		"lock0": _none(stage)
		"lock1", "lock2": # a ring around somebody, near or far
			var ring := TorusMesh.new()
			ring.inner_radius = 0.27
			ring.outer_radius = 0.32
			Gear.add(stage, ring, Vector3.ZERO, gold, Vector3(90, 0, 0))
			for i in 4:
				var a := i * PI * 0.5
				Gear.add(stage, Gear.box(0.04, 0.16, 0.04), Vector3(sin(a), cos(a), 0) * 0.34, gold, Vector3(0, 0, -rad_to_deg(a)))
			var k := 1.0 if what == "lock1" else 0.55
			var red := Gear.mat(Color("d8303a"))
			Gear.add(stage, Gear.ball(0.085 * k), Vector3(0, 0.1, 0) * k, red)
			Gear.add(stage, Gear.cyl(0.07 * k, 0.13 * k, 0.2 * k, 16), Vector3(0, -0.08, 0) * k, red)
		"blood0": _none(stage)
		"blood1":
			var red := Gear.mat(Color("b3121a"))
			red.roughness = 0.2
			Gear.add(stage, Gear.ball(0.24), Vector3(0, -0.12, 0), red)
			Gear.add(stage, Gear.cyl(0.0, 0.215, 0.42, 20), Vector3(0, 0.2, 0), red)
		_: _dice(stage)
