extends Node
## Automated checks, started with:  godot --path . -- <mode> [key=value ...]
##   rules          crafting, combat, climbing, smashing and crate checks
##   bots           bot-only match, reports the result
##   host / join    two-process network check on this computer
##   keys dir=...   plays through the menus and a fight with simulated keys (needs a window)
##   arenas n=..    builds n generated arenas and checks them (first= to start elsewhere)
##   weather dir=.. pictures of every weather and theme (needs a window)
##   smooth         is running smooth on this screen? (needs a window)
##   maps dir=...   pictures of generated arenas from above (needs a window)
##   body dir=...   pictures of running, jumping, sliding, climbing, falling (needs a window)
##   glory          earning glory, what it unlocks, and what stays locked
##   road dir=...   pictures of the Road to Glory and an unlocked reward (needs a window)
##   levels         do harder computer fighters win more? (n= duels per pair)
##   wardrobe       every look can be worn, saved and chosen on the workbench
##   dressup dir=.. pictures of all hats, hair, clothes and wings (needs a window)
##   feel [dir=]    striking where you push, climbing limits, bloody bodies, watching others
##   teams          teams: who can hurt whom, who wins, eight fighters in the big arena
##   asia           nunchaku, sai, bo, naginata and throwing stars (dir=DIR saves pictures)
##   archer         computer fighters draw and shoot; the crossbow
##   record   fights against computer fighters are written down for later
##   spar [n=] [from=] [level=] [learn] [patient]   computer fighters against people with random habits, weapons and arenas
##   person         the best computer fighter against tricks people use: trick= n= level=3 weather= gear= cheap=1 late=13 (steps to react)
##   fair           computer fighters attack each other as well as people
##   dangers        parrying, spikes, fire, powder barrels, ice and lightning
##   quake [dir=]   earthquakes in the Japanese garden (pictures need a window)
##   skate [dir=]   the legs on ice (pictures need a window)
##   hide [dir=]    hiding in bushes and surprise attacks (pictures need a window)
##   seek [level=]  how long computer fighters look for somebody hidden
##   lurk n=2       how often legendary ones hide in real fights
##   cloth [dir=]   capes and tabards while running, dodging and lying down; what they cost
##   lock           what the lock on setting allows
##   ambush         legendary computer fighters lie in wait; rustling leaves
##   names [dir=]   typing a name in the lobby, and names over the fighters (pictures need a window)
##   schmutzli [dir=]   Santa, Schmutzli and the elves at Christmas (pictures need a window)
##   boss [dir=]    the giant Santa (pictures need a window)
##   dragon [part=air|grab|ground|end] [dir=]  the other boss (pictures need a window)
##   bosshost, bossjoin [foe=dragon]   the same fight over the network, one each in two games on this computer
##   raid n=2 level=1 [fights=4] [foe=dragon]  computer fighters against the giant Santa: who wins, how fast
##   twists [dir=]  silly rules for a round (pictures need a window). twist=... sets one for the other checks
##   wits           computer fighters keep out of spikes and fire, push others in, and parry (first= seed)
##   hazards dir=.. pictures of all of those (needs a window)
##   heft           heavy swings are hard to stop, chains tangle
##   whirl          weapons on a chain: tap, whirl, let go (dir=... for pictures)
##   castle          building, mending, the ballista, waves and losing the treasure (dir= for pictures)
##   siege           how many waves bots hold: people= plan=none|ring|gap|fence|fort level= rich=1
##   castleshow      pictures of a castle, built and attacked (dir=)
##   castlehost, castlejoin   the same over the network
##   crown [part=rules|show] [dir=]  steal the crown (pictures need a window)
##   crownhost, crownjoin   the same over the network, one each in two games on this computer
##   climb level=1 [seed=0] [first=1] [n=4]  an ordinary fight: somebody waits up on a platform or behind walls. How long until a computer fighter gets there?
##   stroll n=3 level=1 [fights=2] [seed=0]  somebody takes the crown and only walks round the edge, over the walkways: do they get caught?
##   packets           what is sent to the other computers fits, also with eight fighters and everything flying about
##   hostcard          pressing Host a game (opens a real game on the network: only in a copy on other ports)
##   reign n=4 level=1 [teams] [fights=3]  computer fighters steal the crown: how long, how often it changes heads
##   padplay        playing with a controller
##   feed           who defeated whom, and being the last of your team
##   balance        bots duel: heavy and chain weapons (which=0..5) against fast ones
##   padmenu        every menu with nothing but a controller
##   menus dir=...  pictures of every menu and of all icons (needs a window)
##   plunge [dir=]  attacks from the air: they wait for the landing and hit below (pictures need a window)
##   davide         sprinting, sneaking, blood and falling platforms
##   looks dir=...  pictures of sneaking, blood and a falling platform (needs a window)
##   moves dir=...  frame-by-frame sheet of each kind of strike (needs a window)
##   shots dir=...  screenshots of each screen

const PERSON := preload("res://tools/person.gd")
const SPARRING := preload("res://tools/sparring.gd")
var _args := {}
var _fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_path = "user://test_%s_loadouts.cfg" % OS.get_cmdline_user_args()[0] # never touch the players' own gear
	DirAccess.remove_absolute(Game.save_path)
	Game.settings_path = "user://test_%s_settings.cfg" % OS.get_cmdline_user_args()[0]
	DirAccess.remove_absolute(Game.settings_path)
	Glory.path = "user://test_%s_glory.cfg" % OS.get_cmdline_user_args()[0]
	DirAccess.remove_absolute(Glory.path)
	Glory.total = 0 if OS.get_cmdline_user_args()[0] in ["glory", "road"] else 99999 # other checks have everything unlocked
	Game.bot_level = 1
	Game.health = 1 if OS.get_cmdline_user_args()[0] in ["raid", "levels", "bots"] else 0 # the others count on 100
	Game.blood = true
	var a := OS.get_cmdline_user_args()
	for x in a:
		var kv := x.split("=")
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.choose_arena(_args.get("seed", "0")) # checks rely on the original courtyard; seed= (empty) is random
	Game.choose_look(_args.get("weather", "snow" if a[0] == "padmenu" else "sun"))
	Game.fixed_twist = _args.get("twist", "never")
	await get_tree().process_frame
	await call("_" + a[0])
	print("AUTOTEST %s: %s" % [a[0], "OK" if _fails == 0 else "%d FAILED" % _fails])
	get_tree().quit(1 if _fails else 0)


func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		_fails += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _start(gear_a: Dictionary, gear_b: Dictionary) -> Array:
	Game.start_local()
	Game._req_add("test1", gear_a)
	Game._req_add("test2", gear_b)
	Game.big = _args.has("big")
	Game.begin()
	for s in Game.slots.duplicate():
		Game._req_loadout(s.id, s.loadout, true)
	Game.match_node.clock = 10.0
	await _steps(3)
	return Game.match_node.fighters.values()


func _press(f: Fighter, b: int, move := Vector2.ZERO, held := 0) -> void:
	var p := f._presses.duplicate()
	if b >= 0:
		p[b] += 1
	f.set_input(move, f.in_yaw, 0.0, held, p)


func _put(f: Fighter, pos: Vector3, yaw_deg: float) -> void:
	f.place(pos, deg_to_rad(yaw_deg))
	f.velocity = Vector3.ZERO
	f.state = Fighter.IDLE
	f.stamina = 100.0
	_press(f, -1)


func _rules() -> void:
	for v in get_tree().root.find_children("*", "PlayerView", true, false):
		v.queue_free()
	_check(not Gear.is_valid({"handle": 99}), "broken loadouts rejected")
	for p in Gear.PRESETS:
		_check(Gear.is_valid(p), "preset affordable: " + Gear.weapon_name(p))
	var rich := {"handle": 2, "head": 3, "material": 3, "extra": 2, "offhand": 2, "armor": 3, "ranged": 3}
	_check(not Gear.is_valid(rich), "over-budget gear rejected")
	var sword: Dictionary = Gear.PRESETS[0]
	var hammer: Dictionary = Gear.PRESETS[1]
	var fs := await _start(sword, hammer)
	var m: Match = Game.match_node
	var a: Fighter = fs[0]
	var b: Fighter = fs[1]
	for v in get_tree().root.find_children("*", "PlayerView", true, false):
		v.dev = "" # the test drives the fighters
	m.views.clear()

	var pad := {JOY_BUTTON_A: Dev.JUMP, JOY_BUTTON_X: Dev.DODGE, JOY_BUTTON_Y: Dev.SHOVE, JOY_BUTTON_B: Dev.SNEAK,
		JOY_BUTTON_RIGHT_SHOULDER: Dev.HEAVY, JOY_BUTTON_LEFT_SHOULDER: Dev.SWITCH, JOY_BUTTON_DPAD_UP: Dev.SWITCH, JOY_BUTTON_LEFT_STICK: Dev.SPRINT}
	var wrong := []
	for button in pad:
		for down in [true, false]:
			var e := InputEventJoypadButton.new()
			e.device = 7
			e.button_index = button
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			if Dev.buttons("pad7") != ((1 << pad[button]) if down else 0):
				wrong.append(button)
	for axis in {JOY_AXIS_TRIGGER_LEFT: 0, JOY_AXIS_TRIGGER_RIGHT: 0}:
		for down in [true, false]:
			var e := InputEventJoypadMotion.new()
			e.device = 7
			e.axis = axis
			e.axis_value = 1.0 if down else 0.0
			Input.parse_input_event(e)
			Input.flush_buffered_events()
			if Dev.buttons("pad7") != ((1 << (Dev.BLOCK if axis == JOY_AXIS_TRIGGER_LEFT else Dev.LIGHT)) if down else 0):
				wrong.append("trigger %d" % axis)
	_check(wrong.is_empty(), "controller buttons do what the help says %s" % str(wrong))

	_put(a, Vector3(-16, 0.05, 1), 0)
	_put(b, Vector3(-16, 0.05, -0.4), 180)
	await _steps(5)
	_press(a, Dev.LIGHT)
	await _steps(50)
	var front := 100.0 - b.hp
	_check(front > 5 and front < 25, "sword hit does sensible damage (%.1f)" % front)
	b.hp = 100
	_put(a, Vector3(-16, 0.05, 1), 0)
	_put(b, Vector3(-16, 0.05, -0.4), 180)
	_press(b, -1, Vector2.ZERO, 1 << Dev.BLOCK)
	await _steps(8)
	_press(a, Dev.LIGHT)
	await _steps(50)
	_check(100.0 - b.hp < front * 0.7, "blocking reduces damage (%.1f)" % (100.0 - b.hp))
	b.hp = 100
	_put(a, Vector3(-16, 0.05, 1), 0)
	_put(b, Vector3(-16, 0.05, -0.4), 0)
	await _steps(30)
	_press(a, Dev.LIGHT)
	await _steps(50)
	_check(100.0 - b.hp > front * 1.3, "backstab hurts more (%.1f)" % (100.0 - b.hp))

	# wall at x=10.5 (brick)
	var idx := -1
	for i in m.arena.blocks.size():
		var n: Node3D = m.arena.blocks[i].node
		if n.position.distance_to(Vector3(10.5, 0.75, 0)) < 0.2:
			idx = i
	_put(a, Vector3(11.5, 0.05, 0), 90)
	_put(b, Vector3(-16, 0.05, 5), 0)
	await _steps(5)
	_press(a, Dev.LIGHT)
	await _steps(50)
	_check(m.arena.blocks[idx].hp == 80.0, "sword cannot break a stone wall")
	_put(a, Vector3(-16, 0.05, 5), 0)
	_put(b, Vector3(11.5, 0.05, 0), 90)
	await _steps(5)
	_press(b, Dev.HEAVY)
	await _steps(120)
	_check(m.arena.blocks[idx].node.collision_layer == 0, "hammer smashes a stone wall")
	_check(m.arena.blocks[idx + 1].node.collision_layer == 0, "the wall above collapses")

	# climbing: ledge onto a 2 m block, then a ladder to the keep roof
	_put(a, Vector3(15.5, 0.05, -10), 180)
	await _steps(5)
	_press(a, Dev.JUMP, Vector2(0, -1))
	await _steps(40)
	_check(a.global_position.y > 1.8, "climbs a 2 m ledge (y=%.2f)" % a.global_position.y)
	_put(a, Vector3(2.1, 0.05, 5.6), 0)
	await _steps(5)
	_press(a, -1, Vector2(0, -1))
	await _steps(95)
	_check(a.global_position.y > 3.2, "climbs the ladder to the keep (y=%.2f)" % a.global_position.y)

	# shove a crate off the keep onto somebody
	b.hp = 100
	var crate: Prop = null
	for p in m.arena.props:
		if p.global_position.distance_to(Vector3(3.6, 4.0, 1.8)) < 0.6:
			crate = p
	_check(crate != null, "crate is waiting on the keep roof")
	if crate:
		_put(a, Vector3(2.4, 3.45, 1.8), -90)
		_put(b, Vector3(6.6, 0.05, 1.8), 90)
		await _steps(5)
		_press(a, Dev.SHOVE)
		var landed := false
		for i in 90:
			await get_tree().physics_frame
			if b.hp < 100:
				landed = true
		_check(landed, "pushed crate crushes the player below (%.1f damage, crate at %s)" % [100 - b.hp, crate.global_position])

	# running into crates must never hurt
	a.hp = 100
	_put(b, Vector3(-16, 0.05, -14), 0)
	for p: Prop in m.arena.props:
		if p.global_position.y > 1.0 or p.global_position.length() > 18.0:
			continue
		for side in [Vector3(1.6, 0, 0), Vector3(-1.6, 0, 0), Vector3(0, 0, 1.6), Vector3(0, 0, -1.6)]:
			var at: Vector3 = p.global_position + side
			at.y = 0.05
			if m.arena.props.any(func(o): return o != p and Vector2(o.global_position.x - at.x, o.global_position.z - at.z).length() < 1.2):
				continue # no room to stand there
			_put(a, at, 0)
			_press(a, -1, Vector2(-side.x, -side.z).normalized())
			await _steps(45)
			_press(a, Dev.JUMP, Vector2(-side.x, -side.z).normalized())
			await _steps(25)
			if not is_instance_valid(a):
				_check(false, "running into crates is harmless")
				return
	_check(is_instance_valid(a) and a.hp == 100, "running into crates is harmless (%.0f damage)" % (100 - a.hp))

	# each way of moving gives its own strike
	a.state = Fighter.IDLE
	for w in [[Vector2(-1, 0), Fighter.FROM_RIGHT, "left"], [Vector2(1, 0), Fighter.FROM_LEFT, "right"],
			[Vector2(0, -1), Fighter.CHOP, "forward"], [Vector2(0, 1), Fighter.RISE, "back"]]:
		b.hp = 100
		_put(a, Vector3(-16, 0.05, 2), 0)
		_put(b, Vector3(-16, 0.05, 0.4), 180)
		await _steps(5)
		_press(a, Dev.LIGHT, w[0])
		await _steps(3)
		var got := a.dir
		var top := 0.0
		for i in 45:
			await get_tree().physics_frame
			top = maxf(top, b.global_position.y)
		_check(got == w[1] and b.hp < 100, "moving %s picks its own slash (%.1f damage, lifted %.1f m)" % [w[2], 100 - b.hp, top])
	b.hp = 100
	_put(a, Vector3(-16, 0.05, 4.6), 0)
	_put(b, Vector3(-16, 0.05, 0.4), 180)
	await _steps(5)
	_press(a, Dev.DODGE, Vector2(0, -1))
	await _steps(9)
	_press(a, Dev.LIGHT, Vector2(0, -1))
	await _steps(45)
	_check(b.hp < 100, "attack out of a slide connects from 4 m (%.1f)" % (100 - b.hp))

	# being hit must not freeze you
	_put(a, Vector3(-16, 0.05, 2), 0)
	_put(b, Vector3(-16, 0.05, 0.4), 180)
	b.hp = 100
	await _steps(10)
	_press(a, Dev.LIGHT)
	var waited := 0
	while b.state != Fighter.STUN and waited < 60:
		await get_tree().physics_frame
		waited += 1
	var facing := b.rotation.y
	b.in_yaw = facing + PI * 0.5
	_press(b, -1, Vector2(0, -1))
	var locked := 0
	while b.state == Fighter.STUN and locked < 90:
		await get_tree().physics_frame
		locked += 1
	_check(waited < 60 and locked < 18 and absf(angle_difference(facing, b.rotation.y)) > 0.8,
		"hit: control back after %.2f s, turned %.0f degrees meanwhile" % [locked / 60.0, rad_to_deg(absf(angle_difference(facing, b.rotation.y)))])
	b.take_hit(12.0, a.global_position, 1.0)
	_press(b, -1)
	await _steps(8)
	_press(b, Dev.DODGE, Vector2(0, 1))
	await _steps(6)
	_check(b.state == Fighter.DODGE, "can dodge out of a light hit early")
	b.hp = 100
	await _steps(40)

	# katana: quick, and at its best out of a slide
	var ka := Gear.stats(Gear.PRESETS[5])
	var shielded: Dictionary = Gear.PRESETS[5].duplicate()
	shielded.offhand = 1
	_check(ka.slide > Gear.stats(sword).slide and ka.windup < Gear.stats(shielded).windup, "katana: strong slides, slower with a shield")
	var power := []
	for l in Gear.PRESETS:
		var s := Gear.stats(l)
		power.append("%s %.0f dmg %.2f s" % [Gear.weapon_name(l), s.damage, s.windup + s.active + s.recover])
	print("  note  ", " | ".join(power))
	Game.leave()
	await _steps(3)
	fs = await _start(Gear.PRESETS[5], sword)
	for v in get_tree().root.find_children("*", "PlayerView", true, false):
		v.dev = ""
	for far in [1.6, 4.2]:
		fs[1].hp = 100
		_put(fs[0], Vector3(-16, 0.05, 0.4 + far), 0)
		_put(fs[1], Vector3(-16, 0.05, 0.4), 180)
		await _steps(10)
		if far > 3.0:
			_press(fs[0], Dev.DODGE, Vector2(0, -1))
			await _steps(9)
		_press(fs[0], Dev.LIGHT, Vector2(0, -1))
		await _steps(45)
		_check(fs[1].hp < 95 and fs[1].hp > 50, "katana hits from %.1f m (%.1f damage)" % [far, 100 - fs[1].hp])
	# ... but armour stops it better than other weapons
	var cut := []
	for def in [0.0, 0.42]:
		fs[1].hp = 100
		fs[1].st.def = def
		_put(fs[0], Vector3(-16, 0.05, 2.0), 0)
		_put(fs[1], Vector3(-16, 0.05, 0.4), 180)
		await _steps(30)
		_press(fs[0], Dev.LIGHT, Vector2(0, -1))
		await _steps(45)
		cut.append(100 - fs[1].hp)
	_check(cut[0] > 0 and cut[1] < cut[0] * 0.5, "plate stops the katana better (%.1f -> %.1f damage)" % cut)

	# chain weapons
	var chain_hits := 0
	for head in [4, 3, 0]:
		Game.leave()
		await _steps(3)
		fs = await _start({"handle": 1, "head": head, "material": 2, "extra": 2, "offhand": 0, "armor": 1, "ranged": 0}, sword)
		for v in get_tree().root.find_children("*", "PlayerView", true, false):
			v.dev = ""
		a = fs[0]
		b = fs[1]
		_put(b, Vector3(-16, 0.05, -14), 0)
		_put(a, Vector3(-16, 0.05, 2), 0)
		await _steps(150)
		_check(a.rig._points[-1].y < a.rig._points[0].y - 0.4, "chain hangs down at rest")
		for dist in [1.2, 1.8, 2.4]:
			var hits := ""
			var landed := 0
			for w in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				for btn in [Dev.LIGHT, Dev.HEAVY]:
					b.hp = 100
					_put(a, Vector3(-16, 0.05, 2), 0)
					_put(b, Vector3(-16, 0.05, 2 - dist), 180)
					await _steps(20)
					_press(a, btn, w)
					await _steps(3)
					a.in_move = Vector2.ZERO
					var fastest := 0.0
					for i in 80:
						var was := a.rig.ball_position()
						await get_tree().physics_frame
						fastest = maxf(fastest, was.distance_to(a.rig.ball_position()) * 60)
					hits += " %.0f(%.0f m/s)" % [100 - b.hp, fastest]
					landed += int(b.hp < 100)
			chain_hits += landed
			_check(landed >= 3, # single swings vary a lot
				 "%s on a chain at %.1f m: %d of 8 hit:%s" % [Gear.PARTS.head[head].name, dist, landed, hits])

	_check(chain_hits >= 54, "chain weapons land %d of 72 swings" % chain_hits)

	# beating someone gives a second wind, and they drop a healing flask
	Game.leave()
	await _steps(3)
	fs = await _start(sword, sword)
	for v in get_tree().root.find_children("*", "PlayerView", true, false):
		v.dev = ""
	_put(fs[0], Vector3(-16, 0.05, 2.0), 0)
	_put(fs[1], Vector3(-16, 0.05, 0.4), 180)
	await _steps(10)
	fs[0].stamina = 10.0
	fs[1].hp = 3.0
	_press(fs[0], Dev.LIGHT, Vector2(0, -1))
	await _steps(45)
	var mt: Match = Game.match_node
	_check(fs[1].state == Fighter.DEAD and fs[0].stamina > 90.0, "the winner of a fight gets their stamina back (%.0f)" % fs[0].stamina)
	_check(mt.flasks.size() == 1, "the defeated drop a healing flask")
	fs[0].hp = 40.0
	if mt.flasks:
		_put(fs[0], mt.flasks.values()[0].global_position + Vector3.UP * 0.05, 0)
	await _steps(5)
	_check(fs[0].hp == 90.0 and mt.flasks.is_empty(), "walking over it heals 50 (%.0f hp)" % fs[0].hp)

	# side weapons
	var old_bow := {"handle": 0, "head": 6, "material": 2, "extra": 0, "offhand": 0, "armor": 1}
	_check(not Gear.is_valid(old_bow) and Gear.is_valid(Gear.upgrade(old_bow)) and Gear.upgrade(old_bow).ranged == 2,
		"a bow is a side weapon now, and old saved gear moves it there")
	Game.leave()
	await _steps(3)
	var bow := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 2}
	fs = await _start(bow, sword)
	mt = Game.match_node
	for v in get_tree().root.find_children("*", "PlayerView", true, false):
		v.dev = ""
	_put(fs[0], Vector3(-16, 0.05, 2.5), 0)
	_put(fs[1], Vector3(-16, 0.05, -6), 180)
	await _steps(5)
	_check(not fs[0].aiming and fs[0].st.ranged <= 0.0 and fs[0].ammo == 6, "starts with the sword in hand and 6 arrows")
	_press(fs[0], Dev.SWITCH)
	await _steps(3)
	_check(fs[0].aiming and fs[0].st.ranged > 0.0 and fs[0].rig.holding_side, "the switch button takes the bow")
	var arrow_hits := []
	for i in 5:
		fs[1].hp = 100
		_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
		await _steps(35)
		if i == 0:
			await _steps(60)
			_check(fs[0].drawing() and fs[0].drawn() == 1.0 and mt._arrows.is_empty(), "holding the button keeps the bow drawn")
			if _args.has("dir"):
				await _shot("bow_drawn")
		_press(fs[0], -1)
		await _steps(40)
		arrow_hits.append(roundi(100 - fs[1].hp))
	_check(arrow_hits.min() >= 15 and fs[0].ammo == 1, "arrows hit hard at range %s, 1 arrow left" % str(arrow_hits))
	# switching back right after a shot, while the bow is still reloading
	fs[0].stamina = 100.0
	_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
	await _steps(20)
	_press(fs[0], Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
	await _steps(3)
	_check(fs[0].state == Fighter.BLOCK and fs[0].ammo == 1, "blocking lowers the bow and keeps the arrow")
	_press(fs[0], -1)
	await _steps(5)
	fs[1].hp = 100
	_press(fs[0], Dev.LIGHT)
	await _steps(60)
	_check(fs[0].ammo == 0 and 100 - fs[1].hp < arrow_hits.min() * 0.7, "a quick tap is a weak shot (%.0f damage)" % (100 - fs[1].hp))
	fs[0].ammo = 1
	fs[0].equip(true)
	_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
	await _steps(32)
	_press(fs[0], -1)
	await _steps(3)
	_press(fs[0], Dev.SWITCH)
	await _steps(3)
	_check(not fs[0].aiming and fs[0].state == Fighter.IDLE, "switch back right after a shot, without waiting for the reload")
	fs[0].ammo = 1
	_press(fs[0], Dev.SWITCH)
	await _steps(3)
	_put(fs[1], Vector3(-16, 0.05, 15), 180) # out of the way: the last arrow lands on the ground
	fs[0].stamina = 100.0
	_press(fs[0], Dev.LIGHT)
	await _steps(90)
	_check(not fs[0].aiming and fs[0].ammo == 0, "out of arrows: the sword comes back by itself")
	var stuck := mt._arrows.values().filter(func(w): return w.stuck)
	_check(stuck.size() >= 1 and stuck.size() == mt._arrows.size(), "missed arrows stay where they landed (%d)" % stuck.size())
	if stuck:
		_put(fs[0], stuck[0].node.global_position + Vector3.UP * 0.1, 0)
		await _steps(5)
	_check(fs[0].ammo >= 1 and fs[0].ammo + mt._arrows.size() == stuck.size(), "walking over your arrow picks it up (%d arrows, %d left on the ground)" % [fs[0].ammo, mt._arrows.size()])
	_press(fs[0], Dev.SWITCH)
	await _steps(3)
	_check(fs[0].aiming, "and you can shoot it again")
	fs[1].die()
	await _wait(4.6)
	_check(Game.phase == "craft" and Game.slots[0].wins == 1, "winning a round goes back to crafting")


func _bots() -> void:
	Engine.time_scale = float(_args.get("speed", "1"))
	Game.start_local()
	for i in int(_args.get("n", "2")):
		Game.add_bot()
	if _args.has("big"):
		Game.set_big(true)
	Game.set_teams(_args.has("teams"))
	for r in int(_args.get("rounds", "3")):
		Game.start_fight()
		var m: Match = Game.match_node
		var t := 0.0
		while not m.over and t < 120.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
		var s := []
		for f: Fighter in m.fighters.values():
			s.append("%s hp %.0f at %s" % [Gear.weapon_name(f.info.loadout), f.hp, f.global_position.snapped(Vector3.ONE * 0.1)])
		print("  round %d: %.0f s  %s" % [r + 1, t, " | ".join(s)])
		_check(m.over, "round finished")
		while Game.phase == "fight":
			await get_tree().physics_frame


func _host() -> void:
	Game.broadcasts = not _args.has("quiet") # quiet: like an iPad, which may not broadcast
	_check(Game.start_host() == "", "hosting")
	Game.add_player("host_dev")
	while Game.slots.size() < 2:
		await get_tree().process_frame
	await _wait(0.5)
	Game.begin()
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[0], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var remote: Fighter = Game.match_node.fighters.values()[1]
	var start := remote.global_position
	if Game.look == "garden":
		Game.match_node.clock = 3.3
		Game.match_node._next_quake = 0.0
	await _wait(3.5)
	var kegs: Array = Game.match_node.arena.props.filter(func(p): return p.powder)
	Game.match_node.light(kegs[0], -1, 0.2)
	remote.burning = 1.5
	await _wait(2.0)
	_check(remote.global_position.distance_to(start) > 1.0, "client's input moves their fighter on the host")
	print("  note  arena ", Game.arena_seed, " ", Game.look, " ", hash(_stamp(Game.match_node.arena)))
	_check(remote.info.loadout.head == 3, "client's crafted gear arrived")
	_check(Game.slot_name(remote.info) == "Davide", "and the name they typed")
	_check(remote.info.loadout.look.hat == 6 and remote.info.loadout.look.skin == 2, "and their panettone, with the broken skin repaired")
	Game.match_node.fighters.values()[0].die()
	await _wait(5.0)
	print("  note  host phase after round: ", Game.phase)
	_check(Game.phase in ["craft", "lobby"] and Game.slots[0].wins == 0, "round ended")


func _join() -> void:
	Game.start_search()
	var t := 0.0
	while Game.found_hosts.is_empty() and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_check(not Game.found_hosts.is_empty(), "the game shows up by itself (%.1f s, %s)" % [t, Game.found_hosts.keys()])
	Game.join("127.0.0.1")
	while Game.phase != "lobby":
		await get_tree().process_frame
	Game.add_player("join_dev")
	while Game.my_slots().is_empty():
		await get_tree().process_frame
	Game.rename(Game.my_slots()[0].id, "Davide")
	while Game.phase != "craft":
		await get_tree().process_frame
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[1].merged({"look": {"hat": 6, "skin": 99}}), true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var v: PlayerView = Game.match_node.views[0]
	v.set_physics_process(false)
	var me := v.fighter
	var start := me.global_position
	var p := PackedByteArray()
	p.resize(Dev.COUNT)
	var speeds := []
	var alight := false
	var pass_on := func(): Game.send_input.rpc_id(1, me.id, Vector2(0, -1), me.rotation.y, 0.0, 0, p)
	get_tree().physics_frame.connect(pass_on)
	var until := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until:
		var was := me.shown_position()
		await get_tree().process_frame
		var speed := me.shown_position().distance_to(was) / maxf(get_process_delta_time(), 0.001)
		alight = alight or me.burning > 0.0
		if me.shown_speed > 4.5:
			speeds.append(speed)
	get_tree().physics_frame.disconnect(pass_on)
	speeds.sort()
	if speeds.size() > 20:
		print("  note  running speed as the client sees it: %.1f to %.1f m/s (%d pictures)" % [speeds[speeds.size() / 10], speeds[speeds.size() * 9 / 10], speeds.size()])
	print("  note  arena ", Game.arena_seed, " ", Game.look, " ", hash(_stamp(Game.match_node.arena)))
	_check(me.global_position.distance_to(start) > 1.0, "client sees their fighter move")
	_check(alight and Game.match_node.arena.props.filter(func(p): return p.gone).size() >= 1, "client sees flames and an exploding barrel")
	_check(Game.twist == _args.get("twist", ""), "both play the same twist (%s)" % Game.twist)
	if Game.look == "garden":
		var arena: Arena = Game.match_node.arena
		_check(arena.decks.any(func(d): return d.down) and arena.lanterns.any(func(l): return l.down) and arena.blocks.any(func(b): return b.has("cracked")), "client sees what the earthquake did")
	while Game.phase == "fight":
		await get_tree().process_frame
	_check(Game.phase == "craft" and Game.slots[1].wins == 1, "client sees the round result")
	_check(Glory.now() == 99999 + 30, "and earns glory on their own computer (+%d)" % (Glory.now() - 99999))


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(_args.dir).path_join(file + ".png"))


func _shots() -> void:
	await _wait(0.5)
	await _shot("1_menu")
	var main := get_tree().root.get_node("Main")
	main._settings_page()
	await _wait(0.2)
	await _shot("1_settings")
	main._back_to_menu()
	Game.start_local()
	Game._req_add("kbm", Gear.PRESETS[0])
	Game._req_add("keys", Gear.PRESETS[1])
	await _wait(0.3)
	Game.choose_look("christmas")
	Game.add_bot()
	await _wait(0.2)
	await _shot("2_lobby")
	Game.begin()
	await _wait(0.8)
	await _shot("3_craft")
	for s in Game.slots.duplicate():
		Game._req_loadout(s.id, s.loadout, true)
	await _wait(1.5)
	await _shot("4_start")
	var m: Match = Game.match_node
	for f in m.fighters.values():
		m.bots.append(Bot.new(f))
	for v in m.views:
		v.set_physics_process(false)
	for i in 8:
		for k in 80:
			await get_tree().physics_frame
			for v in m.views:
				v.yaw = v.fighter.in_yaw
		await _shot("5_fight_%d" % i)
	main._show_pause()
	await _wait(0.2)
	await _shot("6_pause")
	_button("Settings").pressed.emit()
	await _wait(0.2)
	await _shot("7_pause_settings")


