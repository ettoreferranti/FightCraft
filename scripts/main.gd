extends Node
## Shows the right screen for the current game phase.

var _ui := Control.new()
var _shown := ""
var _screen: Control
var _players: HBoxContainer # the lobby's places
var _refresh_later := false # the lobby changed during a click
var _hint: Label # why something in the lobby did not work
var _rules: Dictionary = {} # the lobby's buttons for teams and arena size
var _joins := {} # the lobby's pictures of input devices
var _backdrop: Backdrop
var _back := Callable() # what B, E, M and Esc do on this page
var _road: Road
var _sticks := {} # controller -> [direction held, seconds until it repeats]
var _craft_status: Label
var _glory_line: Label
var _hosts_box: HBoxContainer
var _hosts_shown := []
var _pause: Control
var _notice: Label


func _ready() -> void:
	add_child(Icons.new())
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = Ui.theme()
	layer.add_child(_ui)
	Game.changed.connect(_on_changed)
	Input.joy_connection_changed.connect(func(_id, _on):
		if Game.phase == "lobby":
			_shade_joins())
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
				Game.fixed_look = a.trim_prefix("weather=") # only this time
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
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): # keep what is being clicked
			_refresh_later = true
		else:
			_refresh_lobby()
	elif Game.phase == "craft":
		var parts := []
		if Game.teams:
			for t in Game.TEAMS:
				var team := Game.slots.filter(func(s): return s.team == t)
				if team:
					parts.append("%s: %d win%s (%d of %d ready)" % [Game.side_name(team[0]), team[0].wins, "" if team[0].wins == 1 else "s", team.filter(func(s): return s.ready).size(), team.size()])
		for s in ([] if Game.teams else Game.slots):
			parts.append("%s: %d win%s%s" % [Game.slot_name(s), s.wins, "" if s.wins == 1 else "s", "  READY" if s.ready else ""])
		# breaks only between two fighters, not inside a name
		_craft_status.text = "     ".join(parts.map(func(p): return p.replace(" ", "\u00a0")))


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
	_road = null
	_back = Callable()
	if Game.phase == "fight" and _backdrop:
		_backdrop.free() # at once: the fight builds its own arena in the same place
		_backdrop = null


func _page(title: String, size := 44, dim := 0.34) -> VBoxContainer:
	if not _backdrop:
		_backdrop = Backdrop.new()
		add_child(_backdrop)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.05, 0.04, dim)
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
	var v := _page("FIGHTCRAFT", 110, 0.18)
	v.add_child(Ui.label("Forge your weapon. Smash the castle. Win.", 24, Color("f0dfc0")))
	_notice = Ui.label(Game.info, 20, Color("ff8a70"))
	v.add_child(_notice)
	var h := Ui.row()
	v.add_child(h)
	var first := Ui.card("Play here", "fight", Game.start_local)
	h.add_child(first)
	h.add_child(Ui.card("Host a game", "host", func():
		var trouble := Game.start_host() # if it works, this page is gone by now
		if trouble and is_instance_valid(_notice):
			_notice.text = trouble))
	h.add_child(Ui.card("Join a game", "join", _join_page))
	h.add_child(Ui.card("Road to Glory", "road", _road_page))
	h.add_child(Ui.card("Settings", "settings", _settings_page))
	if not OS.has_feature("ios"): # iPad apps are closed by swiping them away
		h.add_child(Ui.card("Quit", "quit", func(): get_tree().quit()))
	var gap := Control.new()
	gap.custom_minimum_size.y = 40
	v.add_child(gap)
	first.grab_focus()


## A title with pictures to choose from next to it. Left and right change the choice.
func _pick_row(parent: Control, title: String, cards: Array, chosen: int, action: Callable, size_of := Vector2(108, 112)) -> Strip:
	var h := Ui.row(12)
	parent.add_child(h)
	var l := Ui.label(title, 22, Color("f0dfc0"))
	l.custom_minimum_size.x = 150
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(l)
	var s := Strip.new().setup(cards, chosen, size_of)
	s.custom_minimum_size.x = cards.size() * (size_of.x + Strip.GAP) + 4
	s.focus_mode = Control.FOCUS_ALL
	s.picked.connect(func(i):
		Sfx.play("clink", -14.0)
		action.call(i))
	h.add_child(s)
	return s


