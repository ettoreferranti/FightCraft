class_name CraftPanel
extends PanelContainer
## One player's workbench: pick parts and looks, see the result, press ready.

const BARS := [["Damage", "damage", 32.0], ["Reach", "reach", 3.8], ["Attack speed", "", 1.0],
	["Wall smashing", "structure", 110.0], ["Move speed", "speed", 6.2], ["Armour", "def", 0.42], ["Blocking", "block", 0.94]]

var slot_id := 0
var dev := ""
var loadout := {}
var ready_now := false
var _row := 0
var _rows: Array = [] # every row of both pages: {page, kind, key, box, name, value}
var _page := 0 # 0 gear, 1 looks
var _tabs: Array = []
var _cam: Camera3D
var _grid: GridContainer
var _face_near := 0.0
var _turn := 0.0
var _bars: Array = []
var _rig := Rig.new()
var _title := Label.new()
var _desc := Label.new()
var _money := Label.new()
var _ready_btn := Button.new()


func setup(slot: Dictionary) -> void:
	slot_id = slot.id
	dev = slot.dev
	loadout = slot.loadout.duplicate(true)
	loadout = Glory.only_open(loadout)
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
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	v.add_child(tabs)
	for i in 2:
		var b := Button.new()
		b.text = ["Weapons & armour", "Your fighter"][i]
		b.focus_mode = FOCUS_NONE
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44
		b.add_theme_font_size_override("font_size", 21)
		b.pressed.connect(_open.bind(i))
		tabs.add_child(b)
		_tabs.append(b)
		if i == 0:
			var hint := Label.new()
			hint.text = "  %s  " % {"kbm": "[Q]", "keys": "[L]"}.get(dev, "[LB / RB]")
			hint.add_theme_color_override("font_color", Color("ffd75e"))
			tabs.add_child(hint)
	var line := ColorRect.new()
	line.color = Color("ffd75e")
	line.custom_minimum_size.y = 3
	line.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(line)

	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size.y = 150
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
	_cam = cam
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

	for s in Gear.SLOTS:
		_add_row(v, 0, "gear", s, Gear.SLOT_NAMES[s])
	_add_row(v, 1, "random", "", "Surprise me")
	for r in Wardrobe.ROWS:
		_add_row(v, 1, "look", r, Wardrobe.ROW_NAMES[r])
	_desc.add_theme_color_override("font_color", Color("e8d9a8"))
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_desc)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	v.add_child(grid)
	_grid = grid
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


func _add_row(v: Control, page: int, kind: String, key: String, title: String) -> void:
	var h := HBoxContainer.new()
	var name_l := Label.new()
	name_l.text = title
	name_l.custom_minimum_size.x = 130
	var value := Label.new()
	value.size_flags_horizontal = SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := {"page": page, "kind": kind, "key": key, "box": h, "name": name_l, "value": value}
	h.add_child(name_l)
	h.add_child(_arrow("<", row, -1))
	h.add_child(value)
	h.add_child(_arrow(">", row, 1))
	v.add_child(h)
	_rows.append(row)


func _shown() -> Array:
	return _rows.filter(func(r): return r.page == _page)