func _key(code: Key, down: bool, right := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	if right:
		e.location = KEY_LOCATION_RIGHT
	Input.parse_input_event(e)


func _tap(code: Key, right := false) -> void:
	_key(code, true, right)
	await _steps(4)
	_key(code, false, right)
	await _steps(4)


func _click(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = Vector2(400, 400)
	Input.parse_input_event(e)


func _button(starts: String) -> Button:
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.text.begins_with(starts) and not b.is_queued_for_deletion():
			return b
	return null


func _keys() -> void:
	_button("Settings").pressed.emit()
	await _steps(3)
	var rows := get_tree().root.find_children("*", "Strip", true, false)
	_check(rows.size() == 5 and rows[0].at == 3 and rows[1].at == 1 and rows[4].at == 1, "settings show the current choices")
	rows[0].step(-1)
	rows[1].step(1)
	rows[4].step(-1)
	_check(Game.sound == 2 and Game.mouse == 2 and not Game.blood, "choosing changes them")
	Game.sound = 3
	Game.mouse = 1
	Game.blood = true
	Game.load_settings()
	_check(Game.sound == 2 and Game.mouse == 2 and not Game.blood, "settings are remembered")
	Game.sound = 3
	Game.mouse = 1
	Game.set_blood(true)
	_button("Back").pressed.emit()
	await _steps(3)
	_check(_button("Play here") != null, "Back returns to the menu")
	Game.start_local()
	await _steps(5)
	await _tap(KEY_SPACE)
	await _tap(KEY_N)
	_check(Game.slots.size() == 2, "Space and N join the lobby")
	var edit: LineEdit = get_tree().root.find_children("*", "LineEdit", true, false)[0]
	edit.grab_focus()
	for c in "a n":
		var e := InputEventKey.new()
		e.keycode = OS.find_keycode_from_string("Space" if c == " " else c.to_upper())
		e.physical_keycode = e.keycode
		e.unicode = c.unicode_at(0)
		e.pressed = true
		Input.parse_input_event(e)
		await _steps(2)
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		await _steps(2)
	var chosen := Game.fixed_seed
	_check(edit.text == "a n" and Game.slots.size() == 2 and chosen > 0, "typing an arena name does not join or leave")
	await _tap(KEY_ENTER)
	_check(Game.phase == "lobby" and not edit.has_focus(), "Enter finishes typing")
	Game.choose_arena("0")
	await _tap(KEY_ENTER)
	_check(Game.phase == "craft", "Enter starts crafting")
	if Game.phase != "craft":
		return
	for p in get_tree().root.find_children("*", "CraftPanel", true, false):
		p.loadout = Gear.PRESETS[0].merged({"look": Wardrobe.random()})
	var panel: CraftPanel = get_tree().root.find_children("*", "CraftPanel", true, false)[1]
	var before: int = panel.loadout.handle
	await _tap(KEY_RIGHT)
	_check(panel.loadout.handle != before, "arrow keys change a part")
	await _tap(KEY_LEFT)
	await _tap(KEY_SPACE)
	await _tap(KEY_N)
	_check(Game.phase == "fight", "both ready starts the fight")
	if Game.phase != "fight":
		return
	var m: Match = Game.match_node
	m.clock = 10.0
	var a: Fighter = m.fighters.values()[0]
	var b: Fighter = m.fighters.values()[1]
	var from := a.global_position
	_key(KEY_W, true)
	await _steps(30)
	_key(KEY_W, false)
	_check(a.global_position.distance_to(from) > 1.0, "W moves player 1")
	from = b.global_position
	_key(KEY_UP, true)
	await _steps(30)
	_key(KEY_UP, false)
	_check(b.global_position.distance_to(from) > 1.0, "Up moves player 2")
	_put(a, Vector3(-16, 0.05, 1.2), 0)
	_put(b, Vector3(-16, 0.05, -0.6), 180)
	m.views[0].yaw = 0.0
	m.views[1].yaw = PI
	await _steps(20)
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "mouse is captured")
	_click(MOUSE_BUTTON_LEFT, true)
	await _steps(16)
	await _shot("6_slash")
	_click(MOUSE_BUTTON_LEFT, false)
	await _steps(50)
	_check(b.hp < 100.0, "left click hits player 2")
	_key(KEY_PERIOD, true)
	await _steps(18)
	await _shot("7_heavy")
	await _steps(6)
	await _shot("8_heavy_end")
	_key(KEY_PERIOD, false)
	await _steps(60)
	_check(a.hp < 100.0, ". (heavy) hits player 1 (distance %.2f, reach %.2f, facing %.0f, aim %.0f)" % [a.global_position.distance_to(b.global_position), b.st.reach + 0.45, rad_to_deg(b.rotation.y), rad_to_deg(b.in_yaw)])
	for i in 4: # one flick of the wheel
		_click(MOUSE_BUTTON_WHEEL_DOWN, true)
		_click(MOUSE_BUTTON_WHEEL_DOWN, false)
		await _steps(2)
	_check(a.aiming, "a flick of the mouse wheel takes the side weapon")
	await _steps(25)
	_click(MOUSE_BUTTON_WHEEL_UP, true)
	_click(MOUSE_BUTTON_WHEEL_UP, false)
	await _steps(4)
	_check(not a.aiming, "and the next one puts it away")
	await _tap(KEY_R)
	_check(not a.aiming, "R does nothing any more")
	_click(MOUSE_BUTTON_RIGHT, true)
	await _steps(12)
	_check(a.state == Fighter.BLOCK, "right click blocks")
	_click(MOUSE_BUTTON_RIGHT, false)
	await _steps(10)
	_key(KEY_SHIFT, true, true)
	await _steps(5)
	_check(b.state == Fighter.DODGE and a.state != Fighter.DODGE, "right Shift dodges player 2 only")
	_key(KEY_SHIFT, false, true)
	await _steps(40)
	_key(KEY_SHIFT, true)
	await _steps(5)
	_check(a.state == Fighter.DODGE and b.state != Fighter.DODGE, "left Shift dodges player 1 only")
	_key(KEY_SHIFT, false)
	if _args.has("mousebridge"): # pretend to be the iPad app
		var pad := PacketPeerUDP.new()
		pad.set_dest_address("127.0.0.1", TabletMouse.GAME_PORT)
		_put(a, Vector3(-16, 0.05, 5), 0)
		m.views[0]._lock = null
		var yaw: float = m.views[0].yaw
		pad.put_packet("100.0,0.0,0".to_utf8_buffer())
		await _steps(8)
		_check(absf(m.views[0].yaw - yaw + 0.3) < 0.05, "iPad mouse turns the camera")
		pad.put_packet("0.0,0.0,1".to_utf8_buffer())
		await _steps(8)
		_check(a.state == Fighter.ATTACK, "iPad left click attacks")
		pad.put_packet("0.0,0.0,0".to_utf8_buffer())
		await _steps(60)
		pad.put_packet("0.0,0.0,2".to_utf8_buffer())
		await _steps(8)
		_check(a.state == Fighter.BLOCK, "iPad right click blocks")
		pad.put_packet("0.0,0.0,0".to_utf8_buffer())
		await _steps(8)
		_check(a.state == Fighter.IDLE, "releasing it stops blocking")
		pad.put_packet("0.0,0.0,0,1.0".to_utf8_buffer())
		await _steps(8)
		_check(a.aiming, "iPad mouse wheel takes the side weapon")
		a.equip(false)
	# camera must stay out of walls, whichever way it looks beside one
	var v: PlayerView = m.views[0]
	var inside := 0
	for spot in [Vector3(-11.15, 0.05, 0), Vector3(-9.85, 0.05, 1), Vector3(-20.5, 0.05, 3), Vector3(-3.0, 0.05, 2.9)]:
		_put(a, spot, 0)
		v._pos = spot
		for i in 24:
			v.yaw = i * TAU / 24.0
			await _steps(3)
			var q := PhysicsPointQueryParameters3D.new()
			q.position = v._cam.global_position
			q.collision_mask = Fighter.WORLD
			if a.get_world_3d().direct_space_state.intersect_point(q, 1):
				inside += 1
	_check(inside == 0, "camera stays out of walls (%d of 96 views inside)" % inside)
	for w in [[a, KEY_W, KEY_C, "W", "C"], [b, KEY_UP, KEY_K, "Up", "K"]]:
		_put(a, Vector3(-16, 0.05, 5), 0)
		_put(b, Vector3(16, 0.05, 5), 0)
		await _steps(30)
		_key(w[1], true)
		await _steps(5)
		_key(w[1], false)
		await _steps(5)
		_key(w[1], true)
		await _steps(8)
		_check(w[0].sprinting, "double-tap %s sprints" % w[3])
		_key(w[1], false)
		await _steps(8)
		_check(not w[0].sprinting, "letting go stops it")
		_key(w[2], true)
		await _steps(8)
		_check(w[0].sneaking, "%s sneaks" % w[4])
		_key(w[2], false)
		await _steps(8)
	await _tap(KEY_ESCAPE)
	_check(get_tree().paused, "Esc pauses")
	_button("Settings").pressed.emit()
	await _steps(3)
	_button("Back").pressed.emit()
	await _steps(3)
	_check(get_tree().paused and _button("Keep fighting") != null, "settings from the pause menu and back")
	await _tap(KEY_ESCAPE)
	_check(not get_tree().paused, "Esc resumes")


func _stamp(a: Arena) -> Array:
	var out := [a.props.size(), a.blocks.size()]
	for n in a.get_children():
		if n is StaticBody3D: # crates settle a little, so they are counted instead
			out.append(n.transform)
	return out


func _arenas() -> void:
	var first := int(_args.get("first", "1"))
	var kinds := {}
	for number in range(first, first + int(_args.get("n", "20"))):
		Game.fixed_seed = number
		Game.fixed_look = _args.get("weather", Looks.ALL[number % Looks.ALL.size()])
		var fs := await _start(Gear.PRESETS[0], Gear.PRESETS[1])
		var m: Match = Game.match_node
		for v in m.views:
			v.dev = ""
		m._next_quake = INF # this takes long enough for one
		var stamp := _stamp(m.arena)
		var twin := Arena.new()
		twin.big = Game.big
		twin.seed_no = number
		twin.look = Game.look
		twin.position.y = -200
		add_child(twin)
		var twin_stamp := _stamp(twin)
		var same := twin_stamp == stamp and twin.spawns == m.arena.spawns
		twin.free()
		# crates must rest where they were put
		var homes := m.arena.props.map(func(p): return p.global_position)
		await _steps(150)
		var moved := 0
		for i in homes.size():
			if homes[i].distance_to(m.arena.props[i].global_position) > 0.35:
				moved += 1
		# walk everywhere: flood the ground from the first spawn
		var q := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.8
		q.shape = cap
		q.collision_mask = Fighter.WORLD
		var free_cells := {}
		var far := int(m.arena.half * 2) - 3
		for x in range(-far, far + 1):
			for z in range(-far, far + 1):
				q.transform.origin = Vector3(x * 0.5, 0.95, z * 0.5)
				if m.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
					free_cells[Vector2i(x, z)] = true
		var start := Vector2i(roundi(m.arena.spawns[0].x * 2), roundi(m.arena.spawns[0].z * 2))
		var seen := {start: true}
		var todo := [start]
		while todo:
			var c: Vector2i = todo.pop_back()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if free_cells.has(c + d) and not seen.has(c + d):
					seen[c + d] = true
					todo.append(c + d)
		var reach := 100.0 * seen.size() / free_cells.size()
		var ok: bool = m.arena.spawns.all(func(p): return seen.has(Vector2i(roundi(p.x * 2), roundi(p.z * 2))))
		var healthy: bool = fs.all(func(f): return f.hp == 100)
		# bring every platform down on somebody
		var bad := 0
		for i in m.arena.blocks.size():
			var block: Dictionary = m.arena.blocks[i]
			if not block.has("deck") or m.arena.decks[block.deck].down:
				continue
			var n: Node3D = m.arena.decks[block.deck].node
			var loads: Array = m.arena.props.filter(func(p): return m.arena.on_deck(block.deck, p.global_position))
			_put(fs[0], Vector3(m.arena.spawns[0].x, 0.05, m.arena.spawns[0].z), 0)
			_put(fs[1], (n.transform * Vector3(1.0, 0, 0)) * Vector3(1, 0, 1) + Vector3.UP * 0.05, 0)
			fs[0].hp = 100
			fs[1].hp = 100
			m._damage_block(i, 99.0, fs[0].id)
			await _steps(100)
			if fs[1].hp > 85 or fs[1].hp <= 0 or loads.any(func(p): return p.global_position.y > 2.2):
				print("  note  platform %d at %s: hp %.0f, crates at %s" % [block.deck, n.position, fs[1].hp, loads.map(func(p):
					var under: Dictionary = fs[0]._ray(p.global_position + Vector3.DOWN * 0.6, p.global_position + Vector3.DOWN * 4.0, 7)
					return [p.global_position.snapped(Vector3.ONE * 0.1), under.get("position"), under.collider.get_child(0).get_class() if under else ""])])
				bad += 1
			if fs[1].hp <= 0:
				break
		_check(bad == 0, "   all platforms fall on whoever is below")
		kinds["%d/%d/%d" % [m.arena.blocks.size(), m.arena.decks.size(), m.arena.props.size()]] = true
		_check(same and ok and healthy and moved == 0 and reach > 97.0,
			"arena %d (%s): %d breakable, %d platforms, %d crates (%d moved), %.1f%% of the ground reachable%s" % [number, Game.look, m.arena.blocks.size(), m.arena.decks.size(), m.arena.props.size(), moved, reach, "" if same else ", NOT REPEATABLE"])
		Game.leave()
		await _steps(3)
	print("  note  %d different mixes" % kinds.size())


## Every weather, seen from above and from where a player stands.
func _weather() -> void:
	var seen := {}
	for i in 200:
		seen[Looks.random()] = true
	_check(seen.size() == Looks.ALL.size() - 1 and not seen.has("christmas"), "random weather uses all but Christmas")
	var l := ""
	for i in Looks.ALL.size() + 1:
		l = Looks.next(l)
	_check(l == "", "the weather button goes through all of them")
	for look in Looks.ALL:
		Game.fixed_look = look
		Game.fixed_seed = int(_args.get("seed", "11"))
		Game.start_local()
		Game._req_add("test1", Gear.PRESETS[0])
		for i in 3 if look == "christmas" else 1:
			Game.add_bot()
		Game.begin()
		Game._req_loadout(Game.slots[0].id, Gear.PRESETS[0], true)
		_check(Game.look == look and Game.slot_name(Game.slots[1]) == ("Santa" if look == "christmas" else Game.slots[1].nick), "%s: you fight %s" % [look, Game.slot_name(Game.slots[1])])
		var m: Match = Game.match_node
		m.clock = 10.0
		m.bots.clear()
		for v in m.views:
			v.dev = ""
			v._intro = 0.0
		var fs := m.fighters.values()
		await _steps(60)
		await _shot(look + "_view")
		m.views[0].set_process(false)
		var cam := Camera3D.new()
		m.views[0]._view.add_child(cam)
		cam.make_current()
		cam.look_at_from_position(Vector3(17, 9, 19), Vector3(0, 0.5, 0))
		await _steps(5)
		await _shot(look + "_high")
		if look == "christmas":
			for i in fs.size():
				_put(fs[i], m.arena.spawns[0] + Vector3(i * 1.4 - 2, 0, 0), 180)
			cam.look_at_from_position(m.arena.spawns[0] + Vector3(0, 1.5, 4.2), m.arena.spawns[0] + Vector3(0, 1.0, 0))
			await _steps(20)
			await _shot("christmas_santa")
		Game.leave()
		await _steps(3)


func _maps() -> void:
	for number in [0, 1, 2, 3, 4, 5, 6, 7]:
		Game.fixed_seed = number
		await _start(Gear.PRESETS[0], Gear.PRESETS[1])
		var m: Match = Game.match_node
		for v in m.views:
			v.dev = ""
			v.visible = v == m.views[0]
			v.set_process(false)
		(m.views[0].get_parent() as GridContainer).columns = 1
		var cam := Camera3D.new()
		m.views[0]._view.add_child(cam)
		cam.make_current()
		cam.look_at_from_position(Vector3(0, 33, 27), Vector3(0, 0, 3))
		await _steps(20)
		await _shot("map_%d" % number)
		Game.leave()
		await _steps(3)


func _davide() -> void:
	var sword: Dictionary = Gear.PRESETS[0]
	var fs := await _start(sword, sword)
	var m: Match = Game.match_node
	for v in m.views:
		v.dev = ""
	var a: Fighter = fs[0]
	var b: Fighter = fs[1]
	_put(b, Vector3(16, 0.05, 2), 0)
	var dist := []
	for held in [0, 1 << Dev.SPRINT, 1 << Dev.SNEAK, 1 << Dev.SPRINT | 1 << Dev.SNEAK]:
		_put(a, Vector3(-19, 0.05, 5), 0)
		await _steps(5)
		a.stamina = 60.0
		var z := a.global_position.z
		_press(a, -1, Vector2(0, -1), held)
		await _steps(60)
		dist.append([z - a.global_position.z, a.stamina])
	print("  note  [metres, stamina] after 1 s: run %s sprint %s sneak %s both %s" % dist)
	_check(dist[1][0] > dist[0][0] * 1.3 and dist[1][1] < 45, "sprinting is faster and costs stamina")
	_check(dist[2][0] < dist[0][0] * 0.6 and dist[2][1] > 60, "sneaking is slow and free")
	_check(absf(dist[3][0] - dist[2][0]) < 0.3 and dist[3][1] > 60, "no sprinting while sneaking")
	_put(a, Vector3(-19, 0.05, 5), 0)
	a.stamina = 5.0
	_press(a, -1, Vector2(0, -1), 1 << Dev.SPRINT)
	await _steps(90)
	_check(not a.sprinting, "out of breath: the sprint ends by itself")
	_put(a, Vector3(-16, 0.05, 2), 0)
	_press(a, -1, Vector2.ZERO, 1 << Dev.SNEAK)
	await _steps(5)
	_check(a.sneaking and a._shape.shape.height < 1.5, "sneaking makes you small")
	_press(a, Dev.DODGE, Vector2(0, -1), 1 << Dev.SNEAK)
	var dodged := false
	for i in 30:
		await get_tree().physics_frame
		dodged = dodged or a.state == Fighter.DODGE
	_check(not dodged and a.stamina == 100.0, "no dodging while sneaking")
	_press(a, Dev.LIGHT, Vector2.ZERO, 1 << Dev.SNEAK)
	await _steps(20)
	_press(a, Dev.DODGE, Vector2(0, -1), 1 << Dev.SNEAK)
	for i in 40:
		await get_tree().physics_frame
		dodged = dodged or a.state == Fighter.DODGE
	_check(not dodged, "nor after an attack")
	_press(a, -1)
	await _steps(5)
	_check(not a.sneaking and a._shape.shape.height > 1.7, "letting go stands up")
	_press(a, Dev.DODGE, Vector2(0, -1))
	await _steps(4)
	_check(a.state == Fighter.DODGE, "then dodging works again")

	# double tap, as a player's screen sees it
	var v := PlayerView.new()
	var got := []
	for taps in [[1, 30], [1, 6, 8, 30], [1, 6, 40, 30]]: # forward, pause, forward
		v._sprint = false
		v._forward = false
		v._last_tap = -9.0
		for i in taps.size():
			for k in taps[i]:
				v._time += 1.0 / 60.0
				v._watch_double_tap(Vector2(0, -1 if i % 2 else 0))
		got.append(v._sprint)
	v.free()
	_check(not got[0] and not got[2], "holding or tapping slowly does not sprint")
	_check(got[1], "double tap sprints")

	# blood
	a.hp = 100
	b.hp = 100
	_put(a, Vector3(-16, 0.05, 2), 0)
	_put(b, Vector3(-16, 0.05, 0.4), 180)
	await _steps(20)
	_press(a, Dev.LIGHT)
	await _steps(50)
	_check(b.hp < 100 and m.arena._stains.size() > 0, "a hit leaves %d blood stains" % m.arena._stains.size())
	Game.set_blood(false)
	_check(m.arena._stains.is_empty(), "switching blood off cleans up")
	b.hp = 100
	_put(a, Vector3(-16, 0.05, 2), 0)
	_put(b, Vector3(-16, 0.05, 0.4), 180)
	await _steps(5)
	_press(a, Dev.LIGHT)
	await _steps(50)
	_check(b.hp < 100 and m.arena._stains.is_empty(), "no blood when it is off")
	Game.blood = true
	Game.load_settings()
	_check(not Game.blood, "the setting is remembered")
	Game.set_blood(true)

	# poles
	for i in m.arena.blocks.size():
		var block: Dictionary = m.arena.blocks[i]
		if not block.has("deck") or m.arena.decks[block.deck].down:
			continue
		var deck: Dictionary = m.arena.decks[block.deck]
		var home: Vector3 = deck.node.position
		var pole: Vector3 = block.node.position
		var crates: Array = m.arena.props.filter(func(p): return m.arena.on_deck(block.deck, p.global_position))
		a.hp = 100
		b.hp = 100
		var out := Vector3(0, 0, -signf(pole.z)) if deck.size.x > 3.7 else (pole - home).slide(Vector3.UP).normalized()
		_put(a, (pole + out * 1.1) * Vector3(1, 0, 1) + Vector3.UP * 0.05, rad_to_deg(atan2(out.x, out.z)))
		# as if chased underneath: right below the first crate
		var under: Vector3 = crates[0].global_position if crates else home
		under.y = 0.05
		if under.distance_to(Vector3(pole.x, 0.05, pole.z)) < 0.9:
			under.z += signf(pole.z) * 0.9
		_put(b, under, 0)
		await _steps(10)
		var swings := 0
		while deck.down == false and swings < 8:
			swings += 1
			a.stamina = 100
			b.hp = 100 # the swings may reach them too, it is the platform that counts
			_press(a, Dev.HEAVY)
			await _steps(75)
		await _steps(75)
		var fallen := crates.filter(func(p): return p.global_position.y < 2.0).size()
		_check(deck.down and deck.node.collision_layer == 0 and fallen == crates.size() and crates.size() > 0 and b.hp < 85 and a.hp > 60,
			"platform at (%.0f, %.0f): %d sword swings, %d of %d crates fell, below -%.0f hp, attacker -%.0f hp" % [home.x, home.z, swings, fallen, crates.size(), 100 - b.hp, 100 - a.hp])
		if a.state == Fighter.DEAD or b.state == Fighter.DEAD:
			_check(false, "nobody should die from a single platform at full health")
			return


func _looks() -> void:
	var fs := await _start(Gear.PRESETS[0], Gear.PRESETS[1])
	var m: Match = Game.match_node
	for v in m.views:
		v.dev = ""
		v.visible = v == m.views[0]
	m.views[0].set_process(false)
	var cam := Camera3D.new()
	m.views[0]._view.add_child(cam)
	cam.make_current()
	var a: Fighter = fs[0]
	var b: Fighter = fs[1]
	_put(a, Vector3(-16, 0.05, 2), 0)
	_put(b, Vector3(-16, 0.05, 0), 180)
	_press(a, -1, Vector2(0.1, 0), 1 << Dev.SNEAK)
	cam.look_at_from_position(Vector3(-12.5, 1.6, 1), Vector3(-16, 0.8, 1))
	await _steps(30)
	await _shot("sneak")
	_press(a, -1, Vector2(0, 1), 1 << Dev.SPRINT)
	await _steps(14)
	await _shot("sprint")
	_put(a, Vector3(-16, 0.05, 1.6), 0)
	_put(b, Vector3(-16, 0.05, 0), 180)
	await _steps(5)
	for i in 3:
		b.hp = 100 if i < 2 else 5
		_press(a, Dev.LIGHT)
		for k in 45:
			await get_tree().physics_frame
			if b.hp < 100 and b.hp != 5 and b.state == Fighter.STUN and b.state_t < 0.02 and i == 0:
				await _steps(5)
				await _shot("blood_hit")
	await _steps(120)
	await _shot("blood_after")
	b.state = Fighter.IDLE
	b.hp = 100
	m.over = false
	_put(a, Vector3(-16, 0.05, 1.6), 0)
	_put(b, Vector3(-16, 0.05, 0), 180)
	cam.look_at_from_position(Vector3(-12.6, 1.5, 0.6), Vector3(-16, 1.0, 0.6))
	await _steps(40)
	_press(a, Dev.HEAVY)
	while b.hp == 100:
		await get_tree().physics_frame
	for k in 6:
		await _shot("hit_%d" % k)
		await _steps(4)
	var s := m.arena.decks.filter(func(d): return d.size.x < 3.7)[0] as Dictionary
	var at: Vector3 = s.node.position
	b.state = Fighter.IDLE
	b.hp = 100
	_put(b, Vector3(at.x, 0.05, at.z), 0)
	cam.look_at_from_position(at + Vector3(6, 1.5, 7), at + Vector3.DOWN * 0.8)
	await _steps(20)
	await _shot("platform_1")
	for i in m.arena.blocks.size():
		if m.arena.blocks[i].has("deck") and m.arena.decks[m.arena.blocks[i].deck] == s:
			m._damage_block(i, 99.0, a.id)
			break
	for k in 4:
		await _steps(14)
		await _shot("platform_%d" % (k + 2))
	cam.look_at_from_position(Vector3(0, 3.5, 6), Vector3(0, 1.5, 18))
	await _steps(5)
	await _shot("balcony")


## How even the movement on screen is, at whatever rate this screen draws.
func _smooth() -> void:
	var fs := await _start(Gear.PRESETS[0], Gear.PRESETS[1])
	for v in Game.match_node.views:
		v.dev = ""
	var f: Fighter = fs[0]
	_put(f, Vector3(-19, 0.05, 5), 0)
	_press(f, -1, Vector2(0, -1))
	await _steps(40)
	var drawn := []
	var raw := []
	var last := f.shown_position()
	var last_raw := f.global_position
	var begun := Time.get_ticks_usec()
	for i in 100:
		await get_tree().process_frame
		var now := f.shown_position()
		drawn.append(now.distance_to(last))
		raw.append(f.global_position.distance_to(last_raw))
		last = now
		last_raw = f.global_position
	print("  note  %.0f pictures a second" % (100.0e6 / (Time.get_ticks_usec() - begun)))
	var still := func(l): return l.filter(func(x): return x < 0.005).size()
	_check(still.call(drawn) < 5, "pictures without movement while running: %d of 100 (before: %d)" % [still.call(drawn), still.call(raw)])


func _moves() -> void:
	var fs := await _start(Gear.PRESETS[5] if _args.has("katana") else {"handle": 0, "head": 0, "material": 3, "extra": 0, "offhand": 1, "armor": 2, "ranged": 0},
		{"handle": 1, "head": 4, "material": 2, "extra": 2, "offhand": 0, "armor": 1, "ranged": 0})
	var m: Match = Game.match_node
	for v in m.views:
		v.dev = ""
		v.visible = v == m.views[0]
	var cam := Camera3D.new()
	m.views[0]._view.add_child(cam)
	cam.fov = 50
	cam.make_current()
	m.views[0].set_process(false)
	var sheet := Image.create(6 * 300, 5 * 260, false, Image.FORMAT_RGBA8)
	var rows := [[0, Vector2(-1, 0), 0], [0, Vector2(0, -1), 0], [0, Vector2(0, 1), 0], [1, Vector2(-1, 0), 0], [1, Vector2(0, -1), 1]]
	for r in rows.size():
		var f: Fighter = fs[rows[r][0]]
		_put(fs[1 - rows[r][0]], Vector3(16, 0.05, 10), 0)
		_put(f, Vector3(-16, 0.05, 2.4), 0)
		await _steps(40)
		_press(f, Dev.HEAVY if rows[r][2] else Dev.LIGHT, rows[r][1])
		await _steps(2)
		f.in_move = Vector2.ZERO
		var k := Fighter.heavy_time(f.st, rows[r][2] == 1)
		var gap: int = maxi(2, int((f.st.windup + f.st.active + f.st.recover * 0.6) * k * 60 / 6))
		for c in 6:
			await _steps(gap)
			var at := f.global_position + Vector3.UP * 1.2
			cam.look_at_from_position(at + Vector3(-2.9, 0.9, -3.4), at)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = m.views[0]._view.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var w := img.get_width()
			var h := img.get_height()
			img = img.get_region(Rect2i(int(w * 0.5 - minf(w, h) * 0.5), int(h * 0.5 - minf(w, h) * 0.43), int(minf(w, h)), int(minf(w, h) * 0.87)))
			img.resize(300, 260)
			sheet.blit_rect(img, Rect2i(0, 0, 300, 260), Vector2i(c * 300, r * 260))
	sheet.save_png(String(_args.dir).path_join("moves.png"))


func _plunge() -> void:
	var names := ["sword", "hammer", "lance", "chain", "katana"]
	var gears := [Gear.PRESETS[0], Gear.PRESETS[1], Gear.PRESETS[3],
		{"handle": 1, "head": 4, "material": 2, "extra": 2, "offhand": 0, "armor": 1, "ranged": 0}, Gear.PRESETS[5]]
	var sheet := Image.create(7 * 240, 5 * 260, false, Image.FORMAT_RGBA8)
	for g in gears.size():
		Game.leave()
		await _steps(2)
		var fs := await _start(gears[g], Gear.PRESETS[2])
		var m: Match = Game.match_node
		for v in m.views:
			v.dev = ""
			v.visible = v == m.views[0]
		var a: Fighter = fs[0]
		var b: Fighter = fs[1]
		# a jump at somebody, then a drop from a walkway's height
		for c in [[Vector3(-16, 0.05, 1.9), "jumping at them"], [Vector3(-16, 4.0, 1.2), "dropping on them"], [Vector3(-16, 4.0, 6.0), "nobody below"]]:
			_put(b, Vector3(-16, 0.05, 0), 180)
			_put(a, c[0], 0)
			b.hp = 100
			b._streak = 0
			var drop: bool = c[0].y > 1.0
			if not drop:
				await _steps(5)
				_press(a, Dev.JUMP, Vector2(0, -1))
			await _steps(4)
			_press(a, Dev.LIGHT, Vector2(0, -1) if c[0].z < 3.0 else Vector2.ZERO)
			await _steps(2)
			var kind := a.dir
			var high := -1.0
			for i in 80:
				await _steps(1)
				if b.hp < 100 and high < 0.0:
					high = a.global_position.y
			if c[0].z > 3.0:
				_check(kind == Fighter.PLUNGE and b.hp == 100.0 and a.state == Fighter.IDLE, "%s: %s, ends on the ground" % [names[g], c[1]])
			else:
				_check(kind == Fighter.PLUNGE and b.hp < 100, "%s: %s takes %.0f, from %.1f m up" % [names[g], c[1], 100 - b.hp, high])
		_put(a, Vector3(-16, 0.05, 1.5), 0)
		await _steps(5)
		_press(a, Dev.LIGHT)
		await _steps(3)
		_check(a.dir != Fighter.PLUNGE, "%s: on the ground everything is as before" % names[g])
		if not _args.has("dir"):
			continue
		var cam := Camera3D.new()
		m.views[0]._view.add_child(cam)
		cam.fov = 50
		cam.make_current()
		m.views[0].set_process(false)
		await _steps(50)
		_put(b, Vector3(-16, 0.05, 0), 180)
		_put(a, Vector3(-16, 3.2, 1.2), 0)
		await _steps(3)
		_press(a, Dev.LIGHT, Vector2(0, -1))
		for c in 7:
			await _steps(5)
			var at := Vector3(-16, 1.7, 0.4)
			cam.look_at_from_position(at + Vector3(-5.2, 0.5, -0.5), at)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = m.views[0]._view.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var h := img.get_height()
			img = img.get_region(Rect2i(int(img.get_width() * 0.5 - h * 0.46), 0, int(h * 0.92), h))
			img.resize(240, 260)
			sheet.blit_rect(img, Rect2i(0, 0, 240, 260), Vector2i(c * 240, g * 260))
	if _args.has("dir"):
		sheet.save_png(String(_args.dir).path_join("plunge.png"))


## Keep attacking someone: they must not be stuck. "combo" mode.
func _combo() -> void:
	var sword: Dictionary = Gear.PRESETS[0]
	for how in ["standing still", "dodging", "running away", "hitting back"]:
		var victim_dodges: bool = how == "dodging"
		Game.leave()
		await _steps(3)
		var fs := await _start(sword, sword)
		for v in get_tree().root.find_children("*", "PlayerView", true, false):
			v.dev = ""
		var a: Fighter = fs[0]
		var b: Fighter = fs[1]
		_put(a, Vector3(-16, 0.05, 1.6), 0)
		_put(b, Vector3(-16, 0.05, 0.0), 180)
		await _steps(10)
		var hits := 0
		var hp := b.hp
		var stuck := 0.0 # longest time in a row without control
		var run := 0.0
		var escaped := false
		var stunned := 0
		for i in 240: # 4 seconds of attacking, walking after them
			a.stamina = 100.0
			var to := b.global_position - a.global_position
			a.in_yaw = atan2(-to.x, -to.z)
			if i % 6 == 0:
				_press(a, Dev.LIGHT, Vector2(0, -1))
			else:
				_press(a, -1, Vector2(0, -1))
			if victim_dodges and b.state == Fighter.STUN:
				_press(b, Dev.DODGE, Vector2(0, 1))
			elif how == "hitting back":
				b.in_yaw = atan2(to.x, to.z)
				b.stamina = 100.0
				_press(b, Dev.LIGHT if i % 6 == 3 else -1)
			elif how == "running away":
				b.in_yaw = atan2(-to.x, -to.z) # facing away from the attacker
				_press(b, -1, Vector2(0, -1))
			if b.hp < hp - 0.5:
				hits += 1
			if b.hp < 50.0:
				b.hp = 100.0
			hp = b.hp
			run = run + 1.0 / 60.0 if b.state == Fighter.STUN else 0.0
			stuck = maxf(stuck, run)
			escaped = escaped or b.state == Fighter.DODGE
			stunned += int(b.state == Fighter.STUN)
			await _steps(1)
		var gap := a.global_position.distance_to(b.global_position)
		if how == "hitting back":
			print("  note  hitting back: landed %.0f damage" % (100.0 - a.hp))
			_check(a.hp < 75.0, "someone being chained can hit back (%.0f damage)" % (100.0 - a.hp))
		print("  note  %s: %d hits in 4 s, staggered %d%% of the time, longest %.2f s, distance at the end %.1f m" % [
			how, hits, stunned * 100 / 240, stuck, gap])
		if how == "dodging":
			_check(escaped and hits <= 2, "someone being chained can dodge away (%d hits)" % hits)
		elif how == "running away":
			_check(hits <= 4, "someone being chained can run away (%d hits in 4 s)" % hits)
		else:
			_check(stuck < 0.6, "nobody stays staggered for long (%.2f s)" % stuck)


func _pad_axis(axis: int, value: float, steps := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 7
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _steps(steps if steps else 3)


## Playing with a controller: aim while whirling, crouch and run with one press.
func _padplay() -> void:
	var fs := await _start({"handle": 1, "head": 4, "material": 2, "offhand": 0, "armor": 1, "ranged": 0, "extra": 2}, Gear.PRESETS[0])
	var m: Match = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	for v in m.views:
		v.dev = ""
	var view: PlayerView = m.views[0]
	view.dev = "pad7"
	var a: Fighter = fs[0]
	_put(a, Vector3(-16, 0.05, 8), 0)
	_put(fs[1], Vector3(16, 0.05, -8), 0)
	view.yaw = 0.0
	await _steps(20)
	await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _steps(20)
	var spot := a.lash_spot()
	var yaw := view.yaw
	await _pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.4)
	await _pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(a.whirling() and absf(view.yaw - yaw) > 0.3 and a.lash_spot().distance_to(spot) > 0.8, "whirl with RT and aim with the stick: the mark moved %.1f m" % a.lash_spot().distance_to(spot))
	await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(a.dir == Fighter.LASH, "letting go of RT strikes")
	await _steps(60)
	await _pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_check(a.state == Fighter.BLOCK, "LT blocks")
	await _pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _steps(20)
	await _pad_press(JOY_BUTTON_B)
	await _steps(20)
	_check(a.sneaking, "B once: down, and it stays")
	await _pad_press(JOY_BUTTON_B)
	await _steps(5)
	_check(not a.sneaking, "B again: up")
	await _pad_press(JOY_BUTTON_B)
	await _steps(10)
	a.stamina = 100.0
	var e := InputEventJoypadButton.new()
	e.device = 7
	e.button_index = JOY_BUTTON_X
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _steps(4)
	_check(a.state != Fighter.DODGE and not a.sneaking, "X in a crouch gets up first")
	var dodged := false
	for i in 15:
		await _steps(1)
		dodged = dodged or a.state == Fighter.DODGE
	_check(dodged, "and then dodges")
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _steps(60)
	a.stamina = 100.0
	_put(a, Vector3(-16, 0.05, 10), 0)
	view.yaw = 0.0
	await _pad_axis(JOY_AXIS_LEFT_Y, -0.55) # not far enough to count as a double push
	await _pad_press(JOY_BUTTON_LEFT_STICK)
	await _steps(12)
	_check(a.sprinting, "one press of the left stick runs")
	a.stamina = 0.5
	await _steps(10)
	_check(not a.sprinting, "until out of breath")
	a.stamina = 60.0
	await _steps(10)
	_check(not a.sprinting, "which needs a fresh press")
	await _pad_press(JOY_BUTTON_LEFT_STICK)
	await _steps(6)
	_check(a.sprinting, "running again")
	await _pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _steps(5)
	await _pad_axis(JOY_AXIS_LEFT_Y, -0.55)
	await _steps(5)
	_check(not a.sprinting, "stopping ends it")
	await _pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	_press(fs[1], -1)
	Game.leave()
	await _steps(3)
	fs = await _start({"handle": 1, "head": 0, "material": 2, "offhand": 0, "armor": 1, "ranged": 0, "extra": 0}, Gear.PRESETS[0])
	m = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	for v in m.views:
		v.dev = ""
	m.views[0].dev = "pad7"
	a = fs[0]
	_put(a, Vector3(-16, 0.05, 8), 0)
	_put(fs[1], Vector3(16, 0.05, -8), 0)
	await _steps(20)
	var full := await _pulls(a, 0.0, 1.0)
	var half := await _pulls(a, 0.5, 1.0)
	var light := await _pulls(a, 0.0, 0.35)
	_check(full[0] == 12 and half[0] == 12 and light[0] == 12, "every quick pull of RT counts: %d of 12, half let go %d, light %d" % [full[0], half[0], light[0]])
	_check(full[1] >= 4 and half[1] >= full[1] - 1 and light[1] >= full[1] - 1, "and blows follow each other: %d, half let go %d, light %d" % [full[1], half[1], light[1]])
	await _pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.5)
	await _steps(5)
	_check(a.state == Fighter.BLOCK, "a tired finger on LT keeps the guard up")
	await _pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_press(fs[1], -1)
	Game.leave()
	await _steps(3)


