class_name Road
extends SubViewportContainer
## The Road to Glory as a walk past everything that can be unlocked.

const GAP := 1.9
var at := 0
var _cam := Camera3D.new()
var _world := SubViewport.new()
var _ground := Node3D.new()
var _stands := {} # step -> Rig
var _name: Label
var _text: Label
var _x := 0.0


func setup(name_label: Label, text_label: Label) -> void:
	_name = name_label
	_text = text_label
	stretch = true
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size.y = 420
	_world.own_world_3d = true
	_world.msaa_3d = Viewport.MSAA_4X
	add_child(_world)
	_world.add_child(_ground)
	_cam.fov = 38
	_world.add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 155, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	_world.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fb0d6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9c4dd")
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	var length := Glory.ROAD.size() * GAP
	Gear.add(_ground, Gear.box(length + 60, 0.2, 60), Vector3(-length * 0.5, -0.45, 20), Gear.mat(Color("5f8f45")))
	Gear.add(_ground, Gear.box(length + 60, 0.2, 2.2), Vector3(-length * 0.5, -0.4, -1.2), Gear.mat(Color("c9ab7a")))
	var gold := Gear.mat(Color("ffd75e"))
	var done := Glory.reached()
	for i in Glory.ROAD.size():
		var open := i < done
		var pos := Vector3(-i * GAP, 0, 0)
		Gear.add(_ground, Gear.cyl(0.62, 0.72, 0.3, 24), pos + Vector3.DOWN * 0.15, gold if open else Gear.mat(Color("6d6a66")))
		var l := Label3D.new()
		l.text = "%d" % Glory.needed(i)
		l.font_size = 64
		l.pixel_size = 0.004
		l.outline_size = 16
		l.modulate = Color("ffd75e") if open else Color.WHITE
		l.position = pos + Vector3(0, -0.15, -0.75)
		l.rotation_degrees.y = 180
		_world.add_child(l)
		if not open: # a padlock says it, so that the thing itself can be seen in full
			var lock := Node3D.new()
			lock.position = pos + Vector3(0.42, 0.1, -0.42)
			lock.rotation_degrees.y = -20
			_ground.add_child(lock)
			Gear.add(lock, Gear.box(0.22, 0.18, 0.09), Vector3.ZERO, Gear.mat(Color("d9a520"), 0.6))
			var bow := TorusMesh.new()
			bow.inner_radius = 0.055
			bow.outer_radius = 0.085
			Gear.add(lock, bow, Vector3(0, 0.1, 0), Gear.mat(Color("aab2bd"), 0.6), Vector3(90, 0, 0))
			Gear.add(lock, Gear.box(0.03, 0.07, 0.02), Vector3(0, -0.01, -0.05), Gear.mat(Color("2b2524")))
	at = mini(done, Glory.ROAD.size() - 1)
	_x = -at * GAP
	_show()


func step(by: int) -> void:
	var to := clampi(at + by, 0, Glory.ROAD.size() - 1)
	if to != at:
		at = to
		Sfx.play("clink", -14.0)
		_show()


func _show() -> void:
	var need := Glory.needed(at)
	var open := need <= Glory.now()
	_name.text = Glory.title(at)
	_name.add_theme_color_override("font_color", Color("ffd75e") if open else Color.WHITE)
	var about: String = Glory.item(at).get("desc", "")
	_text.text = (about + "\n" if about else "") + ("Unlocked!" if open else "Unlocks at %d glory, %d to go" % [need, need - Glory.now()])


func _process(dt: float) -> void:
	_x = lerpf(_x, -at * GAP, 1.0 - exp(-dt * 8.0))
	_cam.position = Vector3(_x, 1.35, -6.4)
	_cam.rotation_degrees = Vector3(-4, 180, 0)
	var middle := roundi(-_x / GAP)
	for d in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]: # one new figure per picture, nearest first
		var i: int = middle + d
		if i >= 0 and i < Glory.ROAD.size() and not _stands.has(i):
			_stands[i] = _figure(i)
			break
	for i in _stands.keys():
		if absi(i - middle) > 8:
			_stands[i].queue_free()
			_stands.erase(i)
			continue
		var r: Rig = _stands[i]
		r.pose(Fighter.IDLE, 0, false, 0, true, 0, dt)
		r.position = Vector3(-i * GAP, r.position.y, 0)
		var back: bool = Glory.ROAD[i][0] == "back"
		r.rotation.y = (PI if back else 0.0) + sin(Time.get_ticks_msec() * 0.0009 + i) * 0.6


func _figure(i: int) -> Rig:
	var row: String = Glory.ROAD[i][0]
	var l := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 0, "ranged": 0, "look": Wardrobe.DEFAULT.duplicate()}
	l.look.hat = 0 if row == "armor" else 1
	l.look.back = 1
	if row in Gear.SLOTS:
		l[row] = Glory.ROAD[i][1]
	else:
		l.look[row] = Glory.ROAD[i][1]
		if row == "hair_color":
			l.look.hair = 4
		elif row == "color":
			l.look.outfit = 4
	var r := Rig.new()
	_world.add_child(r)
	r.setup(l, Game.COLORS[i % 4], row)
	if row == "ranged":
		r.equip(true)
		r._main_w.visible = false
	return r


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			step(1)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			step(-1)
		elif e.button_index == MOUSE_BUTTON_LEFT: # click on a figure to walk there
			step(roundi((e.position.x - size.x * 0.5) / (size.y * 0.43)))

