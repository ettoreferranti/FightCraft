class_name CraftPanel
extends PanelContainer
## One player's workbench: pick parts and looks, see the result, press ready.

const BARS := [["Damage", "damage", 32.0], ["Attack speed", "", 1.0], ["Armour", "def", 0.42], ["Move speed", "speed", 6.2]]

var slot_id := 0
var dev := ""
var loadout := {}
var ready_now := false
var _row := 0
var _rows: Array = [] # everything that can be chosen, on both pages: {page, kind, key, name}
var _kinds: Strip # what to change, top to bottom
var _choices: Strip # what it can be, left to right
var _choices_of := -1 # the row _choices shows
var _built := 0 # what the figure wears
var _page := 0 # 0 gear, 1 looks
var _tabs: Array = []
var _cam: Camera3D
var _grid: GridContainer
var _face_near := 0.0
var _turn := 0.0
var _bars: Array = []
var _rig := Rig.new()
var _feet_near := 0.0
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
	var narrow := Game.my_slots().size() > 2 # three or four next to each other
	var col := Game.color_of(slot)
	add_theme_stylebox_override("panel", Ui.panel(col))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	add_child(v)
	_title.text = "%s's workbench  (%s)" % [Game.slot_name(slot), Dev.label(dev)]
	_title.add_theme_font_size_override("font_size", 24)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS # a long name must not widen the panel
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
		b.add_theme_font_size_override("font_size", 15 if narrow else 21)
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
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.custom_minimum_size.y = 150
	box.size_flags_vertical = SIZE_EXPAND_FILL
	var middle := HBoxContainer.new() # what to change on the left, everything about it on the right
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(middle)
	_kinds = Strip.new().setup([], 0, Vector2(88, 71), true)
	_kinds.picked.connect(func(i):
		_row = i
		_refresh())
	middle.add_child(_kinds)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	middle.add_child(right)
	right.add_child(box)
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
		_rows.append({"page": 0, "kind": "gear", "key": s, "name": Gear.SLOT_NAMES[s]})
	_rows.append({"page": 1, "kind": "random", "key": "", "name": "Surprise me"})
	for r in Wardrobe.ROWS:
		_rows.append({"page": 1, "kind": "look", "key": r, "name": Wardrobe.ROW_NAMES[r]})
	_choices = Strip.new().setup([], 0, Vector2(112, 124))
	_choices.lit = true
	_choices.picked.connect(_choose)
	right.add_child(_choices)
	_desc.add_theme_color_override("font_color", Color("e8d9a8"))
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	if narrow: # always the same height, so that nothing jumps
		_desc.add_theme_font_size_override("font_size", 14)
		_desc.custom_minimum_size.y = 62
		_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	right.add_child(_desc)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6 if narrow else 12)
	right.add_child(grid)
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
		p.custom_minimum_size = Vector2(24 if narrow else 60, 12)
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.size_flags_vertical = SIZE_SHRINK_CENTER
		grid.add_child(p)
		_bars.append(p)
	_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_money.add_theme_font_size_override("font_size", 20)
	right.add_child(_money)
	_ready_btn.focus_mode = FOCUS_NONE
	_ready_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ready_btn.custom_minimum_size.y = 42
	_ready_btn.pressed.connect(_toggle_ready)
	v.add_child(_ready_btn)
	_refresh()


func _shown() -> Array:
	return _rows.filter(func(r): return r.page == _page)


## Which choices a row offers. Bows are chosen as side weapons, not as weapon heads.
func _options(row: Dictionary) -> Array:
	if row.kind == "random":
		return [0]
	var all: Array = Gear.PARTS[row.key] if row.kind == "gear" else Wardrobe.OPTIONS[row.key]
	return range(all.size()).filter(func(i): return not all[i].has("side"))


func _card(row: Dictionary, i: int) -> Dictionary:
	if row.kind == "random":
		return {"icon": Icons.of("dice"), "name": "A new you"}
	var c := {"icon": Icons.of("%s:%d" % [row.key, i])}
	c.name = (Gear.PARTS if row.kind == "gear" else Wardrobe.OPTIONS)[row.key][i].name
	c.locked = not Glory.is_open(row.key, i)
	if c.locked:
		c.note = "at %d glory" % Glory.needed(Glory.step_of(row.key, i))
	elif row.kind == "gear":
		c.note = "%d gold" % Gear.PARTS[row.key][i].cost
	return c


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
	if not ready_now:
		_choices.step(step)


func _choose(at: int) -> void:
	if ready_now:
		_refresh()
		return
	var row: Dictionary = _shown()[_row]
	match row.kind:
		"random": loadout.look = Wardrobe.random(true)
		"look": loadout.look[row.key] = _options(row)[at]
		"gear": loadout[row.key] = _options(row)[at]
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
	if _built != loadout.hash():
		_built = loadout.hash()
		_rig.setup(loadout, Game.color_of(Game.slot(slot_id)))
	var st := Gear.stats(loadout)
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
	var at: Dictionary = shown[_row]
	var kinds := shown.map(func(r):
		var c := _card(r, 0 if r.kind == "random" else _chosen(r))
		return {"icon": c.icon, "name": r.name, "locked": c.get("locked", false)})
	if _kinds.cards.size() != kinds.size() or _choices_of < 0:
		_kinds.show_cards(kinds, _row)
	_kinds.cards = kinds
	_kinds.at = _row
	_kinds.queue_redraw()
	var options := _options(at)
	var chosen := 0 if at.kind == "random" else options.find(_chosen(at))
	if _choices_of != _rows.find(at):
		_choices_of = _rows.find(at)
		_choices.show_cards(options.map(func(i): return _card(at, i)), chosen)
	_choices.at = chosen
	_choices.queue_redraw()
	match at.kind:
		"random": _desc.text = "Left or right: somebody completely different"
		"gear": _desc.text = Gear.part(loadout, at.key).desc
		"look": _desc.text = Wardrobe.pick(loadout.look, at.key).get("desc", "Only looks, nobody fights better or worse")
	if at.kind != "random" and not _open_at(at):
		_desc.text = "Unlocks at %d glory (you have %d)" % [Glory.needed(Glory.step_of(at.key, _chosen(at))), Glory.now()]
	_grid.visible = _page == 0
	for i in BARS.size():
		var value: float = 0.42 / (st.windup + st.active + st.recover) if BARS[i][1] == "" else st[BARS[i][1]] / BARS[i][2]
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
	_feet_near = lerpf(_feet_near, 1.0 if at == "shoes" else 0.0, ease_in)
	_rig._grip.visible = maxf(_face_near, _feet_near) < 0.3 # no hammer in front of the hat
	_turn = lerpf(_turn, PI if at == "back" else 0.0, ease_in)
	_cam.position = Vector3(0, 1.25, -4.1).lerp(Vector3(0, 1.72, -2.1), _face_near).lerp(Vector3(0, 0.45, -1.9), _feet_near)
	_rig.rotation.y = _turn + sin(Time.get_ticks_msec() * 0.0007) * 0.9
