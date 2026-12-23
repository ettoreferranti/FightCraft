extends Node
## Session state and networking. The host owns everything: clients send requests
## and controller input, the host simulates and sends results back. Local games
## use exactly the same path with no peers connected.

signal changed
signal notice(text: String)

const PORT := 24545
const DISCOVERY_PORT := 24546
const ASK_PORT := 24549 # hosts answer here
const DISCOVERY_TAG := "FIGHTCRAFT19" # change it when old versions can no longer join
const MAX_PLAYERS := 8 # in the big arena
const SMALL_ARENA := 4 # how many fit into the small one
const MAX_HERE := 4 # split-screen players on one computer
const TEAMS := 4
const WINS_NEEDED := 3
const NAME_LENGTH := 16
const COLORS := [Color("c0392b"), Color("2e6fc9"), Color("2f9e54"), Color("d9a520"),
	Color("8644b8"), Color("e0701c"), Color("27a7a7"), Color("e06aa8")] # teams wear the first four
const COLOR_NAMES := ["Red", "Blue", "Green", "Gold", "Purple", "Orange", "Teal", "Pink"]

var save_path := "user://loadouts.cfg"
var settings_path := "user://settings.cfg"
# settings of this computer only
const SOUND := [["off", -80.0], ["quiet", -14.0], ["medium", -7.0], ["loud", 0.0]]
const MOUSE := [["slow", 0.6], ["normal", 1.0], ["fast", 1.6], ["very fast", 2.4]]
enum { LOCK_OFF, LOCK_CLOSE, LOCK_ON }
const LOCK := [["off", "keep your eyes open"], ["close only", "up to 6 m, no bows"], ["on", "up to 25 m"]]
const HEALTH := [["low", 100.0], ["normal", 125.0], ["high", 160.0], ["very high", 200.0]]
var lock := LOCK_OFF # may people lock on to an enemy? The host decides
var health := 1 # of everybody at the start of a round, the host decides
var blood := true
var sound := 3
var mouse := 1
var bot_level := 1 # of the computer fighter added last, see Bot.LEVELS; each has its own in its slot
var slots: Array = [] # {id, peer, dev, bot, loadout, ready, wins, color, team, level, glory, why, name, nick}
var teams := false # else everybody fights alone
var boss_fight := false # or everybody together against the giant Santa or the dragon
var royal := false # steal the crown, alone or in teams, instead of being the last one standing
var castle := false # or everybody together builds a castle and holds it against raiders
var best_waves := 0 # on this computer
var fixed_boss := "santa" # who it is, or "surprise"
var big := false # the big arena
var phase := "menu" # menu, lobby, craft, fight
var round_no := 0
var arena_seed := 0 # this round's arena
var look := "snow" # this round's weather or theme, see Looks
var fixed_look := "" # host's choice; empty = random every round
var twist := "" # this round's silly rule, see Twists
var fixed_twist := "surprise" # host's choice, one of Twists.all_choices()
var _last_twist := ""
var _twist_bag: Array = [] # those still to come, see Twists.pick
var _plain_rounds := 1 # since the last twist
var fixed_seed := -1 # host's choice; -1 = a new arena every round
var info := ""
var match_node: Node = null
var _last_phase := ""
var online := false
var found_hosts := {} # ip -> last seen (ms)
var _next_id := 1
var _udp: PacketPeerUDP
var _beacon := 0.0
var _to_ask: Array = [] # addresses still to ask in this sweep
var broadcasts := true # checks switch it off to behave like an iPad


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func(): notice.emit("Connected!"))
	multiplayer.connection_failed.connect(func(): leave("Could not connect to that computer."))
	multiplayer.server_disconnected.connect(func(): leave("The host left the game."))


func _input(e: InputEvent) -> void:
	Dev.track(e)


func is_host() -> bool:
	return multiplayer.is_server()


func my_slots() -> Array:
	var me := multiplayer.get_unique_id()
	return slots.filter(func(s): return s.peer == me and not s.bot)


func slot(id: int) -> Dictionary:
	for s in slots:
		if s.id == id:
			return s
	return {}


