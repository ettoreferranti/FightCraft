class_name CraftPanel
extends PanelContainer
## One player's workbench: pick parts, see the result, press ready.

const BARS := [["Damage", "damage", 32.0], ["Reach", "reach", 3.8], ["Attack speed", "", 1.0],
	["Wall smashing", "structure", 110.0], ["Move speed", "speed", 6.2], ["Armour", "def", 0.42], ["Blocking", "block", 0.94]]

var slot_id := 0
var dev := ""
var loadout := {}
var ready_now := false
var _row := 0
var _rows: Array = []
var _bars: Array = []
var _rig := Rig.new()
var _title := Label.new()
var _desc := Label.new()
var _money := Label.new()
var _ready_btn := Button.new()


func setup(slot: Dictionary) -> void:
	slot_id = slot.id
	dev = slot.dev
	loadout = slot.loadout.duplicate()
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	var col: Color = Game.COLORS[slot.color]
	add_theme_stylebox_override("panel", Ui.panel(col))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	add_child(v)
	_title.text = "%s's workbench  (%s)" % [Game.COLOR_NAMES[slot.color], Dev.label(dev)]
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", col.lightened(0.4))
	v.add_child(_title)

	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size.y = 200
	box.size_flags_vertical = SIZE_EXPAND_FILL
	box.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.25, -4.1)
	cam.rotation_degrees.y = 180
	cam.fov = 40
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 150, 0)
	sun.light_energy = 1.6
	vp.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9c4dd")
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	vp.add_child(_rig)

	for i in Gear.SLOTS.size():
		var h := HBoxContainer.new()
		var name_l := Label.new()
		name_l.text = Gear.SLOT_NAMES[Gear.SLOTS[i]]
		name_l.custom_minimum_size.x = 130
		var value := Label.new()
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.add_child(name_l)
		h.add_child(_arrow("<", i, -1))
		h.add_child(value)
		h.add_child(_arrow(">", i, 1))
		v.add_child(h)
		_rows.append([name_l, value])
	_desc.add_theme_color_override("font_color", Color("e8d9a8"))
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_desc)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	v.add_child(grid)
	for b in BARS:
		var l := Label.new()
		l.text = b[0]
		l.add_theme_font_size_override("font_size", 14)
		grid.add_child(l)
		var p := ProgressBar.new()
		p.show_percentage = false
		p.max_value = 1.0
		p.step = 0.001
		p.custom_minimum_size = Vector2(60, 12)
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.size_flags_vertical = SIZE_SHRINK_CENTER
		grid.add_child(p)
		_bars.append(p)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money.add_theme_font_size_override("font_size", 20)
	v.add_child(_money)
	_ready_btn.focus_mode = FOCUS_NONE
	_ready_btn.custom_minimum_size.y = 42
	_ready_btn.pressed.connect(_toggle_ready)
	v.add_child(_ready_btn)
	_refresh()


func _arrow(text: String, row: int, step: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.x = 40
	b.pressed.connect(func():
		_row = row
		_change(step))
	return b


func _unhandled_input(e: InputEvent) -> void:
	var n := Dev.nav(e)
	if n.is_empty() or n[0] != dev:
		return
	match n[1]:
		"up": _row = posmod(_row - 1, Gear.SLOTS.size())
		"down": _row = posmod(_row + 1, Gear.SLOTS.size())
		"left": _change(-1)
		"right": _change(1)
		"ok", "start": _toggle_ready()
		"back":
			if ready_now:
				_toggle_ready()
	_refresh()


func _change(step: int) -> void:
	if ready_now:
		return
	var s: String = Gear.SLOTS[_row]
	loadout[s] = posmod(loadout[s] + step, Gear.PARTS[s].size())
	while Gear.part(loadout, s).has("side"): # bows are chosen as side weapons
		loadout[s] = posmod(loadout[s] + step, Gear.PARTS[s].size())
	Sfx.play("clink", -14.0)
	_refresh()


func _toggle_ready() -> void:
	if not ready_now and Gear.cost(loadout) > Gear.BUDGET:
		Sfx.play("thud")
		return
	ready_now = not ready_now
	Sfx.play("clang" if ready_now else "thud", -10.0)
	if ready_now:
		Game.save_gear(dev, loadout)
	_refresh()
	Game.send_loadout(slot_id, loadout.duplicate(), ready_now)


func _refresh() -> void:
	_rig.setup(loadout, Game.COLORS[Game.slot(slot_id).color])
	var st := Gear.stats(loadout)
	for i in _rows.size():
		var p := Gear.part(loadout, Gear.SLOTS[i])
		_rows[i][1].text = "%s  (%d)" % [p.name, p.cost]
		var c := Color("ffd75e") if i == _row else Color.WHITE
		_rows[i][0].add_theme_color_override("font_color", c)
		_rows[i][1].add_theme_color_override("font_color", c)
	_desc.text = Gear.part(loadout, Gear.SLOTS[_row]).desc
	for i in BARS.size():
		var value: float = 0.42 / (st.windup + st.active + st.recover) if BARS[i][1] == "" else st[BARS[i][1]] / BARS[i][2]
		if BARS[i][1] == "reach" and st.ranged > 0.0:
			value = 1.0
		_bars[i].value = clampf(value, 0.02, 1.0)
	var left := Gear.BUDGET - Gear.cost(loadout)
	_money.text = "%d gold left" % left if left >= 0 else "%d gold too expensive!" % -left
	_money.add_theme_color_override("font_color", Color("ffd75e") if left >= 0 else Color("ff6a5a"))
	var key: String = {"kbm": "Space", "keys": "N"}.get(dev, "A")
	_ready_btn.text = "READY!  Waiting for the others..." if ready_now else "Ready to fight  [%s]" % key


func _process(dt: float) -> void:
	_rig.pose(Fighter.IDLE, 0, false, 0, true, 0, dt)
	_rig.rotation.y = sin(Time.get_ticks_msec() * 0.0007) * 0.9