## Twelve pulls of RT, up and down between two depths: [presses seen, blows begun].
func _pulls(f: Fighter, low: float, high: float) -> Array:
	await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _steps(60)
	var seen := 0
	var blows := 0
	var was := false
	var t := 9.0
	for i in 12 * 16:
		f.stamina = 100.0
		var v := lerpf(low, high, 0.5 - 0.5 * cos(i * TAU / 16.0))
		await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0 if i == 0 else v, 1)
		var down := bool(f.in_held & (1 << Dev.LIGHT))
		seen += int(down and not was)
		was = down
		if f.state == Fighter.ATTACK:
			blows += int(f.state_t < t)
			t = f.state_t
		else:
			t = 9.0
	await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _steps(60)
	return [seen, blows]


func _pad_press(button: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 7
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _steps(3)


## Striking where the stick points, climbing limits, watching others and bloody bodies.
## With dir= it also takes pictures (needs a window).
func _feel() -> void:
	var sword: Dictionary = Gear.PRESETS[0]
	var hammer: Dictionary = Gear.PRESETS[1]
	var fs := await _start(sword, hammer)
	for v in get_tree().root.find_children("*", "PlayerView", true, false):
		v.dev = ""
	var a: Fighter = fs[0]
	var b: Fighter = fs[1]
	# [device, where the enemy stands, which way you face, stick, should it hit]; the camera looks to -Z
	for c in [
		["pad7", Vector3(0, 0, 1.6), 0, Vector2(0, 1), true, "enemy behind, stick back"],
		["pad7", Vector3(1.6, 0, 0), 0, Vector2(1, 0), true, "enemy on the right, stick right"],
		["pad7", Vector3(1.1, 0, 1.1), 0, Vector2(0.3, 0.9), true, "enemy behind to the right, stick roughly there"],
		["pad7", Vector3(0, 0, 1.6), 180, Vector2.ZERO, true, "facing the enemy, camera looks away, no stick"],
		["keys", Vector3(0, 0, 1.6), 0, Vector2(0, 1), true, "arrow keys: enemy behind, Down"],
		["kbm", Vector3(0, 0, 1.6), 0, Vector2(0, 1), true, "mouse: enemy behind, S"],
		["kbm", Vector3(0, 0, -1.6), 0, Vector2(1, 0), true, "mouse: enemy ahead, stepping right"],
		["kbm", Vector3(0, 0, 1.6), 0, Vector2.ZERO, false, "mouse: looking away, not moving"]]:
		a.info.dev = c[0]
		_put(a, Vector3(-16, 0.05, 0), c[2])
		a.in_yaw = 0.0
		_put(b, Vector3(-16, 0.05, 0) + c[1], 0)
		b.hp = 100
		b._streak = 0
		await _steps(3)
		_press(a, Dev.LIGHT, c[3])
		await _steps(30)
		_check((b.hp < 100) == c[4], "%s: %s" % ["hits" if c[4] else "misses", c[5]])
		await _steps(30)
	a.info.dev = "pad7"
	_put(b, Vector3(10, 0.05, 14), 0)
	_put(a, Vector3(-16, 0.05, 0), 0)
	await _steps(3)
	_press(a, Dev.LIGHT, Vector2(-1, 0))
	await _steps(12)
	_check(a.forward().dot(Vector3.LEFT) > 0.95, "nobody near: swings where the stick points")
	await _steps(60)
	a.info.dev = "test1"

	# climbing
	_put(a, Vector3(15.5, 0.05, -10), 180)
	await _steps(5)
	_press(a, Dev.JUMP, Vector2(0, -1))
	await _steps(35)
	_check(a.global_position.y > 1.8 and a.stamina < 80.0, "climbing costs stamina (%.0f left)" % a.stamina)
	await _steps(30)
	_put(a, Vector3(15.5, 0.05, -10), 180)
	await _steps(5)
	a.stamina = 1.0
	a._regen_wait = 5.0
	_press(a, Dev.JUMP, Vector2(0, -1))
	await _steps(30)
	_check(a.global_position.y < 1.0, "too tired to climb")
	for at in [Vector3(20.4, 4.2, 5), Vector3(5, 4.2, 20.4), Vector3(17.6, 6.2, 17.0)]:
		_put(a, at, rad_to_deg(atan2(-at.x, -at.z)) if at.x == at.z else (-90 if at.x > at.z else 180))
		var top := 0.0
		for i in 60:
			_press(a, Dev.JUMP if i % 10 == 0 else -1, Vector2(0, -1))
			await _steps(1)
			top = maxf(top, a.global_position.y)
		_check(top < 6.5 and maxf(absf(a.global_position.x), absf(a.global_position.z)) < 21.0, "no climbing the outer wall (highest %.1f m)" % top)
	_put(a, Vector3(19.5, 7.5, 5), -90)
	a.velocity = Vector3(15, 0, 0)
	await _steps(60)
	_check(a.global_position.x < 21.0, "nor being thrown over it (x=%.1f)" % a.global_position.x)

	# blood on the body
	a.hp = a.max_hp
	b.hp = b.max_hp * 0.4
	await _wait(0.1)
	_check(b.rig._blood > 0.5 and a.rig._blood == 0.0 and b.rig._meshes.all(func(m): return m.has_meta("cloth") or m.material_overlay != null), "the wounded are bloody, the unhurt are not")
	Game.blood = false
	await _wait(0.1)
	_check(b.rig._blood == 0.0, "no blood on bodies when it is off")
	Game.blood = true

	# watching the others
	Game.leave()
	await _steps(3)
	Game.start_local()
	Game._req_add("pad7", sword)
	Game._req_add("test2", hammer)
	Game._req_add("test3", Gear.PRESETS[5])
	Game.begin()
	for s in Game.slots.duplicate():
		Game._req_loadout(s.id, s.loadout, true)
	Game.match_node.clock = 10.0
	await _steps(3)
	fs = Game.match_node.fighters.values()
	var view: PlayerView = Game.match_node.views[0]
	for v in Game.match_node.views:
		if v != view:
			v.dev = ""
	fs[1].hp = 55
	fs[2].hp = 25
	_put(fs[1], Vector3(-16, 0.05, 1.7), 0)
	_put(fs[2], Vector3(-16, 0.05, 0), 160)
	fs[0].die()
	await _steps(60)
	_check(view.subject == fs[0], "first you see yourself fall")
	await _steps(90)
	_check(view.subject == fs[1] and view._cam.global_position.distance_to(fs[1].global_position) < 6.0, "then you watch another player")
	if _args.has("dir"):
		await _shot("watch")
		var cam := Camera3D.new()
		Game.match_node.add_child(cam)
		cam.look_at_from_position(Vector3(-13.6, 1.5, 0.8), Vector3(-16, 1.0, 0.8))
		view._view.world_3d = get_viewport().world_3d
		var was := view._cam
		view.set_process(false)
		was.global_transform = cam.global_transform
		await _wait(0.2)
		await _shot("bodies")
		view.set_process(true)
	await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_check(view.subject == fs[2], "attack shows the next player")
	fs[2].die()
	await _steps(130)
	_check(Game.match_node.over and view.subject == fs[2], "the round ends as before")


## Pictures of whole movements, frame by frame: "body dir=..." (needs a window).
func _body() -> void:
	var fs := await _start({"handle": 0, "head": 0, "material": 3, "extra": 0, "offhand": 1, "armor": 2, "ranged": 0}, Gear.PRESETS[1])
	var m: Match = Game.match_node
	for v in m.views:
		v.dev = ""
		v.visible = v == m.views[0]
	var view: PlayerView = m.views[0]
	var cam := Camera3D.new()
	view._view.add_child(cam)
	cam.fov = 40
	cam.make_current()
	view.set_process(false)
	var f: Fighter = fs[0]
	if _args.has("costume"):
		f.rig.dress_up(_args.costume)
	if _args.has("outfit"):
		var l: Dictionary = f.info.loadout.duplicate()
		l.look = Wardrobe.clean(Wardrobe.DEFAULT.merged({"hat": 2, "hair": 4, "outfit": int(_args.outfit), "color": 3, "back": 2}, true))
		f.rig.setup(l, Color.RED)
	_put(fs[1], Vector3(16, 0.05, 12), 0)
	# [name, button, stick, held, steps before the first picture, steps between, start]
	var rows := [["stand", -1, Vector2.ZERO, 0, 30, 14], ["run", -1, Vector2(0, -1), 0, 30, 4], ["sprint", -1, Vector2(0, -1), 1 << Dev.SPRINT, 40, 4],
		["jump", Dev.JUMP, Vector2.ZERO, 0, 1, 6], ["run and jump", Dev.JUMP, Vector2(0, -1), 0, 1, 6], ["sneak", -1, Vector2(0, -1), 1 << Dev.SNEAK, 30, 9],
		["slide", Dev.DODGE, Vector2(0, -1), 0, 2, 4], ["climb", Dev.JUMP, Vector2(0, -1), 0, 4, 5], ["block", -1, Vector2(1, 0), 1 << Dev.BLOCK, 20, 5], ["die", -2, Vector2.ZERO, 0, 2, 5]]
	var sheet := Image.create(8 * 240, rows.size() * 260, false, Image.FORMAT_RGBA8)
	for r in rows.size():
		var row: Array = rows[r]
		_put(f, Vector3(15.5, 0.05, -10) if row[0] == "climb" else Vector3(-19, 0.05, 4.5), 180 if row[0] == "climb" else 0)
		await _steps(50)
		if row[0] == "run and jump":
			_press(f, -1, Vector2(0, -1))
			await _steps(25)
		if row[1] == -2:
			f.die()
		else:
			_press(f, row[1], row[2], row[3])
		await _steps(row[4])
		for c in 8:
			await get_tree().process_frame
			var at := f.shown_position() + Vector3.UP * 0.95
			if "jump" in row[0]:
				at.y = 1.5
			cam.look_at_from_position(at + Vector3(4.3 if row[0] != "climb" else -4.3, 0.5, -1.6 if row[0] != "climb" else 1.6), at)
			await RenderingServer.frame_post_draw
			var img: Image = view._view.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var h := img.get_height()
			img = img.get_region(Rect2i(int(img.get_width() * 0.5 - h * 0.46), 0, int(h * 0.92), h))
			img.resize(240, 260)
			sheet.blit_rect(img, Rect2i(0, 0, 240, 260), Vector2i(c * 240, r * 260))
			await _steps(row[5])
	for part in 2:
		sheet.get_region(Rect2i(0, part * 1300, 1920, 1300)).save_png(String(_args.dir).path_join("body%d.png" % part))


## Every look can be built and worn, broken ones are repaired, and the workbench page works.
func _wardrobe() -> void:
	_check(Wardrobe.clean(null) == Wardrobe.DEFAULT and Wardrobe.clean({"hat": 999, "skin": "x", "evil": 1}) == Wardrobe.DEFAULT, "broken looks are repaired")
	var rig := Rig.new()
	add_child(rig)
	var worst := 0
	for row in Wardrobe.ROWS:
		for i in Wardrobe.OPTIONS[row].size():
			for armor in [0, 3]:
				var l: Dictionary = Gear.PRESETS[0].duplicate()
				l.armor = armor
				l.look = Wardrobe.DEFAULT.merged({row: i}, true)
				rig.setup(l, Color.RED)
				for k in 3:
					rig.pose(Fighter.IDLE, 0, false, 5.0, k != 1, 0, 0.016)
				worst = maxi(worst, rig._meshes.size())
	print("  note  at most %d shapes in one fighter" % worst)
	for costume in ["hat", "santa", "schmutzli", "elf"]:
		for i in 20:
			var l: Dictionary = Gear.PRESETS[0].duplicate()
			l.look = Wardrobe.random()
			rig.setup(l, Color.RED)
			rig.dress_up(costume)
			rig.pose(Fighter.IDLE, 0, false, 5.0, true, 0, 0.016)
	rig.queue_free()
	_check(true, "all looks, with and without Christmas costumes, can be worn")
	Game.start_local()
	Game._req_add("kbm", Gear.PRESETS[0].duplicate())
	Game._req_add("keys", Gear.PRESETS[1].duplicate())
	Game.begin()
	await _steps(3)
	var panel: CraftPanel = get_tree().root.find_children("*", "CraftPanel", true, false)[0]
	var tap := func(code: Key):
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = true
		panel._unhandled_input(e)
	tap.call(KEY_Q)
	_check(panel._page == 1, "Q opens the fighter page")
	tap.call(KEY_Q)
	_check(panel._page == 0, "and goes back")
	var other: CraftPanel = get_tree().root.find_children("*", "CraftPanel", true, false)[1]
	var shoulder := InputEventJoypadButton.new()
	shoulder.button_index = JOY_BUTTON_RIGHT_SHOULDER
	shoulder.pressed = true
	_check(other._page == 0 and Dev.nav(shoulder) == ["pad0", "page"], "only for that player, on controllers with the shoulder buttons")
	for page in 2:
		panel._open(page)
		await _steps(3)
		var tall := panel.get_combined_minimum_size().y
		_check(tall <= 730.0, "tab %d fits below the title on a normal screen (%.0f of 730)" % [page + 1, tall])
	panel._open(0)
	panel._tabs[1].pressed.emit()
	_check(panel._page == 1, "clicking the tab works too")
	tap.call(KEY_S)
	tap.call(KEY_D)
	tap.call(KEY_D)
	_check(panel.loadout.look.hat == 2, "a chicken can be chosen")
	tap.call(KEY_SPACE)
	_check(Game.slots[0].loadout.look.hat == 2 and Game.slots[0].ready, "and arrives in the fight")
	_check(Game.load_gear("kbm").look.hat == 2, "and is remembered")
	_check(Game.slots[1].loadout.look == Wardrobe.DEFAULT, "the other player keeps their own look")


## Pictures of every look, one row at a time: "dressup dir=..." (needs a window).
func _dressup() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1900, 1300)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 150, 0)
	vp.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("5d6b80")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color("b9c4dd")
	vp.add_child(we)
	var sheets := {"hats": [], "heads": [], "bodies": [], "backs": [], "random": [], "lucy": [], "shoes": [], "capes": []}
	for i in 26:
		sheets.shoes.append({"hat": 1, "back": 1, "outfit": 3, "shoes": i % 13, "color": 0 if i < 13 else 1 + i % 8, "armor": 1})
	for i in 14:
		sheets.capes.append({"hat": 1, "back": 0 if i % 2 else 7, "outfit": i % 7, "shoes": i % 13, "build": i % 4, "body": i % 3, "color": i % 9})
	for i in 7:
		sheets.lucy.append({"hat": 19, "back": 7, "armor": 1})
	for i in Wardrobe.OPTIONS.hat.size():
		sheets.hats.append({"hat": i, "hair": 1 + i % 9, "face": i % 8, "color": i % 9})
	for i in 10:
		sheets.heads.append({"hat": 1, "hair": i, "hair_color": i, "skin": i, "face": i % 8, "color": 3})
	for i in 10:
		sheets.heads.append({"hat": 1, "hair": i, "hair_color": 10 - i, "skin": 9 - i, "beard": i % 5, "face": (i + 3) % 8})
	for i in 14:
		sheets.bodies.append({"hat": 1, "hair": 3 + i % 4, "body": i % 3, "build": (i / 3) % 4, "outfit": i % 7, "color": i % 9, "back": 1})
	for i in 14:
		sheets.backs.append({"hat": 1, "hair": i % 10, "back": i % 8, "outfit": i % 7, "color": (i + 1) % 9, "armor": 1})
	for i in 20:
		sheets.random.append(Wardrobe.random())
	for name in sheets:
		var rigs := []
		var close: bool = name in ["hats", "heads"]
		var feet: bool = name == "shoes"
		var cols := 13 if feet else 10 if close or name == "random" else 7
		var cell := Vector2(1.0, 1.35) if close else (Vector2(1.55, 2.4) if cols == 7 else Vector2(1.4, 2.6))
		if feet:
			cell = Vector2(0.56, 0.95)
		for i in sheets[name].size():
			var r := Rig.new()
			vp.add_child(r)
			var l: Dictionary = Gear.PRESETS[0].duplicate()
			l.armor = sheets[name][i].get("armor", i % 4)
			l.offhand = 0
			l.look = Wardrobe.clean(Wardrobe.DEFAULT.merged(sheets[name][i], true))
			r.setup(l, Game.COLORS[i % Game.COLORS.size()])
			r.position = Vector3(-(i % cols) * cell.x, -(i / cols) * cell.y, 0)
			var turn: float = 3.6 if name == "backs" else (i * 0.9 if name == "lucy" else 0.4)
			if feet:
				turn = 0.9 if i < 13 else 0.35
			if name == "capes":
				turn = 2.6 + i * 0.35
			r.rotation.y = turn
			for k in 30:
				var at := r.position
				if name == "capes": # caught in the middle of a run
					r.position += Vector3(0, 0, -5.0 * 0.02 * k).rotated(Vector3.UP, turn)
				r.pose(Fighter.IDLE, 0, false, 5.0 if name == "capes" else 0.0, true, 0, 0.02)
				r.position = at
				r.rotation.y = turn
			r._body.visible = not feet
			rigs.append(r)
		var rows := ceili(sheets[name].size() / float(cols))
		cam.position = Vector3(-(cols - 1) * cell.x * 0.5, (0.24 if feet else 1.65 if close else 1.05) - (rows - 1) * cell.y * 0.5, -6)
		cam.rotation_degrees.y = 180
		vp.size = Vector2i(1900, int(1900.0 * rows * cell.y / (cols * cell.x)))
		cam.size = rows * cell.y
		await _wait(0.2)
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(String(_args.dir).path_join(name + ".png"))
		for r in rigs:
			r.free()
	vp.queue_free()
	Game.start_local()
	Game._req_add("kbm", Gear.PRESETS[0].duplicate())
	Game._req_add("keys", Gear.PRESETS[1].duplicate())
	Game.begin()
	await _steps(3)
	for p in get_tree().root.find_children("*", "CraftPanel", true, false):
		p._open(1)
		p._row = 1
		p.loadout.look = Wardrobe.random()
		p._refresh()
	var first: CraftPanel = get_tree().root.find_children("*", "CraftPanel", true, false)[0]
	first._open(0)
	await _wait(1.0)
	await _shot("workbench")
	first._open(1)
	first.loadout.look.shoes = 10
	first._row = first._shown().find_custom(func(r): return r.key == "shoes")
	first._refresh()
	await _wait(3.0)
	await _shot("workbench_shoes")


func _glory() -> void:
	var seen := {}
	for i in Glory.ROAD.size():
		var r: Array = Glory.ROAD[i]
		var known: Array = Gear.PARTS.get(r[0], Wardrobe.OPTIONS.get(r[0], []))
		_check(r[1] < known.size() and not seen.has(r), "step %d: %s at %d" % [i + 1, Glory.title(i), Glory.needed(i)]) if r[1] >= known.size() or seen.has(r) else null
		seen[r] = true
		if i > 0 and Glory.needed(i) <= Glory.needed(i - 1):
			_check(false, "steps get further and further")
	print("  note  %d steps, first at %d, last at %d glory" % [Glory.ROAD.size(), Glory.needed(0), Glory.needed(Glory.ROAD.size() - 1)])
	for dev in ["kbm", "keys"]:
		var l := Game.load_gear(dev)
		_check(Gear.is_valid(l) and Glory.locked_in(l) < 0, "%s starts with gear everybody has: %s" % [dev, Gear.weapon_name(l)])
	Game.save_gear("kbm", Gear.PRESETS[5].merged({"look": Wardrobe.DEFAULT.merged({"hat": 7}, true)}))
	var old := Game.load_gear("kbm")
	_check(Gear.is_valid(old) and Glory.locked_in(old) < 0 and old.head == 0 and old.look.hat == 0, "a saved katana and crown wait until they are earned")
	for i in 50:
		if Glory.locked_in(Gear.PRESETS[0].merged({"look": Wardrobe.random(true)})) >= 0:
			_check(false, "surprises only use unlocked looks")
	# a round against a bot, on a harder level
	Game.start_local()
	Game.bot_level = 2
	Game._req_add("kbm", Gear.PRESETS[0])
	Game.add_bot()
	Game.begin()
	await _steps(3)
	var panel: CraftPanel = get_tree().root.find_children("*", "CraftPanel", true, false)[0]
	panel.loadout.look.hat = 2
	panel._refresh()
	panel._toggle_ready()
	_check(not panel.ready_now and "locked" in panel._ready_btn.text, "no fighting with a locked chicken: " + panel._ready_btn.text)
	panel.loadout.look.hat = 0
	panel._toggle_ready()
	await _steps(3)
	_check(Game.phase == "fight", "the fight starts without it")
	var m: Match = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	var fs: Array = m.fighters.values()
	fs[1].hp = 1.0
	m.strike(fs[0], fs[1], 50.0, fs[0].global_position, 1.0)
	while Game.phase == "fight":
		await get_tree().physics_frame
	await _steps(3)
	_check(Glory.now() == 10 + 23 + 30, "a won round against a hard bot earns %d (%s)" % [Glory.now(), Glory.last_why])
	_check(Glory.is_open("hat", 3) and Glory.is_open("head", 1) and not Glory.is_open("hat", 2), "which unlocks the first steps, not the third")
	Glory.total = -1
	_check(Glory.now() == 63, "glory is remembered")
	Game.start_fight()
	await _steps(3)
	m = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	m.fighters.values()[0].die()
	while Game.phase == "fight":
		await get_tree().physics_frame
	_check(Glory.now() == 73, "losing still earns 10")
	Game.set_bot_level(3)
	Game.bot_level = 0
	Game.load_settings()
	_check(Game.bot_level == 3, "the level of the computer fighters is remembered")


## Every level against the next one, with the same gear.
func _levels() -> void:
	Game.start_local()
	Game._req_add("test1", Gear.PRESETS[0])
	for l in Bot.LEVELS.size():
		Game.add_bot_of(l)
	Game.start_fight()
	var all: Array = Game.match_node.fighters.values()
	_check(all.all(func(f): return f.hp == all[0].hp and f.stamina == 100.0) and Bot.LEVELS.all(func(l): return l.damage <= 1.0)
		and (Gear.PRESETS + Gear.MASTERS).all(func(g): return Gear.cost(g) <= Gear.BUDGET), "nobody cheats: same health and stamina, no stronger blows, gear anybody can afford")
	Game.leave()
	Game.bot_level = 1
	await _steps(3)
	var n := int(_args.get("n", "40"))
	for low in ([int(_args.low)] if _args.has("low") else range(3)):
		var won := [0, 0]
		for i in n:
			var gear: Dictionary = Gear.PRESETS[i / 2 % Gear.PRESETS.size()]
			var fs := await _start(gear, gear)
			var m: Match = Game.match_node
			for v in m.views:
				v.dev = ""
				v.set_physics_process(false)
			_put(fs[0], Vector3(-16, 0.05, 6), 0)
			_put(fs[1], Vector3(-16, 0.05, -2), 180)
			for k in 2:
				var b := Bot.new(fs[k])
				b.level = low + (k + i) % 2 # takes turns, so that sides do not matter
				m.bots.append(b)
			var t := 0.0
			while not m.over and t < 60.0:
				await get_tree().physics_frame
				t += 1.0 / 60.0
			for k in 2:
				if m.over and fs[k].state != Fighter.DEAD:
					won[(k + i) % 2] += 1
			Game.leave()
			await _steps(2)
		_check(won[1] > won[0], "%s beats %s: %d to %d" % [Bot.LEVELS[low + 1].name, Bot.LEVELS[low].name, won[1], won[0]])


func _road() -> void:
	var main := get_parent()
	Glory.total = 330
	main._back_to_menu()
	await _wait(0.3)
	await _shot("menu")
	main._road_page()
	await _wait(1.2)
	await _shot("road")
	var road: Road = get_tree().root.find_children("*", "Road", true, false)[0]
	road.step(9)
	await _wait(1.5)
	await _shot("road_far")
	main._back_to_menu()
	Game.start_local()
	Game._req_add("kbm", Gear.PRESETS[0])
	Game._req_add("keys", Gear.PRESETS[1])
	Game.add_bot()
	await _wait(0.3)
	await _shot("lobby")
	Glory.earn(120, "test")
	Game.begin()
	await _wait(0.5)
	get_tree().root.find_children("*", "CraftPanel", true, false)[1].loadout.head = 8
	get_tree().root.find_children("*", "CraftPanel", true, false)[1]._row = 1
	get_tree().root.find_children("*", "CraftPanel", true, false)[1]._refresh()
	await _wait(0.3)
	await _shot("unlocked")
	await _wait(5.0)
	await _shot("craft")
	print("  note  workbench needs %.0f" % get_tree().root.find_children("*", "CraftPanel", true, false)[0].get_combined_minimum_size().y)


func _hide() -> void:
	Game.start_local()
	for d in ["kbm", "keys", "pad7"]:
		Game._req_add(d, Gear.PRESETS[3].merged({"look": {"hat": 6}})) # a long lance sticks out of any bush
	Game.set_teams(true)
	while Game.slots[1].team != 0:
		Game.next_team(Game.slots[1].id)
	while Game.slots[2].team != 1:
		Game.next_team(Game.slots[2].id)
	Game.begin()
	for s in Game.my_slots():
		Game._req_loadout(s.id, s.loadout, true)
	await _steps(3)
	var m: Match = Game.match_node
	m.clock = 10.0
	for v in m.views:
		v.dev = ""
		v._intro = 0.0
	var fs: Array = m.fighters.values()
	var me: Fighter = fs[0]
	var mate: Fighter = fs[1]
	var foe: Fighter = fs[2]
	var cam := func(f: Fighter) -> Camera3D: return m.views.filter(func(v): return v.fighter == f)[0]._cam
	var sees := func(who: Fighter, whom: Fighter) -> bool: # is any piece of them on this camera's layers?
		return whom.rig.find_children("*", "VisualInstance3D", true, false).any(func(n): return n.layers & cam.call(who).cull_mask)
	var bush: Vector3 = m.arena.covers[2].zone.frame.origin
	var out := Vector3(0, 0, 1) # open ground that way
	var turn := 0.0
	_put(me, bush + Vector3.UP * 0.05, turn + 180)
	_put(foe, bush + out * 6.0 + Vector3.UP * 0.05, turn)
	_put(mate, bush + out * 7.0 + out.cross(Vector3.UP) * 2.0 + Vector3.UP * 0.05, turn)
	await _steps(10)
	_check(not me.concealed and sees.call(foe, me), "not hidden at once")
	await _steps(70)
	_check(me.concealed and me.poised and not sees.call(foe, me), "standing still in a bush: the enemy's camera sees no piece of you")
	_check(sees.call(mate, me) and sees.call(me, me), "your teammate and you still do")
	var c: Dictionary = m.arena.covers[2]
	_check(c.solid.all(func(n): return n.layers & cam.call(foe).cull_mask and not n.layers & cam.call(me).cull_mask) and c.ghost.all(func(n): return n.visible and n.layers & cam.call(me).cull_mask and not n.layers & cam.call(foe).cull_mask), "the bush is see-through for you alone")
	var foe_view: PlayerView = m.views.filter(func(v): return v.fighter == foe)[0]
	_check(foe_view._nearest(25.0) != me and foe._closest(foe.forward(), 60.0, 9.0) != me, "no locking on, no blow finds you from afar")
	var bot := Bot.new(foe)
	_check(not bot._notices(me), "computer fighters do not notice you either")
	if _args.has("dir"):
		await _wait(0.8)
		_check(foe_view._tags.get(me.id, 0.0) == 0.0, "no name over the bush")
		await _shot("hide")
	_put(foe, bush + out * 1.4 + Vector3.UP * 0.05, turn)
	await _steps(2)
	_check(bot._notices(me), "unless they stand right in front of you")
	# out and at them
	var got := []
	for hidden in [false, true, true]:
		var late: bool = got.size() == 2
		_put(foe, bush + out * 3.4 + Vector3.UP * 0.05, turn)
		foe.hp = 100.0
		foe._since_hit = 9.0
		foe._breather = 0.0
		me._since_hit = 9.0
		me._hidden_t = 0.0
		me._surprise = 0.0
		me.concealed = false
		_put(me, bush + (Vector3.ZERO if hidden else out * 1.6) + Vector3.UP * 0.05, turn + 180)
		await _steps(80 if hidden else 5)
		if hidden:
			_put(me, bush + out * 1.6 + Vector3.UP * 0.05, turn + 180)
		if late:
			await _steps(100)
		_press(me, Dev.LIGHT)
		await _steps(3)
		_check(not me.concealed, "attacking shows you")
		var reeled := 0
		for i in 60:
			await _steps(1)
			reeled += int(foe.state == Fighter.STUN)
		got.append([100.0 - foe.hp, reeled])
	_check(got[1][0] > got[0][0] * 1.7 and got[1][1] > got[0][1] + 15, "a surprise attack: %.0f instead of %.0f, reeling for %d steps instead of %d" % [got[1][0], got[0][0], got[1][1], got[0][1]])
	_check(absf(got[2][0] - got[0][0]) < 0.1, "too late, an ordinary blow (%.0f)" % got[2][0])
	_put(me, bush + Vector3.UP * 0.05, 0)
	me._since_hit = 9.0
	await _steps(60)
	var hid := me.concealed
	me.burning = 1.0
	await _steps(2)
	_check(hid and not me.concealed, "flames give you away")
	Game.leave()
	await _steps(3)
	# every generated arena has room for thickets
	var with := 0
	for number in range(1, 21):
		var a := Arena.new()
		a.seed_no = number
		a.big = number % 3 == 0
		a.look = Looks.ALL[number % Looks.ALL.size()]
		add_child(a)
		with += int(a.covers.any(func(x): return not x.zone.round))
		a.free()
	_check(with >= 17, "%d of 20 arenas have a thicket" % with)
	if _args.has("dir"):
		Game.fixed_seed = 7
		var two := await _start(Gear.PRESETS[3], Gear.PRESETS[0])
		m = Game.match_node
		for v in m.views:
			v.dev = ""
			v._intro = 0.0
		var thick: Dictionary = m.arena.covers[-1].zone
		var at: Vector3 = thick.frame.origin
		print("  note  thicket ", thick.half, " at ", at)
		out = (Vector3.ZERO - at).slide(Vector3.UP).normalized()
		turn = rad_to_deg(atan2(out.x, out.z))
		_put(two[0], at + Vector3.UP * 0.05, turn + 180)
		_put(two[1], at + out * 6.0 + Vector3.UP * 0.05, turn)
		await _wait(2.0)
		var v: PlayerView = m.views[1] # the enemy's camera, from above on the open side
		v.set_process(false)
		v._cam.look_at_from_position(at + Vector3(-7, 4.5, 6), at + Vector3.UP * 0.8)
		await _wait(0.2)
		await _shot("hide_thicket")


## How long do computer fighters look for somebody who hid without being seen?
func _seek() -> void:
	var found := []
	for i in 12:
		var fs := await _round(Gear.PRESETS[0], Gear.PRESETS[0], "sun")
		var m: Match = Game.match_node
		var c: Dictionary = m.arena.covers[i % m.arena.covers.size()]
		_put(fs[0], c.zone.frame.origin + Vector3.UP * 0.05, 0)
		var far: Vector3 = m.arena.spawns[0] if m.arena.spawns[0].distance_to(fs[0].global_position) > 15.0 else m.arena.spawns[1]
		_put(fs[1], far, 0)
		await _steps(60)
		var b := Bot.new(fs[1])
		b.level = int(_args.get("level", "3"))
		m.bots.append(b)
		var t := 0.0
		while fs[0].concealed and t < 40.0:
			await _steps(1)
			t += 1.0 / 60.0
		found.append(roundi(t))
	print("  note  found after (seconds, 40 = never): ", found)
	_check(found.any(func(t): return t < 40) and found.any(func(t): return t > 6), "they search, but do not know where you are")