func _weather_row(parent: Control) -> Strip:
	var all := [""] + Looks.ALL
	var cards := all.map(func(l): return {"icon": Icons.of("weather:" + (l if l else "any")), "name": Looks.NAMES[l]})
	return _pick_row(parent, "Weather", cards, all.find(Game.fixed_look), func(i):
		Game.choose_look(all[i])
		if _backdrop:
			_backdrop.show_look(all[i]))


func _twist_row(parent: Control) -> Strip:
	var all := Twists.all_choices()
	var cards := all.map(func(t): return {"icon": Icons.of("twist:" + t), "name": Twists.choice_name(t)})
	return _pick_row(parent, "Twist", cards, all.find(Game.fixed_twist), func(i): Game.choose_twist(all[i]))


## In the lobby one card goes round all the choices.
## The first press chooses a boss fight, the next ones who it is.
func _press_boss() -> void:
	if Game.boss_fight:
		var all := Game.BOSSES.keys() + ["surprise"]
		Game.choose_boss(all[(all.find(Game.fixed_boss) + 1) % all.size()])
		_show_boss()
		Sfx.play("roar" if Game.fixed_boss == "dragon" else ("ho" if Game.fixed_boss == "santa" else "clink"), -12.0)
	else:
		Game.set_boss_fight()


func _show_boss() -> void:
	var b: Button = _rules.boss
	b.text = "Boss fight:\n" + ("Surprise" if Game.fixed_boss == "surprise" else String(Game.BOSSES[Game.fixed_boss][0]))
	b.icon = Icons.of({"santa": "boss"}.get(Game.fixed_boss, "boss_" + Game.fixed_boss))


func _twist_card() -> Button:
	var b := Ui.card("", "twist:surprise", func(): pass, Vector2(122, 140))
	var show := func():
		b.text = "Twist:\n" + Twists.choice_name(Game.fixed_twist)
		b.icon = Icons.of("twist:" + Game.fixed_twist)
	b.pressed.connect(func():
		var all := Twists.all_choices()
		Game.choose_twist(all[(all.find(Game.fixed_twist) + 1) % all.size()])
		Sfx.play("clink", -14.0)
		show.call())
	show.call()
	return b


func _level_name(i: int) -> String:
	return String(Bot.LEVELS[i].name).capitalize()


func _level_row(parent: Control) -> Strip:
	var cards := range(Bot.LEVELS.size()).map(func(i): return {"icon": Icons.of("bot:%d" % i), "name": _level_name(i)})
	return _pick_row(parent, "Computer", cards, Game.bot_level, Game.set_bot_level)


func _road_page() -> void:
	_close_screen()
	var v := _page("Road to Glory", 50)
	_back = _back_to_menu
	v.add_child(Ui.label(Glory.progress_text(), 22, Color("e8d9a8")))
	var road := Road.new()
	_road = road
	var title := Ui.label("", 28)
	var text := Ui.label("", 18, Color("c9b79a"))
	text.custom_minimum_size.y = 54
	v.add_child(road)
	v.add_child(title)
	v.add_child(text)
	road.setup(title, text)
	var h := Ui.row()
	v.add_child(h)
	for b in [["<", func(): road.step(-1)], ["Back", _back_to_menu], [">", func(): road.step(1)]]:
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
	_back = back
	var small := Vector2(108, 98) # five rows have to fit
	var names := func(list: Array, icon: String) -> Array:
		return range(list.size()).map(func(i): return {"icon": Icons.of(icon + str(i)), "name": String(list[i]).capitalize()})
	var first := _pick_row(v, "Sound", names.call(Game.SOUND.map(func(x): return x[0]), "sound"), Game.sound, func(i):
		Game.set_sound(i)
		Sfx.play("clang"), small)
	_pick_row(v, "Mouse speed", names.call(Game.MOUSE.map(func(x): return x[0]), "mouse"), Game.mouse, Game.set_mouse, small)
	var hearts := range(Game.HEALTH.size()).map(func(i): return {"icon": Icons.of("health%d" % i), "name": String(Game.HEALTH[i][0]).capitalize(), "note": "%d points" % Game.HEALTH[i][1]})
	_pick_row(v, "Health", hearts, Game.health, Game.set_health, small)
	var locks := range(Game.LOCK.size()).map(func(i): return {"icon": Icons.of("lock%d" % i), "name": String(Game.LOCK[i][0]).capitalize(), "note": Game.LOCK[i][1]})
	_pick_row(v, "Lock on", locks, Game.lock, Game.set_lock, Vector2(150, 98))
	_pick_row(v, "Blood", names.call(["off", "on"], "blood"), int(Game.blood), func(i): Game.set_blood(i == 1), small)
	v.add_child(_centred(Ui.card("Back", "return", back, Vector2(120, 98))))
	first.grab_focus()


