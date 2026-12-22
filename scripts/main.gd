extends Node
## Shows the right screen for the current game phase.

var _ui := Control.new()
var _shown := ""
var _screen: Control
var _lobby_list: Label
var _craft_status: Label
var _glory_line: Label
var _hosts_box: VBoxContainer
var _hosts_shown := []
var _pause: Control
var _notice: Label


func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = Ui.theme()
	layer.add_child(_ui)
	Game.changed.connect(_on_changed)
	Game.notice.connect(func(t): if _notice: _notice.text = t)
	_on_changed()
	var args := OS.get_cmdline_user_args()
	var play := false # seed=... and weather=... just set up the game
	for a in args:
		if args[0].begins_with("seed=") or args[0].begins_with("weather="):
			play = true
			if a.begins_with("seed="):
				Game.choose_arena(a.trim_prefix("seed="))
			elif a.trim_prefix("weather=") in Looks.ALL:
				Game.choose_look(a.trim_prefix("weather="))
	if args.size() > 0 and not play:
		var t: Node = load("res://tools/autotest.gd").new()
		add_child(t)


func _on_changed() -> void:
	var key := "%s%d" % [Game.phase, Game.round_no if Game.phase == "fight" else 0]
	if key != _shown:
		_shown = key
		_close_screen()
		match Game.phase:
			"menu": _menu()
			"lobby": _lobby()
			"craft": _craft()
			"fight": _fight()
	if Game.phase == "lobby":
		_refresh_lobby()
	elif Game.phase == "craft":
		var parts := []
		for s in Game.slots:
			parts.append("%s: %d win%s%s" % [Game.slot_name(s), s.wins, "" if s.wins == 1 else "s", "  READY" if s.ready else ""])
		_craft_status.text = "     ".join(parts)


func _close_screen() -> void:
	_resume()
	TabletMouse.capture(false)
	if Game.match_node:
		Game.match_node.queue_free()
		Game.match_node = null
	if _screen:
		_screen.queue_free()
		_screen = null
	_notice = null


func _page(title: String, size := 44) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = Color("1b1613")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(bg)
	_screen = bg
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	bg.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	v.add_child(Ui.label(title, size, Color("ffd75e")))
	return v


func _menu() -> void:
	var v := _page("FIGHTCRAFT", 96)
	v.add_child(Ui.label("Forge your weapon. Smash the castle. Win.", 22, Color("c9b79a")))
	_notice = Ui.label(Game.info, 20, Color("ff8a70"))
	v.add_child(_notice)
	var first := Ui.button("Play on this computer", Game.start_local)
	v.add_child(first)
	v.add_child(Ui.button("Host a network game", func(): _notice.text = Game.start_host()))
	v.add_child(Ui.button("Join a network game", _join_page))
	v.add_child(Ui.button("Road to Glory", _road_page))
	v.add_child(Ui.button("Settings", _settings_page))
	if not OS.has_feature("ios"): # iPad apps are closed by swiping them away
		v.add_child(Ui.button("Quit", func(): get_tree().quit()))
	first.grab_focus()


func _weather_button() -> Button:
	var b := Ui.button("", func(): pass)
	var show_it := func(): b.text = ("Weather: " if Game.phase == "lobby" else "Next weather: ") + Looks.NAMES[Game.fixed_look]
	show_it.call()
	b.pressed.connect(func():
		Game.choose_look(Looks.next(Game.fixed_look))
		show_it.call())
	return b


## A button whose text shows the current choice and changes when pressed.
func _choice(text: Callable, change: Callable) -> Button:
	var b := Ui.button(text.call(), func(): pass)
	b.pressed.connect(func():
		change.call()
		b.text = text.call())
	return b


func _bot_button() -> Button:
	return _choice(func(): return "Computer fighters: " + Bot.LEVELS[Game.bot_level].name, Game.next_bot_level)


func _road_page() -> void:
	_close_screen()
	var v := _page("Road to Glory", 50)
	v.add_child(Ui.label(Glory.progress_text(), 22, Color("e8d9a8")))
	var road := Road.new()
	var title := Ui.label("", 28)
	var text := Ui.label("", 18, Color("c9b79a"))
	text.custom_minimum_size.y = 54
	v.add_child(road)
	v.add_child(title)
	v.add_child(text)
	road.setup(title, text)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	for b in [["<", func(): road.step(-1)], ["Back  [Esc]", _back_to_menu], [">", func(): road.step(1)]]:
		var button := Ui.button(b[0], b[1])
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size.x = 260 if b[0].length() > 1 else 90
		h.add_child(button)
	v.add_child(Ui.label("Every round earns glory: for fighting, for each enemy you defeat and for winning. Tougher computer fighters are worth more.", 16, Color("c9b79a")))