func _ambush() -> void:
	var fs := await _round(Gear.PRESETS[0], Gear.PRESETS[0], "sun")
	var m: Match = Game.match_node
	# rustling
	var bush: Vector3 = m.arena.covers[2].zone.frame.origin
	_put(fs[0], bush + Vector3.UP * 0.05, 0)
	_put(fs[1], Vector3(16, 0.05, 0), 0)
	await _steps(60)
	var still := 0
	var was: float = fs[0]._rustle_in
	for i in 60 * 40:
		await _steps(1)
		still += int(fs[0]._rustle_in > was + 1.0)
		was = fs[0]._rustle_in
	_check(fs[0].concealed and still >= 4 and still <= 8, "sitting still for 40 s: the leaves rustle %d times" % still)
	var ear := Bot.new(fs[1])
	ear.level = 3
	ear._known[fs[0].id] = Vector3.ZERO
	for i in 20:
		ear.hear(fs[0])
	_check(ear._known[fs[0].id] == Vector3.ZERO, "too far away to hear")
	_put(fs[1], bush + Vector3(0, 0.05, 8), 0)
	for i in 20:
		ear.hear(fs[0])
	_check(ear._known[fs[0].id] == fs[0].global_position, "close by, computer fighters go and look")
	# somebody walks past a legendary one
	var jumped := 0
	var hid := 0
	var hurt := []
	for i in 8:
		fs = await _round(Gear.PRESETS[0], Gear.PRESETS[0], "sun")
		m = Game.match_node
		bush = m.arena.covers[2].zone.frame.origin
		_put(fs[1], bush + Vector3(0, 0.05, 4), 0)
		_put(fs[0], Vector3(16, 0.05, 0), 0)
		await _steps(5)
		var b := Bot.new(fs[1])
		b.level = 3
		b._lair_wait = 0.0
		m.bots.append(b)
		var t := 0.0
		while not fs[1].poised and t < 8.0:
			await _steps(1)
			t += 1.0 / 60.0
		if not fs[1].poised:
			continue
		hid += 1
		_put(fs[0], bush + Vector3(2.2, 0.05, 9), 0)
		fs[0].hp = 125.0
		_press(fs[0], -1, Vector2(0, -1)) # north, past the bush
		for k in 60 * 4:
			await _steps(1)
			if fs[0].hp < 125.0:
				break
		hurt.append(roundi(125.0 - fs[0].hp))
		jumped += int(125.0 - fs[0].hp > 20.0)
	_check(hid >= 6 and jumped >= 4, "legendary: hid %d times of 8, jumped out at a passer-by %d times %s" % [hid, jumped, hurt])


## Real fights between legendary ones (n= fighters): do they hide, and does it always end?
func _lurk() -> void:
	var n := int(_args.get("n", "2"))
	var hides := 0
	var pounces := 0
	var times := []
	for i in int(_args.get("fights", "8")):
		Game.fixed_seed = i + 1
		Game.start_local()
		for k in n:
			Game.add_bot_of(3)
		Game.start_fight()
		var m: Match = Game.match_node
		var t := 0.0
		var before := {}
		var ready := {}
		while not m.over and t < 150.0:
			await _steps(1)
			t += 1.0 / 60.0
			for b in m.bots:
				hides += int(b._f.poised and not before.get(b, false))
				before[b] = b._f.poised
				pounces += int(b._pounce > 0.0 and not ready.get(b, false))
				ready[b] = b._pounce > 0.0
		times.append(roundi(t))
		_check(m.over, "the fight ends")
		Game.leave()
		await _steps(2)
	Game.bot_level = 1
	print("  note  %d fights of %d: hid %d times, jumped out %d times, seconds %s" % [times.size(), n, hides, pounces, times])
	_check(hides > 0, "they do hide")


## A person and two computer fighters against three: do they back the person up?
func _mates() -> void:
	for level in [1, 2, 3]:
		Game.leave()
		await _steps(2)
		Game.start_local()
		Game._req_add("test1", Gear.PRESETS[0])
		for k in 5:
			Game.add_bot_of(level)
		Game.set_teams(true)
		for k in 6:
			Game.slots[k].team = int(k > 2)
			Game.slots[k].loadout = Gear.PRESETS[0].duplicate()
		Game.begin()
		for s in Game.my_slots():
			Game._req_loadout(s.id, s.loadout, true)
		await _steps(3)
		var m: Match = Game.match_node
		if level == 1:
			_check(m.squads.is_empty(), "normal ones do not play together")
			continue
		_check(m.squads.size() == 2 and m.squads.all(func(s): return s.bots.size() in [2, 3]), "%s: two squads" % Bot.LEVELS[level].name)
		m.squads.erase(m.squads[1])
		m.bots = m.squads[0].bots.duplicate()
		m.squads[0]._bait_wait = 99.0
		m.clock = 10.0
		for v in m.views:
			v.dev = ""
			v.set_physics_process(false)
		var fs: Array = m.fighters.values()
		_put(fs[0], Vector3(-16, 0.05, 6), 0) # the person fights somebody
		_put(fs[3], Vector3(-16, 0.05, 3.8), 180)
		_put(fs[1], Vector3(-15, 0.05, 14), 0)
		_put(fs[2], Vector3(-13, 0.05, 14), 0)
		_put(fs[4], Vector3(-3, 0.05, 14), 0) # nearer to the two
		_put(fs[5], Vector3(16, 0.05, -12), 0)
		await _steps(20)
		_check(m.squads[0].prey == fs[3] and m.bots.all(func(b): return b.target == fs[3]), "both go for whoever the person is fighting")
		var behind := false
		var hurt := 0
		for i in 600:
			await _steps(1)
			if fs[3].state == Fighter.DEAD:
				break
			hurt = i
			for f in [fs[1], fs[2]]:
				behind = behind or fs[3].forward().dot((f.global_position - fs[3].global_position).normalized()) < -0.2 and f.global_position.distance_to(fs[3].global_position) < 3.0
		_check(fs[3].state == Fighter.DEAD, "together they bring them down (%.1f s)" % (hurt / 60.0))
		_check(behind or hurt < 240 or level == 2, "the legendary ones get behind them, if there is time")


## Equal teams, the same gear: one plays together, in the other everybody fights for themselves.
func _tactics() -> void:
	var n := int(_args.get("n", "3"))
	var level := int(_args.get("level", "3"))
	Squad.without = _args.get("without", "")
	var first := int(_args.get("first", "0"))
	var won := [0, 0]
	var tally := {"hunt": 0, "bait": 0, "sprung": 0, "round": 0, "rest": 0}
	var times := []
	for i in range(first, first + int(_args.get("fights", "10"))):
		Game.leave()
		await _steps(2)
		Game.fixed_seed = i / 2 + 1
		Game.start_local()
		for k in n * 2:
			Game.add_bot_of(level)
		Game.set_teams(true)
		for k in n * 2:
			Game.slots[k].team = k % 2
			Game.slots[k].loadout = Gear.PRESETS[(i / 2 + k / 2) % Gear.PRESETS.size()].duplicate()
		Game.start_fight()
		var m: Match = Game.match_node
		if m.squads.size() != 2:
			_check(false, "two squads")
			return
		var smart := i % 2 # takes turns, so that sides do not matter
		for s in m.squads.duplicate():
			if s.bots[0]._f.info.team != smart:
				for b in s.bots:
					b.squad = null
				m.squads.erase(s)
		var t := 0.0
		while not m.over and t < 120.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
		times.append(roundi(t))
		for k in tally:
			tally[k] += m.squads[0].tally[k]
		for f: Fighter in m.fighters.values():
			if m.over and f.state != Fighter.DEAD:
				won[int(f.info.team == smart)] += 1
				break
	if won[0] + won[1] >= 20:
		_check(won[1] > won[0], "playing together pays off")
	print("  note  TOTAL %d against %d, level %d: together %d, each for themselves %d, %s, seconds %s" % [n, n, level, won[1], won[0], tally, times])


func _cloth() -> void:
	var looks := [{"back": 0, "outfit": 0, "shoes": 0}, {"back": 7, "outfit": 2, "shoes": 7}]
	var gear := []
	for l in looks:
		gear.append(Gear.PRESETS[0].merged({"offhand": 0, "ranged": 0, "armor": 1, "look": Wardrobe.DEFAULT.merged(l.merged({"hat": 1}), true)}, true))
	var fs := await _round(gear[0], gear[1], "sun")
	var m: Match = Game.match_node
	_put(fs[0], Vector3(13.4, 0.05, 6), 0)
	_put(fs[1], Vector3(15.4, 0.05, 6), 0)
	await _wait(1.3)
	var rig: Rig = fs[0].rig
	var cape: Cloth = rig._cloths[-1]
	var hem := func() -> Vector3: return cape._shape[6]
	_check(hem.call().y < -0.3 and hem.call().z < 0.4, "standing still, the cape hangs down %s" % hem.call())
	_check(rig._cloths.size() == 3 and fs[1].rig._cloths.size() == 2, "cape, front and back; cape and robe")
	var film := func(name: String) -> void:
		if not _args.has("dir"):
			return
		for i in 2: # from behind and from the side
			var w: PlayerView = m.views[i]
			w.set_process(false)
			var mid: Vector3 = (fs[0].global_position + fs[1].global_position) * 0.5 + Vector3.UP * 0.9
			if name == "cloth_step": # the robe alone
				mid = fs[1].global_position + Vector3.UP * 0.9
			w._cam.look_at_from_position(mid + (Vector3(0.8, 0.5, 3.4) if i == 0 else Vector3(-2.6, 0.5, -2.6)), mid)
		await _shot(name)
	await film.call("cloth_still")
	for f in fs:
		_press(f, -1, Vector2(0, -1))
	# legs must not stick through the long robe
	var robe: Cloth = fs[1].rig._cloths[0]
	var bare := func() -> float:
		var r: Rig = fs[1].rig
		var inv := r._body.global_transform.affine_inverse()
		var out := 0.0
		for leg in [r._leg_l, r._leg_r]:
			var knee: Vector3 = inv * r._bones[leg].lower.global_position
			for c in 4:
				var line := robe._shape.slice(c * 7, c * 7 + 7)
				for i in 6:
					if knee.y <= line[i].y and knee.y > line[i + 1].y:
						var on: Vector3 = line[i].lerp(line[i + 1], (line[i].y - knee.y) / (line[i].y - line[i + 1].y))
						out = maxf(out, (knee - on).dot(robe._out(c)) + 0.06)
		return out
	var through := 0.0
	var high := -9.0
	var turning := 0.0
	var trail := -9.0
	var most := 0.0
	var worst := 0.0
	for i in 45:
		await _steps(1)
		await get_tree().process_frame
		most = maxf(most, hem.call().z)
		through = maxf(through, bare.call())
		for c: Cloth in rig._cloths + fs[1].rig._cloths:
			for line in c._at.size():
				for k in 6:
					worst = maxf(worst, absf(c._at[line][k].distance_to(c._at[line][k + 1]) * 6.0 / c._length - 1.0))
	_check(most > 0.35, "running, it flies out behind (%.2f m)" % most)
	_check(worst < 0.35, "and hardly stretches (%.0f%%)" % (worst * 100.0))
	await film.call("cloth_run")
	for way in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO]:
		_press(fs[1], -1, way)
		for i in 60:
			await _steps(1)
			await get_tree().process_frame
			if i < 30:
				turning = maxf(turning, bare.call())
			else:
				through = maxf(through, bare.call())
			for f in fs: # both capes, both edges
				var q: Cloth = f.rig._cloths[-1]
				for k in 14:
					high = maxf(high, q._shape[k].y - q._pins[0].y)
			if i >= 30 and way != Vector2.ZERO:
				trail = maxf(trail, fs[1].rig._cloths[-1]._shape[6].y)
	_check(high < 0.12, "the capes stay below the shoulders (%.2f m)" % high)
	_check(trail < 0.3, "and hang down behind a runner (%.2f m)" % trail)
	_check(through < 0.03, "knees stay inside the long robe, whichever way you go (%.2f m)" % through)
	_check(turning < 0.08, "or hardly show in a quick turn (%.2f m)" % turning)
	await film.call("cloth_step")
	for f in fs:
		_press(f, -1, Vector2.ZERO)
	await _wait(0.6)
	fs[0].rig.flash(Color.WHITE)
	fs[0].hp = 15.0
	await _wait(0.5)
	await film.call("cloth_blood")
	# what it costs: eight fighters' worth, over and over
	var legs := [[Vector3(-0.13, 0, 0), Vector3(-0.13, -0.4, -0.1), Vector3(-0.13, -0.8, 0)], [Vector3(0.13, 0, 0), Vector3(0.13, -0.4, 0.1), Vector3(0.13, -0.8, 0.2)]]
	var from := Time.get_ticks_usec()
	for i in 100:
		for f in 8:
			for c: Cloth in rig._cloths:
				c.step(0.016, legs, -9.0)
	print("  note  cloth of eight fighters: %.2f ms per picture" % ((Time.get_ticks_usec() - from) / 100000.0))


func _lock() -> void:
	var was := Game.lock
	for kind in 3:
		Game.set_lock(kind)
		Game.lock = 0
		Game.load_settings()
		_check(Game.lock == kind, "%s: remembered" % Game.LOCK[kind][0])
		var fs := await _round(Gear.PRESETS[0].merged({"ranged": 1}, true), Gear.PRESETS[0], "sun")
		var v: PlayerView = Game.match_node.views[0]
		_check(fs[0].info.lock == kind, "the round follows the host")
		v.dev = "kbm"
		v.set_physics_process(true)
		var tries := []
		for far in [4.0, 12.0]:
			v._lock = null
			_put(fs[0], Vector3(15, 0.05, 6), 0)
			_put(fs[1], Vector3(15, 0.05, 6.0 - far), 0)
			await _steps(3)
			_key(KEY_Q, true)
			await _steps(3)
			_key(KEY_Q, false)
			await _steps(3)
			tries.append(v._lock == fs[1])
		_check(tries == [[false, false], [true, false], [true, true]][kind], "%s: near and far %s" % [Game.LOCK[kind][0], tries])
		if kind == Game.LOCK_CLOSE:
			_put(fs[1], Vector3(15, 0.05, 2), 0)
			await _steps(3)
			v._lock = fs[1]
			await _steps(5)
			_check(v._lock == fs[1], "stays on somebody close")
			_put(fs[1], Vector3(15, 0.05, -3), 0)
			await _steps(3)
			_check(v._lock == null, "lets go when they get away")
			_put(fs[1], Vector3(15, 0.05, 2), 0)
			fs[0].equip(true)
			v._lock = fs[1]
			await _steps(3)
			_check(v._lock == null and fs[0].aiming, "and when you take out the bow")
		v.dev = "keys"
		_put(fs[0], Vector3(15, 0.05, 6), 0)
		_put(fs[1], Vector3(15, 0.05, -4), 0)
		await _steps(5)
		_check(v._lock == fs[1], "arrow keys: always")
	Game.set_lock(was)
	for old in [[0, 0], [1, 1], [2, 3]]: # settings from when there were three sound levels
		var c := ConfigFile.new()
		c.set_value("sound", "level", old[0])
		c.save(Game.settings_path)
		Game.load_settings()
		_check(Game.sound == old[1], "sound %d from before is now %s" % [old[0], Game.SOUND[Game.sound][0]])
	Game.set_sound(2)
	Game.sound = 0
	Game.load_settings()
	_check(Game.sound == 2, "medium is remembered")


func _name_field(at: int) -> LineEdit:
	return get_parent()._players.get_child(at).find_children("*", "LineEdit", true, false)[0]


## Does the page need more room than the screen has?
func _fits(what: String) -> void:
	await _steps(3)
	var page: Control = get_parent()._screen.get_child(0)
	var need := page.get_combined_minimum_size()
	var room := page.get_viewport_rect().size
	_check(need.x <= room.x and need.y <= room.y and page.size.x <= room.x + 1.0, "%s fits the screen (needs %s of %s)" % [what, need, room])


func _long_names() -> void:
	for people in [1, 4]:
		for won in [0, 2]:
			Game.start_local()
			for i in people:
				Game._req_add(["kbm", "keys", "pad0", "pad1"][i], Gear.PRESETS[i], "WWWWMMMMWWWWMMMM")
			while Game.slots.size() < 8:
				Game.add_bot_of(3)
			for s in Game.slots:
				s.wins = won
			await _fits("the lobby with 8, %d of them people," % people)
			Game.begin()
			Game.info = "WWWWMMMMWWWWMMMM IS THE CHAMPION!  New match:"
			get_parent()._shown = ""
			Game.changed.emit()
			for p in get_tree().root.find_children("*", "CraftPanel", true, false):
				p.loadout.head = 8 # the longest description
				p._row = 1
				p._refresh()
			await _fits("the workbench with 8, %d of them people," % people)
			if _args.has("dir") and won:
				await _wait(1.5)
				await _shot("craft_long_%d" % people)
			Game.leave()


func _names() -> void:
	await _long_names()
	for l in Bot.LEVELS.size():
		var got := []
		for i in Bot.NAMES[l][1].size():
			got.append(Bot.funny_name(l, got))
		var once := {}
		for n in got:
			once[n] = true
		_check(once.size() == got.size() and got.all(func(n): return Game.clean_name(n) == n), "%s: %d different names that fit: %s" % [Bot.LEVELS[l].name, got.size(), ", ".join(got)])
	if _args.has("dir"):
		Game.start_local()
		Game.add_player("kbm")
		for l in [0, 0, 1, 1, 2, 2, 3]:
			Game.add_bot_of(l)
		await _wait(2.0)
		await _shot("names_bots")
		Game.leave()
		Game.bot_level = 1
	Game.start_local()
	Game.add_player("kbm")
	Game.add_player("keys")
	Game.add_bot()
	Game.add_bot()
	await _steps(3)
	var edit := _name_field(0)
	_check(edit.text == "" and edit.placeholder_text == "Red", "without a name you are called by your colour")
	edit.grab_focus()
	edit.text = "Dav"
	edit.caret_column = 3
	Game.next_team(Game.slots[1].id) # something else changes meanwhile
	await _steps(2)
	var again := _name_field(0)
	_check(again != edit and again.has_focus() and again.text == "Dav" and again.caret_column == 3 and Game.slots[0].name == "", "typing goes on when the lobby changes")
	again.text = "Davide the Greatest"
	again.text_submitted.emit(again.text)
	await _steps(2)
	_check(Game.slot_name(Game.slots[0]) == "Davide the Great" and _name_field(0).text == "Davide the Great", "Enter keeps it, not too long: " + Game.slot_name(Game.slots[0]))
	Game.rename(Game.slots[0].id, "Davide")
	Game.rename(Game.slots[1].id, "Ettore")
	Game.rename(Game.slots[2].id, "Grandpa")
	_check(Game.slot_name(Game.slots[2]) == "Grandpa" and Game.slot_name(Game.slots[3]) == Game.slots[3].nick, "computer fighters can be renamed")
	Game.remove_player("keys")
	Game.add_player("keys")
	_check(Game.slot_name(Game.slots[3]) == "Ettore", "remembered for this keyboard")
	Game.rename(Game.slots[3].id, " ")
	_check(Game.slot_name(Game.slots[3]) == Game.plain_name(Game.slots[3]), "an empty one is the colour again")
	Game.rename(Game.slots[3].id, "Ettore")
	if _args.has("dir"):
		await _wait(0.6)
		await _shot("names_lobby")
	Game.set_teams(true)
	if _args.has("dir"):
		await _wait(2.0)
		await _shot("names_lobby_teams")
	Game.begin()
	for s in Game.my_slots():
		Game.send_loadout(s.id, s.loadout, true)
	await _steps(3)
	var m: Match = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	var by := {}
	for f in m.fighters.values():
		by[Game.slot_name(f.info)] = f
	var me: Fighter = by["Davide"]
	var mate: Fighter = by["Ettore"]
	var foe: Fighter = by["Grandpa"]
	var other: Fighter = m.fighters.values().filter(func(f): return f not in [me, mate, foe])[0]
	var v: PlayerView = m.views.filter(func(x): return x.fighter == me)[0]
	for x in m.views:
		x.dev = ""
		x._intro = 0.0
	_check(me.is_friend(mate) and not me.is_friend(foe), "Davide and Ettore against the computers")
	_put(me, Vector3(-19, 0.05, 6), 0)
	_put(mate, Vector3(-17.8, 0.05, 2.5), 0)
	_put(foe, Vector3(-19.4, 0.05, 0), 180)
	_put(other, Vector3(16, 0.05, -12), 180)
	await _wait(1.0)
	var seen := func(f: Fighter) -> bool: return v._tags.get(f.id, 0.0) > 0.9
	_check(seen.call(mate) and seen.call(foe) and not v._tags.has(me.id), "names over friend and enemy, not over yourself")
	if _args.has("dir"):
		await _shot("names_fight")
		mate.hp = mate.max_hp * 0.5
		await _shot("names_half")
		mate.hp = mate.max_hp * 0.2
		await _shot("names_low")
		mate.hp = mate.max_hp
	_press(foe, -1, Vector2.ZERO, 1 << Dev.SNEAK)
	_put(me, Vector3(-19, 0.05, 9), 0)
	_press(foe, -1, Vector2.ZERO, 1 << Dev.SNEAK)
	await _wait(1.0)
	_check(foe.sneaking and v._tags[foe.id] == 0.0, "no name over an enemy sneaking further away")
	_press(foe, -1)
	await _wait(1.0)
	_check(seen.call(foe), "it is back when they stand up")
	var wall := StaticBody3D.new()
	wall.collision_layer = Fighter.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(12, 6, 0.3)
	wall.add_child(shape)
	m.add_child(wall)
	wall.position = Vector3(-19, 3, 4.5)
	await _wait(1.0)
	_check(v._tags[foe.id] == 0.0 and seen.call(mate), "behind a wall only friends have a name")
	wall.free()
	foe.die()
	await _wait(0.5)
	_check(v._tags[foe.id] == 0.0, "none over the fallen")


func _teams() -> void:
	Game.start_local()
	Game._req_add("pad5", Gear.PRESETS[0])
	Game._req_add("pad6", Gear.PRESETS[0])
	Game.add_bot()
	Game.add_bot()
	Game.set_teams(true)
	_check(Game.slots.map(func(s): return s.team) == [0, 0, 1, 1], "people start together")
	Game.add_bot()
	Game.add_bot()
	Game.set_teams(false)
	Game.set_teams(true)
	_check(Game.slots.map(func(s): return s.team) == [0, 0, 1, 1, 1, 0], "more computers fill up both sides")
	Game.remove_slot(Game.slots[5].id)
	Game.remove_slot(Game.slots[4].id)
	Game.set_big(false)
	_check(Game.slot_name(Game.slots[1]) == "Red 2" and Game.slot_name(Game.slots[2]) == Game.slots[2].nick, "named after their team, computer fighters have silly names")
	for s in Game.slots.duplicate():
		while Game.slot(s.id).team != 0:
			Game.next_team(s.id)
	Game.begin()
	_check(Game.phase == "lobby", "no fight with everybody in one team")
	Game.next_team(Game.slots[2].id)
	Game.next_team(Game.slots[3].id)
	_check(not Game.big and Game.set_big(false), "four fit into the small arena")
	Game.begin()
	for s in Game.my_slots():
		Game._req_loadout(s.id, s.loadout, true)
	await _steps(3)
	var m: Match = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	for v in m.views:
		v.dev = ""
	var fs: Array = m.fighters.values()
	_check(fs[0].global_position.distance_to(fs[1].global_position) < 3.0 and fs[0].global_position.distance_to(fs[2].global_position) > 15.0, "teams start together, opposite each other")
	_put(fs[0], Vector3(-16, 0.05, 1.4), 0)
	_put(fs[1], Vector3(-16, 0.05, 0), 0)
	_put(fs[2], Vector3(-15.2, 0.05, 0), 0)
	_put(fs[3], Vector3(16, 0.05, 0), 0)
	await _steps(3)
	_press(fs[0], Dev.LIGHT)
	await _steps(40)
	_check(fs[1].hp == 100 and fs[2].hp < 100, "a blow hurts the enemy, not the friend beside them")
	_put(fs[1], Vector3(-16, 0.05, 0), 0)
	_put(fs[2], Vector3(-16, 0.05, -3), 0)
	fs[2].hp = 100
	Game.event.rpc("arrow", [900, fs[0].id, Vector3(-16, 1.3, 1.2), Vector3(0, 0.6, -30), 20.0, 6])
	await _steps(20)
	_check(fs[1].hp == 100 and fs[2].hp < 100, "arrows fly past friends")
	fs[1].die()
	await _steps(5)
	_check(not m.over, "one of the team fell, the round goes on")
	fs[2].die()
	fs[3].die()
	while Game.phase == "fight":
		await get_tree().physics_frame
	_check(Game.slots.map(func(s): return s.wins) == [1, 1, 0, 0] and "Red team won" in Game.info, "the whole team wins: " + Game.info)
	_check(Game.slots[0].glory == Game.slots[1].glory and Game.slots[1].glory > 10, "and earns the glory for it, also whoever fell (%d)" % Game.slots[1].glory)
	Game.leave()
	await _steps(3)
	Game.start_local()
	for i in 6:
		Game._req_add("pad%d" % i, Gear.PRESETS[0])
	_check(Game.slots.size() == 4, "four people at most on one computer")
	for i in 6:
		Game.add_bot()
	_check(Game.slots.size() == 8 and Game.big and not Game.set_big(false), "eight fighters, in the big arena by itself")
	_check(Game.slots.map(func(s): return s.color) == range(8), "everybody has a colour of their own")
	Game.fixed_seed = -1
	for in_teams in [false, true]:
		Game.phase = "lobby"
		Game.set_teams(in_teams)
		if in_teams:
			for i in 8:
				Game.slots[i].team = i % 4 if i < 6 else 0
		Game.start_fight()
		await _steps(3)
		m = Game.match_node
		m.bots.clear()
		await _steps(60)
		fs = m.fighters.values()
		var near := 99.0
		for a in fs:
			for b in fs:
				if a.id < b.id and not a.is_friend(b):
					near = minf(near, a.global_position.distance_to(b.global_position))
		_check(near > 12.0 and fs.all(func(f): return f.grounded and f.hp == 100 and f.global_position.y < 0.2), "%s start %.0f m apart, on free ground" % ["four teams" if in_teams else "eight alone", near])


func _asia() -> void:
	for head in [11, 12, 13, 14]:
		var l := {"handle": 2 if head == 14 else 0, "head": head, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 4}
		var fs := await _start(l, Gear.PRESETS[0])
		var m: Match = Game.match_node
		for v in m.views:
			v.dev = ""
		var name := Gear.weapon_name(l)
		var worked := 0
		var most := 0.0
		for way in [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_put(fs[0], Vector3(-16, 0.05, 1.5), 0)
			_put(fs[1], Vector3(-16, 0.05, 0), 0)
			fs[1].rotation.y = PI
			fs[1].hp = 100
			fs[0].stamina = 100
			await _steps(20)
			fs[0].in_move = way
			_press(fs[0], Dev.LIGHT)
			for i in 45:
				await _steps(1)
				if _args.has("dir") and way in [Vector2.LEFT, Vector2.UP] and i == int((fs[0].st.windup + fs[0].st.active * 0.5) * 60):
					await _shot("asia_%d_%s" % [head, "side" if way == Vector2.LEFT else "chop"])
			fs[0].in_move = Vector2.ZERO
			if fs[1].hp < 100:
				worked += 1
			most = maxf(most, 100 - fs[1].hp)
		_check(worked == 5, "%s hits in every direction (%d of 5, up to %.0f damage, swing %.2f s)" % [name, worked, most, fs[0].st.windup + fs[0].st.active + fs[0].st.recover])
		if head == 12:
			_check(fs[0].st.block > 0.75, "sai block well without a shield")
		if head == 11:
			_put(fs[0], Vector3(-16, 0.05, 6), 0)
			_put(fs[1], Vector3(-16, 0.05, 0), 0)
			fs[1].hp = 100
			fs[0].equip(true)
			fs[0].in_yaw = 0.0
			fs[0].in_pitch = 0.02
			for i in 3:
				await _steps(5)
				_press(fs[0], Dev.LIGHT)
				await _steps(25)
			_check(fs[0].ammo == 5 and fs[1].hp < 85, "three throwing stars in a row (%d left, %.0f damage)" % [fs[0].ammo, 100 - fs[1].hp])
		Game.leave()
		await _steps(3)


func _archer() -> void:
	for side in [2, 3, 1, 4]:
		var l := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": side}
		var fs := await _start(l, Gear.PRESETS[0])
		var m: Match = Game.match_node
		for v in m.views:
			v.dev = ""
		m.bots = [Bot.new(fs[0])]
		fs[0].info.bot = true # aims like one, not through a camera
		var most := 0.0
		for i in 600:
			if i % 60 == 0:
				_put(fs[0], Vector3(-16, 0.05, 4), 0)
				_put(fs[1], Vector3(-16, 0.05, -8), 180)
			await get_tree().physics_frame
			most = maxf(most, 100 - fs[1].hp)
			fs[1].hp = 100
		var left: int = fs[0].ammo
		_check(left < Gear.PARTS.ranged[side].ammo and most > 8.0, "a computer fighter shoots: %s (%d left, up to %.0f damage)" % [Gear.PARTS.ranged[side].name, left, most])
		m.bots.clear()
		fs[0].info.bot = false
		if side == 3:
			fs[0].ammo = 3
			fs[0].equip(true)
			fs[0]._go(Fighter.IDLE)
			fs[0].stamina = 100
			_put(fs[0], Vector3(-16, 0.05, 2.5), 0)
			_put(fs[1], Vector3(-16, 0.05, -6), 180)
			await _steps(5)
			_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
			await _steps(90)
			_check(fs[0].ammo == 3 and fs[0].drawing(), "the crossbow waits while you hold")
			# put the crosshair on the enemy's chest, wherever the camera sits
			var seat := PlayerView.seat_of()
			var way := Vector3.FORWARD
			for i in 5:
				var eye: Vector3 = fs[0].global_position + Vector3.UP * seat.y + way.cross(Vector3.UP).normalized() * seat.x
				way = (fs[1].global_position + Vector3.UP * 1.1 - eye).normalized()
			fs[0].set_input(Vector2.ZERO, atan2(-way.x, -way.z), asin(way.y), 0, fs[0]._presses.duplicate())
			await _steps(30)
			_check(fs[0].ammo == 2 and fs[1].hp < 80, "and shoots when you let go (%.0f damage)" % (100 - fs[1].hp))
		Game.leave()
		await _steps(3)


func _fair() -> void:
	for kind in ["four teams", "each alone", "two teams as they start"]:
		if _args.has("only") and not kind.begins_with(_args.only):
			continue
		var on_people := 0.0
		var on_bots := 0.0
		var after := [0, 0] # how often a bot is after a bot, after a person
		for round_no in 5:
			Game.start_local()
			for i in 2:
				Game._req_add("pad%d" % (i + 4), Gear.PRESETS[0])
			for i in 6:
				Game.add_bot_of(1)
			Game.fixed_seed = 21 + round_no
			Game.set_teams(kind != "each alone")
			if kind == "four teams":
				for i in 8:
					Game.slots[i].team = i / 2
			Game.start_fight()
			await _steps(3)
			var m: Match = Game.match_node
			for v in m.views:
				v.dev = ""
			m.clock = 10.0
			for i in 60 * 14:
				await get_tree().physics_frame
				for b: Bot in m.bots:
					if b.target:
						after[0 if b.target.info.bot else 1] += 1
				for f: Fighter in m.fighters.values(): # nobody dies, so it stays eight
					if f.info.bot:
						on_bots += 100 - f.hp
					else:
						on_people += 100 - f.hp
					if f.state != Fighter.DEAD:
						f.hp = 100
			Game.leave()
			await _steps(3)
		var share := 100.0 * on_people / maxf(on_people + on_bots, 1.0)
		var chased: float = 100.0 * after[1] / maxf(after[0] + after[1], 1.0)
		_check(chased < 45.0 and on_bots > 100.0, "%s: bots are after one of the two people %.0f%% of the time; they take %.0f%% of the damage (standing still)" % [kind, chased, share])


func _heft() -> void:
	var base := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0}
	var hammer: Dictionary = base.merged({"handle": 1, "head": 3}, true)
	for c in [["hammer", hammer, 0.8, 16.0, true], ["hammer, hit early", hammer, 0.1, 16.0, false], ["hammer, heavy blow", hammer, 0.8, 32.0, false], ["short sword", base, 0.8, 16.0, false]]:
		var fs := await _start(c[1], base)
		_put(fs[0], Vector3(-16, 0.05, 6), 0)
		_put(fs[1], Vector3(-16, 0.05, 1), 180)
		_press(fs[0], Dev.LIGHT)
		await _steps(2)
		while fs[0].state == Fighter.ATTACK and fs[0].state_t < fs[0].st.windup * c[2]:
			await _steps(1)
		Game.match_node.strike(fs[1], fs[0], c[3], fs[1].global_position, 1.0)
		_check((fs[0].state == Fighter.ATTACK) == c[4] and fs[0].hp < 95.0, "%s: %s" % [c[0], "keeps swinging, but it hurts" if c[4] else "is stopped"])
		Game.leave()
		await _steps(3)
	for extra in [2, 0]:
		var fs := await _start(base.merged({"extra": extra}, true), base)
		_put(fs[0], Vector3(-16, 0.05, 2), 0)
		_put(fs[1], Vector3(-16, 0.05, 0), 180)
		for i in 2:
			_press(fs[1], -1, Vector2.ZERO, 1 << Dev.BLOCK)
			fs[1]._go(Fighter.BLOCK)
			fs[1].stamina = 100.0
			Game.match_node.strike(fs[0], fs[1], 15.0, fs[0].global_position, 1.0)
			if i == 0:
				_check((fs[1].state == Fighter.STUN) == (extra == 2), "blocking a sword with%s" % (" a chain: tangled" if extra == 2 else "out a chain: nothing special"))
			else:
				_check(fs[1].state == Fighter.BLOCK, "not twice in a row")
		Game.leave()
		await _steps(3)