## The name somebody typed in the lobby, else their colour, or a silly one for computer fighters.
func slot_name(s: Dictionary) -> String:
	return s.name if s.get("name", "") else plain_name(s)


func plain_name(s: Dictionary) -> String:
	if s.has("foe"):
		return BOSSES[s.foe][0] if BOSSES.has(s.foe) else "Raider" if s.foe == "raider" else "Schmutzli" if s.has("costume") else "Elf"
	if s.bot:
		return {"santa": "Santa", "schmutzli": "Schmutzli"}.get(costume(s), s.nick)
	var n: String = COLOR_NAMES[color_no(s)]
	if teams: # Red 1, Red 2 ...
		n += " %d" % (slots.filter(func(x): return x.team == s.team and x.id < s.id).size() + 1)
	return n


## Teams share a colour, otherwise everybody has their own.
func color_no(s: Dictionary) -> int:
	return s.team if teams else s.color


func color_of(s: Dictionary) -> Color:
	return COLORS[color_no(s)]


func same_side(a: Dictionary, b: Dictionary) -> bool:
	return a.id == b.id or (teams and a.team == b.team) or (together() and a.has("foe") == b.has("foe"))


## Everybody on one side, against the computer.
func together() -> bool:
	return boss_fight or castle


## How many parties would fight each other.
func sides() -> int:
	if together():
		return 0 if slots.is_empty() else 2
	var seen := {}
	for s in slots:
		seen[s.team if teams else s.id] = true
	return seen.size()


func side_name(s: Dictionary) -> String:
	return COLOR_NAMES[s.team] + " team" if teams else slot_name(s)


## At Christmas the first computer fighter is Santa, the second is Schmutzli and the others are elves.
func costume(s: Dictionary) -> String:
	if s.has("foe"):
		return s.get("costume", s.foe) if s.foe not in ["dragon", "raider"] else ""
	if look != "christmas":
		return ""
	if not s.bot or together():
		return "hat"
	var here := slots.filter(func(x): return x.bot).map(func(x): return x.id)
	return {0: "santa", 1: "schmutzli"}.get(here.find(s.id), "elf")


# --- starting and stopping ------------------------------------------------

func start_local() -> void:
	_reset()
	phase = "lobby"
	changed.emit()


func start_host() -> String:
	_reset()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_PLAYERS) != OK:
		return "Could not start hosting. Is another game already hosting here?"
	multiplayer.multiplayer_peer = peer
	online = true
	_udp = PacketPeerUDP.new()
	_udp.bind(ASK_PORT)
	_udp.set_broadcast_enabled(true)
	phase = "lobby"
	changed.emit()
	return ""


func join(ip: String) -> String:
	stop_search()
	_reset()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		return "That address does not look right."
	multiplayer.multiplayer_peer = peer
	online = true
	return ""


func leave(message := "") -> void:
	_reset()
	phase = "menu"
	info = message
	changed.emit()


func _reset() -> void:
	stop_search()
	if online:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	_last_phase = ""
	slots = []
	teams = false
	boss_fight = false
	royal = false
	castle = false
	big = false
	round_no = 0
	twist = ""
	info = ""
	_next_id = 1


func _lan_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32)):
			out.append(a)
	return out


func lan_ip() -> String:
	var out := _lan_addresses()
	return " or ".join(out) if out else "unknown (no network?)"


# --- finding games on the local network -------------------------------------
# Hosts announce themselves to the whole network. Apple does not let iPads do that,
# so whoever is searching also asks every nearby address, and hosts answer.

func start_search() -> void:
	stop_search()
	found_hosts.clear()
	_udp = PacketPeerUDP.new()
	if _udp.bind(DISCOVERY_PORT) != OK:
		_udp = null


func _neighbours() -> Array:
	var out := []
	for a in _lan_addresses():
		var start: String = a.substr(0, a.rfind(".") + 1)
		for i in range(1, 255):
			out.append(start + str(i))
	return out