## Shows what the last round unlocked, for a few seconds.
func _celebrate() -> void:
	if Glory.news.is_empty():
		return
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.panel(Color("ffd75e")))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(p)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(Ui.label("  UNLOCKED ON THE ROAD TO GLORY  ", 30, Color("ffd75e")))
	for step in Glory.news:
		v.add_child(Ui.label(Glory.title(step), 26))
		v.add_child(Ui.label(Glory.item(step).get("desc", ""), 18, Color("c9b79a")))
	Glory.news = []
	Sfx.play("win", -4.0)
	var t := c.create_tween()
	t.tween_interval(4.0)
	t.tween_property(c, "modulate:a", 0.0, 0.6)
	t.tween_callback(c.queue_free)


func _settings_page() -> void:
	_close_screen()
	_fill_settings(_page("Settings", 56), _back_to_menu)


func _back_to_menu() -> void:
	_close_screen()
	_menu()


func _fill_settings(v: VBoxContainer, back: Callable) -> void:
	var first := _choice(func(): return "Sound: " + Game.SOUND[Game.sound][0], func():
		Game.next_sound()
		Sfx.play("clang"))
	v.add_child(first)
	v.add_child(_choice(func(): return "Mouse speed: " + Game.MOUSE[Game.mouse][0], Game.next_mouse))
	v.add_child(_choice(func(): return "Blood: " + ("on" if Game.blood else "off"), func(): Game.set_blood(not Game.blood)))
	v.add_child(Ui.button("Back", back))
	first.grab_focus()


func _join_page() -> void:
	_close_screen()
	Game.start_search()
	var v := _page("Join a game")
	v.add_child(Ui.label("Games on this network show up here:", 20))
	_hosts_box = VBoxContainer.new()
	_hosts_shown = []
	v.add_child(_hosts_box)
	v.add_child(Ui.label("or type the address shown on the host's screen:", 20))
	var edit := LineEdit.new()
	edit.placeholder_text = "192.168.1.23"
	edit.custom_minimum_size = Vector2(460, 48)
	edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(edit)
	_notice = Ui.label("", 20, Color("ff8a70"))
	edit.text_submitted.connect(_join)
	v.add_child(Ui.button("Join", func(): _join(edit.text)))
	v.add_child(Ui.button("Back", func():
		_shown = ""
		Game.leave()))
	v.add_child(_notice)


func _join(ip: String) -> void:
	_shown = "joining"
	var error := Game.join(ip.strip_edges())
	_notice.text = error if error else "Connecting to %s ..." % ip


func _lobby() -> void:
	var v := _page("Who is fighting?")
	if Game.online:
		v.add_child(Ui.label("Hosting. Others can join at:  " + Game.lan_ip() if Game.is_host() else "Connected to the host", 22, Color("9fd08a")))
	v.add_child(Ui.label("Press to join (press again to leave):", 22))
	v.add_child(Ui.label("SPACE  =  keyboard + mouse          N  =  arrow keys          A  =  controller", 22, Color("e8d9a8")))
	_lobby_list = Ui.label("", 28)
	_lobby_list.custom_minimum_size.y = 190
	_lobby_list.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(_lobby_list)
	var buttons := []
	if Game.is_host():
		v.add_child(Ui.label("Arena (type a number or a word to always get the same one):", 18, Color("c9b79a")))
		var edit := LineEdit.new()
		edit.placeholder_text = "new every round"
		edit.text = str(Game.fixed_seed) if Game.fixed_seed >= 0 else ""
		edit.custom_minimum_size = Vector2(460, 44)
		edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		edit.focus_mode = Control.FOCUS_CLICK
		edit.select_all_on_focus = true
		edit.text_changed.connect(Game.choose_arena)
		edit.text_submitted.connect(func(_t): edit.release_focus())
		v.add_child(edit)
		buttons.append(Ui.button("Start  [Enter]", Game.begin))
		buttons.append(_weather_button())
		buttons.append(Ui.button("Add a computer fighter", Game.toggle_bot))
		buttons.append(_bot_button())
	buttons.append(Ui.button("Back to menu", func(): Game.leave()))
	for b in buttons:
		b.focus_mode = Control.FOCUS_NONE # Space and A are for joining here
		v.add_child(b)


func _refresh_lobby() -> void:
	var lines := []
	for s in Game.slots:
		var where := "" if s.bot or not Game.online else ("  on this computer" if s.peer == multiplayer.get_unique_id() else "  over the network")
		lines.append("%s   -   %s%s" % [Game.slot_name(s) if s.bot else Game.COLOR_NAMES[s.color], Dev.label(s.dev), where])
	if lines.is_empty():
		lines = ["Nobody yet..."]
	elif Game.slots.size() == 1:
		lines.append("(a computer fighter will join you)")
	_lobby_list.text = "\n".join(lines)