func _centred(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c


func _join_page() -> void:
	_close_screen()
	Game.start_search()
	var v := _page("Join a game")
	v.add_child(Ui.label("Games on this network show up here:", 22))
	_hosts_box = Ui.row()
	_hosts_box.custom_minimum_size.y = 200
	_hosts_shown = []
	v.add_child(_hosts_box)
	v.add_child(Ui.label("or type the address shown on the host's screen:", 20))
	var edit := LineEdit.new()
	edit.placeholder_text = "192.168.1.23"
	edit.custom_minimum_size = Vector2(300, 48)
	edit.text_submitted.connect(_join)
	var line := Ui.row()
	v.add_child(line)
	line.add_child(edit)
	var go := Ui.button("Join", func(): _join(edit.text))
	go.custom_minimum_size.x = 140
	line.add_child(go)
	_notice = Ui.label("", 20, Color("ff8a70"))
	v.add_child(_notice)
	_back = func():
		_shown = ""
		Game.leave()
	var back := Ui.card("Back", "return", _back, Vector2(130, 130))
	v.add_child(_centred(back))
	back.grab_focus()


func _join(ip: String) -> void:
	_shown = "joining"
	var error := Game.join(ip.strip_edges())
	_notice.text = error if error else "Connecting to %s ..." % ip


func _lobby() -> void:
	var v := _page("Who is fighting?", 42)
	v.add_theme_constant_override("separation", 9)
	if Game.online:
		v.add_child(Ui.label("Hosting. Others can join at:  " + Game.lan_ip() if Game.is_host() else "Connected to the host, who starts the fight", 20, Color("9fd08a")))
	_players = Ui.row(8)
	v.add_child(_players)
	_hint = Ui.label("", 17, Color("ffb08a"))
	v.add_child(_hint)
	_rules = {}
	var who := Ui.row(8) # everybody who can still be added
	v.add_child(who)
	who.add_child(Ui.label("Add  ", 24, Color("f0dfc0")))
	_joins = {}
	for d in [["kbm", "Keyboard\n[Space]"], ["keys", "Arrow keys\n[N]"], ["pad", "Controller\n[A]"]]:
		var b := Ui.card(d[1], "dev_" + d[0], _add_person.bind(d[0]), Vector2(122, 146))
		if not Game.is_host(): # their A and Space only join
			b.focus_mode = Control.FOCUS_NONE
		who.add_child(b)
		_joins[d[0]] = b
	var h := Ui.row()
	if not Game.is_host():
		var leave := Ui.card("Menu", "return", func(): Game.leave(), Vector2(150, 140))
		leave.focus_mode = Control.FOCUS_NONE
		h.add_child(leave)
		v.add_child(h)
		return
	var gap := Control.new()
	gap.custom_minimum_size.x = 14
	who.add_child(gap)
	for i in Bot.LEVELS.size():
		who.add_child(Ui.card(_level_name(i) + "\ncomputer", "bot:%d" % i, func():
			Sfx.play("clang" if Game.add_bot_of(i) else "thud", -10.0), Vector2(122, 146)))
	_weather_row(v)
	v.add_child(h)
	var start := Ui.card("Start", "fight", Game.begin, Vector2(170, 140))
	h.add_child(start)
	h.add_child(Ui.card("Menu", "return", func(): Game.leave(), Vector2(130, 140)))
	for r in [["alone", "Each alone", "alone", func(): Game.set_teams(false)], ["teams", "Teams", "teams", func(): Game.set_teams(true)],
			["boss", "Boss fight", "boss", _press_boss],
			["crown", "Steal the\ncrown", "crown", func(): Game.set_royal(not Game.royal)],
			["castle", "Hold the\ncastle", "castle", Game.set_castle],
			["small", "Small arena", "small_arena", func():
				if not Game.set_big(false):
					Sfx.play("thud")
					_hint.text = "The small arena is for up to %d fighters." % Game.SMALL_ARENA],
			["big", "Big arena", "big_arena", func(): Game.set_big(true)]]:
		if r[0] in ["alone", "small"]:
			var space := Control.new()
			space.custom_minimum_size.x = 6
			h.add_child(space)
		_rules[r[0]] = Ui.card(r[1], r[2], r[3], Vector2(104, 140))
		h.add_child(_rules[r[0]])
	_show_boss()
	var apart := Control.new()
	apart.custom_minimum_size.x = 6
	h.add_child(apart)
	h.add_child(_twist_card())
	var arena := VBoxContainer.new()
	arena.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(arena)
	arena.add_child(Ui.label("Arena number\nor word", 15, Color("c9b79a")))
	var edit := LineEdit.new()
	edit.placeholder_text = "new every round"
	edit.text = str(Game.fixed_seed) if Game.fixed_seed >= 0 else ""
	edit.custom_minimum_size = Vector2(150, 40)
	edit.focus_mode = Control.FOCUS_CLICK
	edit.select_all_on_focus = true
	edit.text_changed.connect(Game.choose_arena)
	edit.text_submitted.connect(func(_t): start.grab_focus())
	arena.add_child(edit)
	start.grab_focus()


## Pressing the picture of a keyboard half or a controller does the same as its join key.
func _add_person(dev: String) -> void:
	if dev == "pad":
		dev = _free_pad()
	if dev == "" or Game.slots.size() >= Game.MAX_PLAYERS or Game.my_slots().any(func(s): return s.dev == dev):
		Sfx.play("thud", -10.0)
		return
	Sfx.play("clang", -12.0)
	Game.add_player(dev)


## A connected controller nobody plays with yet, or "".
func _free_pad() -> String:
	for id in Input.get_connected_joypads():
		if not Game.my_slots().any(func(s): return s.dev == "pad%d" % id):
			return "pad%d" % id
	return ""


## Four or eight places: who sits there (press to remove them), or how to get in.
func _refresh_lobby() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var typing := [] # somebody is changing a name: they go on where they were
	if focus is LineEdit and focus.has_meta("slot"):
		typing = [focus.get_meta("slot"), focus.text, focus.caret_column]
		focus.set_meta("slot", -1) # taking it away is not the end of typing
		focus = null
	var at := focus.get_parent().get_index() if focus and _players.is_ancestor_of(focus) else -1
	var deep := focus.get_index() if at >= 0 else 0 # the picture or the team below it
	for c in _players.get_children():
		_players.remove_child(c) # not free(): one of them may be the button being pressed
		c.queue_free()
	var places := Game.MAX_PLAYERS if Game.big else Game.SMALL_ARENA
	var wide := 166.0 if Game.big else 210.0
	_hint.text = ""
	for r in _rules: # the chosen ones are lit
		var on: bool = {"alone": not Game.teams and not Game.together(), "castle": Game.castle, "teams": Game.teams, "boss": Game.boss_fight, "crown": Game.royal, "small": not Game.big, "big": Game.big}[r]
		var look: StyleBoxFlat = _rules[r].get_theme_stylebox("normal").duplicate()
		look.bg_color = Color(0.36, 0.25, 0.15, 0.96) if on else Color(0.16, 0.125, 0.1, 0.88)
		look.border_color = Color("b98f4a") if on else Color(1, 1, 1, 0.14)
		look.set_border_width_all(3 if on else 1)
		_rules[r].add_theme_stylebox_override("normal", look)
	for i in places:
		var s: Dictionary = Game.slots[i] if i < Game.slots.size() else {}
		var may: bool = not s.is_empty() and (Game.is_host() or s.peer == multiplayer.get_unique_id())
		var p := Button.new()
		p.disabled = not may
		p.focus_mode = Control.FOCUS_ALL if may and Game.is_host() else Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			var look := Ui.panel(Game.color_of(s) if s else Color(1, 1, 1, 0.16))
			look.bg_color.a = 0.88 if s else 0.5
			if state == "hover":
				look.bg_color = Color(0.42, 0.13, 0.1, 0.95)
			elif state == "focus":
				look.draw_center = false
				look.border_color = Color("ffd75e")
				look.set_border_width_all(5)
			p.add_theme_stylebox_override(state, look)
		p.custom_minimum_size = Vector2(wide, 190)
		var place := VBoxContainer.new()
		place.add_theme_constant_override("separation", 4)
		_players.add_child(place)
		place.add_child(p)
		if Game.teams:
			place.add_child(_team_button(s))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		p.add_child(v)
		if s.is_empty():
			v.add_child(Ui.label("Free", 22, Color("a99f93")))
			v.add_child(Ui.label("a computer joins you" if i == 1 and Game.slots.size() == 1 and not Game.together() else "", 15, Color("a99f93")))
			continue
		p.pressed.connect(func():
			Sfx.play("thud", -8.0)
			Game.remove_slot(s.id))
		var pic := TextureRect.new()
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.texture = Icons.fighter(s.loadout, Game.color_no(s), Game.costume(s))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size.y = 126
		v.add_child(pic)
		if Game.may_rename(s):
			var edit := _name_edit(s)
			v.add_child(edit)
			if typing and typing[0] == s.id:
				edit.text = typing[1]
				edit.grab_focus()
				edit.caret_column = typing[2]
		else:
			v.add_child(Ui.label(Game.slot_name(s), 20, Game.color_of(s).lightened(0.45)))
		var where := "" if s.bot or not Game.online or s.peer == multiplayer.get_unique_id() else "  (network)"
		v.add_child(Ui.label(_level_name(s.level) if s.bot else Dev.label(s.dev) + where, 14, Color("c9b79a")))
		if may:
			var cross := Ui.label("x", 24, Color("ff8a70")) # says: pressing this removes them
			cross.position = Vector2(wide - 26, 2)
			p.add_child(cross)
	_shade_joins()
	if at >= 0: # stay in the row while somebody is left there
		var left := mini(at, Game.slots.size() - 1)
		var to: Control = _players.get_child(left).get_child(deep) if left >= 0 else null
		if to and to.focus_mode == Control.FOCUS_ALL:
			to.grab_focus()
		else:
			_focus_start()


## A fighter's name, to click and type over. It counts when you press Enter or click somewhere else.
func _name_edit(s: Dictionary) -> LineEdit:
	var e := LineEdit.new()
	e.set_meta("slot", s.id)
	e.text = s.get("name", "")
	e.placeholder_text = Game.plain_name(s)
	e.max_length = Game.NAME_LENGTH
	e.add_theme_font_size_override("font_size", 16)
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.focus_mode = Control.FOCUS_CLICK
	e.select_all_on_focus = true
	e.tooltip_text = "Click to change the name"
	var col := Game.color_of(s).lightened(0.45)
	e.add_theme_color_override("font_color", col)
	e.add_theme_color_override("font_placeholder_color", col)
	for state in ["normal", "focus"]:
		var look := StyleBoxFlat.new()
		look.bg_color = Color(0, 0, 0, 0.45)
		look.border_color = Color("ffd75e") if state == "focus" else Color(1, 1, 1, 0.25)
		look.set_border_width_all(2 if state == "focus" else 1)
		look.set_corner_radius_all(6)
		look.set_content_margin_all(2)
		e.add_theme_stylebox_override(state, look)
	e.focus_exited.connect(func(): Game.rename(e.get_meta("slot"), e.text))
	e.text_submitted.connect(func(_t):
		e.release_focus()
		_focus_start())
	return e


## The team's name under a fighter; pressing it moves them to the next team.
func _team_button(s: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 34
	if s.is_empty():
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = true
		b.modulate.a = 0.0
		return b
	var may: bool = Game.is_host() or s.peer == multiplayer.get_unique_id()
	b.focus_mode = Control.FOCUS_ALL if may else Control.FOCUS_NONE
	b.disabled = not may
	b.text = Game.side_name(s)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var look := StyleBoxFlat.new()
		look.bg_color = Game.color_of(s).lightened(0.15 if state == "hover" else 0.0)
		look.set_corner_radius_all(8)
		if state == "focus":
			look.draw_center = false
			look.border_color = Color("ffd75e")
			look.set_border_width_all(4)
		b.add_theme_stylebox_override(state, look)
	b.add_theme_color_override("font_disabled_color", Color.WHITE)
	b.pressed.connect(func():
		Sfx.play("clink", -12.0)
		Game.next_team(s.id))
	return b


## Dark: already playing, or no (other) controller connected.
func _shade_joins() -> void:
	for d in _joins:
		var free: bool = _free_pad() != "" if d == "pad" else not Game.my_slots().any(func(s): return s.dev == d)
		_joins[d].modulate = Color.WHITE if free else Color(0.5, 0.5, 0.5)


func _focus_start() -> void:
	for b: Button in _screen.find_children("*", "Button", true, false):
		if b.text == "Start":
			b.grab_focus()


func _craft() -> void:
	var v := _page(Game.info if Game.info else "Craft your gear", 30)
	_craft_status = Ui.label("", 18, Color("c9b79a"))
	_craft_status.autowrap_mode = TextServer.AUTOWRAP_WORD # or eight names push the page off the screen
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
## Everything else here is moving through the menus with any keyboard half or controller.
func _input(e: InputEvent) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if e is InputEventMouseButton and e.pressed and f is LineEdit and not f.get_global_rect().has_point(e.position):
		f.release_focus()
	if e is InputEventJoypadMotion:
		_sticks.get_or_add(e.device, [-1, 0.0])
	if Game.phase == "fight" and not _pause:
		return
	if e is InputEventJoypadMotion: # _process turns the stick into steps
		get_viewport().set_input_as_handled()
		return
	if Game.phase == "craft" or (e is InputEventKey and f is LineEdit):
		return
	var enter: bool = e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ENTER, KEY_KP_ENTER]
	if enter and Game.phase == "lobby":
		get_viewport().set_input_as_handled()
		Game.begin()
		return
	var n := Dev.nav(e)
	if n:
		get_viewport().set_input_as_handled()
		_navigate(n[0], n[1])


func _navigate(dev: String, act: String) -> void:
	if _pause:
		if act == "start":
			_resume()
			return
	elif Game.phase == "lobby":
		var mine := Game.my_slots().any(func(s): return s.dev == dev)
		if act == "start":
			Game.begin()
			return
		if act == "back":
			if mine:
				Game.remove_player(dev)
			else:
				Game.leave()
			return
		if not mine:
			if act == "ok":
				Sfx.play("clang", -12.0)
				Game.add_player(dev)
			return
	elif _road:
		if act in ["left", "right"]:
			_road.step(1 if act == "right" else -1)
		elif act in ["back", "ok"]:
			_back.call()
		return
	if act == "back":
		if _back.is_valid():
			_back.call()
		return
	var root: Control = _pause if _pause else _screen
	var f := get_viewport().gui_get_focus_owner()
	if not f or not root.is_ancestor_of(f):
		f = root.find_next_valid_focus()
		if f:
			f.grab_focus()
		return
	if act in ["ok", "start"]:
		if f is Button:
			Sfx.play("clang", -16.0)
			f.pressed.emit()
			return
		act = "down" # a choice is already made: on to the next row
	if f is Strip and act in ["left", "right"]:
		f.step(1 if act == "right" else -1)
		return
	var to := _next_to(root, f, act)
	if to:
		to.grab_focus()
		Sfx.play("clink", -16.0)


## The next thing in that direction: along the same row, or in the row above or below
## (coming from a row of pictures, its first button).
func _next_to(root: Control, f: Control, act: String) -> Control:
	var way: Vector2 = {"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN}.get(act, Vector2.ZERO)
	var from := f.get_global_rect().get_center()
	var best: Control = null
	var best_far := INF
	for c: Control in root.find_children("*", "Control", true, false):
		if c == f or c.focus_mode != Control.FOCUS_ALL or not c.is_visible_in_tree() or not (c is BaseButton or c is Strip):
			continue
		var to := c.get_global_rect().get_center() - from
		var ahead := to.dot(way)
		if ahead < 30.0 or (way.y == 0.0 and absf(to.y) > 40.0):
			continue
		var aside := c.global_position.x if f is Strip else absf(to.x)
		var far := ahead if way.y == 0.0 else ahead * 100.0 + aside
		if far < best_far:
			best_far = far
			best = c
	return best


## In menus the left stick works like the D-pad: one step per push, then repeating.
func _stick_steps(dt: float) -> void:
	if Game.phase == "fight" and not _pause:
		return
	for id in _sticks:
		var v := Dev.move("pad%d" % id)
		var way := -1
		if v.length() > 0.55:
			if absf(v.x) > absf(v.y):
				way = JOY_BUTTON_DPAD_RIGHT if v.x > 0.0 else JOY_BUTTON_DPAD_LEFT
			else:
				way = JOY_BUTTON_DPAD_DOWN if v.y > 0.0 else JOY_BUTTON_DPAD_UP
		var held: Array = _sticks[id]
		held[1] -= dt
		if way == held[0] and (way < 0 or held[1] > 0.0):
			continue
		held[1] = 0.13 if way == held[0] else 0.4
		held[0] = way
		for down in ([true, false] if way >= 0 else []):
			var e := InputEventJoypadButton.new()
			e.device = id
			e.button_index = way
			e.pressed = down
			Input.parse_input_event(e)


func _unhandled_input(e: InputEvent) -> void:
	var esc: bool = e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE
	var n := Dev.nav(e)
	if Game.phase == "fight" and (esc or (n and n[1] == "start")):
		if _pause:
			_resume()
		else:
			_show_pause()
	elif esc and Game.phase in ["lobby", "craft"]:
		Game.leave()
	elif esc and _back.is_valid():
		_back.call()


func _show_pause() -> void:
	TabletMouse.capture(false)
	_pause = CenterContainer.new()
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_pause)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.panel(Color("8a6a45")))
	_pause.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	_back = _resume
	v.add_child(Ui.label("Pause", 34, Color("ffd75e")))
	var h := Ui.row()
	v.add_child(h)
	var b := Ui.card("Keep fighting", "fight", _resume)
	h.add_child(b)
	var other := func(title: String, icon: String, fill: Callable):
		h.add_child(Ui.card(title, icon, func():
			for c in v.get_children():
				v.remove_child(c) # not free(): one of them is the button being pressed
				c.queue_free()
			fill.call(v, func():
				_pause.queue_free()
				_pause = null
				_show_pause())))
	if Game.is_host():
		other.call("Next round", "host", _fill_next_round)
	other.call("Settings", "settings", _fill_settings)
	h.add_child(Ui.card("Leave", "quit", func(): Game.leave()))
	b.grab_focus()
	if not Game.online:
		get_tree().paused = true
		_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		process_mode = Node.PROCESS_MODE_ALWAYS
		Game.match_node.process_mode = Node.PROCESS_MODE_PAUSABLE
		_screen.process_mode = Node.PROCESS_MODE_PAUSABLE