func stop_search() -> void:
	_to_ask.clear()
	_beacon = 0.0
	if _udp:
		_udp.close()
	_udp = null


func _process(dt: float) -> void:
	if not _udp:
		return
	if online and is_host():
		_beacon -= dt
		if _beacon <= 0.0 and phase == "lobby":
			_beacon = 1.0
			if broadcasts:
				_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
				_udp.put_packet(DISCOVERY_TAG.to_utf8_buffer())
		while _udp.get_available_packet_count() > 0:
			var asked := _udp.get_packet().get_string_from_utf8()
			if asked == DISCOVERY_TAG + "?" and phase == "lobby":
				_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
				_udp.put_packet(DISCOVERY_TAG.to_utf8_buffer())
	elif not online:
		_beacon -= dt
		if _to_ask.is_empty() and _beacon <= 0.0:
			_beacon = 1.5
			_to_ask = _neighbours()
		for i in mini(8, _to_ask.size()): # a few at a time, not to flood the network
			_udp.set_dest_address(_to_ask.pop_back(), ASK_PORT)
			_udp.put_packet((DISCOVERY_TAG + "?").to_utf8_buffer())
		while _udp.get_available_packet_count() > 0:
			var text := _udp.get_packet().get_string_from_utf8()
			if text == DISCOVERY_TAG:
				found_hosts[_udp.get_packet_ip()] = Time.get_ticks_msec()


# --- lobby and crafting requests ---------------------------------------------

func _on_peer_connected(id: int) -> void:
	if is_host():
		_sync.rpc_id(id, slots, phase, round_no, info, arena_seed, look, teams, big, twist, boss_fight, royal, castle)


func _on_peer_disconnected(id: int) -> void:
	if not is_host():
		return
	for s in slots.filter(func(x): return x.peer == id):
		if match_node:
			match_node.drop_fighter(s.id)
	slots = slots.filter(func(x): return x.peer != id)
	if phase == "craft" and sides() < 2:
		phase = "lobby"
	_push()
	if phase == "craft":
		_check_all_ready()


func _push() -> void:
	if online:
		multiplayer.multiplayer_peer.refuse_new_connections = phase != "lobby"
	_sync.rpc(slots, phase, round_no, info, arena_seed, look, teams, big, twist, boss_fight, royal, castle)


@rpc("authority", "call_local", "reliable")
func _sync(s: Array, p: String, r: int, i: String, a: int, l: String, in_teams: bool, large: bool, silly: String, as_one: bool, for_crown: bool, with_castle: bool) -> void:
	var ended := _last_phase == "fight" and p == "craft" # the host has changed phase already
	_last_phase = p
	slots = s
	teams = in_teams
	boss_fight = as_one
	royal = for_crown
	castle = with_castle
	big = large
	phase = p
	if ended:
		_collect_glory()
	round_no = r
	arena_seed = a
	look = l if l in Looks.ALL else "snow"
	twist = silly if Twists.INFO.has(silly) else ""
	info = i
	changed.emit()


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else 1


func add_player(dev: String) -> void:
	_req_add.rpc_id(1, dev, load_gear(dev), _load_name(dev))


func remove_player(dev: String) -> void:
	_req_remove.rpc_id(1, dev)


## Pressing a place in the lobby empties it: the host may do that to anybody, others to themselves.
func remove_slot(id: int) -> void:
	_req_remove_slot.rpc_id(1, id)


func send_loadout(id: int, loadout: Dictionary, ready: bool) -> void:
	_req_loadout.rpc_id(1, id, loadout, ready)


@rpc("any_peer", "call_local", "reliable")
func _req_add(dev: String, loadout: Dictionary, called := "") -> void:
	var who := _sender()
	if phase != "lobby" or slots.any(func(s): return s.peer == who and s.dev == dev and not s.bot):
		return
	if slots.filter(func(s): return s.peer == who and not s.bot).size() >= MAX_HERE:
		return
	if not Gear.is_valid(loadout):
		loadout = Gear.PRESETS[0].duplicate()
	loadout = loadout.duplicate()
	loadout.look = Wardrobe.clean(loadout.get("look"))
	_add_slot(who, dev, loadout, false, called)