func _craft() -> void:
	var v := _page(Game.info if Game.info else "Craft your gear", 30)
	_craft_status = Ui.label("", 18, Color("c9b79a"))
	v.add_child(_craft_status)
	var gained := "+%d glory!   " % Glory.last_gain if Glory.last_gain > 0 else ""
	_glory_line = Ui.label(gained + Glory.progress_text(), 18, Color("ffd75e"))
	_glory_line.tooltip_text = Glory.last_why
	Glory.last_gain = 0
	v.add_child(_glory_line)
	_celebrate.call_deferred()
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	for s in Game.my_slots():
		var p := CraftPanel.new()
		h.add_child(p)
		p.setup(s)


func _fight() -> void:
	var m := Match.new()
	Game.match_node = m
	add_child(m)
	var grid := GridContainer.new()
	grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_ui.add_child(grid)
	_screen = grid
	var mine := Game.my_slots()
	grid.columns = 1 if mine.size() < 2 else 2
	for s in mine:
		var view := PlayerView.new()
		view.setup(m, m.fighters[s.id], s.dev)
		grid.add_child(view)
	if mine.is_empty():
		var view := PlayerView.new()
		view.setup(m, m.fighters.values()[0], "")
		grid.add_child(view)
	if mine.any(func(s): return s.dev == "kbm"):
		TabletMouse.capture(true)
	if OS.has_feature("mobile"): # tablet keyboards often have no Esc key
		var b := Button.new()
		b.text = "II"
		b.focus_mode = Control.FOCUS_NONE
		b.top_level = true
		b.position = Vector2(20, 20)
		b.custom_minimum_size = Vector2(56, 56)
		b.pressed.connect(func(): if not _pause: _show_pause())
		grid.add_child(b)


## Clicking next to a text field finishes typing, so the join keys work again.
func _input(e: InputEvent) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if e is InputEventMouseButton and e.pressed and f is LineEdit and not f.get_global_rect().has_point(e.position):
		f.release_focus()


func _unhandled_input(e: InputEvent) -> void:
	var esc: bool = e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE
	var n := Dev.nav(e)
	if Game.phase == "fight" and (esc or (n and n[1] == "start")):
		if _pause:
			_resume()
		else:
			_show_pause()
	elif Game.phase == "lobby":
		if n and n[1] == "ok":
			if Game.my_slots().any(func(s): return s.dev == n[0]):
				Game.remove_player(n[0])
			else:
				Game.add_player(n[0])
		elif (n and n[1] == "start") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]):
			Game.begin()
		elif esc:
			Game.leave()
	elif Game.phase == "menu" and _screen and _screen.find_children("*", "Road", true, false) and (esc or (n and n[1] == "back")):
		_back_to_menu()
	elif Game.phase == "craft" and esc:
		Game.leave()


func _show_pause() -> void:
	TabletMouse.capture(false)
	_pause = CenterContainer.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_pause)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.panel(Color("8a6a45")))
	_pause.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	var b := Ui.button("Keep fighting", _resume)
	v.add_child(b)
	v.add_child(Ui.label("This arena is number %d" % Game.arena_seed, 18, Color("c9b79a")))
	if Game.is_host():
		var keep := Ui.button("", func(): pass)
		var show_it := func(): keep.text = "Next round: " + ("this arena again" if Game.fixed_seed == Game.arena_seed else "a new arena")
		show_it.call()
		keep.pressed.connect(func():
			Game.fixed_seed = -1 if Game.fixed_seed == Game.arena_seed else Game.arena_seed
			show_it.call())
		v.add_child(keep)
		v.add_child(_weather_button())
		v.add_child(_bot_button())
	v.add_child(Ui.button("Settings", func():
		for c in v.get_children():
			c.queue_free()
		_fill_settings(v, func():
			_pause.queue_free()
			_show_pause())))
	v.add_child(Ui.button("Leave the game", func(): Game.leave()))
	b.grab_focus()
	if not Game.online:
		get_tree().paused = true
		_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		process_mode = Node.PROCESS_MODE_ALWAYS
		Game.match_node.process_mode = Node.PROCESS_MODE_PAUSABLE
		_screen.process_mode = Node.PROCESS_MODE_PAUSABLE


func _resume() -> void:
	if not _pause:
		return
	_pause.queue_free()
	_pause = null
	get_tree().paused = false
	if Game.phase == "fight" and Game.my_slots().any(func(s): return s.dev == "kbm"):
		TabletMouse.capture(true)


func _process(_dt: float) -> void:
	if _hosts_box and is_instance_valid(_hosts_box) and not Game.online:
		var now := Time.get_ticks_msec()
		var hosts := Game.found_hosts.keys().filter(func(ip): return now - Game.found_hosts[ip] < 4000)
		if hosts != _hosts_shown:
			_hosts_shown = hosts
			for c in _hosts_box.get_children():
				c.queue_free()
			for ip in hosts:
				_hosts_box.add_child(Ui.button("Join game at " + ip, _join.bind(ip)))