## What the host can change during a fight, for the round after it.
func _fill_next_round(v: VBoxContainer, back: Callable) -> void:
	_back = back
	v.add_child(Ui.label("Next round", 34, Color("ffd75e")))
	var first := _weather_row(v)
	_twist_row(v)
	_level_row(v)
	_pick_row(v, "Arena", [{"icon": Icons.of("dice"), "name": "A new one"}, {"icon": Icons.of("same_arena"), "name": "This again", "note": "number %d" % Game.arena_seed}],
		int(Game.fixed_seed == Game.arena_seed), func(i): Game.fixed_seed = Game.arena_seed if i == 1 else -1)
	var sizes := _pick_row(v, "Size", [{"icon": Icons.of("small_arena"), "name": "Small"}, {"icon": Icons.of("big_arena"), "name": "Big"}], int(Game.big), func(_i): pass)
	sizes.picked.connect(func(i):
		if not Game.set_big(i == 1): # too many for the small one
			sizes.at = 1)
	v.add_child(_centred(Ui.card("Back", "return", back, Vector2(110, 110))))
	first.grab_focus()


func _resume() -> void:
	if not _pause:
		return
	_back = Callable()
	_pause.queue_free()
	_pause = null
	get_tree().paused = false
	if Game.phase == "fight" and Game.my_slots().any(func(s): return s.dev == "kbm"):
		TabletMouse.capture(true)


func _process(dt: float) -> void:
	_stick_steps(dt)
	if _refresh_later and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_refresh_later = false
		if Game.phase == "lobby":
			_refresh_lobby()
	if _hosts_box and is_instance_valid(_hosts_box) and not Game.online:
		var now := Time.get_ticks_msec()
		var hosts := Game.found_hosts.keys().filter(func(ip): return now - Game.found_hosts[ip] < 4000)
		if hosts != _hosts_shown:
			_hosts_shown = hosts
			for c in _hosts_box.get_children():
				c.queue_free()
			for ip in hosts:
				var b := Ui.card(ip, "host", _join.bind(ip))
				_hosts_box.add_child(b)
				if ip == hosts[0] and not get_viewport().gui_get_focus_owner() is LineEdit:
					b.grab_focus()