@rpc("any_peer", "call_local", "reliable")
func _req_remove(dev: String) -> void:
	var who := _sender()
	if phase == "lobby":
		slots = slots.filter(func(s): return s.peer != who or s.dev != dev)
		_push()


@rpc("any_peer", "call_local", "reliable")
func _req_remove_slot(id: int) -> void:
	var who := _sender()
	if phase == "lobby":
		slots = slots.filter(func(s): return s.id != id or (who != 1 and s.peer != who))
		_push()


@rpc("any_peer", "call_local", "reliable")
func _req_loadout(id: int, loadout: Dictionary, ready: bool) -> void:
	var s := slot(id)
	if phase != "craft" or s.is_empty() or s.peer != _sender() or not Gear.is_valid(loadout):
		return
	loadout = loadout.duplicate()
	loadout.look = Wardrobe.clean(loadout.get("look"))
	s.loadout = loadout
	s.ready = ready
	_push()
	_check_all_ready()


func _add_slot(peer: int, dev: String, loadout: Dictionary, bot: bool, called := "") -> void:
	if slots.size() >= MAX_PLAYERS:
		return
	if slots.size() >= SMALL_ARENA:
		big = true
	var color := 0
	while slots.any(func(s): return s.color == color):
		color += 1
	slots.append({"id": _next_id, "peer": peer, "dev": dev, "bot": bot, "loadout": loadout,
		"ready": bot, "wins": 0, "color": color, "team": _short_team(), "level": bot_level, "name": clean_name(called),
		"nick": Bot.funny_name(bot_level, slots.map(func(s): return s.nick)) if bot else ""})
	_next_id += 1
	_push()


## Whoever joins goes where fewer are, among the teams there are.
func _short_team() -> int:
	var best := 0
	var size := 99
	for t in TEAMS:
		var n := slots.filter(func(s): return s.team == t).size()
		if (n > 0 or t < 2) and n < size:
			best = t
			size = n
	return best


## Teams or everybody alone. People start together, computer fighters fill up both
## sides, so that they also fight each other. Without a mix they take turns.
func set_teams(on: bool) -> void:
	if not is_host() or phase != "lobby" or (teams == on and not together()):
		return
	teams = on
	boss_fight = false
	castle = false
	var mixed := slots.any(func(s): return s.bot) and slots.any(func(s): return not s.bot)
	var size := [slots.filter(func(s): return not s.bot).size(), 0]
	for i in slots.size():
		slots[i].team = i % 2
		if mixed:
			slots[i].team = 0
			if slots[i].bot:
				slots[i].team = 0 if size[0] < size[1] else 1
				size[slots[i].team] += 1
	_push()


const BOSSES := {
	"santa": ["Giant Santa", "Fight him together. Jump over the rings, parry the candy cane!"],
	"dragon": ["Dragon", "Hide from the fire. Shoot it down, then hit it hard!"],
}


func choose_boss(who: String) -> void:
	fixed_boss = who
	_save_settings()


## Who everybody fights in this round.
func boss_kind() -> String:
	for s in slots:
		if BOSSES.has(s.get("foe", "")):
			return s.foe
	return "santa"


func set_boss_fight() -> void:
	if is_host() and phase == "lobby":
		teams = false
		boss_fight = true
		royal = false
		castle = false
		_push()


## With or without teams, but not against a boss.
func set_royal(on: bool) -> void:
	if is_host() and phase == "lobby":
		royal = on
		boss_fight = boss_fight and not on
		castle = castle and not on
		_push()


func set_castle() -> void:
	if is_host() and phase == "lobby":
		castle = true
		teams = false
		boss_fight = false
		royal = false
		_push()


## Build, mend, take away or be ready: the castle decides if that is possible.
@rpc("any_peer", "call_local", "reliable")
func castle_ask(id: int, what: String, data: Array) -> void:
	var s := slot(id)
	if is_host() and match_node and match_node.castle and match_node.fighters.has(id) and not s.is_empty() and s.peer == _sender():
		match_node.castle.ask(match_node.fighters[id], what, data)