func _arrow(text: String, row: Dictionary, step: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size.x = 40
	b.add_theme_font_size_override("font_size", 13)
	for state in ["normal", "hover", "pressed"]: # slim, so that everything fits on the screen
		var s: StyleBox = Ui.theme().get_stylebox(state, "Button")
		s.set_content_margin_all(3 if row.page == 1 else 5)
		b.add_theme_stylebox_override(state, s)
	b.pressed.connect(func():
		_row = _shown().find(row)
		_change(step))
	return b


func _unhandled_input(e: InputEvent) -> void:
	var n := Dev.nav(e)
	if n.is_empty() or n[0] != dev:
		return
	match n[1]:
		"up": _row = posmod(_row - 1, _shown().size())
		"down": _row = posmod(_row + 1, _shown().size())
		"page": _open(1 - _page)
		"left": _change(-1)
		"right": _change(1)
		"ok", "start": _toggle_ready()
		"back":
			if ready_now:
				_toggle_ready()
	_refresh()


func _open(page: int) -> void:
	if page != _page:
		_page = page
		_row = 0
		Sfx.play("clink", -14.0)
	_refresh()


func _change(step: int) -> void:
	if ready_now:
		return
	var row: Dictionary = _shown()[_row]
	if row.kind != "gear":
		match row.kind:
			"random": loadout.look = Wardrobe.random(true)
			"look": loadout.look[row.key] = posmod(loadout.look[row.key] + step, Wardrobe.OPTIONS[row.key].size())
		Sfx.play("clink", -14.0)
		_refresh()
		return
	var s: String = row.key
	loadout[s] = posmod(loadout[s] + step, Gear.PARTS[s].size())
	while Gear.part(loadout, s).has("side"): # bows are chosen as side weapons
		loadout[s] = posmod(loadout[s] + step, Gear.PARTS[s].size())
	Sfx.play("clink", -14.0)
	_refresh()


func _toggle_ready() -> void:
	if not ready_now and (Gear.cost(loadout) > Gear.BUDGET or Glory.locked_in(loadout) >= 0):
		Sfx.play("thud")
		return
	ready_now = not ready_now
	Sfx.play("clang" if ready_now else "thud", -10.0)
	if ready_now:
		Game.save_gear(dev, loadout)
	_refresh()
	Game.send_loadout(slot_id, loadout.duplicate(true), ready_now)


func _refresh() -> void:
	_rig.setup(loadout, Game.COLORS[Game.slot(slot_id).color])
	var st := Gear.stats(loadout)
	for r in _rows:
		r.box.visible = r.page == _page
		match r.kind:
			"random": r.value.text = "?"
			"gear": r.value.text = "%s  (%d)" % [Gear.part(loadout, r.key).name, Gear.part(loadout, r.key).cost]
			"look": r.value.text = Wardrobe.pick(loadout.look, r.key).name
	for i in 2: # the open tab is bright and touches the line below it
		var open := i == _page
		for state in ["normal", "hover", "pressed"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color("ffd75e") if open else (Color("4a3524") if state == "hover" else Color("2a211b"))
			s.corner_radius_top_left = 10
			s.corner_radius_top_right = 10
			_tabs[i].add_theme_stylebox_override(state, s)
			_tabs[i].add_theme_color_override("font_%scolor" % ("" if state == "normal" else state + "_"), Color("2a1c10") if open else Color("b5a48a"))
	var shown := _shown()
	for i in shown.size():
		var c := Color("ffd75e") if i == _row else Color.WHITE
		if shown[i].kind != "random" and not _open_at(shown[i]):
			shown[i].value.text += "   LOCKED"
			c = Color("d98f5a") if i == _row else Color("8d837a")
		shown[i].name.add_theme_color_override("font_color", c)
		shown[i].value.add_theme_color_override("font_color", c)
	var at: Dictionary = shown[_row]
	match at.kind:
		"random": _desc.text = "Left or right: a completely new you"
		"gear": _desc.text = Gear.part(loadout, at.key).desc
		"look": _desc.text = Wardrobe.pick(loadout.look, at.key).get("desc", "Only looks, nobody fights better or worse")
	if at.kind != "random" and not _open_at(at):
		_desc.text = "Unlocks at %d glory (you have %d)" % [Glory.needed(Glory.step_of(at.key, _chosen(at))), Glory.now()]
	_grid.visible = _page == 0
	for i in BARS.size():
		var value: float = 0.42 / (st.windup + st.active + st.recover) if BARS[i][1] == "" else st[BARS[i][1]] / BARS[i][2]
		if BARS[i][1] == "reach" and st.ranged > 0.0:
			value = 1.0
		_bars[i].value = clampf(value, 0.02, 1.0)
	_money.visible = _page == 0 or Gear.cost(loadout) > Gear.BUDGET
	var left := Gear.BUDGET - Gear.cost(loadout)
	_money.text = "%d gold left" % left if left >= 0 else "%d gold too expensive!" % -left
	_money.add_theme_color_override("font_color", Color("ffd75e") if left >= 0 else Color("ff6a5a"))
	var key: String = {"kbm": "Space", "keys": "N"}.get(dev, "A")
	_ready_btn.text = "READY!  Waiting for the others..." if ready_now else "Ready to fight  [%s]" % key
	var locked := Glory.locked_in(loadout)
	if locked >= 0:
		_ready_btn.text = "Still locked  -  " + Glory.title(locked)


func _chosen(row: Dictionary) -> int:
	return loadout[row.key] if row.kind == "gear" else loadout.look[row.key]


func _open_at(row: Dictionary) -> bool:
	return Glory.is_open(row.key, _chosen(row))


func _process(dt: float) -> void:
	_rig.pose(Fighter.IDLE, 0, false, 0, true, 0, dt)
	var at: String = _shown()[_row].key if _page == 1 else ""
	var ease_in := 1.0 - exp(-dt * 7.0)
	_face_near = lerpf(_face_near, 1.0 if at in Wardrobe.FACE_ROWS else 0.0, ease_in)
	_turn = lerpf(_turn, PI if at == "back" else 0.0, ease_in)
	_cam.position = Vector3(0, 1.25, -4.1).lerp(Vector3(0, 1.72, -2.1), _face_near)
	_rig.rotation.y = _turn + sin(Time.get_ticks_msec() * 0.0007) * 0.9