## A fresh round in the original courtyard, without cameras or computer fighters.
func _round(gear_a: Dictionary, gear_b: Dictionary, look := "snow") -> Array:
	Game.leave()
	await _steps(3)
	Game.fixed_look = look
	var fs := await _start(gear_a, gear_b)
	for v in Game.match_node.views:
		v.dev = ""
		v.set_physics_process(false)
	return fs


## `a` strikes `b`, who raises the guard `early` seconds before the blow lands. Returns what b lost.
func _duel_blow(a: Fighter, b: Fighter, button: int, early: float, twice := false) -> float:
	b.hp = 100
	_put(a, Vector3(-16, 0.05, 2), 0)
	_put(b, Vector3(-16, 0.05, 0.4), 180)
	await _steps(60)
	_press(a, button)
	await _steps(2)
	var lands: float = a.st.windup * Fighter.heavy_time(a.st, button == Dev.HEAVY)
	if twice:
		_press(b, Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
	while a.state == Fighter.ATTACK and a.state_t < lands - early:
		await _steps(1)
	_press(b, Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
	for i in 40:
		await _steps(1)
		if a.state == Fighter.STUN or b.hp < 100:
			break
	return 100.0 - b.hp


func _slid(f: Fighter, from: Vector3) -> float:
	return (f.global_position - from).slide(Vector3.UP).length()


func _dangers() -> void:
	var sword := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 0, "ranged": 2}
	var hammer: Dictionary = sword.merged({"handle": 1, "head": 3, "ranged": 0}, true)
	var chain: Dictionary = sword.merged({"extra": 2, "ranged": 0}, true)
	# parrying
	var fs := []
	for c in [["sword", sword, Dev.LIGHT], ["heavy hammer", hammer, Dev.HEAVY], ["chain", chain, Dev.LIGHT]]:
		fs = await _round(c[1], sword)
		var lost := 99.0
		for early in ([0.1] if c[0] != "chain" else [0.1, 0.0, -0.1, -0.2]): # its head arrives when it arrives
			lost = await _duel_blow(fs[0], fs[1], c[2], early)
			if lost == 0.0 and fs[0].state == Fighter.STUN:
				break
		_check(lost == 0.0 and fs[0].state == Fighter.STUN and fs[1].state == Fighter.BLOCK, "%s: parried (lost %.1f)" % [c[0], lost])
		if c[0] == "heavy hammer":
			_press(fs[1], Dev.LIGHT)
			await _steps(40)
			_check(fs[0].hp < 100.0, "and there is time to strike back (%.1f)" % (100.0 - fs[0].hp))
			lost = await _duel_blow(fs[0], fs[1], c[2], 0.4)
			_check(lost > 0.0 and fs[0].state != Fighter.STUN, "too early is an ordinary block (lost %.1f)" % lost)
	fs = await _round(sword, sword)
	var spam := await _duel_blow(fs[0], fs[1], Dev.LIGHT, 0.1, true)
	_check(spam > 0.0, "hammering the block button does not parry (lost %.1f)" % spam)
	var m: Match = Game.match_node
	fs[1].hp = 100.0
	_put(fs[0], Vector3(-16, 0.05, 6), 0)
	_put(fs[1], Vector3(-16, 0.05, -2), 180)
	await _steps(40)
	Game.event.rpc("arrow", [900, fs[0].id, Vector3(-16, 1.3, 5), Vector3(0, 0.6, -30), 25.0, 6])
	await _steps(6)
	_press(fs[1], Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
	await _steps(45)
	_check(fs[1].hp == 100.0 and fs[0].hp < 100.0, "a parried arrow flies back to the archer (%.0f)" % (100.0 - fs[0].hp))

	# spikes and fire
	var spikes: Vector3 = m.arena.zones.filter(func(z): return z.kind == "spikes")[1].frame.origin
	var fire: Vector3 = m.arena.zones.filter(func(z): return z.kind == "fire")[1].frame.origin
	var got := []
	for shoved in [false, true]:
		for f in fs:
			f.hp = 100.0
			f.pushed_age = 9.0
			f.spike_wait = 0.0
		_put(fs[1], spikes + Vector3(1.9, 0.05, 0), -90)
		_put(fs[0], spikes + Vector3(3.2, 0.05, 0), 90)
		await _steps(5)
		if shoved:
			_press(fs[0], Dev.SHOVE)
			await _steps(25)
		else:
			_press(fs[1], -1, Vector2(0, 1))
			fs[1].in_yaw = -PI * 0.5
			while fs[1].hp == 100.0 and fs[1].state_t < 2.0:
				await _steps(1)
		got.append(100.0 - fs[1].hp)
	_check(got[0] > 5 and got[0] < 12 and got[1] > 28, "spikes: %.0f walking in, %.0f shoved in" % got)
	fs[1].hp = 100.0
	_put(fs[1], fire + Vector3(0, 0.05, 0), 0)
	_put(fs[0], Vector3(-16, 0.05, 5), 0)
	await _steps(5)
	var alight: bool = fs[1].burning > 0.0
	_put(fs[1], Vector3(-16, 0.05, -4), 0)
	await _steps(260)
	_check(alight and fs[1].burning == 0.0 and fs[1].hp < 95.0 and fs[1].hp > 75.0, "fire burns for a while (lost %.0f)" % (100.0 - fs[1].hp))
	fs[1].burning = 2.5
	fs[1].stamina = 100.0
	_press(fs[1], Dev.DODGE, Vector2(0, 1))
	await _steps(25)
	_press(fs[1], -1)
	_check(fs[1].burning == 0.0, "rolling puts it out")
	fs[1].hp = 2.0
	fs[1].burning = 2.0
	fs[1].burnt_by = fs[0].id
	fs[0].stamina = 10.0
	await _steps(35)
	_check(fs[1].state == Fighter.DEAD and m.beaten.get(fs[0].id, []) == [fs[1].id] and fs[0].stamina > 90.0, "burning to death counts for whoever pushed them in")

	# powder barrels
	for how in ["walk", "shove", "arrow", "wall"]:
		fs = await _round(sword, sword)
		m = Game.match_node
		var keg: Prop = m.arena.props.filter(func(p): return p.powder)[0]
		var other: Prop = m.arena.props.filter(func(p): return p.powder)[1]
		_put(fs[0], Vector3(-16, 0.05, 1.3) if how != "wall" else Vector3(9, 0.05, 0), 0)
		_put(fs[1], Vector3(-16, 0.05, -4.5), 180)
		await _steps(3) # out of the way first
		keg.global_position = Vector3(-16, 0.61, 0) if how != "wall" else Vector3(11.4, 0.61, 0)
		await _steps(3)
		match how:
			"walk":
				_press(fs[0], -1, Vector2(0, -1))
				await _steps(120)
				_check(not keg.gone and m.fuses.is_empty(), "walking into a powder barrel is harmless")
			"shove":
				other.global_position = Vector3(-18, 0.61, -3)
				_press(fs[0], Dev.SHOVE)
				await _steps(20)
				_press(fs[0], -1, Vector2(0, 1))
				await _steps(120)
				_check(keg.gone and fs[1].hp < 90.0 and fs[0].hp == 100.0, "shoved at somebody it explodes there (%.0f, me %.0f)" % [100.0 - fs[1].hp, 100.0 - fs[0].hp])
				_check(other.gone, "and sets off the next one")
			"arrow":
				Game.event.rpc("arrow", [901, fs[1].id, Vector3(-16, 0.8, -3), Vector3(0, 0.6, 30), 25.0, 6])
				await _steps(15)
				_check(keg.gone and fs[0].hp < 80.0, "an arrow sets it off at once (%.0f)" % (100.0 - fs[0].hp))
			"wall":
				var brick := -1
				for i in m.arena.blocks.size():
					if m.arena.blocks[i].node.position.distance_to(Vector3(10.5, 0.75, 0)) < 0.2:
						brick = i
				m.light(keg, fs[1].id, 0.1)
				await _steps(20)
				_check(m.arena.blocks[brick].hp <= 0.0 and fs[0].hp == 100.0, "it blows walls apart, and they shield you")

	# ice: hard to stop on
	var ran := []
	var flew := []
	for spot in [Vector3(-16, 0.05, 2), Vector3(-7, 0.05, 12)]:
		fs = await _round(sword, sword)
		_put(fs[1], Vector3(16, 0.05, 3), 0)
		_put(fs[0], spot, 90)
		await _steps(3)
		fs[0].velocity = Vector3(-6, 0, 0)
		var from: Vector3 = fs[0].global_position
		await _steps(80)
		ran.append(_slid(fs[0], from))
		var at: Vector3 = spot + Vector3(-1.2, 0, 0)
		_put(fs[0], spot, 90)
		_put(fs[1], at, -90)
		await _steps(3)
		_press(fs[0], Dev.SHOVE)
		await _steps(80)
		flew.append(_slid(fs[1], at))
	_check(ran[1] > ran[0] * 2.5 and flew[1] > flew[0] * 1.4, "ice: stopping takes %.1f m instead of %.1f, a shove sends you %.1f m instead of %.1f" % [ran[1], ran[0], flew[1], flew[0]])

	# rain
	fs = await _round(sword, sword, "rain")
	m = Game.match_node
	_check(m.arena.zones.all(func(z): return z.kind not in ["fire", "ice"]), "rain puts out the fires")
	for f in fs:
		f.hp = 100.0
	_put(fs[0], Vector3(-16, 0.05, 2), 0)
	_put(fs[1], Vector3(16, 0.05, 2), 0)
	m._next_bolt = 0.0
	await _steps(2)
	_check(m.omens.size() == 1 and fs[0].hp + fs[1].hp == 200.0, "lightning gives a warning")
	await _steps(85)
	_check(fs[0].hp + fs[1].hp < 185.0, "and strikes whoever stays (%.0f)" % (200.0 - fs[0].hp - fs[1].hp))
	Game.leave()
	await _steps(3)

	# every generated arena has its dangers, away from the starting places
	var short := []
	var all := 0
	for big in [false, true]:
		for number in range(1, 41):
			var a := Arena.new()
			a.seed_no = number
			a.big = big
			a.look = ["snow", "sun", "garden", "christmas"][number % 4]
			add_child(a)
			var n := {"spikes": 0, "fire": 0, "ice": 0, "water": 0}
			for z in a.zones:
				n[z.kind] = n.get(z.kind, 0) + 1
			all += n.spikes + n.fire
			n.powder = a.props.filter(func(p): return p.powder).size()
			var safe: bool = a.spawns.all(func(p): return not a.zone_at(p, ["spikes", "fire"], 0.8))
			if n.spikes < 4 or n.fire < 2 or n.powder < 2 or not safe or a.look in Arena.FROZEN and n.ice < 1:
				short.append([number, big, a.look, n, safe])
			a.free()
	print("  note  dangers per arena: %.1f" % (all / 80.0))
	_check(short.is_empty(), "80 generated arenas all have dangers, none where people start %s" % str(short))


## How far a shove sends somebody, and how high they get.
func _flight(fs: Array, twist: String) -> Vector2:
	Game.twist = twist
	for f in fs:
		f.hp = 100.0
	var spot := Vector3(-16, 0.05, 2)
	_put(fs[0], spot, 90)
	_put(fs[1], spot + Vector3(-1.2, 0, 0), -90)
	await _steps(30)
	fs[1]._streak = 0
	_press(fs[0], Dev.SHOVE)
	var far := 0.0
	var high := 0.0
	for i in 120:
		await _steps(1)
		far = maxf(far, _slid(fs[1], spot + Vector3(-1.2, 0, 0)))
		high = maxf(high, fs[1].global_position.y)
	return Vector2(far, high)


func _twists() -> void:
	var sword := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 1, "armor": 1, "ranged": 1}
	# how often
	var seen := {}
	var last := ""
	var again := 0
	var plain := 0
	var bag := []
	var order := []
	for i in 3000:
		var t := Twists.pick("surprise", last, plain, bag)
		if t:
			order.append(t)
		plain = 0 if t else plain + 1
		seen[t] = seen.get(t, 0) + 1
		if t and t == last:
			again += 1
		if t:
			last = t
	_check(seen.size() == 6 and absf(1.0 - seen[""] / 3000.0 - 0.38) < 0.04 and again == 0, "a bit more than one round in three, never the same twist twice in a row %s" % seen)
	var full := range(order.size() / 5).all(func(k): return Twists.INFO.keys().all(func(t): return t in order.slice(k * 5, k * 5 + 5)))
	_check(full, "all five come before one comes again (%s ...)" % [order.slice(0, 10)])
	Game._twist_bag = ["moon"]
	Game._last_twist = "bouncy"
	Game._save_settings()
	Game._twist_bag = []
	Game.load_settings()
	_check(Game._twist_bag == ["moon"] and Game._last_twist == "bouncy", "and that is remembered after closing the game")
	Game.choose_look("rain")
	Game.choose_twist("moon")
	Game.set_health(3)
	Game.fixed_look = ""
	Game.fixed_twist = "never"
	Game.health = 0
	Game.load_settings()
	_check(Game.fixed_look == "rain" and Game.fixed_twist == "moon" and Game.health == 3, "weather, twist and health are remembered too")
	Game.choose_look("sun")
	Game.choose_twist("never")
	var strong := await _round(sword, sword)
	_check(strong[0].hp == 200.0 and strong[0].max_hp == 200.0, "very high health: 200 points")
	Game.set_health(0)
	_check(Twists.pick("never", "") == "" and Twists.pick("always", "moon") not in ["", "moon"] and Twists.pick("glass", "glass") == "glass", "never, always, and a chosen one")
	# whole matches, one round after the other
	for choice in ["always", "surprise"]:
		Game.fixed_twist = choice
		await _round(sword, sword)
		var came := []
		for i in 24:
			came.append(Game.twist)
			Game.finish_round(Game.slots[i % 2].id)
			await _steps(2)
			for s in Game.slots.duplicate():
				Game._req_loadout(s.id, s.loadout, true)
			await _steps(2)
		var gap := 0
		var longest := 0
		for t in came:
			gap = 0 if t else gap + 1
			longest = maxi(longest, gap)
		_check(longest == 0 if choice == "always" else longest <= 3, "24 rounds with %s: at most %d in a row without a twist %s" % [choice, longest, came])
	Game.fixed_twist = "never"
	var card: Button = get_parent()._twist_card()
	var shown := []
	for i in Twists.all_choices().size():
		card.pressed.emit()
		shown.append(Game.fixed_twist)
	card.free()
	_check(shown.has("moon") and shown.size() == 8 and Twists.all_choices().all(func(t): return t in shown), "the lobby card goes through every twist %s" % [shown])
	Game.fixed_twist = "never"
	var fs := await _round(sword, sword)
	var usual := await _flight(fs, "")
	var jumps := []
	for t in ["", "moon"]:
		Game.twist = t
		_put(fs[0], Vector3(-16, 0.05, 5), 0)
		await _steps(10)
		_press(fs[0], Dev.JUMP)
		var top := 0.0
		for i in 150:
			await _steps(1)
			top = maxf(top, fs[0].global_position.y)
		jumps.append(top)
	_check(jumps[1] > jumps[0] * 2.3 and fs[0].grounded, "moon: jumps %.1f m instead of %.1f" % [jumps[1], jumps[0]])
	# room to fly: along the open side of the courtyard
	var moon := await _flight(fs, "moon")
	var bounced := await _flight(fs, "bouncy")
	_check(moon.y > 0.4 and moon.x > usual.x * 1.2, "moon: a shove sends you %.1f m far and %.1f m up, not %.1f" % [moon.x, moon.y, usual.x])
	_check(bounced.x > usual.x * 1.2 and _slid(fs[1], Vector3(-21, 0, 2)) > 1.0, "bouncy: %.1f m, into the wall and back again" % bounced.x)
	# glass
	Game.twist = "glass"
	var m: Match = Game.match_node
	fs[1].hp = 100.0
	_put(fs[1], Vector3(-16, 0.05, 0), 180)
	_put(fs[0], Vector3(-16, 0.05, 1.5), 0)
	await _steps(30)
	fs[1].take_hit(3.0, fs[0].global_position, 1.0, 0.0, 0.0, false)
	fs[1].take_hit(8.0, fs[0].global_position, 1.0, 0.0, 0.0, false)
	_put(fs[1], Vector3(-16, 0.05, 0), 180)
	fs[1].state = Fighter.BLOCK
	m.strike(fs[0], fs[1], 17.0, fs[0].global_position, 1.0)
	_check(fs[1].hp > 75.0, "glass: shoves, spikes you wade into and blocked blows do not break you (%.0f)" % fs[1].hp)
	fs[1].state = Fighter.IDLE
	m.strike(fs[0], fs[1], 12.0, fs[0].global_position, 1.0)
	_check(fs[1].state == Fighter.DEAD, "one proper hit does")
	# big heads
	Game.fixed_twist = "heads"
	fs = await _round(sword, sword)
	var hurt := []
	for t in ["", "heads"]:
		Game.twist = t
		fs[1].hp = 100.0
		_put(fs[0], Vector3(-16, 0.05, 2), 0)
		_put(fs[1], Vector3(-16, 0.05, 0.4), 180)
		await _steps(10)
		_press(fs[0], Dev.LIGHT, Vector2(0, -1))
		await _steps(50)
		hurt.append(100.0 - fs[1].hp)
	_check(hurt[1] > hurt[0] * 1.25 and fs[0].rig._head.scale.x > 2.0, "big heads: a chop does %.0f instead of %.0f" % [hurt[1], hurt[0]])
	# hammers, and your own gear afterwards
	Game.fixed_twist = "hammers"
	fs = await _round(sword, sword)
	_check(fs.all(func(f): return f.info.loadout.head == 3 and f.side_st.is_empty() and f.info.loadout.offhand == 1), "hammer time: a hammer for everybody")
	Game.finish_round(fs[0].id)
	await _steps(3)
	_check(Game.phase == "craft" and Game.slots.all(func(s): return s.loadout.head == 0 and s.loadout.ranged == 1 and not s.has("crafted")), "and your own weapon back afterwards")
	Game.fixed_twist = "never"
	if _args.has("dir"):
		for t in Twists.INFO:
			Game.fixed_twist = t
			fs = await _round(Gear.PRESETS[0], Gear.PRESETS[2], "sun")
			m = Game.match_node
			m.clock = 1.0
			for v in m.views:
				v._intro = 0.0
			await _steps(40)
			await _shot("twist_" + t)


func _quake() -> void:
	var sword := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 0, "ranged": 0}
	var tripped := [0, 0]
	var quakes := 6
	for n in quakes:
		var fs := await _round(sword, sword, "garden")
		var m: Match = Game.match_node
		var decks := func(): return m.arena.decks.filter(func(d): return d.down).size()
		_put(fs[0], Vector3(-16, 0.05, 5), 0)
		_put(fs[1], Vector3(-18, 0.05, 5), 0)
		m._next_quake = 0.0
		await _steps(2)
		_press(fs[1], -1, Vector2.ZERO, 1 << Dev.SNEAK)
		var crates := m.arena.props.map(func(p): return p.global_position)
		await _steps(110)
		var calm: bool = decks.call() == 0 and m.arena.lanterns.all(func(l): return not l.down)
		var doomed: Array = m._doomed.duplicate()
		var warned: bool = doomed.all(func(i): return m.threat(m.arena.decks[i].node.global_position * Vector3(1, 0, 1)) != Vector3.INF)
		var stood := [false, false]
		for i in 210:
			for k in 2: # up and down, one of them sneaking
				_press(fs[k], -1, Vector2(0, -1 if i / 40 % 2 == 0 else 1), (1 << Dev.SNEAK) if k == 1 else 0)
			await _steps(1)
			for k in 2:
				if fs[k].state == Fighter.STUN and not stood[k]:
					stood[k] = true
					tripped[k] += 1
			if n == 0 and i == 80 and _args.has("dir"):
				await _picture(m, Vector3(0, 0, 0), Vector3(12, 9, 14), "quake_wide")
		var lit := m.arena.zones.filter(func(z): return z.kind == "fire").size()
		var down := m.arena.lanterns.filter(func(l): return l.down)
		var moved := 0
		for i in crates.size():
			if crates[i].distance_to(m.arena.props[i].global_position) > 0.3:
				moved += 1
		if n > 0:
			continue
		_check(calm and warned, "first only a warning, and the platforms that will fall can be told")
		_check(decks.call() == doomed.size() and doomed.size() > 0, "then %d platforms come down" % doomed.size())
		_check(moved > 5 and m.fuses.is_empty(), "%d of %d crates tumble, no barrel goes off by itself" % [moved, crates.size()])
		_check(down.size() == 2 and lit > 2, "two lanterns fall over and burn (%d fires)" % lit)
		_check(fs[0].hp == 100.0 and fs[1].hp == 100.0, "in the open the shaking itself hurts nobody")
		if _args.has("dir"):
			var at: Vector3 = down[0].node.global_position * Vector3(1, 0, 1)
			await _picture(m, at, Vector3(0.5, 5.5, 2.5), "quake_lantern")
			await _picture(m, Vector3(10.5, 1, 0), Vector3(5, 2.0, 3.0), "quake_wall")
		var brick := -1
		for i in m.arena.blocks.size():
			if m.arena.blocks[i].node.position.distance_to(Vector3(10.5, 0.75, 0)) < 0.2:
				brick = i
		_put(fs[0], Vector3(11.5, 0.05, 0), 90)
		for i in 5:
			_press(fs[0], Dev.LIGHT)
			await _steps(50)
		_check(m.arena.blocks[brick].hp <= 0.0, "a sword breaks a cracked wall")
		for i in 12: # until nothing is left to fall
			m._quake = -1.0
			m._next_quake = 0.0
			for f in fs:
				f.hp = 100.0
			await _steps(310)
		_check(decks.call() == m.arena.decks.size() and m.arena.lanterns.all(func(l): return l.down), "after many of them everything is down, and nothing breaks")
	_check(tripped[0] >= 2 and tripped[1] == 0, "running you stumble (%d of %d), sneaking never" % [tripped[0], quakes])


func _picture(m: Match, at: Vector3, from: Vector3, file: String) -> void:
	m.views[1].visible = false
	(m.views[0].get_parent() as GridContainer).columns = 1
	m.views[0].set_process(false)
	var cam := Camera3D.new()
	m.views[0]._view.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(at + from, at)
	await _steps(3)
	await _shot(file)
	cam.queue_free()


## The list of defeats in the corner, and the last one of a team.
func _feed() -> void:
	Game.start_local()
	Game.add_player("kbm")
	for i in 5:
		Game.add_bot()
	await _steps(3)
	Game.rename(Game.slots[0].id, "Davide")
	Game.set_teams(true)
	Game.begin()
	for s in Game.my_slots():
		Game.send_loadout(s.id, s.loadout, true)
	await _steps(3)
	var m: Match = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	var v: PlayerView = m.views[0]
	v.dev = ""
	v._intro = 0.0
	var me := v.fighter
	var mates: Array = m.fighters.values().filter(func(f): return f != me and f.is_friend(me))
	var foes: Array = m.fighters.values().filter(func(f): return not f.is_friend(me))
	_check(mates.size() == 2 and foes.size() == 3, "three against three")
	var i := 0
	for f in m.fighters.values():
		_put(f, Vector3(-19 + i * 1.5, 0.05, 6), 0)
		i += 1
	await _steps(3)
	_check(m.feed.is_empty() and v._alone_t <= 0.0, "nothing to tell yet")
	m.strike(me, foes[0], 999.0, me.global_position, 1.0)
	await _steps(2)
	var last := func() -> Array: return m.feed[-1].slice(1) if m.feed else []
	_check(m.feed.size() == 1 and last.call() == [foes[0], me, String(Gear.part(me.info.loadout, "head").name).to_lower()], "you defeated somebody, with your weapon: %s" % last.call()[2])
	mates[0].hp = 1.0
	mates[0].burning = 2.0
	mates[0].burnt_by = foes[1].id
	mates[0]._scorch_t = 9.0
	await _steps(2)
	_check(m.feed.size() == 2 and last.call() == [mates[0], foes[1], "fire"], "sent into a fire")
	_check(not v._alone, "one teammate is still there")
	m._hurt(mates[1], 999.0, Vector3.ZERO, 1.0, 0.0, 0.0, "SPIKED!", false)
	await _wait(0.2)
	_check(m.feed.size() == 3 and last.call() == [mates[1], null, "spikes"], "walked into spikes by themselves")
	_check(v._alone and v._alone_t > 3.0 and not m.over, "you are told that you are the last one")
	if _args.has("dir"):
		await _shot("feed")
	m.strike(foes[2], me, 999.0, foes[2].global_position, 1.0)
	await _wait(0.3)
	_check(m.feed.size() == 4 and m.over and last.call()[1] == foes[2] and not v._alone, "the last defeat is told too")
	await _wait(0.5)
	_check(m.feed.size() == 4, "each only once")
	Game.leave()
	await _steps(3)