func may_rename(s: Dictionary) -> bool:
	return s.peer == multiplayer.get_unique_id() # the host also names the computer fighters


## An empty name is the colour again (the silly name for computer fighters). People keep theirs for next time, one for each keyboard half or controller.
func rename(id: int, text: String) -> void:
	var s := slot(id)
	text = clean_name(text)
	if s.is_empty() or not may_rename(s) or text == s.get("name", ""):
		return
	if not s.bot:
		var c := ConfigFile.new()
		c.load(settings_path)
		c.set_value("names", s.dev, text)
		c.save(settings_path)
	_req_rename.rpc_id(1, id, text)


@rpc("any_peer", "call_local", "reliable")
func _req_rename(id: int, text: String) -> void:
	var s := slot(id)
	if phase == "lobby" and not s.is_empty() and s.peer == _sender():
		s.name = clean_name(text)
		_push()


static func clean_name(text: String) -> String:
	return text.strip_escapes().strip_edges().left(NAME_LENGTH).strip_edges()


func _load_name(dev: String) -> String:
	var c := ConfigFile.new()
	c.load(settings_path)
	return clean_name(str(c.get_value("names", dev, "")))


func next_team(id: int) -> void:
	_req_next_team.rpc_id(1, id)


@rpc("any_peer", "call_local", "reliable")
func _req_next_team(id: int) -> void:
	var s := slot(id)
	if phase == "lobby" and not s.is_empty() and (_sender() == 1 or s.peer == _sender()):
		s.team = (s.team + 1) % TEAMS
		_push()


## The small arena is too tight for more than four.
func set_big(on: bool) -> bool:
	if not is_host() or (not on and slots.filter(func(s): return not s.has("foe")).size() > SMALL_ARENA):
		return false
	big = on
	if phase == "lobby":
		_push()
	return true


## A computer fighter of this level joins. The next one that joins by itself is like it.
func add_bot_of(level: int) -> bool:
	if not is_host() or phase != "lobby" or slots.size() >= MAX_PLAYERS:
		return false
	bot_level = level
	_save_settings()
	add_bot()
	return true


func add_bot() -> void:
	_add_slot(1, "bot", _bot_gear(), true)


func _bot_gear() -> Dictionary:
	var best := Bot.LEVELS.size() - 1 # the hard ones bring the good gear half of the time
	var all := Gear.MASTERS if bot_level == best or bot_level == best - 1 and randf() < 0.5 else Gear.PRESETS
	if boss_fight and fixed_boss != "santa": # something to shoot or throw at the dragon
		all = all.filter(func(p): return p.ranged > 0)
	var l: Dictionary = all.pick_random().duplicate()
	l.look = Wardrobe.random()
	return l


func begin() -> void:
	if not is_host() or phase != "lobby" or slots.is_empty():
		return
	if slots.size() == 1 and not together(): # Santa can be fought alone
		add_bot()
	if sides() < 2:
		notice.emit("Everybody is in the same team! Press a team's name to change it.")
		return
	to_craft("The dragon flies: take something to shoot or throw!" if boss_fight and fixed_boss != "santa" else "Hold the castle: a bow is useful on the walls, a hammer is not." if castle else "")


func to_craft(message: String) -> void:
	for s in slots:
		s.ready = s.bot
		if s.bot:
			s.loadout = _bot_gear()
	info = message
	phase = "craft"
	_push()


func _check_all_ready() -> void:
	if phase == "craft" and sides() > 1 and slots.all(func(s): return s.ready):
		start_fight()


func choose_look(l: String) -> void:
	fixed_look = l
	_save_settings()
	if phase == "lobby" and l: # so that Santa shows up in the list
		look = l
		_push()
	elif phase == "lobby" and look == "christmas":
		look = "snow"
		_push()


