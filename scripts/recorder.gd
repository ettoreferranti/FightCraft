class_name Recorder
## Writes down how people fight against the computer: who stood where, did what and got hurt.
## Only on this device, only the last fights, and without names. The computer fighters are measured
## against it (see tools/fights.py).

const KEEP := 40
const STEP := 0.05
const LONGEST := 180.0

static var folder := "user://fights"

var _match: Match
var _lines := PackedStringArray()
var _left := 0.0
var _saved := false


## Null if this is no fight to learn from.
static func of(m: Match) -> Recorder:
	var people := Game.slots.filter(func(s): return not s.bot and not s.has("foe"))
	var bots := Game.slots.filter(func(s): return s.bot and not s.has("foe"))
	if not Game.is_host() or people.is_empty() or bots.is_empty() or Game.together() or Game.settings_path != "user://settings.cfg" and folder == "user://fights": # no checks
		return null
	var r := Recorder.new()
	r._match = m
	return r


func _head() -> String:
	var who := []
	for f: Fighter in _match.fighters.values():
		who.append({"id": f.id, "bot": f.info.bot, "level": f.info.level, "team": f.info.team, "pad": String(f.info.dev).begins_with("pad"),
			"gear": Gear.SLOTS.map(func(k): return f.info.loadout[k]), "weapon": Gear.weapon_name(f.info.loadout), "hp": f.max_hp})
	return JSON.stringify({"v": 1, "big": Game.big, "look": Game.look, "twist": Game.twist, "crown": Game.royal, "teams": Game.teams, "who": who})


func update(dt: float) -> void:
	_left -= dt
	if _left > 0.0 or _lines.size() * STEP > LONGEST:
		return
	_left = STEP if _left < -STEP else _left + STEP
	if _lines.is_empty():
		_lines.append(_head())
	var now := [snappedf(_match.clock - Match.COUNTDOWN, 0.01)]
	for f: Fighter in _match.fighters.values():
		var p := f.global_position
		now.append([f.id, snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(f.rotation.y, 0.01), f.state, snappedf(f.state_t, 0.01),
			f.dir, int(f.heavy), int(f.grounded), int(f.aiming), roundi(f.hp), roundi(f.stamina), snappedf(f.in_move.x, 0.1), snappedf(f.in_move.y, 0.1), f.in_held])
	_lines.append(JSON.stringify(now))


func save() -> void:
	if _saved or _lines.size() < 40:
		return
	_saved = true
	DirAccess.make_dir_recursive_absolute(folder)
	var out := FileAccess.open("%s/%s.jsonl" % [folder, Time.get_datetime_string_from_system().replace(":", "-")], FileAccess.WRITE)
	if not out:
		return
	out.store_string("\n".join(_lines) + "\n")
	out.close()
	var old := Array(DirAccess.get_files_at(folder)).filter(func(n): return n.ends_with(".jsonl"))
	old.sort()
	for n in old.slice(0, maxi(0, old.size() - KEEP)):
		DirAccess.remove_absolute(folder + "/" + n)