## Weapons on a chain: tap, whirl, let go.
func _whirl() -> void:
	var base := {"handle": 1, "material": 2, "offhand": 0, "armor": 2, "ranged": 0, "extra": 2}
	for head in [0, 3, 4]:
		var g: Dictionary = base.merged({"head": head}, true)
		var what: String = Gear.PARTS.head[head].name
		var after := []
		var harm := []
		for case in [["tap", 1.2, 0], ["tap", 2.0, 0], ["tap", 3.8, 0], ["whirl", 1.0, 20], ["whirl", 2.5, 20], ["strike", 1.2, 14], ["strike", 3.1, 14], ["full", 3.1, 100], ["far", 4.6, 100]]:
			var fs := await _round(g, Gear.PRESETS[0], "sun")
			_put(fs[0], Vector3(-16, 0.05, 5), 0)
			_put(fs[1], Vector3(-16, 0.05, 5 - case[1]), 180)
			await _steps(10)
			var t := 0
			if case[0] == "tap":
				_press(fs[0], Dev.LIGHT)
			else:
				_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
				if case[0] != "whirl":
					if case[0] in ["full", "far"]: # out of the way while it goes round
						_put(fs[1], Vector3(16, 0.05, 5), 180)
					await _steps(case[2])
					fs[1].hp = 100.0
					_put(fs[1], Vector3(-16, 0.05, 5 - case[1]), 180)
					_press(fs[0], -1)
			while fs[1].hp >= 100.0 and t < 100:
				await _steps(1)
				t += 1
			after.append(snappedf(t / 60.0, 0.01))
			harm.append(roundi(100.0 - fs[1].hp))
			_press(fs[0], -1)
		print("  note  %s: after %s s, damage %s" % [what, after, harm])
		_check(harm[0] > 0 and harm[1] > 0 and harm[2] == 0 and after[0] < 0.5, "%s: a tap is quick and short" % what)
		_check(harm[3] > 0 and harm[4] > 0 and harm[3] < harm[7] * 0.4, "%s: the whirl hits all around, lightly" % what)
		_check(harm[5] > 0 and harm[6] > 0 and after[6] < 0.35 and harm[7] > harm[6] * 1.3, "%s: letting go strikes far, harder after a long whirl" % what)
		_check(harm[8] == 0, "%s: not farther than the circle says" % what)
	# not even a heavy blow pushes through
	var brute := await _round(base.merged({"head": 4}, true), {"handle": 1, "head": 3, "material": 2, "offhand": 0, "armor": 3, "ranged": 0, "extra": 3}, "sun")
	_put(brute[0], Vector3(-16, 0.05, 5), 0)
	_put(brute[1], Vector3(16, 0.05, 5), 180)
	_press(brute[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
	await _steps(30)
	_put(brute[1], Vector3(-16, 0.05, 3), 180)
	_press(brute[1], Dev.HEAVY)
	await _steps(60)
	_check(brute[0].hp >= 100.0 and brute[1].hp < 100.0, "a heavy hammer does not push through the whirl (%.0f, %.0f)" % [brute[0].hp, brute[1].hp])
	# nobody walks in, breath runs out, and it can be called off
	var g: Dictionary = base.merged({"head": 4}, true)
	var fs := await _round(g, Gear.PRESETS[0], "sun")
	_put(fs[0], Vector3(-16, 0.05, 5), 0)
	_put(fs[1], Vector3(-16, 0.05, -1), 180)
	_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
	await _steps(30)
	_check(fs[0].whirling() and fs[0]._ring.visible and fs[0]._spot.visible, "the circle and the mark are on the ground")
	var close := 9.0
	fs[1].in_yaw = PI
	for i in 90:
		fs[1].set_input(Vector2(0, -1), PI, 0.0, 0, fs[1]._presses)
		await _steps(1)
		close = minf(close, fs[1].global_position.distance_to(fs[0].global_position))
	_check(close > 1.6 and fs[1].hp < 100.0, "walking into it: kept %.1f m away, %.0f health left" % [close, fs[1].hp])
	_put(fs[1], Vector3(16, 0.05, 5), 180)
	var t := 0
	while fs[0].whirling() and t < 400:
		await _steps(1)
		t += 1
	_check(t < 300 and fs[0].dir == Fighter.LASH and fs[0].stamina < 1.0, "out of breath, the head flies off (%.1f s)" % ((t + 120) / 60.0))
	await _steps(60)
	_check(fs[0].state == Fighter.IDLE and not fs[0]._ring.visible, "and that is the end of it")
	for b in [Dev.BLOCK, Dev.DODGE]:
		fs[0].stamina = 100.0
		_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
		await _steps(30)
		_press(fs[0], b, Vector2.ZERO, (1 << Dev.LIGHT) | (1 << b))
		await _steps(2)
		_check(fs[0].state == (Fighter.BLOCK if b == Dev.BLOCK else Fighter.DODGE), "called off with a %s" % ("block" if b == Dev.BLOCK else "dodge"))
		_press(fs[0], -1)
		await _steps(50)
	if not _args.has("dir"):
		return
	var m: Match = Game.match_node
	for v in m.views:
		v.visible = v == m.views[0]
		v.set_process(false)
	(m.views[0].get_parent() as GridContainer).columns = 1
	var cam := Camera3D.new()
	m.views[0]._view.add_child(cam)
	cam.fov = 60
	cam.make_current()
	var sheet := Image.create(5 * 384, 3 * 300, false, Image.FORMAT_RGBA8)
	_put(fs[0], Vector3(-16, 0.05, 5), 0)
	_put(fs[1], Vector3(-16, 0.05, 1.2), 180)
	fs[0].stamina = 100.0
	_press(fs[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.LIGHT)
	for c in 15:
		if c == 10:
			_press(fs[0], -1)
		await _steps(5 if c < 10 else 4)
		await get_tree().process_frame
		var at: Vector3 = fs[0].shown_position() + Vector3.UP * 1.0
		cam.look_at_from_position(at + (Vector3(1.6, 1.9, 4.6) if c < 5 else Vector3(5.0, 0.9, -1.5)), at + Vector3(0, 0, -1.2))
		await RenderingServer.frame_post_draw
		var img: Image = m.views[0]._view.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var h := img.get_height()
		img = img.get_region(Rect2i(int(img.get_width() * 0.5 - h * 0.64), 0, int(h * 1.28), h))
		img.resize(384, 300)
		sheet.blit_rect(img, Rect2i(0, 0, 384, 300), Vector2i(c % 5 * 384, c / 5 * 300))
	sheet.save_png(String(_args.dir).path_join("whirl.png"))


## Raising the guard: the weapon stays the right way up and still, and a blow can be called off.
func _guard() -> void:
	var worst := {}
	var upside := {}
	for p in Gear.PRESETS.size():
		for shield in [0, 1]:
			var gear: Dictionary = Gear.PRESETS[p].merged({"offhand": shield}, true)
			var fs := await _round(gear, Gear.PRESETS[0], "sun")
			var f: Fighter = fs[0]
			_put(fs[1], Vector3(16, 0.05, 2), 0)
			var what := Gear.weapon_name(f.info.loadout) + (" + shield" if shield else "")
			worst[what] = 0.0
			upside[what] = 1.0
			for before in [-1, Dev.LIGHT, Dev.HEAVY]:
				for way in [Vector2.ZERO, Vector2(0, 1), Vector2(1, 0)]:
					_put(f, Vector3(-16, 0.05, 2), 0)
					f.stamina = 100.0
					await _steps(10)
					if before >= 0:
						_press(f, before, way)
						await _steps(20)
					_press(f, Dev.BLOCK, way, 1 << Dev.BLOCK)
					while f.state != Fighter.BLOCK:
						await _steps(1)
					await _steps(25)
					var last: Basis = f.rig._grip.global_basis.orthonormalized()
					for i in 25:
						await _steps(1)
						var now: Basis = f.rig._grip.global_basis.orthonormalized()
						worst[what] = maxf(worst[what], rad_to_deg(last.get_rotation_quaternion().angle_to(now.get_rotation_quaternion())))
						upside[what] = minf(upside[what], now.y.y)
						last = now
					_press(f, -1)
					await _steps(8)
	for what in worst:
		_check(worst[what] < 8.0 and upside[what] > 0.3, "%s: moves at most %.0f degrees a step, points up %.2f" % [what, worst[what], upside[what]])
	# a block while winding up calls the blow off, later it does not
	for late in [false, true]:
		var fs := await _round(Gear.PRESETS[1], Gear.PRESETS[1], "sun")
		var f: Fighter = fs[0]
		_put(f, Vector3(-16, 0.05, 2), 0)
		_put(fs[1], Vector3(-16, 0.05, 0.4), 180)
		await _steps(5)
		var full: float = f.stamina
		_press(f, Dev.LIGHT)
		await _steps(18 if late else 8)
		_press(f, Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
		await _steps(2)
		var at_once := f.state == Fighter.BLOCK
		await _steps(50)
		_check(at_once != late and (fs[1].hp < 100.0) == late, "a block %s (%.0f health left)" % ["too late: the blow lands" if late else "in time: guard up, no blow", fs[1].hp])
		_check(f.state == Fighter.BLOCK and (late or f.stamina < full - 3.0), "the guard is up afterwards, the stamina spent (%.0f)" % f.stamina)
	# holding the block and striking out of it is still a blow
	var pair := await _round(Gear.PRESETS[0], Gear.PRESETS[0], "sun")
	_put(pair[0], Vector3(-16, 0.05, 2), 0)
	_put(pair[1], Vector3(-16, 0.05, 0.4), 180)
	_press(pair[0], Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
	await _steps(20)
	_press(pair[0], Dev.LIGHT, Vector2.ZERO, 1 << Dev.BLOCK)
	await _steps(30)
	_check(pair[1].hp < 100.0, "striking out of the guard still works (%.0f)" % pair[1].hp)
	# with a controller, between two enemies who are about equally close
	Game.leave()
	await _steps(3)
	Game.start_local()
	Game._req_add("pad5", Gear.PRESETS[1])
	Game._req_add("test1", Gear.PRESETS[0])
	Game._req_add("test2", Gear.PRESETS[0])
	Game.begin()
	for s in Game.slots.duplicate():
		Game._req_loadout(s.id, s.loadout, true)
	Game.match_node.clock = 10.0
	await _steps(3)
	for v in Game.match_node.views:
		v.dev = ""
		v.set_physics_process(false)
	var three: Array = Game.match_node.fighters.values()
	_put(three[0], Vector3(-16, 0.05, 2), 0)
	_put(three[1], Vector3(-17.5, 0.05, 0), 0)
	_put(three[2], Vector3(-14.5, 0.05, 0), 0)
	_press(three[0], Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
	await _steps(20)
	var turned := 0.0
	for i in 60:
		three[1].global_position.z = 0.1 * (i % 4)
		three[2].global_position.z = 0.1 * ((i + 2) % 4)
		var yaw := three[0].rotation.y as float
		await _steps(1)
		turned = maxf(turned, absf(rad_to_deg(angle_difference(yaw, three[0].rotation.y))))
	_check(turned < 4.0, "keeps facing one of two (%.1f degrees a step)" % turned)


## Weather "ice": slippery everywhere, high and low, with skates on.
func _iced() -> void:
	var far := {}
	var high := {}
	var pushed := {}
	for look in ["sun", "ice"]:
		var fs := await _round(Gear.PRESETS[0].merged({"look": {"shoes": 1}}), Gear.PRESETS[2], look)
		var m: Match = Game.match_node
		var f: Fighter = fs[0]
		_put(fs[1], Vector3(16, 0.05, 12), 0)
		var skates := int(f.rig._look.shoes) == Wardrobe.SKATES
		_check(skates == (look == "ice"), "%s: %s" % [look, "skates for everybody" if skates else "own shoes"])
		var deck: Dictionary = m.arena.decks[0]
		for d in m.arena.decks:
			if maxf(d.size.x, d.size.z) > maxf(deck.size.x, deck.size.z):
				deck = d
		var b: Node3D = deck.node
		var along: Vector3 = b.global_basis.x if deck.size.x > deck.size.z else b.global_basis.z
		for high_up in [false, true]:
			var at: Vector3 = b.global_position + along * 2.0 + Vector3.UP * 0.25 if high_up else Vector3(-16, 0.05, 2)
			var way := -along if high_up else Vector3.LEFT
			if high_up:
				for p in m.arena.props:
					p.global_position += Vector3.UP * 40.0
					p.freeze = true
			_put(f, at, 0)
			await _steps(20)
			f.velocity = way * 5.0
			at = f.global_position
			await _steps(60)
			(high if high_up else far)[look] = _slid(f, at)
			_check(absf(f.global_position.y - at.y) < 0.3, "still at the same height (%.1f)" % f.global_position.y)
		var keg: Prop = m.arena.props[0]
		keg.freeze = false
		keg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-16, 0.62, -4))
		await _steps(20)
		var from := keg.global_position
		keg.shove(f.id, Vector3(0, 0, 1) * 40.0 * 4.0)
		await _steps(60)
		pushed[look] = (keg.global_position - from).length()
	_check(far.ice > far.sun * 2.5, "on the ground you slide %.1f m instead of %.1f" % [far.ice, far.sun])
	_check(high.ice > high.sun * 2.5, "on a walkway you slide %.1f m instead of %.1f" % [high.ice, high.sun])
	_check(pushed.ice > pushed.sun * 1.5, "a crate slides %.1f m instead of %.1f" % [pushed.ice, pushed.sun])


func _skate() -> void:
	var fs := await _round(Gear.PRESETS[0], Gear.PRESETS[2], "snow")
	var m: Match = Game.match_node
	var f: Fighter = fs[0]
	var start := Vector3.INF # room to skate: ice for ten metres, nothing in the way
	for x in range(-18, 19, 2):
		for z in range(-12, 15, 2):
			var free := range(0, 11).all(func(k): return m.arena.on_ice(Vector3(x, 0.05, z - k)))
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 0.6, z), Vector3(x, 0.6, z - 10))
			if free and start == Vector3.INF and not f.get_world_3d().direct_space_state.intersect_ray(ray):
				start = Vector3(x, 0.05, z)
	var turn_at := Vector3.INF # and room to turn right after four metres
	for x in range(-18, 13):
		for z in range(-12, 15):
			var free := range(0, 9).all(func(k): return m.arena.on_ice(Vector3(x, 0.05, z - k)) and (k > 4 or m.arena.on_ice(Vector3(x + k, 0.05, z - 7))))
			for d in range(0, 7):
				for way in [[Vector3(x, 0.6, z - d), Vector3(x + 6, 0.6, z - d)], [Vector3(x + d, 0.6, z), Vector3(x + d, 0.6, z - 9)]]:
					free = free and not f.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(way[0], way[1]))
			if free and turn_at == Vector3.INF:
				turn_at = Vector3(x, 0.05, z)
	_check(turn_at != Vector3.INF, "and to turn (%s)" % turn_at)
	_check(start != Vector3.INF, "there is room to skate (%s)" % start)
	_put(fs[1], Vector3(16, 0.05, 12), 0)
	var cam: Camera3D
	var sheet: Image
	if _args.has("dir"):
		for v in m.views:
			v.visible = v == m.views[0]
			v.set_process(false)
		(m.views[0].get_parent() as GridContainer).columns = 1
		cam = Camera3D.new()
		m.views[0]._view.add_child(cam)
		cam.fov = 36
		cam.make_current()
		sheet = Image.create(8 * 240, 4 * 260, false, Image.FORMAT_RGBA8)
	for row in 4: # from the side, from the front, letting go, sprinting
		_put(f, start, 0)
		await _steps(30)
		_press(f, -1, Vector2(0, -1), 1 << Dev.SPRINT if row == 3 else 0)
		await _steps(45)
		if row == 2:
			_press(f, -1)
			await _steps(12)
		var wide := 0.0
		var strokes := f.rig.strides()
		for c in 8:
			for i in 7:
				await _steps(1)
				for leg in [f.rig._leg_r, f.rig._leg_l]:
					wide = maxf(wide, absf(leg.rotation_degrees.z))
			if cam:
				await get_tree().process_frame
				var at := f.shown_position() + Vector3.UP * 0.9
				cam.look_at_from_position(at + (Vector3(0.6, 0.4, -4.6) if row == 1 else Vector3(4.3, 0.5, -1.6)), at)
				await RenderingServer.frame_post_draw
				var img: Image = m.views[0]._view.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var h := img.get_height()
				img = img.get_region(Rect2i(int(img.get_width() * 0.5 - h * 0.46), 0, int(h * 0.92), h))
				img.resize(240, 260)
				sheet.blit_rect(img, Rect2i(0, 0, 240, 260), Vector2i(c * 240, row * 260))
		if row == 2:
			_check(f.rig.skating() > 0.6 and wide < 25.0 and f.rig.strides() - strokes <= 1, "letting go: coasting on both feet (%.0f)" % wide)
		else:
			_check(f.rig.skating() > 0.8 and wide > 25.0, "on ice the legs push out sideways (%.0f degrees, %d strokes)" % [wide, f.rig.strides() - strokes])
	if sheet:
		sheet.save_png(String(_args.dir).path_join("skate.png"))
	# turning: a curve to the side, a hockey stop to go back
	for back in [false, true]:
		var film: Image = Image.create(8 * 240, 260, false, Image.FORMAT_RGBA8) if cam else null
		_put(f, turn_at, 0)
		f.velocity = Vector3.ZERO
		await _steps(30)
		_press(f, -1, Vector2(0, -1))
		await _steps(50)
		var from := f.global_position
		var fast := f.shown_speed
		_press(f, -1, Vector2(0, 1) if back else Vector2(1, 0))
		var done := 0
		var ahead := 0.0
		var off := 0.0 # how far the body looks away from where it glides
		var least := 99.0
		var jump := 0.0
		var spray := 0
		for i in 150:
			var was := f.rotation.y
			await _steps(1)
			jump = maxf(jump, absf(angle_difference(was, f.rotation.y)))
			ahead = maxf(ahead, from.z - f.global_position.z)
			if not done:
				least = minf(least, f.shown_speed)
			spray += int(f.rig.scraping())
			if f.shown_speed > 1.5:
				off = maxf(off, absf(rad_to_deg(f.velocity.signed_angle_to(f.forward(), Vector3.UP))))
			var there: float = f.velocity.z if back else -absf(f.velocity.z) + 0.8
			if not done and there > (2.0 if back else 0.0):
				done = i
			if film and i % 9 == 4 and i / 9 < 8:
				await get_tree().process_frame
				var at := f.shown_position() + Vector3.UP * 0.9
				cam.look_at_from_position(at + Vector3(1.0, 0.7, -4.6), at)
				await RenderingServer.frame_post_draw
				var img: Image = m.views[0]._view.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var h := img.get_height()
				img = img.get_region(Rect2i(int(img.get_width() * 0.5 - h * 0.46), 0, int(h * 0.92), h))
				img.resize(240, 260)
				film.blit_rect(img, Rect2i(0, 0, 240, 260), Vector2i(i / 9 * 240, 0))
		print("  note  %s at %.1f m/s: %.1f s, %.1f m further ahead, slowest %.1f, looks up to %.0f degrees aside, %d steps of spray, %.0f degrees a step" % ["back" if back else "aside", fast, done / 60.0, ahead, least, off, spray, rad_to_deg(jump)])
		if back:
			_check(done > 30 and ahead > 1.5 and spray > 5, "turning back: brakes sideways first")
		else:
			_check(done > 50 and ahead > 2.5 and least > 2.5, "turning aside: glides on and round in a curve")
		_check(jump < deg_to_rad(16), "the body does not snap round")
		if film:
			film.save_png(String(_args.dir).path_join("skate_back.png" if back else "skate_turn.png"))
	_put(f, start, 0)
	_press(f, -1, Vector2(0, -1))
	await _steps(40)
	_put(fs[1], f.global_position + Vector3(1.6, 0, -1.0), 180)
	_press(f, Dev.LIGHT, Vector2(1, 0))
	await _steps(3)
	_check(f.state == Fighter.ATTACK and f.forward().x > 0.6, "blows still go where you aim at once")
	fs = await _round(Gear.PRESETS[0], Gear.PRESETS[2], "sun")
	_put(fs[0], Vector3(-16, 0.05, 5), 0)
	_press(fs[0], -1, Vector2(0, -1))
	await _steps(40)
	_check(fs[0].rig.skating() < 0.01, "on grass they walk as before")


## A boss fight with these on the players' side.
func _against_santa(gear: Array, bots := 0, level := 1, boss := "santa") -> Match:
	Game.leave()
	await _steps(3)
	Game.fixed_look = _args.get("weather", "sun")
	Game.start_local()
	for i in gear.size():
		Game._req_add("test%d" % i, gear[i])
	for i in bots:
		Game.add_bot()
		Game.slots[-1].level = level
	Game.fixed_boss = _args.get("foe", boss)
	Game.set_boss_fight()
	Game.begin()
	for s in Game.slots.duplicate():
		if not s.bot:
			Game._req_loadout(s.id, s.loadout, true)
	if Game.phase == "craft":
		Game._check_all_ready()
	var m: Match = Game.match_node
	m.clock = 10.0
	for v in m.views:
		v.dev = ""
		v.set_physics_process(false)
	await _steps(2)
	return m


func _boss() -> void:
	var sword := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 1, "armor": 0, "ranged": 0}
	var m := await _against_santa([sword, sword])
	var b := m.boss
	var a: Fighter = m.fighters.values()[0]
	var c: Fighter = m.fighters.values()[1]
	_check(b != null and Game.slots.size() == 2 + 1 + Boss.elves(2) and b.max_hp == Boss.health(2) and a.is_friend(c) and not a.is_friend(b), "two people, Santa and his elves (%.0f health)" % b.max_hp)
	_check(not m.over and m.fighters.values().filter(func(f): return f.absent and not f.visible).size() == Boss.elves(2), "the elves are not there yet")
	if _args.has("dir"):
		m.clock = 1.0
		for v in m.views:
			v._intro = 0.0
		_put(b, Vector3(-16, 0, -4), 180)
		_put(a, Vector3(-16.8, 0.05, 4), 0)
		_put(c, Vector3(-14.5, 0.05, 4), 0)
		await _steps(50)
		await _shot("boss_start")
		m.clock = 10.0
	var spot := Vector3(-16, 0, -2)
	var ready := func() -> void: # Santa stands still until he is told what to do
		_put(b, spot, 180)
		b.act = Boss.WALK
		b._wait = 99.0
		b._foe = a
		b._foe_t = 99.0
		b._stuck = 0.0
		b.waves.clear()
		for f in [a, c]:
			f.hp = 100.0
			f._streak = 0
			f._breather = 0.0
	_put(c, Vector3(15, 0.05, 15), 0)
	ready.call()
	# hitting him
	_put(a, spot + Vector3(0, 0.05, 2.0), 0)
	await _steps(5)
	var was := b.global_position
	_press(a, Dev.HEAVY)
	await _steps(70)
	_check(b.hp < b.max_hp and b.global_position.distance_to(was) < 0.3, "a sword reaches him but does not push him (%.0f)" % (b.max_hp - b.hp))
	# the candy cane: hits, and can be parried
	for how in ["stand", "parry"]:
		ready.call()
		_put(a, spot + Vector3(0, 0.05, 3.2), 0)
		await _steps(40)
		b._begin(Boss.SWING)
		while b.act == Boss.SWING and b.state_t < b._wind(Boss.SWING) - 0.08:
			await _steps(1)
		if how == "parry":
			_press(a, Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
		await _steps(12)
		if _args.has("dir") and how == "stand":
			await _shot("boss_swing")
		if how == "stand":
			_check(a.hp < 90.0, "the candy cane hurts (%.0f left)" % a.hp)
		else:
			_check(a.hp == 100.0 and b.act == Boss.DIZZY, "a parry makes him dizzy")
			var before := b.hp
			m.strike(a, b, 10.0, a.global_position, 1.0)
			_check(before - b.hp >= 14.9, "and everything hurts him more then")
	# the ring
	for jump in [false, true]:
		ready.call()
		_put(a, spot + Vector3(0, 0.05, 7.5), 0)
		await _steps(60)
		b._begin(Boss.STOMP)
		while b.act == Boss.STOMP:
			await _steps(1)
		while b.waves and b.wave_near(a).is_empty():
			await _steps(1)
		if jump:
			_press(a, Dev.JUMP)
		if _args.has("dir") and jump:
			await _steps(6)
			await _shot("boss_ring")
		await _steps(40)
		_check((a.hp == 100.0) == jump, "the ring: %s (%.0f left)" % ["jumped over" if jump else "hurts whoever stands there", a.hp])
	# presents
	ready.call()
	_put(a, spot + Vector3(0, 0.05, 9.0), 0)
	a.hp = 400.0
	await _steps(20)
	b._begin(Boss.THROW)
	await _steps(95)
	if _args.has("dir"):
		await _shot("boss_presents")
	await _steps(60)
	_check(a.hp < 385.0 and b.gifts.is_empty(), "presents explode (%.0f left)" % a.hp)
	# leaping
	ready.call()
	_put(a, spot + Vector3(0, 0.05, 11.0), 0)
	await _steps(20)
	_check(b._leap(), "he finds room to land")
	await _steps(110)
	_check(b.global_position.distance_to(spot) > 5.0 and b.global_position.y < 0.05 and a.hp < 90.0, "and lands on whoever stays (%.0f left)" % a.hp)
	# on the moon he floats
	var tops := []
	var times := []
	for t in ["", "moon"]:
		Game.twist = t
		ready.call()
		_put(a, spot + Vector3(0, 0.05, 11.0), 0)
		a.hp = 400.0
		await _steps(5)
		b._leap()
		var top := 0.0
		var time := 0
		while b.act == Boss.LEAP and time < 400:
			await _steps(1)
			time += 1
			top = maxf(top, b.global_position.y)
		tops.append(top)
		times.append(time / 60.0)
	_check(tops[1] > tops[0] * 1.5 and times[1] > times[0] + 0.5, "moon: he leaps %.1f m high instead of %.1f, %.1f s instead of %.1f" % [tops[1], tops[0], times[1], times[0]])
	ready.call()
	_put(b, Vector3(-16, 0, -12), 180)
	_put(a, Vector3(-16, 0.05, 14), 0)
	var bounce := 0.0
	for i in 90:
		await _steps(1)
		bounce = maxf(bounce, b.global_position.y)
		if _args.has("dir") and i == 45:
			await _shot("boss_moon")
	b._wait = 99.0
	_put(a, b.global_position * Vector3(1, 0, 1) + Vector3(0, 0.05, 2.5), 0)
	await _steps(60)
	_check(bounce > 0.8 and b.global_position.y < 0.05, "he bounds along (%.1f m) and comes down again (%.2f)" % [bounce, b.global_position.y])
	Game.twist = ""
	# helping up
	ready.call()
	_put(a, Vector3(-16, 0.05, 12), 0)
	_put(c, Vector3(-15, 0.05, 12), 0)
	a.die()
	await _steps(40)
	_check(not m.over and a.state == Fighter.DEAD, "one of two falls: the fight goes on")
	if _args.has("dir"):
		await _steps(120)
		await _shot("boss_help")
	var steps := 0
	while a.state == Fighter.DEAD and steps < 400:
		steps += 1
		await _steps(1)
	_check(a.state == Fighter.IDLE and a.hp == Boss.HELPED_AT and a.collision_layer == Fighter.FIGHTERS, "a teammate next to them helps them up")
	# half his health
	ready.call()
	var flasks := m.flasks.size()
	b.hp = b.max_hp * 0.5 + 1.0
	m.strike(a, b, 10.0, a.global_position, 1.0)
	await _steps(5)
	var elves := m.fighters.values().filter(func(f): return f.info.get("foe", "") == "elf")
	_check(b.angry and elves.all(func(f): return f.state != Fighter.DEAD and f.visible), "at half his health he gets angry and the elves come")
	_check(m.flasks.size() > flasks, "and he loses a healing flask")
	if _args.has("dir"):
		await _shot("boss_angry")
	# the end
	c.die()
	b.hp = 1.0
	m.strike(a, b, 10.0, a.global_position, 1.0)
	await _steps(3)
	_check(m.over and elves.all(func(f): return f.state == Fighter.DEAD), "when he falls it is over, the elves give up")
	await _steps(260)
	_check(Game.phase == "craft" and Game.slots.size() == 2 and Game.slots.all(func(x): return x.wins == 1 and x.glory > 0), "both win, also whoever lay on the ground, and Santa is gone from the list (%s)" % Game.info)
	for x in Game.slots.duplicate():
		Game._req_loadout(x.id, x.loadout, true)
	await _steps(3)
	m = Game.match_node
	m.clock = 10.0
	m.fighters.values()[0].die()
	m.fighters.values()[1].die()
	await _steps(260)
	_check(Game.phase == "craft" and Game.slots.size() == 2 and Game.slots.all(func(x): return x.wins == 1), "all fallen: he wins (%s)" % Game.info)
	Game.leave()
	Game.start_local()
	Game._req_add("test", sword)
	Game.set_boss_fight()
	Game.begin()
	_check(Game.slots.size() == 1 and Game.phase == "craft", "he can be fought alone")
	Game.leave()
	_check(not Game.boss_fight, "leaving forgets it")


func _dragon() -> void:
	var sword := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 1, "armor": 0, "ranged": 2}
	Game.fixed_seed = 7
	var m := await _against_santa([sword, sword], 0, 1, "dragon")
	_check(m.boss is Dragon and Game.slots.size() == 3 and m.boss.max_hp == Dragon.life(2), "two people and a dragon (%.0f health)" % m.boss.max_hp)
	var d: Dragon = m.boss
	var a: Fighter = m.fighters.values()[0]
	var c: Fighter = m.fighters.values()[1]
	var part_of: String = _args.get("part", "")
	var pics := _args.has("dir")
	var ready := func(where: Vector3, yaw: float, up: bool) -> void:
		if d.prey >= 0:
			d._drop_prey(false)
		d.position = where + Vector3.UP * (Dragon.HIGH if up else 0.0)
		d.rotation.y = deg_to_rad(yaw)
		d._go(Fighter.IDLE)
		d.act = Dragon.FLY if up else Boss.WALK
		d._wait = 99.0
		d._air_t = 0.0
		d._ground_t = 99.0
		d._torn = 0.0
		d.wings = 1.0
		d._foe = a
		d._foe_t = 999.0
		d.gifts.clear()
		for z in m.arena.zones:
			if z.kind == "fire":
				z.kind = "ashes"
		for f in [a, c]:
			f.hp = 100.0
			f.burning = 0.0
			f._streak = 0
			f._breather = 0.0
			_press(f, -1)
	# somewhere free: nothing but grass between two spots
	for z in m.arena.zones.duplicate():
		if z.kind in ["fire", "spikes"]:
			m.arena.zones.erase(z)
	for i in m.arena.blocks.size():
		m.arena.break_block(i)
	for x in m.arena.decks:
		x.node.collision_layer = 0
	for p in m.arena.props:
		p.vanish()
	var far := Vector3(-17, 0.05, 17)
	_put(c, far, 0)
	ready.call(Vector3(0, 0, -12), 90, true)
	_put(a, Vector3(17, 0.05, 17), 0)
	await _steps(120)
	_check(d.high() and d.global_position.y > 7.0 and maxf(absf(d.global_position.x), absf(d.global_position.z)) < m.arena.half, "it circles above the arena")
	if part_of in ["", "air"]:
		# swooping: fire along a line, unless you leave it
		for leave in [false, true]:
			ready.call(Vector3(-15, 0, -14), -90, true)
			_put(a, Vector3(0, 0.05, -14), 90)
			await _steps(2)
			d._line_up(Dragon.SWOOP)
			_check(m.threat(a.global_position) != Vector3.INF, "it can be seen coming") if not leave else null
			await _steps(60)
			if pics and not leave:
				await _shot("dragon_line")
			if leave:
				_put(a, a.global_position + Vector3(0, 0, 3.2), 90)
			await _steps(74)
			if pics and not leave:
				await _shot("dragon_swoop")
			await _steps(70)
			_check((a.hp > 99.0) == leave, "fire from above: %s (%.0f left)" % ["next to it nothing happens" if leave else "hurts and burns", a.hp])
		var hot := m.arena.zones.filter(func(z): return z.kind == "fire").size()
		_check(hot >= 4, "and the ground burns (%d patches)" % hot)
		d._go(Fighter.IDLE) # no new fires meanwhile
		d.act = Dragon.FLY
		d._wait = 99.0
		await _steps(260)
		_check(m.arena.zones.filter(func(z): return z.kind == "fire").is_empty() or pics, "for a while")
		# a roof helps
		var roof := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(5, 0.2, 5)
		roof.add_child(shape)
		m.arena.add_child(roof)
		roof.position = Vector3(0, 3, -14)
		ready.call(Vector3(-15, 0, -14), -90, true)
		_put(a, Vector3(0, 0.05, -14), 90)
		await _steps(2)
		d._line_up(Dragon.SWOOP)
		await _steps(200)
		_check(a.hp > 99.0, "under a roof you are safe (%.0f)" % a.hp)
		roof.free()
		await _steps(240)
		# spitting
		ready.call(Vector3(-10, 0, -10), -90, true)
		_put(a, Vector3(4, 0.05, -12), 90)
		d._begin(Dragon.SPIT)
		await _steps(100)
		if pics:
			await _shot("dragon_spit")
		await _steps(60)
		_check(a.hp < 90.0 and d.gifts.is_empty(), "fireballs hurt whoever stays (%.0f left)" % a.hp)
		await _steps(240)
	if part_of in ["", "grab"]:
		# grabbing
		for how in ["struggle", "friend", "neither", "dodge"]:
			ready.call(Vector3(-13, 0, -14), -90, true)
			_put(a, Vector3(0, 0.05, -14), 90)
			await _steps(2)
			d._line_up(Dragon.SNATCH)
			for i in 200:
				await _steps(1)
				if how == "dodge" and d._s > d._aim_s - 3.2:
					_press(a, Dev.DODGE, Vector2(0, 1))
				if a.carried or d.act != Dragon.SNATCH:
					break
			if how == "dodge":
				_check(not a.carried and a.hp > 99.0, "rolling away in time: it grabs nothing")
				continue
			_check(a.carried and d.prey == a.id, "it grabs somebody")
			await _steps(70)
			_check(a.global_position.y > 2.5, "and carries them up (%.1f m)" % a.global_position.y)
			if pics and how == "struggle":
				await _shot("dragon_carry")
			if how == "struggle":
				for i in 13:
					_press(a, Dev.JUMP)
					await _steps(3)
			elif how == "friend":
				m.strike(c, d, 60.0, c.global_position, 0.0)
				await _steps(2)
			if how == "neither":
				while a.carried:
					await _steps(1)
			d._wait = 99.0
			if how != "neither":
				_check(not a.carried and d.prey == -1, "free again: %s" % how)
			await _steps(300)
			_check(a.state != Fighter.DEAD and a.global_position.y < 3.5 and not a.carried and (a.hp < 75.0) == (how == "neither"), "back on the ground, %s (%.0f left)" % ["dropped hard" if how == "neither" else "unharmed", a.hp])
	if part_of in ["", "ground"]:
		# shooting it down
		ready.call(Vector3(-8, 0, -14), -90, true)
		_put(a, Vector3(5, 0.05, -14), 90)
		d._line_up(Dragon.SWOOP) # hovers for a moment
		await _steps(40)
		var aim := d.body.head.global_position + Vector3.UP * 0.2 - (a.global_position + Vector3.UP * 1.4)
		var before := d.hp
		Game.event.rpc("arrow", [7777, a.id, a.global_position + Vector3.UP * 1.4, aim.normalized() * 60.0, 25.0, 6])
		await _steps(25)
		_check(d.hp < before - 20.0 and d.wings < 1.0, "an arrow finds its head (%.0f damage, wings %d%%)" % [before - d.hp, roundi(d.wings * 100)])
		d._torn = 200.0
		m.strike(a, d, 5.0, a.global_position, 0.0)
		_check(d.act == Dragon.FALL, "with its wings torn it falls")
		await _steps(30)
		if pics:
			await _shot("dragon_falls")
		await _steps(40)
		_check(d.act == Boss.DIZZY and d.global_position.y < 0.05 and d.collision_layer == Fighter.FIGHTERS, "and lies there, dizzy")
		# hitting it with a sword: body, head
		for part in ["side", "head"]:
			ready.call(Vector3(0, 0, -12), 180, false)
			await _steps(50)
			var at := d.global_position + (Vector3(2.3, 0.05, 1.2) if part == "side" else (d.body.head.global_position - d.global_position) * Vector3(1, 0, 1) + Vector3(0, 0.05, 1.7))
			_put(a, at, 90 if part == "side" else 0)
			if pics:
				await _shot("dragon_" + part)
			before = d.hp
			_press(a, Dev.LIGHT)
			await _steps(40)
			_check(d.hp < before - 5.0, "a sword reaches its %s (%.0f damage)" % [part, before - d.hp])
		# the bite
		for how in ["stand", "parry"]:
			ready.call(Vector3(0, 0, -14), 180, false)
			_put(a, Vector3(0, 0.05, -8.6), 0)
			await _steps(30)
			d._begin(Boss.SWING)
			while d.act == Boss.SWING and d.state_t < d._wind(Boss.SWING) - 0.08:
				await _steps(1)
			if how == "parry":
				_press(a, Dev.BLOCK, Vector2.ZERO, 1 << Dev.BLOCK)
			await _steps(12)
			if pics and how == "stand":
				await _shot("dragon_bite")
			_check(a.hp < 80.0 if how == "stand" else a.hp == 100.0 and d.act == Boss.DIZZY, "the bite %s (%.0f left)" % ["hurts" if how == "stand" else "can be parried, which makes it dizzy", a.hp])
		# the tail
		for jump in [false, true]:
			ready.call(Vector3(0, 0, -8), 180, false)
			_put(a, Vector3(0.5, 0.05, -12.6), 180)
			await _steps(40)
			d._begin(Dragon.TAIL)
			var pressed := false
			for i in 110:
				if not pressed and d.wave_near(a):
					pressed = true
					if jump:
						_press(a, Dev.JUMP)
					if pics and jump:
						await _steps(4)
						await _shot("dragon_tail")
				await _steps(1)
			_check(pressed and (a.hp == 100.0) == jump, "the tail: %s (%.0f left)" % ["jumped over" if jump else "sweeps whoever stands there away", a.hp])
		# breathing fire: in front of it, behind it
		for behind in [false, true]:
			ready.call(Vector3(0, 0, -12), 180, false)
			_put(a, Vector3(0, 0.05, -17.0 if behind else -5.0), 0)
			await _steps(20)
			var turn := d.rotation.y
			d._begin(Dragon.BREATH)
			for i in 130:
				if behind:
					d.rotation.y = turn
				await _steps(1)
				if pics and i == 115 and not behind:
					await _shot("dragon_breath")
			_check((a.hp > 99.0) == behind, "breathing fire: %s (%.0f left)" % ["safe behind it" if behind else "burns whoever is in front", a.hp])
			await _steps(240)
		# taking off
		ready.call(Vector3(0, 0, -12), 180, false)
		_put(a, Vector3(3, 0.05, -10), 0)
		a.ammo = 0
		a.stamina = 100.0
		d._ground_t = 0.0
		await _steps(120)
		_check(d.high() and d.global_position.y > 7.0 and a.ammo == 6 and a.global_position.distance_to(Vector3(3, 0, -10)) > 1.0, "it takes off, blows people away and leaves them new arrows")
		d._air_t = 99.0
		d._wait = 99.0
		await _steps(130)
		_check(not d.high() and d.act != Boss.DIZZY, "after a while it lands by itself")
	if part_of in ["", "end"]:
		# bushes and ice
		ready.call(Vector3(0, 0, -12), 180, false)
		if m.arena.covers:
			var bush: Vector3 = m.arena.covers[0].zone.frame.origin
			d._ignite(bush, 5.0)
			await _steps(3)
			_check(m.arena.cover_at(bush) == -1, "a bush burns down: nobody hides there any more")
		# half its health, the end
		d.hp = d.max_hp * 0.5 + 1.0
		m.strike(a, d, 10.0, a.global_position, 0.0)
		_check(d.angry, "furious at half its health")
		c.die()
		ready.call(Vector3(0, 0, -8), 90, true)
		d.hp = 1.0
		m.strike(a, d, 10.0, a.global_position, 0.0)
		await _steps(80)
		_check(m.over and d.state == Fighter.DEAD and d.global_position.y < 0.05, "beaten in the air, it falls down")
		if pics:
			_put(a, d.global_position + Vector3(4, 0.05, 6), 0)
			await _steps(20)
			await _shot("dragon_dead")
		await _steps(260)
		_check(Game.phase == "craft" and Game.slots.size() == 2 and Game.slots.all(func(x): return x.wins == 1 and x.glory > 0), "both win (%s)" % Game.info)
		Game.fixed_look = "ice"
		for x in Game.slots.duplicate():
			Game._req_loadout(x.id, x.loadout, true)
		await _steps(3)
		m = Game.match_node
		d = m.boss
		d._wait = 99.0
		m.clock = 10.0
		var at := Vector3(m.arena.half - 4.0, 0.0, 0.0)
		for z in 20:
			if m.arena.on_ice(at):
				break
			at.z += 0.5
		d._patch(at, 0.5)
		await _steps(60)
		_check(not m.arena.on_ice(at) and m.arena.zones[-1].kind == "wet", "its fire melts the ice")
		for f: Fighter in m.fighters.values().slice(0, 2):
			f.die()
		await _steps(260)
		_check(Game.phase == "craft" and "dragon won" in Game.info, "all fallen: it wins (%s)" % Game.info)
		Game.leave()
		Game.start_local()
		Game._req_add("test", sword)
		var main: Node = get_tree().current_scene
		Game.fixed_boss = "santa"
		Game.set_boss_fight()
		await _steps(2)
		var names := []
		for i in 3:
			main._press_boss()
			names.append(main._rules.boss.text.get_slice("\n", 1))
			if pics:
				await _wait(1.5)
				await _shot("dragon_lobby%d" % i)
		_check(names == ["Dragon", "Surprise", "Giant Santa"], "the card in the lobby goes through them %s" % [names])
		Game.choose_boss("dragon")
		Game.fixed_boss = "santa"
		Game.load_settings()
		_check(Game.fixed_boss == "dragon", "and it is remembered")
		var body := DragonBody.new()
		add_child(body)
		var from := Time.get_ticks_usec()
		for i in 600:
			body.pose(0.016)
		print("  note  moving its body takes %.2f ms per picture" % ((Time.get_ticks_usec() - from) / 600000.0))
		body.free()
	Game.leave()