## Any number, or any word. Nothing means a new arena every round.
func choose_arena(text: String) -> void:
	text = text.strip_edges()
	if text == "":
		fixed_seed = -1
	elif text.is_valid_int():
		fixed_seed = absi(int(text)) % 1000000
	else:
		fixed_seed = text.to_lower().hash() % 999999 + 1


func start_fight() -> void:
	round_no += 1
	arena_seed = fixed_seed if fixed_seed >= 0 else randi_range(1, 999999)
	look = fixed_look if fixed_look else Looks.random()
	for s in slots:
		if costume(s) == "santa":
			s.loadout = Gear.SANTA.duplicate()
		elif costume(s) == "schmutzli":
			s.loadout = Gear.SCHMUTZLI.duplicate()
		elif costume(s) == "elf": # elves are dressed by Rig
			s.loadout.erase("look")
	twist = Twists.pick(fixed_twist, _last_twist, _plain_rounds, _twist_bag) if not castle else ""
	_plain_rounds = 0 if twist else _plain_rounds + 1
	if twist:
		_last_twist = twist
		_save_settings() # goes on with the others next time
	if twist == "hammers":
		for s in slots:
			s.crafted = s.loadout # given back after the round
			s.loadout = Twists.hammer(s.loadout)
	for s in slots:
		s.hp = HEALTH[health][1]
		s.lock = lock
	if boss_fight:
		_call_boss()
	elif castle:
		_call_raiders()
	info = ""
	phase = "fight"
	_push()


## The boss (and Santa's elves) have places like everybody else, but only while the fight lasts.
func _call_boss() -> void:
	var n := slots.size()
	var foe := {"peer": 1, "dev": "bot", "bot": true, "ready": true, "wins": 0, "team": 9}
	if (fixed_boss if fixed_boss != "surprise" else BOSSES.keys().pick_random()) == "dragon":
		slots.append(foe.merged({"id": 900, "foe": "dragon", "hp": Dragon.life(n), "loadout": Gear.SANTA.merged({"armor": 0}, true), "color": 0, "level": 3}))
		return
	slots.append(foe.merged({"id": 900, "foe": "santa", "hp": Boss.health(n), "loadout": Gear.SANTA.merged({"armor": 0}, true), "color": 0, "level": 3}))
	for i in Boss.elves(n):
		var l: Dictionary = Gear.PRESETS[0].merged({"offhand": 0, "ranged": 0, "armor": 0}, true)
		slots.append(foe.merged({"id": 901 + i, "foe": "elf", "hp": 55.0, "loadout": l, "color": 2, "level": clampi(bot_level, 1, 2)}))
		if i == 0: # Schmutzli comes with them, no stronger than they are
			slots[-1].merge({"costume": "schmutzli", "color": 3, "loadout": Gear.SCHMUTZLI.merged({"armor": 0, "extra": 0, "ranged": 0}, true)}, true)


## Places for the raiders. Those who fall come again as somebody else in the same wave or the next.
func _call_raiders() -> void:
	var kinds := [ # sword, hammer, bow
		{"handle": 0, "head": 0, "material": 1, "extra": 0, "offhand": 1, "armor": 0, "ranged": 0},
		{"handle": 0, "head": 1, "material": 1, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0},
		{"handle": 1, "head": 3, "material": 1, "extra": 0, "offhand": 0, "armor": 1, "ranged": 0},
		{"handle": 0, "head": 0, "material": 1, "extra": 0, "offhand": 0, "armor": 0, "ranged": 1}]
	for i in (12 if big else 9):
		slots.append({"id": 910 + i, "peer": 1, "dev": "bot", "bot": true, "ready": true, "wins": 0, "team": 9, "foe": "raider", "hp": 60.0,
			"loadout": kinds[[0, 2, 1, 3][i % 4]].duplicate(), "color": 4, "level": 0})


## Everybody who plays on this computer adds to the same glory.
func _collect_glory() -> void:
	var sum := 0
	var why := []
	for s in my_slots():
		sum += int(s.get("glory", 0))
		why.append("%s %s" % [slot_name(s), s.get("why", "")])
	if sum > 0:
		Glory.earn(sum, "   ".join(why))