func _bosshost() -> void:
	_check(Game.start_host() == "", "hosting")
	Game.add_player("host_dev")
	while Game.slots.size() < 2:
		await get_tree().process_frame
	await _wait(0.5)
	Game.fixed_boss = _args.get("foe", "santa")
	Game.set_boss_fight()
	Game.begin()
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[0], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var m: Match = Game.match_node
	var me: Fighter = m.fighters.values()[0]
	var other: Fighter = m.fighters.values()[1]
	await _wait(3.6)
	other.hp = 5000.0 # they stay up until it is their turn to fall
	me.hp = 5000.0
	if m.boss is Dragon:
		var d: Dragon = m.boss
		d._foe = other
		d._foe_t = 99.0
		for act in [Dragon.SWOOP, Dragon.SNATCH]:
			d._go(Fighter.IDLE)
			d.position = Vector3(-14, Dragon.HIGH, -14)
			_put(other, Vector3(0, 0.05, -14), 90)
			d._line_up(act)
			await _wait(3.6)
		_check(other.carried or other.hp < 4990.0, "it had the other one")
		d._fall(true)
		await _wait(1.5)
	else:
		m.boss._begin(Boss.THROW)
		await _wait(3.0)
	m.boss.hp = m.boss.max_hp * 0.5 + 1.0
	m.strike(me, m.boss, 10.0, me.global_position, 1.0)
	await _wait(1.0)
	other.die()
	await _wait(1.5)
	other.help = 0.999
	m.boss.global_position = Vector3(0, 0, 0)
	_put(me, other.global_position + Vector3(0.8, 0.05, 0), 0)
	await _wait(1.0)
	_check(other.state != Fighter.DEAD, "the host helped the other one up")
	m.boss.hp = 1.0
	m.strike(me, m.boss, 10.0, me.global_position, 1.0)
	while Game.phase == "fight":
		await get_tree().process_frame
	_check(Game.phase == "craft" and Game.slots.size() == 2 and Game.slots.all(func(x): return x.wins == 1), "both won")
	await _wait(1.0)


func _bossjoin() -> void:
	await _wait(1.0)
	Game.join("127.0.0.1")
	while Game.phase != "lobby":
		await get_tree().process_frame
	Game.add_player("join_dev")
	while Game.phase != "craft":
		await get_tree().process_frame
	_check(Game.boss_fight, "the other computer knows it is a boss fight")
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[1], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var m: Match = Game.match_node
	var me: Fighter = m.views[0].fighter
	var seen := {}
	var fell := false
	while Game.phase == "fight":
		if is_instance_valid(m.boss):
			var b := m.boss
			seen[b.act] = true
			if b is Dragon:
				if b.prey == me.id and me.global_position.y > 2.0:
					seen.carried = true
				if m.arena.zones.any(func(z): return z.kind == "fire" and is_equal_approx(z.half.x, Dragon.PATCH)):
					seen.fire = true
				if b.angry:
					seen.elves = true
			if b.shown_speed > 1.0:
				seen.walks = true
			if b.angry and m.fighters.values().filter(func(f): return f.info.get("foe", "") == "elf" and f.visible and f.state != Fighter.DEAD).size() >= 2:
				seen.elves = true
			if b.hp < b.max_hp * 0.6:
				seen.hurt = true
			if b.state == Fighter.DEAD:
				seen.beaten = true
			fell = fell or me.state == Fighter.DEAD
			if fell and me.state != Fighter.DEAD:
				seen.up = true
		await get_tree().process_frame
	if _args.get("foe", "") == "dragon":
		_check([Dragon.SWOOP, Dragon.SNATCH, Dragon.FALL, Boss.DIZZY, "fire", "carried"].all(func(k): return seen.has(k)), "the other computer sees it swoop, burn the ground, carry them off and crash %s" % seen)
		seen[Boss.THROW] = true
		seen.walks = true
	_check(seen.has(Boss.THROW) and ["walks", "elves", "hurt", "beaten", "up"].all(func(k): return seen.has(k)), "the other computer sees him walk, throw, get angry, call elves, fall, and itself helped up %s" % seen)
	_check(Game.phase == "craft" and Game.slots.size() == 2 and Game.slots[1].wins == 1, "and the result")


## Santa, Schmutzli and the elves: who is who, and what Schmutzli looks like (pictures need a window).
func _schmutzli() -> void:
	Game.fixed_look = "christmas"
	Game.fixed_seed = 7
	Game.start_local()
	Game._req_add("test", Gear.PRESETS[0].duplicate())
	Game.look = "christmas"
	for i in 4:
		Game.add_bot()
	var names := Game.slots.map(func(s): return Game.costume(s))
	_check(names == ["hat", "santa", "schmutzli", "elf", "elf"], "at Christmas: %s" % [names])
	_check(Game.slot_name(Game.slots[2]) == "Schmutzli" and Game.slot_name(Game.slots[1]) == "Santa", "they are called Santa and Schmutzli")
	_check(Gear.cost(Gear.SCHMUTZLI) <= Gear.BUDGET and Gear.is_valid(Gear.SCHMUTZLI), "Schmutzli's gear is allowed (%d points)" % Gear.cost(Gear.SCHMUTZLI))
	if _args.has("dir"):
		await _wait(4.0)
		await _shot("schmutzli_lobby")
	Game.begin()
	for s in Game.slots.duplicate():
		if not s.bot:
			Game._req_loadout(s.id, s.loadout, true)
	await _steps(5)
	var m: Match = Game.match_node
	var fs := m.fighters.values()
	var it: Fighter = fs[2]
	_check(it.st.reach > 1.0 and it.info.loadout.head == 13 and it.max_hp == fs[1].max_hp, "in the fight with a switch, and as healthy as everybody")
	m.bots.clear()
	m.clock = 10.0
	for v in m.views:
		v.dev = ""
		v.set_process(false)
		v.visible = v == m.views[0]
	for i in 5:
		_put(fs[i], Vector3(-19 + i * 1.3, 0.05, 4.5), 180)
	await _steps(40)
	_press(it, Dev.SWITCH)
	await _steps(30)
	_check(it.st.ranged > 0.0, "there are nuts to throw")
	_press(it, Dev.LIGHT)
	await _steps(16)
	_check(m._arrows.size() == 1, "and one flies")
	_press(it, Dev.SWITCH)
	await _steps(40)
	if _args.has("dir"):
		var cam := Camera3D.new()
		m.views[0]._view.add_child(cam)
		cam.fov = 40
		cam.make_current()
		for p in [["all", Vector3(-16.4, 1.0, 4.5), Vector3(0, 0.6, 7.5)], ["front", fs[2].global_position + Vector3.UP * 1.05, Vector3(0.7, 0.3, 3.2)], ["back", fs[2].global_position + Vector3.UP * 1.05, Vector3(1.6, 0.6, -2.9)],
			["face", fs[2].global_position + Vector3.UP * 1.65, Vector3(0.3, 0.05, 1.3)]]:
			cam.look_at_from_position(p[1] + p[2], p[1])
			await _steps(3)
			await _shot("schmutzli_" + p[0])
	# with the giant Santa
	Game.fixed_look = "sun"
	var fight := await _against_santa([Gear.PRESETS[0].duplicate()])
	var help := fight.fighters.values().filter(func(f): return f.info.get("foe", "") == "elf")
	_check(help.size() == Boss.elves(1) and help.filter(func(f): return Game.costume(f.info) == "schmutzli").size() == 1 and help.all(func(f): return f.max_hp == help[0].max_hp), "one of the giant Santa's helpers is Schmutzli, no healthier than an elf")


func _raid() -> void:
	var n := int(_args.get("n", "2"))
	var level := int(_args.get("level", "1"))
	var won := 0
	var fights := int(_args.get("fights", "4"))
	for i in fights:
		Game.fixed_seed = -1
		var m := await _against_santa([], n, level)
		var t := 0.0
		var helped := 0
		var downs := 0
		var acts := {}
		var was := {}
		var last := -1
		var here := m.fighters.values().filter(func(f): return not f.info.has("foe"))
		while not m.over and t < 400.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if m.boss.act != last:
				last = m.boss.act
				acts[last] = acts.get(last, 0) + 1
			for f in here:
				var dead: bool = f.state == Fighter.DEAD
				if dead and not was.get(f.id, false):
					downs += 1
				elif not dead and was.get(f.id, false):
					helped += 1
				was[f.id] = dead
		var win := m.boss.state == Fighter.DEAD
		won += int(win)
		print("  note  %d of level %d: %s after %.0f s, %d%% of him left, %d fell, %d helped up, moves %s" % [n, level, "won" if win else ("lost" if m.over else "NO END"), t, roundi(100.0 * m.boss.hp / m.boss.max_hp), downs, helped, acts])
		_check(m.over, "the fight ends")
	print("  note  TOTAL n=%d level=%d won %d of %d" % [n, level, won, fights])


func _wits() -> void:
	var own := 0
	var pushed := 0
	var parries := 0
	var time := 0.0
	var first := int(_args.get("first", "1"))
	for number in range(first, first + 12):
		Game.leave()
		await _steps(2)
		Game.fixed_seed = number
		Game.fixed_look = _args.get("weather", ["snow", "sun", "rain"][number % 3])
		Game.start_local()
		for i in 4:
			Game.add_bot_of(3)
		Game._req_add("test1", Gear.PRESETS[0])
		Game._req_remove_slot(Game.slots[0].id)
		Game.begin()
		for s in Game.slots.duplicate():
			if not s.bot:
				Game._req_loadout(s.id, s.loadout, true)
		var m: Match = Game.match_node
		if not m:
			_check(false, "the fight starts")
			return
		for v in m.views:
			v.dev = ""
			v.set_physics_process(false)
		m.clock = 10.0
		for s in Game.slots: # the person fights like the others
			if not s.bot:
				m.bots.append(Bot.new(m.fighters[s.id]))
				m.bots[-1].level = 3
		var was := {}
		var t := 0.0
		while not m.over and t < 40.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			for f: Fighter in m.fighters.values():
				var before: Array = was.get(f.id, [0.0, 0.0, false])
				if f.spike_wait > before[0] and f.spike_wait > 0.8 or f.burning > 0.0 and before[1] <= 0.0:
					if f.pushed_age < 1.5:
						pushed += 1
					else:
						own += 1
				var open := f.state == Fighter.STUN and f._stun_len == 0.9
				if open and not before[2]:
					parries += 1
				was[f.id] = [f.spike_wait, f.burning, open]
		time += t
	print("  note  %.0f s of fighting: %d knocked into a danger, %d blundered in, %d parries" % [time, pushed, own, parries])
	_check(own <= 6, "computer fighters look where they walk")
	_check(parries > 0, "they parry")
	Game.leave()
	await _steps(3)


## Pictures of parrying, dangers and ice.
func _hazards() -> void:
	var gear: Dictionary = Gear.PRESETS[0]
	for shot in ["parry", "spikes", "fire", "burning", "powder", "boom", "ice", "barricade", "rain", "omen", "bolt"]:
		Game.fixed_seed = 3 if shot == "barricade" else 0
		var fs := await _round(gear, gear, "rain" if shot in ["rain", "omen", "bolt"] else "snow")
		var m: Match = Game.match_node
		m.views[1].visible = false
		(m.views[0].get_parent() as GridContainer).columns = 1
		m.views[0].set_process(false)
		var cam := Camera3D.new()
		m.views[0]._view.add_child(cam)
		cam.make_current()
		var spikes: Vector3 = m.arena.zones.filter(func(z): return z.kind == "spikes")[0].frame.origin
		var fire := Vector3(7.6, 0, -1.2)
		var look := Vector3(-16, 1, 1)
		_put(fs[0], Vector3(-16, 0.05, 1.8), 0)
		_put(fs[1], Vector3(-16, 0.05, 0.2), 180)
		var wait := 20
		match shot:
			"parry":
				await _duel_blow(fs[0], fs[1], Dev.LIGHT, 0.1)
				wait = 5
			"spikes":
				look = spikes
				_put(fs[1], spikes + Vector3(-1.7, 0.05, 0), 90)
				_put(fs[0], spikes + Vector3(-3.0, 0.05, 0), -90)
				await _steps(5)
				_press(fs[0], Dev.SHOVE)
				wait = 14
			"barricade":
				var z: Dictionary = m.arena.zones.filter(func(o): return o.kind == "spikes" and not o.has("back"))[0]
				look = z.frame.origin
				_put(fs[1], z.frame * Vector3(0, 0.05, 1.7), 0)
			"fire", "rain":
				look = fire
				_put(fs[1], fire + Vector3(0, 0.05, 2.2), 0)
				wait = 60
			"burning":
				fs[1].burning = 9.0
				wait = 50
			"powder", "boom":
				var keg: Prop = m.arena.props.filter(func(p): return p.powder)[0]
				_put(fs[0], Vector3(-16, 0.05, 3.5), 0)
				_put(fs[1], Vector3(-16, 0.05, -1.6), 180)
				await _steps(3)
				keg.global_position = Vector3(-16, 0.61, 0.5)
				m.light(keg, fs[0].id, 9.0 if shot == "powder" else 0.1)
				wait = 20 if shot == "powder" else 16
			"ice":
				look = Vector3(10, 0, -12)
				_put(fs[1], look + Vector3(0, 0.05, 1), 0)
				fs[1].stamina = 100.0
				await _steps(3)
				_press(fs[1], Dev.DODGE, Vector2(0, -1))
				wait = 14
			"omen", "bolt":
				m.omens.append([Vector3(-16, 0, 0.2), Match.OMEN if shot == "omen" else 0.1])
				Game.event.rpc("omen", [Vector3(-16, 0, 0.2)])
				wait = 45 if shot == "omen" else 12
		var from := Vector3(4.2, 2.8, 3.6)
		if shot in ["fire", "rain"]:
			from = Vector3(-1.5, 2.2, 5.5)
		elif shot == "spikes":
			from = Vector3(-5.5, 3.0, -4.5)
		cam.look_at_from_position(look + from, look + Vector3.UP * 0.4)
		await _steps(wait)
		await _shot("hazard_" + shot)


func _balance() -> void:
	var slow := [
		["warhammer", {"handle": 1, "head": 3}], ["axe", {"handle": 1, "head": 2}],
		["morningstar on a chain", {"handle": 0, "head": 4, "extra": 2}], ["sword on a chain", {"handle": 0, "head": 0, "extra": 2}],
		["naginata", {"handle": 2, "head": 14}], ["morningstar", {"handle": 1, "head": 4}],
	]
	var fast := [["sai", {"head": 12, "extra": 4}], ["katana", {"head": 8, "extra": 4}], ["short sword", {"head": 0}]]
	var base := {"handle": 0, "head": 0, "material": 2, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0}
	var a: Array = slow[int(_args.get("which", "0"))]
	var n := int(_args.get("n", "16"))
	for b in fast:
		var won := [0, 0]
		var length := 0.0
		for i in n:
			var gear := [base.merged(a[1], true), base.merged(b[1], true)]
			var fs := await _start(gear[i % 2], gear[1 - i % 2])
			var m: Match = Game.match_node
			for v in m.views:
				v.dev = ""
				v.set_physics_process(false)
			_put(fs[0], Vector3(-16, 0.05, 6), 0)
			_put(fs[1], Vector3(-16, 0.05, -2), 180)
			for k in 2:
				var bot := Bot.new(fs[k])
				bot.level = int(_args.get("level", "2"))
				m.bots.append(bot)
			var t := 0.0
			while not m.over and t < 60.0:
				await get_tree().physics_frame
				t += 1.0 / 60.0
			length += t
			for k in 2:
				if m.over and fs[k].state != Fighter.DEAD:
					won[(k + i) % 2] += 1
			Game.leave()
			await _steps(2)
		print("  note  %s against %s: %d to %d, %.0f s each" % [a[0], b[0], won[0], won[1], length / n])


## From the title to a fight and back with nothing but a controller.
func _padmenu() -> void:
	var main := get_parent()
	var focus := func() -> String:
		var f := get_viewport().gui_get_focus_owner()
		return f.text if f is Button else ("row %d" % f.at if f is Strip else "nothing")
	await _steps(3)
	_check(focus.call() == "Play here", "the menu starts on Play here")
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(focus.call() == "Host a game", "D-pad right goes on")
	for push in [1.0, 0.0]: # the stick, held for a moment
		var e := InputEventJoypadMotion.new()
		e.device = 7
		e.axis = JOY_AXIS_LEFT_X
		e.axis_value = push
		Input.parse_input_event(e)
		await _steps(9)
	_check(focus.call() == "Join a game", "one push of the stick is one step (%s)" % focus.call())
	await _pad_press(JOY_BUTTON_A)
	_check(_button("Join") != null and Game.phase == "menu", "A opens Join a game")
	await _pad_press(JOY_BUTTON_B)
	_check(_button("Play here") != null, "B goes back")
	for i in 3:
		await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	_check(main._road != null, "Road to Glory opens")
	var was: int = main._road.at
	await _pad_press(JOY_BUTTON_DPAD_LEFT)
	_check(main._road.at == was - 1, "and can be walked")
	await _pad_press(JOY_BUTTON_B)
	for i in 4:
		await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(Game.mouse == 2, "Settings: down to the mouse speed, right makes it faster")
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(Game.health == 1, "below it the health")
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(Game.lock == Game.LOCK_CLOSE, "then locking on")
	Game.lock = Game.LOCK_OFF
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	_check(focus.call() == "Back", "down again twice is Back")
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.phase == "lobby" and Game.slots.is_empty(), "A on Play here opens the lobby")
	await _pad_press(JOY_BUTTON_DPAD_UP)
	_check(focus.call() == "Start", "who has not joined cannot change anything")
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots.size() == 1 and Game.slots[0].dev == "pad7", "A joins")
	await _pad_press(JOY_BUTTON_DPAD_UP)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(Game.fixed_look == "ice", "up: the weather (%s)" % Game.fixed_look)
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	_check(focus.call() == "Start", "down is Start again")
	await _pad_press(JOY_BUTTON_DPAD_UP)
	await _pad_press(JOY_BUTTON_DPAD_UP)
	_check(focus.call() == "Keyboard\n[Space]", "up twice: who can be added")
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots.map(func(x): return x.dev) == ["pad7", "kbm"], "the keyboard's picture adds that player, once")
	Game.remove_player("kbm")
	for i in 3:
		await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(focus.call() == "Easy\ncomputer", "further right: the computer fighters")
	await _pad_press(JOY_BUTTON_A)
	for i in 2:
		await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots.map(func(x): return x.level if x.bot else -1) == [-1, 0, 2, 2], "each press adds one of that level")
	await _pad_press(JOY_BUTTON_DPAD_UP)
	for i in 3:
		await _pad_press(JOY_BUTTON_DPAD_LEFT)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots.map(func(x): return x.level if x.bot else -1) == [-1, 2, 2], "pressing the easy one's picture removes just that one")
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots.size() == 1 and not Game.slots[0].bot, "and the others")
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots.is_empty() and Game.phase == "lobby" and focus.call() == "Start", "a player's own picture removes them")
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_B)
	_check(Game.slots.is_empty() and Game.phase == "lobby", "B leaves the fight, not the lobby")
	await _pad_press(JOY_BUTTON_A)
	for i in 3:
		await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.teams and focus.call() == "Teams", "to the right of Start: teams")
	for i in 3:
		await _pad_press(JOY_BUTTON_DPAD_UP)
	_check(focus.call() == "Red team", "up: the team under your picture (%s)" % focus.call())
	await _pad_press(JOY_BUTTON_A)
	_check(Game.slots[0].team == 1 and focus.call() == "Blue team", "A changes it")
	await _pad_press(JOY_BUTTON_START)
	_check(Game.phase == "craft", "Start begins")
	var panel: CraftPanel = get_tree().root.find_children("*", "CraftPanel", true, false)[0]
	await _pad_press(JOY_BUTTON_DPAD_DOWN)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(panel._row == 1 and panel.loadout.head == 1, "workbench: down to the weapon head, right to the scimitar")
	await _pad_press(JOY_BUTTON_DPAD_LEFT)
	for i in 1:
		await _pad_press(JOY_BUTTON_DPAD_LEFT)
	_check(panel.loadout.head == 14, "left from the first choice is the last one, without the bows")
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	_check(Game.phase == "fight" and main._backdrop == null, "A is ready, the fight starts and the menu's arena is gone")
	await _pad_press(JOY_BUTTON_START)
	_check(main._pause != null and focus.call() == "Keep fighting", "Start pauses")
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	await _pad_press(JOY_BUTTON_A)
	await _pad_press(JOY_BUTTON_DPAD_RIGHT)
	_check(Game.fixed_look == "fog", "Next round: another weather")
	await _pad_press(JOY_BUTTON_B)
	_check(main._pause != null and focus.call() == "Keep fighting", "B goes back to the pause menu")
	await _pad_press(JOY_BUTTON_B)
	_check(main._pause == null and not get_tree().paused, "and once more to the fight")
	# the sounds
	var heard := {}
	var listen := func():
		for p in Sfx._players:
			for id in ["defeat", "champion", "win"]:
				if p.stream == Sfx._sounds[id]:
					heard[id] = true
	var m: Match = Game.match_node
	m.bots.clear()
	m.clock = 10.0
	await _steps(2)
	var fs: Array = m.fighters.values()
	Game.slots[0].wins = 2
	fs[1].hp = 1.0
	m.strike(fs[0], fs[1], 60.0, fs[0].global_position, 1.0)
	listen.call()
	_check(heard.has("defeat"), "defeating somebody has its own sound")
	for i in 70:
		await _steps(1)
		listen.call()
	_check(heard.has("champion") and not heard.has("win"), "the third win plays the fanfare")


## Pictures of every menu: "menus dir=..." (needs a window).
func _menus() -> void:
	Glory.total = 330
	var main := get_parent()
	main._back_to_menu()
	await _wait(3.5)
	await _shot("menu")
	main._settings_page()
	await _wait(0.6)
	await _shot("settings")
	var low := _button("Back").get_global_rect().end.y
	_check(low <= get_viewport().get_visible_rect().size.y - 8.0, "all settings fit on the screen (%.0f of %.0f)" % [low, get_viewport().get_visible_rect().size.y])
	main._back_to_menu()
	main._join_page()
	Game.found_hosts["192.168.1.23"] = Time.get_ticks_msec()
	await _wait(0.6)
	await _shot("join")
	main._back.call()
	Game.start_local()
	Game._req_add("kbm", Gear.PRESETS[0])
	Game._req_add("keys", Gear.PRESETS[1])
	_button("Legendary").pressed.emit()
	await _wait(0.8)
	await _shot("lobby")
	for i in 3:
		_button("Normal").pressed.emit()
	_button("Teams").pressed.emit()
	await _wait(1.2)
	await _shot("lobby_teams")
	Game.begin()
	await _wait(1.0)
	var panels := get_tree().root.find_children("*", "CraftPanel", true, false)
	panels[0]._row = 1
	panels[0]._refresh()
	panels[1]._open(1)
	panels[1]._row = 1
	panels[1]._refresh()
	await _wait(1.0)
	await _shot("craft")
	for s in Game.slots.duplicate():
		Game._req_loadout(s.id, s.loadout, true)
	await _wait(0.5)
	main._show_pause()
	await _wait(0.5)
	await _shot("pause")
	_button("Next round").pressed.emit()
	await _wait(1.0)
	await _shot("next_round")
	main._resume()
	# every picture on one sheet
	var keys := []
	for row in Gear.SLOTS:
		for i in Gear.PARTS[row].size():
			if not Gear.PARTS[row][i].has("side"):
				keys.append("%s:%d" % [row, i])
	for row in Wardrobe.ROWS:
		for i in Wardrobe.OPTIONS[row].size():
			keys.append("%s:%d" % [row, i])
	for i in 4:
		keys.append("bot:%d" % i)
	for l in Looks.ALL:
		keys.append("weather:" + l)
	for t in Twists.all_choices():
		keys.append("twist:" + t)
	keys.append_array(["alone", "teams", "small_arena", "big_arena", "fight", "host", "join", "road", "settings", "quit", "return", "dice", "dev_kbm", "dev_keys", "dev_pad", "lock0", "lock1", "lock2", "sound0", "sound1", "sound2", "sound3", "mouse2", "blood0", "blood1"])
	for k in keys:
		Icons.of(k)
	while Icons.waiting():
		await _wait(0.1)
	await _wait(0.2)
	var sheet := Image.create(16 * 110, ceili(keys.size() / 16.0) * 110, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("3a2c20"))
	for i in keys.size():
		var img: Image = Icons.of(keys[i]).get_image()
		img.resize(106, 106)
		sheet.blend_rect(img, Rect2i(0, 0, 106, 106), Vector2i(i % 16, i / 16) * 110)
	sheet.save_png(String(_args.dir).path_join("icons.png"))


func _crown() -> void:
	Game.fixed_seed = 7
	Game.fixed_look = "sun"
	Game.fixed_twist = "never"
	Game.start_local()
	Game._req_add("test1", Gear.PRESETS[0])
	Game._req_add("test2", Gear.PRESETS[0])
	Game._req_add("test3", Gear.PRESETS[0])
	Game.set_boss_fight()
	Game.set_royal(true)
	_check(Game.royal and not Game.boss_fight, "the crown or a boss, not both")
	Game.set_teams(true)
	_check(Game.royal and Game.teams, "but also in teams")
	if _args.has("dir"):
		await _wait(2.0)
		await _shot("crown_lobby")
	Game.set_teams(false)
	Game.begin()
	for s in Game.my_slots():
		Game._req_loadout(s.id, s.loadout, true)
	await _steps(3)
	var m: Match = Game.match_node
	var c := m.crown
	for v in m.views:
		v.dev = ""
		v._intro = 0.0
	if _args.has("dir"):
		await _shot("crown_intro")
	m.clock = Match.COUNTDOWN
	await _steps(40)
	var fs: Array = m.fighters.values()
	var a: Fighter = fs[0]
	var b: Fighter = fs[1]
	var o: Fighter = fs[2]
	_check(c.wearer == null and c.spot.length() < 9.0 and c.spot.y < 0.3, "it lies in the middle, %.1f m from the centre" % c.spot.length())
	if _args.has("dir"):
		_put(a, c.spot + Vector3(0, 0.05, 3.0), 0)
		m.views[0].yaw = 0.0
		await _wait(0.6)
		await _shot("crown_lies")
	_put(a, c.spot + Vector3.UP * 0.05, 0)
	await _steps(3)
	_check(c.wearer == a and a.crowned, "walk over it to wear it")
	await _steps(125)
	_check(int(c.points[a.id]) == 2, "a point for each second (%.1f)" % c.points[a.id])
	_press(a, -1, Vector2(0, -1), 1 << Dev.SPRINT)
	await _steps(5)
	_check(not a.sprinting, "whoever wears it cannot sprint")
	_press(a, -1)
	var spot := Vector3(-19, 0.05, 4)
	_put(a, spot, 0)
	_put(b, spot + Vector3(0, 0, 1.2), 0)
	await _steps(5)
	if _args.has("dir"):
		m.views[1].yaw = 0.0
		await _wait(0.6)
		await _shot("crown_worn")
	_press(b, Dev.LIGHT)
	await _steps(30)
	_check(a.hp < a.max_hp and c.wearer == a, "a light blow leaves it on (%.0f left)" % a.hp)
	_put(a, spot, 0)
	_put(b, spot + Vector3(0, 0, 1.2), 0)
	await _steps(30)
	_press(b, Dev.SHOVE)
	var t := 0
	while c.wearer and t < 40:
		await _steps(1)
		t += 1
	_check(c.wearer == null and not a.crowned, "a shove knocks it off")
	_check(c.spot.distance_to(a.global_position) > 1.0 and c.spot.y < 1.0 and m.arena.zone_at(c.spot, ["fire", "spikes"]).is_empty(), "it lands a few metres away (%.1f)" % c.spot.distance_to(a.global_position))
	await _steps(40)
	_put(b, c.spot + Vector3.UP * 0.05, 0)
	await _steps(3)
	_check(c.wearer == b, "now the other one has it")
	b.die()
	await _steps(5)
	_check(c.wearer == null and not m.over, "falling loses it, and the round goes on")
	if _args.has("dir"):
		await _wait(1.0)
		await _shot("crown_down")
	b.state_t = maxf(b.state_t, Crown.BACK - 0.5)
	await _steps(36)
	_check(b.state != Fighter.DEAD and b.hp == b.max_hp and b.global_position.distance_to(a.global_position) > 8.0, "back again, away from the others")
	_check(b.take_hit(20.0, a.global_position, 1.0) == "miss", "and safe at first")
	await _steps(100)
	_check(b.take_hit(5.0, a.global_position, 1.0) == "hit", "but not for long")
	for at in [Vector3(-20.5, 0.05, -14), Vector3(20.5, 0.05, 12)]: # in a corner it stays inside
		_put(o, c.spot + Vector3.UP * 0.05, 0)
		await _steps(80)
		_put(o, at, 0)
		await _steps(70)
		if c.wearer == o:
			c._fall_off(at.normalized())
		_check(c.wearer == null and absf(c.spot.x) < m.arena.half and absf(c.spot.z) < m.arena.half, "it stays inside the arena")
		await _steps(80)
	_put(b, c.spot + Vector3.UP * 0.05, 0)
	await _steps(3)
	_put(a, Vector3(-16, 0.05, 1), 0)
	_put(o, Vector3(-16, 0.05, -4), 0)
	c.points[b.id] = c.goal - 1.0
	c.worn[b.id] = 29.0
	a.die()
	await _steps(70)
	_check(m.over and c.winner == b.id, "%d points win, also with somebody down" % c.goal)
	_check(o.take_hit(20.0, b.global_position, 1.0) == "miss", "then nobody gets hurt any more")
	if _args.has("dir"):
		await _shot("crown_won")
	var ids := [a.id, b.id]
	while Game.phase == "fight":
		await get_tree().physics_frame
	_check(Game.slot(ids[1]).wins == 1 and Game.slot(ids[0]).wins == 0, "and that is one win: " + Game.info)
	_check("crown" in Game.slot(ids[1]).why, "glory: " + Game.slot(ids[1]).why)


func _crownhost() -> void:
	_check(Game.start_host() == "", "hosting")
	Game.add_player("host_dev")
	while Game.slots.size() < 2:
		await get_tree().process_frame
	await _wait(0.5)
	Game.set_royal(true)
	Game.begin()
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[0], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var m: Match = Game.match_node
	var me: Fighter = m.fighters.values()[0]
	var other: Fighter = m.fighters.values()[1]
	await _wait(4.2)
	_put(other, m.crown.spot + Vector3.UP * 0.05, 0)
	await _wait(2.5)
	_check(m.crown.wearer == other, "the other one took it")
	other.die()
	await _wait(5.5)
	_check(other.state != Fighter.DEAD, "and is back after falling")
	_put(me, m.crown.spot + Vector3.UP * 0.05, 0)
	await _wait(1.0)
	m.crown.points[me.id] = m.crown.goal - 6.0
	while Game.phase == "fight":
		await get_tree().process_frame
	_check(Game.slots[0].wins == 1 and Game.slots[1].wins == 0, "the host won")
	await _wait(1.0)


func _crownjoin() -> void:
	await _wait(1.0)
	Game.join("127.0.0.1")
	while Game.phase != "lobby":
		await get_tree().process_frame
	Game.add_player("join_dev")
	while Game.phase != "craft":
		await get_tree().process_frame
	_check(Game.royal, "the other computer knows it is about the crown")
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[1], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var m: Match = Game.match_node
	var v: PlayerView = m.views[0]
	var me: Fighter = v.fighter
	var c := m.crown
	var seen := {}
	while Game.phase == "fight":
		if is_instance_valid(c):
			if c.visible and not c.wearer and c._look.get_parent() == c:
				seen.lies = true
			if c.wearer == me and c._look.get_parent() == me.rig._head and c.points.get(me.id, 0.0) >= 1.0:
				seen.mine = true
			if c.wearer and c.wearer != me:
				seen.theirs = true
			if me.state == Fighter.DEAD:
				seen.fell = true
			elif seen.has("fell") and me.hp > 50.0 and v._pos.distance_to(me.global_position) < 1.5:
				seen.back = true
			if c.points.values().any(func(p): return p >= c.goal):
				seen.won = true
		await get_tree().process_frame
	_check(["lies", "mine", "theirs", "fell", "back", "won"].all(func(k): return seen.has(k)), "it sees the crown lying, worn, lost, itself coming back, and the points %s" % [seen.keys()])
	_check(Game.phase == "craft" and Game.slots[0].wins == 1, "and the result")


func _reign() -> void:
	var n := int(_args.get("n", "4"))
	var times := []
	var heads := []
	for i in int(_args.get("fights", "3")):
		Game.leave()
		await _steps(2)
		Game.fixed_seed = -1
		Game.fixed_look = _args.get("weather", "")
		Game.fixed_twist = _args.get("twist", "never")
		Game.start_local()
		for k in n:
			Game.add_bot_of(int(_args.get("level", "1")))
		if _args.has("big"):
			Game.set_big(true)
		Game.set_teams(_args.has("teams"))
		Game.set_royal(true)
		Game.begin()
		if Game.phase == "craft":
			Game._check_all_ready()
		await _steps(3)
		var m: Match = Game.match_node
		var free := 0.0
		var falls := 0
		var was := {}
		var t := 0.0
		while not m.over and t < 200.0:
			await _steps(1)
			t += 1.0 / 60.0
			free += 1.0 / 60.0 if not m.crown.wearer else 0.0
			for f in m.fighters.values():
				var dead: bool = f.state == Fighter.DEAD
				falls += int(dead and not was.get(f.id, false))
				was[f.id] = dead
		var pts: Array = m.crown.points.values().map(func(p): return int(p))
		pts.sort()
		times.append(roundi(t))
		heads.append(m.crown.moves)
		_check(m.over, "it ends after %.0f s: %d times on another head, lying around %.0f s, %d fell, points %s" % [t, m.crown.moves, free, falls, pts])
	print("  note  n=%d level %s%s: seconds %s, heads %s" % [n, _args.get("level", "1"), " teams" if _args.has("teams") else "", times, heads])