## What each player earned in the round that just ended (host only).
func _share_glory(winner_id: int, beaten: Dictionary) -> void:
	var worth := func(x: Dictionary) -> float: # tougher computer fighters bring more
		return Bot.LEVELS[x.level].glory if x.get("bot", false) else 1.0
	var winner := slot(winner_id)
	for s in slots:
		s.glory = 0
		s.why = ""
		if s.bot:
			continue
		var parts := ["+%d for fighting" % Glory.TAKING_PART]
		s.glory = Glory.TAKING_PART
		var points := 0.0
		for id in beaten.get(s.id, []):
			points += Glory.DEFEAT * worth.call(slot(id))
		if points > 0.0:
			parts.append("+%d for enemies" % roundi(points))
			s.glory += roundi(points)
		var wore: float = match_node.crown.worn.get(s.id, 0.0) if match_node and match_node.crown else 0.0
		if wore >= 2.0:
			parts.append("+%d for the crown" % int(wore * 0.5))
			s.glory += int(wore * 0.5)
		var waves: int = match_node.castle.held if match_node and match_node.castle else 0
		if waves > 0:
			parts.append("+%d for %d waves" % [waves * 12, waves])
			s.glory += waves * 12
		if not winner.is_empty() and same_side(s, winner): # also those who fell for their team
			var foes := slots.filter(func(x): return not same_side(x, s))
			var alone := foes.all(func(x): return x.bot)
			var level := 1.0
			if alone: # on average, so that one legendary among easy ones is not worth a legendary win
				level = foes.reduce(func(sum, x): return sum + worth.call(x), 0.0) / maxi(1, foes.size())
			if boss_fight:
				level = 2.0
			var win := roundi(Glory.WIN * level)
			if s.wins + 1 >= WINS_NEEDED:
				win += Glory.CHAMPION
			parts.append("+%d for winning" % win)
			s.glory += win
		s.why = ", ".join(parts)


func finish_round(winner_id: int) -> void:
	for s in slots:
		if s.has("crafted"):
			s.loadout = s.crafted
			s.erase("crafted")
	if sides() < 2:
		phase = "lobby"
		info = "Not enough players left"
		_push()
		return
	_share_glory(winner_id, match_node.beaten if match_node else {})
	var message := "Nobody survived that round!"
	var w := slot(winner_id)
	var it := String(BOSSES[boss_kind()][0]).to_lower().replace("santa", "Santa")
	slots = slots.filter(func(s): return not s.has("foe"))
	if castle:
		var waves: int = match_node.castle.held if match_node and match_node.castle else 0
		message = "Your castle held for %d wave%s!" % [waves, "" if waves == 1 else "s"] + ("  A new record!" if waves > best_waves else "  Your best: %d" % best_waves if best_waves else "")
		best_waves = maxi(best_waves, waves)
		_save_settings()
		w = {}
	if boss_fight and w.has("foe"):
		message = "The %s won. Try again!" % it
		w = {}
	if not w.is_empty():
		for s in slots:
			if same_side(s, w):
				s.wins += 1
		message = "%s won the round" % side_name(w) if not boss_fight else "You beat the %s!" % it
		if w.wins >= WINS_NEEDED:
			message = "%s IS THE CHAMPION!  New match:" % side_name(w).to_upper() if not boss_fight else "CHAMPIONS! You won %d boss fights.  New match:" % WINS_NEEDED
			for s in slots:
				s.wins = 0
	to_craft(message)


# --- fight traffic -----------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func send_input(id: int, move: Vector2, yaw: float, pitch: float, held: int, presses: PackedByteArray) -> void:
	var s := slot(id)
	if not is_host() or not match_node or s.is_empty() or s.peer != _sender() or presses.size() != Dev.COUNT:
		return
	if move.is_finite() and is_finite(yaw) and is_finite(pitch):
		match_node.set_input(id, move, yaw, pitch, held, presses)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func snapshot(r: int, data: Array) -> void:
	if match_node and r == round_no:
		match_node.apply_snapshot(data)