func _stroll() -> void:
	var n := int(_args.get("n", "3"))
	var kept := []
	var won := 0
	for i in int(_args.get("fights", "2")):
		Game.leave()
		await _steps(2)
		Game.start_local()
		Game._req_add("test1", Gear.PRESETS[0])
		for k in n:
			Game.add_bot_of(int(_args.get("level", "1")))
		Game.set_royal(true)
		Game.begin()
		Game._req_loadout(Game.my_slots()[0].id, Gear.PRESETS[0], true)
		await _steps(3)
		var m: Match = Game.match_node
		var c := m.crown
		var me: Fighter = m.fighters.values()[0]
		for v in m.views:
			v.dev = ""
		var way := [] # up each ramp, along the walkway, down at the end, and on to the next wall
		var up := [] # which walls have a walkway
		for q in 4:
			var t := Transform3D(Basis(Vector3.UP, -q * PI / 2.0), Vector3.ZERO)
			var high := m.arena.decks.any(func(d): return d.node.global_position.distance_to(t * Vector3(2, 2.4, 18.5)) < 6.0)
			up.append(high)
			way.append_array([t * Vector3(17, 0, 18.5), t * Vector3(9, 0, 18.5), t * Vector3(-9, 0, 18.5), t * Vector3(-14, 0, 18.3), t * Vector3(-17, 0, 17)] if high else [t * Vector3(15, 0, 17.5), t * Vector3(0, 0, 17.5), t * Vector3(-15, 0, 17.5)])
		m.clock = Match.COUNTDOWN
		await _steps(2)
		var at := 1 + randi() % 2 # on a walkway with a head start, the others where they begin
		var wall := up.find(true)
		for q in wall:
			at += 5 if up[q] else 3
		_put(me, way[at] + Vector3.UP * 2.6, 0)
		await _steps(20)
		Game.event.rpc("crown_on", [me.id])
		var t := 0.0
		var stuck := 0.0
		var turn := 0.0
		var before := Vector3.ZERO
		while not m.over and c.wearer == me:
			await _steps(1)
			t += 1.0 / 60.0
			var to: Vector3 = (way[at] - me.global_position).slide(Vector3.UP)
			if to.length() < 0.9:
				at = (at + 1) % way.size()
			stuck = stuck + 1.0 / 60.0 if me.global_position.distance_to(before) < 0.02 else 0.0
			before = me.global_position
			if _args.has("trace") and int(t * 60.0) % 60 == 0:
				print("  trace ", roundi(t * 10.0) / 10.0, " ", me.global_position.snapped(Vector3.ONE * 0.1), " to ", at, " bots ", m.bots.map(func(b): return "%s s%d b%d %s" % [b._f.global_position.snapped(Vector3.ONE * 0.1), b._f.state, b._f.stamina, b._climbs]))
			turn -= 1.0 / 60.0
			if stuck > 0.3:
				stuck = 0.0
				turn = 0.5
				_press(me, Dev.JUMP)
			me.in_yaw = atan2(-to.x, -to.z)
			_press(me, -1, Vector2(0, -1) if turn <= 0.0 else Vector2(1, -0.6).normalized())
		kept.append(roundi(t))
		print("  note  %d s; speed %.1f, the others %s" % [t, me.st.speed, m.bots.map(func(b): return "%.1f%s" % [b._f.st.speed, " bow" if b._f.st.ranged > 0.0 else ""])])
		won += int(m.over)
	print("  note  seconds until it was off: %s" % [kept])
	print("  note  n=%d level %s: the walker won %d of %d" % [n, _args.get("level", "1"), won, kept.size()])
	_check(won * 4 <= kept.size(), "walking round the edge with the crown does not win the round")


func _climb() -> void:
	var times := []
	var never := 0
	var first := int(_args.get("first", "1"))
	for number in range(first, first + int(_args.get("n", "4"))):
		Game.leave()
		await _steps(2)
		Game.fixed_seed = number if not _args.has("seed") else int(_args.seed)
		Game.start_local()
		Game._req_add("test1", Gear.PRESETS[0])
		Game.add_bot_of(int(_args.get("level", "1")))
		if _args.has("big"):
			Game.set_big(true)
		Game.begin()
		Game._req_loadout(Game.my_slots()[0].id, Gear.PRESETS[0].merged({"ranged": 0}, true), true)
		Game.slots[1].loadout = Game.slots[1].loadout.merged({"ranged": 0}, true)
		await _steps(3)
		var m: Match = Game.match_node
		m.clock = 10.0
		var me: Fighter = m.fighters.values()[0]
		var bot: Fighter = m.fighters.values()[1]
		for v in m.views:
			v.dev = ""
		var places := []
		for d in m.arena.decks:
			var at: Vector3 = d.node.global_position + Vector3.UP * 0.3
			if places.all(func(p): return p.distance_to(at) > 7.0):
				places.append(at)
		places.append(Vector3(0, 0.05, 0))
		for at: Vector3 in places.slice(0, 5):
			_put(me, at, 0)
			_put(bot, m.arena.spawns.reduce(func(a, b): return a if a.distance_to(at) > b.distance_to(at) else b), 0)
			var t := 0.0
			while t < 25.0:
				await _steps(1)
				t += 1.0 / 60.0
				me.global_position = at
				me.hp = 100.0
				bot.hp = maxf(bot.hp, 60.0)
				var to := bot.global_position - at
				if absf(to.y) < 0.9 and Vector2(to.x, to.z).length() < 2.4 and bot._ray(bot.center(), me.center(), Fighter.WORLD).is_empty():
					break
			times.append(roundi(t))
			never += int(t >= 25.0)
			if t >= 25.0:
				var b: Bot = m.bots[0]
				print("  note  arena %d: not to %s, stands at %s, way %s leg %d %s" % [number, at.snapped(Vector3.ONE * 0.1), bot.global_position.snapped(Vector3.ONE * 0.1), b._way.slice(b._leg, b._leg + 3), b._leg, b._climbs])
				print("  why   ", {"state": bot.state, "breath": roundi(bot.stamina), "move": bot.in_move, "detour": b._detour, "hop": b._hop, "known": b._known.get(me.id), "ready": m.paths.ready})
		var clock := Time.get_ticks_usec()
		for k in 20:
			m.paths.way(m.arena.spawns[k % 4], places[k % places.size()])
		var search := (Time.get_ticks_usec() - clock) / 20000.0
		var fresh := Paths.new(m.arena)
		var worst := 0.0
		var steps := 0
		while not fresh.ready:
			clock = Time.get_ticks_usec()
			fresh.update(1.0 / 60.0)
			worst = maxf(worst, (Time.get_ticks_usec() - clock) / 1000.0)
			steps += 1
		print("  note  map: %d places, drawn in %d steps of at most %.1f ms; finding a way takes %.1f ms" % [m.paths.size(), steps, worst, search])
	times.sort()
	print("  note  level %s: %d of %d places never reached; seconds %s" % [_args.get("level", "1"), never, times.size(), times])
	_check(never <= maxi(1, times.size() / 8), "computer fighters get to somebody up on a platform (%d of %d)" % [times.size() - never, times.size()])


func _hostcard() -> void:
	await _steps(3)
	_button("Host a game").pressed.emit()
	await _steps(3)
	_check(Game.phase == "lobby" and Game.online, "Host a game opens the lobby")
	Game.leave()
	await _steps(3)


func _packets() -> void:
	for boss in ["", "dragon"]:
		Game.leave()
		await _steps(2)
		Game.start_local()
		Game._req_add("test1", Gear.PRESETS[0])
		for i in 7:
			Game.add_bot()
		if boss:
			Game.set_boss_fight()
			Game.choose_boss(boss)
		Game.begin()
		Game._req_loadout(Game.my_slots()[0].id, Gear.PRESETS[0], true)
		await _steps(3)
		var m: Match = Game.match_node
		for p in m.arena.props:
			p.sleeping = false
			p.linear_velocity = Vector3.UP * 5.0
		var parts := m.snapshot_parts()
		var ids := []
		var things := {}
		var most := 0
		for part in parts:
			most = maxi(most, var_to_bytes([Game.round_no, part]).size())
			ids.append_array(part[1].map(func(d): return d[0]))
			for k in range(0, part[2].size(), 8):
				things[int(part[2][k])] = true
		_check(most < 1330, "%s: at most %d bytes in each of %d packets" % [boss if boss else "brawl", most, parts.size()])
		_check(ids == m.fighters.keys(), "all %d fighters are in it once" % ids.size())
		_check(things.size() == m.arena.props.size(), "and all %d crates" % things.size())


func _castle_start(people: int, bots := 0) -> Match:
	Game.start_local()
	for i in people:
		Game._req_add("test%d" % i, Gear.PRESETS[0])
	Game.set_castle()
	for i in bots:
		Game.add_bot()
	Game.begin()
	for s in Game.my_slots():
		Game._req_loadout(s.id, s.loadout, true)
	if people == 0:
		Game.start_fight()
	await _steps(3)
	var m: Match = Game.match_node
	for v in m.views:
		v.dev = ""
		v._intro = 0.0
	return m


func _castle() -> void:
	Game.start_local()
	Game._req_add("test0", Gear.PRESETS[0])
	Game.set_teams(true)
	Game.set_castle()
	_check(Game.castle and not Game.teams and not Game.boss_fight and not Game.royal, "the castle is a mode of its own")
	if _args.has("dir"):
		await _wait(2.5)
		await _shot("castle_lobby")
	Game.leave()
	await _steps(3)
	var m := await _castle_start(1)
	var c := m.castle
	var a: Fighter = m.fighters.values()[0]
	_check(c != null and Game.phase == "fight", "one player may start alone")
	if _args.has("dir"):
		await _shot("castle_intro")
	m.clock = Match.COUNTDOWN
	await _steps(5)
	_check(c.building and c.wave == 1 and c.supplies == 110, "time to build, with supplies (%d)" % c.supplies)
	_check(m.castle.raiders().all(func(f): return f.absent and not f.visible), "no raiders yet")
	_put(a, Vector3(0, 0.05, 4), 0)
	await _steps(3)
	c.ask(a, "build", ["wall", Vector3(0, 0, 7), 0])
	await _steps(2)
	_check(c.arena.pieces.size() == 1 and c.supplies == 102, "a wall for 8")
	c.ask(a, "build", ["fence", Vector3(0, 0, 7), 0])
	c.ask(a, "build", ["wall", Vector3(1, 0, 1), 0])
	c.ask(a, "build", ["wall", Vector3(0, 0, 17), 0])
	c.ask(a, "build", ["wall", Vector3(NAN, 0, 5), 0])
	c.ask(a, "build", ["keep", Vector3(4, 0, 5), 0])
	await _steps(2)
	_check(c.arena.pieces.size() == 1 and c.supplies == 102, "not on another piece, on the treasure, too far away or nonsense")
	c.ask(a, "build", ["gate", Vector3(2, 0, 7), 0])
	c.ask(a, "build", ["tower", Vector3(-4, 0, 7), 2])
	await _steps(2)
	c.ask(a, "build", ["ballista", Vector3(-4, 0, 7), 0])
	await _steps(2)
	var top: int = c.arena.pieces[-1]
	_check(c.arena.blocks[top].piece == "ballista" and c.arena.blocks[top].at.y == Castle.TOP, "a ballista on a tower")
	_check(c.supplies == 50, "all that costs 60 in total (%d left)" % c.supplies)
	# through the gate
	_put(a, Vector3(2, 0.05, 5), PI)
	_press(a, -1, Vector2(0, -1))
	a.in_yaw = PI
	await _steps(70)
	_check(a.global_position.z > 8.0, "we walk through our gate (z %.1f)" % a.global_position.z)
	var r: Fighter = c.raiders()[0]
	r.absent = false
	r.visible = true
	r.revive(100.0, Vector3(2, 0.05, 7.8))
	_put(r, Vector3(2, 0.05, 7.8), 0)
	_put(a, Vector3(2, 0.05, 6.3), PI)
	_press(a, Dev.LIGHT)
	a.in_yaw = PI
	await _steps(30)
	_check(r.hp < 100.0, "our blades go through the bars of the gate (%.0f left)" % r.hp)
	r.die()
	await _steps(2)
	_put(a, Vector3(0, 0.05, 5), PI)
	_press(a, -1, Vector2(0, -1))
	await _steps(60)
	_check(a.global_position.z < 7.0, "but not through a wall")
	_press(a, -1)
	# damage, mend, remove
	var wall: int = c.arena.pieces[0]
	_check(not m._damage_block(wall, 100.0, a.id), "we do not break our own castle")
	m._damage_block(wall, 100.0, r.id)
	_check(c.arena.blocks[wall].hp == 320.0, "a hammer breaks stone (%.0f)" % c.arena.blocks[wall].hp)
	m._damage_block(wall, 10.0, r.id)
	_check(c.arena.blocks[wall].hp == 316.0, "a blade scratches it")
	var before := c.supplies
	c.ask(a, "mend", [wall])
	await _steps(1)
	_check(c.arena.blocks[wall].hp == 420.0 and c.supplies < before, "mending costs %d" % (before - c.supplies))
	before = c.supplies
	c.ask(a, "remove", [c.arena.pieces[1]])
	await _steps(1)
	_check(c.supplies == before + 10 and c.arena.blocks[c.arena.pieces[1]].hp == 0.0, "taking the gate away gives it all back")
	# up the tower, man the ballista, shoot
	_put(a, Vector3(-4, Castle.TOP + 0.05, 8.0), 0)
	await _steps(5)
	_check(a.grounded and a.global_position.y > 3.3, "one can stand on the tower (%.1f)" % a.global_position.y)
	_press(a, Dev.SHOVE)
	await _steps(4)
	_check(a.manning == top, "shove takes hold of the ballista")
	r.absent = false
	r.revive(100.0, Vector3(-4, 0.05, 15))
	r.visible = true
	_put(r, Vector3(-4, 0.05, 15), 0)
	a.in_yaw = PI + 0.12
	a.in_pitch = -0.6
	m.set_physics_process(true)
	await _steps(2)
	var at_first := r.hp
	a._press(Dev.LIGHT) if a.has_method("_press") else _press(a, Dev.LIGHT)
	a.in_yaw = PI + 0.12
	a.in_pitch = -0.6
	await _steps(1)
	_check(c.loads.get(top, 0.0) > 0.0, "it shoots and has to be loaded again")
	await _steps(30)
	_check(r.hp < at_first - 50.0, "the bolt hits hard: %.0f of %.0f left" % [r.hp, at_first])
	_press(a, Dev.SHOVE)
	await _steps(4)
	_check(a.manning < 0, "and lets go")
	r.die()
	await _steps(2)
	# ready starts the wave
	c.ask(a, "ready", [])
	await _steps(3)
	_check(not c.building, "everybody ready: the wave comes")
	c.ask(a, "build", ["fence", Vector3(4, 0, 5), 0])
	await _steps(1)
	_check(c.arena.pieces.size() == 4, "no building during the wave")
	await _steps(200)
	_check(c.raiders().any(func(f): return f.state != Fighter.DEAD and f.visible), "raiders are here")
	a.die()
	await _steps(60 * 7)
	_check(a.state != Fighter.DEAD and not m.over, "a fallen defender comes back")
	# tower falls with the ballista
	m._damage_block(c.arena.pieces[2], 9999.0, r.id)
	await _steps(40)
	_check(c.arena.blocks[top].hp <= 0.0 or c.arena.blocks[top].node.collision_layer == 0, "the ballista falls with its tower")
	for i in 40: # beat the wave
		c.to_come = 0
		for f in c.raiders():
			if f.state != Fighter.DEAD:
				f.die()
		await _steps(2)
		if c.building:
			break
	_check(c.building and c.held == 1 and c.wave == 2, "wave beaten, time to build again")
	c.ask(a, "ready", [])
	await _steps(5)
	c.gold = 0.1
	_put(a, Vector3(-18, 0.05, -18), 0)
	var one: Fighter = c.raiders()[1]
	c._send(one)
	_put(one, Vector3(0, 0.05, 1.4), 0)
	var t := 0
	while not m.over and t < 400:
		await _steps(1)
		t += 1
	_check(c.lost and m.over, "no treasure left: the castle has fallen")
	while Game.phase == "fight":
		await get_tree().physics_frame
	_check("1 wave" in Game.info and Game.best_waves == 1, "the message: " + Game.info)
	_check(Game.slots.size() == 1 and Game.slots[0].wins == 0, "the raiders are gone again")


func _note(t: String) -> void:
	print("  note ", t)


## Layouts to try: none, ring (stone all round with a gate), gap (ring with an opening), fence.
func _castle_plan(kind: String) -> Array:
	var out := []
	if kind == "none":
		return out
	var piece := "fence" if kind == "fence" else "wall"
	for side in 4:
		for k in 5:
			var at := Vector3(-4 + k * 2, 0, -5).rotated(Vector3.UP, side * PI / 2.0).round()
			if k == 2 and side == 0:
				if kind != "gap":
					out.append(["gate", at, side])
			else:
				out.append([piece, at, side])
	if kind == "fort": # and a ballista on a tower behind the wall, on two sides
		for p in [Vector3(-3, 0, -3), Vector3(3, 0, 3)]:
			out.append(["tower", p, 0])
			out.append(["ballista", p, 0])
	return out


## people= bots, plan=, level=, rich= (supplies do not matter)
func _siege() -> void:
	Game.bot_level = int(_args.get("level", "1"))
	Game.health = 1
	var m := await _castle_start(0, int(_args.get("people", "2")))
	var c := m.castle
	m.clock = Match.COUNTDOWN
	await _steps(3)
	var who: Fighter = c.defenders()[0]
	var plan := _castle_plan(_args.get("plan", "ring"))
	var since := 0.0
	var smashed := {}
	var over_wall := 0
	var log := []
	for wave in 14:
		for p in plan: # build what there is money for, the rest later
			if (c.arena.piece_at(p[1]) < 0 or p[0] == "ballista" and c.arena.pieces.all(func(i): return c.arena.blocks[i].piece != "ballista" or c.arena.blocks[i].hp <= 0.0 or c.arena.blocks[i].at.distance_to(p[1]) > 4.0)) and (_args.has("rich") or c.supplies >= Castle.PIECES[p[0]].cost):
				if _args.has("rich"):
					c.supplies = 9999
				who.global_position = Vector3(p[1].x * 0.6, 0.05, p[1].z * 0.6)
				await _steps(1)
				c.ask(who, "build", [p[0], p[1], p[2]])
				await _steps(1)
		for i in c.arena.pieces:
			c.ask(who, "mend", [i])
		var stood := c.arena.pieces.filter(func(i): return c.arena.blocks[i].hp > 0.0).size()
		_put(who, c.home_of(who), 0)
		await _steps(60)
		c.left = 0.0
		var t := 0.0
		var g := c.gold
		await _steps(5)
		while not c.building and not m.over and t < 240.0:
			await _steps(30)
			t += 0.5
		var stands := c.arena.pieces.filter(func(i): return c.arena.blocks[i].hp > 0.0).size()
		log.append("w%d %ds gold %d->%d pieces %d->%d" % [wave + 1, t, g, c.gold, stood, stands])
		if t >= 240.0:
			for f in c.raiders():
				if f.state != Fighter.DEAD:
					log.append("STUCK %s at %s" % [Gear.weapon_name(f.info.loadout), f.global_position])
			break
		if m.over:
			break
	_note("%s, %s bots level %s: held %d %s | %s" % [_args.get("plan", "ring"), _args.get("people", "2"), _args.get("level", "1"), c.held, c.tally, " | ".join(log)])


func _castlehost() -> void:
	_check(Game.start_host() == "", "hosting")
	Game.add_player("host_dev")
	while Game.slots.size() < 2:
		await get_tree().process_frame
	await _wait(0.5)
	Game.set_castle()
	Game.begin()
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[0], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var m: Match = Game.match_node
	var other: Fighter = m.fighters.values()[1]
	await _wait(8.0)
	_check(m.castle.arena.pieces.size() == 1, "the other one built a wall")
	m._damage_block(m.castle.arena.pieces[0], 60.0, m.castle.raiders()[0].id)
	m.castle.ask(m.fighters.values()[0], "ready", [])
	await _wait(6.0)
	_check(not m.castle.building, "both ready: it begins")
	other.die()
	await _wait(8.0)
	_check(other.state != Fighter.DEAD, "the other one is back")
	m.castle.gold = 0.0
	while Game.phase == "fight":
		await get_tree().process_frame
	await _wait(1.0)


func _castlejoin() -> void:
	await _wait(1.0)
	Game.join("127.0.0.1")
	while Game.phase != "lobby":
		await get_tree().process_frame
	Game.add_player("join_dev")
	while Game.phase != "craft":
		await get_tree().process_frame
	_check(Game.castle, "the other computer knows about the castle")
	Game.send_loadout(Game.my_slots()[0].id, Gear.PRESETS[1], true)
	while Game.phase != "fight":
		await get_tree().process_frame
	var m: Match = Game.match_node
	var c := m.castle
	var me: Fighter = m.views[0].fighter
	while c.wave == 0:
		await get_tree().process_frame
	_check(c.building and c.supplies > 100, "it sees the supplies (%d)" % c.supplies)
	var had := c.supplies
	var at := (me.global_position * Vector3(1, 0, 1)).normalized() * 7.0
	Game.castle_ask.rpc_id(1, me.id, "build", ["wall", at, 0])
	Game.castle_ask.rpc_id(1, m.fighters.values()[0].id, "build", ["wall", -at, 0]) # not ours to command
	await _wait(1.5)
	_check(c.arena.pieces.size() == 1 and c.supplies == had - 8, "it builds one wall")
	Game.castle_ask.rpc_id(1, me.id, "ready", [])
	var seen := {}
	while Game.phase == "fight":
		if is_instance_valid(c) and is_instance_valid(me):
			if c.arena.pieces and c.arena.blocks[c.arena.pieces[0]].hp < 420.0:
				seen.hurt = true
			if not c.building:
				seen.wave = true
			if c.raiders().any(func(f): return f.visible and f.state != Fighter.DEAD and f.shown_position().length() < 17.0):
				seen.raiders = true
			if me.state == Fighter.DEAD:
				seen.fell = true
			elif seen.has("fell") and me.hp > 50.0:
				seen.back = true
		await get_tree().process_frame
	_check(["hurt", "wave", "raiders", "fell", "back"].all(func(k): return seen.has(k)), "it sees the damage, the wave, raiders walking, falling and coming back %s" % [seen.keys()])
	_check("castle" in Game.info, "and the result: " + Game.info)


## Pictures of a small castle being built and attacked.
func _castleshow() -> void:
	var m := await _castle_start(1, 1)
	var c := m.castle
	var v: PlayerView = m.views[0]
	var a := v.fighter
	m.clock = Match.COUNTDOWN + 2.0
	await _steps(5)
	c.supplies = 900
	for p in _castle_plan("fort"):
		a.global_position = Vector3(p[1].x * 0.6, 0.05, p[1].z * 0.6)
		await _steps(1)
		c.ask(a, "build", [p[0], p[1], p[2]])
		await _steps(1)
	c.supplies = 64
	c.left = 60.0
	_put(a, Vector3(1, 0.05, 9.5), PI)
	v.yaw = PI
	v.pitch = -0.35
	v.dev = "kbm"
	v.builder.chosen = 2
	await _wait(1.2)
	await _shot("castle_build")
	_put(a, Vector3(9, 0.05, -12), 2.4)
	v.yaw = 2.4
	v.pitch = -0.2
	v.builder.chosen = 0
	await _wait(1.0)
	await _shot("castle_outside")
	m._damage_block(c.arena.pieces[0], 200.0, c.raiders()[0].id)
	c.wave = 4
	c.sides = [0, 1]
	c.ask(a, "ready", [])
	_put(a, Vector3(3, Castle.TOP + 0.05, 4), 0)
	v.yaw = 0.0
	v.pitch = -0.25
	await _wait(9.0)
	await _shot("castle_wave")


## Random people against a computer fighter, in random arenas. With "learn" most of them are
## variations of those who did best so far, to dig out weak spots. Without it, it is the exam.
func _spar() -> void:
	var n := int(_args.get("n", "14"))
	var first := int(_args.get("from", "0"))
	var level := int(_args.get("level", "3"))
	var good := []
	var won := [0, 0, 0]
	var by := {}
	var hurt := {}
	var long := 0.0
	var kept := 0.0
	Game.health = 1
	for i in n:
		var r := RandomNumberGenerator.new()
		r.seed = hash("style %d" % (first + i))
		seed(first + i)
		var style: Dictionary = SPARRING.draw_patient(r) if _args.has("patient") else SPARRING.draw(r)
		var gear: Dictionary = SPARRING.gear(r)
		if _args.has("learn") and i >= 6 and i % 4:
			var old: Array = good[r.randi() % mini(4, good.size())]
			style = SPARRING.change(old[1], r)
			gear = old[2] if r.randf() < 0.7 else gear
		if _args.has("big_too") or r.randf() < 0.5:
			_args["big"] = ""
		else:
			_args.erase("big")
		Game.fixed_seed = r.randi_range(1, 999999)
		var mine := {}
		if _args.has("tank"):
			gear = PERSON.TANK
		# a real match: somebody with a controller, and a computer fighter that joins as usual
		Game.start_local()
		Game._req_add("pad9", gear)
		Game.add_bot_of(level)
		mine = Game.slots[1].loadout
		Game.big = _args.has("big")
		Game.begin()
		for s in Game.slots.duplicate():
			if not s.bot:
				Game._req_loadout(s.id, s.loadout, true)
		var m: Match = Game.match_node
		m.clock = 10.0
		for v in m.views:
			v.dev = ""
			v.set_physics_process(false)
		await _steps(3)
		var fs: Array = m.fighters.values()
		var high: Vector3 = _surface(m, r, true) if style.high else Vector3.INF
		style.high = high != Vector3.INF
		_put(fs[0], high if style.high else _surface(m, r, false), 0)
		if not _args.has("starts"):
			_put(fs[1], _surface(m, r, false), 0)
		await _steps(2)
		var p = SPARRING.new(fs[0], style)
		var t := 0.0
		var hp: float = fs[1].hp
		var was := "idle"
		while not m.over and t < 60.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if not m.over:
				p.update(1.0 / 60.0, fs[1])
			if fs[1].hp < hp - 0.5:
				hurt[was] = hurt.get(was, 0.0) + (hp - fs[1].hp) / n
			hp = fs[1].hp
			was = "above" if fs[0].dir == Fighter.PLUNGE and fs[0].state == Fighter.ATTACK else "shot" if fs[0].aiming else "back" if fs[1].forward().dot((fs[0].global_position - fs[1].global_position).normalized()) < 0.2 \
				else ["idle", "attack", "block", "dodge", "stun", "climb", "dead"][fs[1].state]
			if fs[1].stamina < 15.0:
				was += " tired"
		long += t / n
		var who := 2 if not m.over else 0 if fs[1].state != Fighter.DEAD else 1
		won[who] += 1
		if who == 0:
			kept += fs[1].hp / fs[1].max_hp
		for k in ["high" if style.high else "low", "big" if Game.big else "small"]:
			by[k] = by.get(k, [0, 0, 0])
			by[k][who] += 1
		var score: float = (1.0 - fs[1].hp / fs[1].max_hp) - (1.0 - fs[0].hp / fs[0].max_hp) * 0.5
		good.append([score, style, gear])
		good.sort_custom(func(x, y): return x[0] > y[0])
		if who == 1:
			var text := []
			for k in style:
				text.append("%s %.1f" % [k, float(style[k])])
			print("  lost  %d %s | %s | me %s | %.0f s, %.0f%% left | %s" % [first + i, "high" if style.high else "low", Gear.weapon_name(gear), Gear.weapon_name(mine), t, 100.0 * fs[0].hp / fs[0].max_hp, ", ".join(text)])
		elif who == 2:
			print("  draw  %d %s" % [first + i, "high" if style.high else "low"])
		Game.leave()
		await _steps(2)
	_note("SPAR level %d from %d: computer %d person %d nobody %d | %.0f s | keeps %.0f%% | %s | hurt %s" % [level, first, won[0], won[1], won[2], long, 100.0 * kept / maxi(1, won[0]), by, hurt])


## A fight against a computer fighter is written down, one against a boss is not.
func _record() -> void:
	Recorder.folder = "user://test_fights"
	for n in DirAccess.get_files_at(Recorder.folder):
		DirAccess.remove_absolute(Recorder.folder + "/" + n)
	Game.start_local()
	Game._req_add("pad9", PERSON.TANK)
	Game.add_bot_of(3)
	Game.begin()
	for s in Game.slots.duplicate():
		if not s.bot:
			Game._req_loadout(s.id, s.loadout, true)
	var m: Match = Game.match_node
	for v in m.views:
		v.dev = ""
		v.set_physics_process(false)
	var fs: Array = m.fighters.values()
	var p = PERSON.new(fs[0], "rush")
	var t := 0.0
	while is_instance_valid(m) and not m.over and t < 90.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if m.clock > Match.COUNTDOWN and not m.over:
			p.update(1.0 / 60.0, fs[1])
	_check(m.over, "the fight ended")
	Game.leave()
	await _steps(5)
	var files := DirAccess.get_files_at(Recorder.folder)
	_check(files.size() == 1, "one fight was written down (%d)" % files.size())
	if files:
		var text := FileAccess.get_file_as_string(Recorder.folder + "/" + files[0])
		var lines := text.strip_edges().split("\n")
		var head: Dictionary = JSON.parse_string(lines[0])
		var last: Array = JSON.parse_string(lines[-1])
		_check(head.who.size() == 2 and head.who[1].level == 3 and not "name" in head.who[0], "with both fighters, and no names")
		_check(minf(last[1][11], last[2][11]) <= 0.0, "up to the last blow")
		_check(last.size() == 3 and absf(lines.size() * Recorder.STEP - last[0]) < 1.0, "20 times a second: %d lines, %.0f s, %d kB" % [lines.size(), last[0], text.length() / 1024])
	Game.start_local()
	Game._req_add("pad9", PERSON.TANK)
	Game.boss_fight = true
	Game.begin()
	for x in Game.slots.duplicate():
		if not x.bot:
			Game._req_loadout(x.id, x.loadout, true)
	await _steps(3)
	_check(Game.match_node != null and Game.match_node.record == null, "boss fights are not written down")
	Game.boss_fight = false
	Game.leave()


## Somewhere to stand, up high or on the ground.
func _surface(m: Match, r: RandomNumberGenerator, high: bool) -> Vector3:
	var space := m.fighters.values()[0].get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	for i in 300:
		var edge: float = m.arena.half - 3.0
		var at := Vector3(r.randf_range(-edge, edge), 9.0, r.randf_range(-edge, edge))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0))
		if not hit or hit.normal.y < 0.95 or hit.collider is Prop or hit.collider is Fighter or m.arena.zone_at(hit.position, ["spikes", "fire"], 1.0):
			continue
		if high and hit.position.y > 1.8 and hit.position.y < 5.0 or not high and hit.position.y < 0.1:
			var ball := PhysicsShapeQueryParameters3D.new()
			var shape := SphereShape3D.new()
			shape.radius = 0.5
			ball.shape = shape
			ball.transform.origin = hit.position + Vector3.UP * 0.9
			if space.intersect_shape(ball, 1).is_empty():
				return hit.position + Vector3.UP * 0.05
	return Vector3.INF if high else Vector3(0, 0.05, 12)


func _person() -> void:
	var trick: String = _args.get("trick", "mix")
	var n := int(_args.get("n", "20"))
	var won := [0, 0, 0] # the computer, the person, nobody
	var left := [0.0, 0.0]
	var by_gear := {}
	var hurt := [{}, {}]
	var long := 0.0
	Game.health = 1
	for i in n:
		var k := int(_args.get("gear", str(i % Gear.PRESETS.size())))
		var gear: Dictionary = Gear.PRESETS[k] if _args.has("cheap") else Gear.MASTERS[k % Gear.MASTERS.size()]
		var fs := await _start(PERSON.TANK if trick == "hunt" or _args.has("tank") else PERSON.GEAR, gear)
		var m: Match = Game.match_node
		for v in m.views:
			v.dev = ""
			v.set_physics_process(false)
		_put(fs[0], Vector3(-16, 0.05, 6), 0)
		_put(fs[1], Vector3(-16, 0.05, -2), 180)
		var b := Bot.new(fs[1])
		b.level = int(_args.get("level", "3"))
		m.bots.append(b)
		var p = PERSON.new(fs[0], trick)
		p.late = int(_args.get("late", "13"))
		if trick in ["high", "drop"]:
			_put(fs[0], m.arena.decks[i % m.arena.decks.size()].node.global_position + Vector3.UP * 0.4, 0)
			_put(fs[1], Vector3(0, 0.05, 0), 0)
		if trick == "hunt":
			_put(fs[0], Vector3([-2.1, 2.1][i % 2], 3.75, -2.5 if i % 4 < 2 else 2.5), 0)
			_put(fs[1], Vector3(-9 + i % 4 * 6, 0.05, 11 if i % 2 else -11), 0)
		var t := 0.0
		var hp := [fs[0].hp, fs[1].hp]
		var was := ["idle", "idle"]
		while not m.over and t < 60.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if not m.over:
				p.update(1.0 / 60.0, fs[1])
			for k2 in 2: # what they were doing when they got hurt
				var f: Fighter = fs[k2]
				if f.hp < hp[k2] - 0.5:
					var what: String = "shot" if fs[1 - k2].st.ranged > 0.0 else was[k2]
					hurt[k2][what] = hurt[k2].get(what, 0.0) + (hp[k2] - f.hp) / n
				hp[k2] = f.hp
				was[k2] = ["idle", "attack", "block", "dodge", "stun", "dead"][mini(f.state, 5)] if f.state != Fighter.ATTACK else "winding" if f.state_t < f.lands_at() else "spent"
		long += t
		var who := 2 if not m.over else 0 if fs[1].state != Fighter.DEAD else 1
		won[who] += 1
		if who == 1:
			left[1] += fs[0].hp / fs[0].max_hp
			by_gear[Gear.weapon_name(gear)] = by_gear.get(Gear.weapon_name(gear), 0) + 1
		elif who == 0:
			left[0] += fs[1].hp / fs[1].max_hp
		Game.leave()
		await _steps(2)
	_note("%s: computer %d, person %d, nobody %d | %.0f s | winner keeps %.0f%% / %.0f%% | lost with %s" % [trick, won[0], won[1], won[2], long / n,
		100.0 * left[0] / maxi(1, won[0]), 100.0 * left[1] / maxi(1, won[1]), by_gear])
	if int(_args.get("level", "3")) == 3:
		_check(won[0] >= won[1] * 2, "the legendary one wins most fights against %s: %d to %d" % [trick, won[0], won[1]])
	for k in 2:
		_note("  %s hurt while: %s" % [["person", "computer"][k], ", ".join(hurt[k].keys().map(func(w): return "%s %.0f" % [w, hurt[k][w]]))])