@rpc("authority", "call_local", "reliable")
func event(kind: String, data: Array) -> void:
	if match_node:
		match_node.on_event(kind, data)


# --- settings on this computer -----------------------------------------------------

func load_settings() -> void:
	var c := ConfigFile.new()
	c.load(settings_path)
	blood = c.get_value("look", "blood", true) == true
	var old := int(c.get_value("sound", "level", 2)) # from when there was no medium
	sound = clampi(int(c.get_value("sound", "step", 3 if old == 2 else old)), 0, SOUND.size() - 1)
	mouse = clampi(int(c.get_value("input", "mouse", 1)), 0, MOUSE.size() - 1)
	bot_level = clampi(int(c.get_value("bots", "level", 1)), 0, Bot.LEVELS.size() - 1)
	health = clampi(int(c.get_value("rules", "health", 1)), 0, HEALTH.size() - 1)
	lock = clampi(int(c.get_value("rules", "lock", LOCK_OFF)), 0, LOCK.size() - 1)
	fixed_boss = str(c.get_value("rules", "boss", "santa"))
	if fixed_boss != "surprise" and not BOSSES.has(fixed_boss):
		fixed_boss = "santa"
	best_waves = int(c.get_value("castle", "waves", 0))
	fixed_look = str(c.get_value("rules", "weather", ""))
	if fixed_look not in Looks.ALL:
		fixed_look = ""
	fixed_twist = str(c.get_value("rules", "twist", "surprise"))
	if fixed_twist not in Twists.all_choices():
		fixed_twist = "surprise"
	_twist_bag = Array(c.get_value("twists", "bag", [])).filter(func(t): return Twists.INFO.has(t))
	_last_twist = str(c.get_value("twists", "last", ""))
	_apply_sound()


func _save_settings() -> void:
	var c := ConfigFile.new()
	c.load(settings_path)
	c.set_value("look", "blood", blood)
	c.set_value("sound", "step", sound)
	c.set_value("input", "mouse", mouse)
	c.set_value("bots", "level", bot_level)
	c.set_value("rules", "health", health)
	c.set_value("rules", "lock", lock)
	c.set_value("rules", "boss", fixed_boss)
	c.set_value("rules", "weather", fixed_look)
	c.set_value("castle", "waves", best_waves)
	c.set_value("rules", "twist", fixed_twist)
	c.set_value("twists", "bag", _twist_bag)
	c.set_value("twists", "last", _last_twist)
	c.save(settings_path)


func _apply_sound() -> void:
	AudioServer.set_bus_volume_db(0, SOUND[sound][1])
	AudioServer.set_bus_mute(0, sound == 0)


func set_blood(on: bool) -> void:
	blood = on
	if match_node and not on:
		match_node.arena.clean_blood()
	_save_settings()


func set_sound(level: int) -> void:
	sound = level
	_apply_sound()
	_save_settings()


## All computer fighters at once, from the pause menu.
func set_bot_level(level: int) -> void:
	bot_level = level
	for s in slots:
		if s.bot:
			s.level = level
	for f in (match_node.fighters.values() if match_node else []):
		if f.info.bot:
			f.info.level = level
	_save_settings()


## From the next round on.
func set_health(amount: int) -> void:
	health = amount
	_save_settings()


## From the next round on.
func set_lock(kind: int) -> void:
	lock = kind
	_save_settings()


func choose_twist(t: String) -> void:
	fixed_twist = t
	_save_settings()


func set_mouse(speed: int) -> void:
	mouse = speed
	_save_settings()


# --- remembering gear per device ------------------------------------------------

func load_gear(dev: String) -> Dictionary:
	var c := ConfigFile.new()
	if c.load(save_path) == OK:
		var l: Variant = Gear.upgrade(c.get_value("gear", dev, {}))
		if Gear.is_valid(l):
			return Glory.only_open(l)
	return Glory.only_open(Gear.PRESETS[1 if dev == "keys" or dev == "pad1" else 0])


func save_gear(dev: String, loadout: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(save_path)
	c.set_value("gear", dev, loadout)
	c.save(save_path)
