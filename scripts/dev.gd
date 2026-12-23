class_name Dev
## Input devices. "kbm" = keyboard + mouse, "keys" = right side of the keyboard,
## "pad0".."pad7" = controllers. Physical keys, so any keyboard layout works.

enum { JUMP, LIGHT, HEAVY, BLOCK, DODGE, SHOVE, SWITCH, SNEAK, SPRINT, COUNT }

const HELP := {
	"kbm": "WASD move  |  Double-tap W sprint  |  C sneak  |  Mouse look  |  Left click attack  |  F heavy  |  Right click block  |  Space jump/climb  |  Shift dodge  |  E shove  |  Mouse wheel side weapon",
	"keys": "Arrows move  |  Double-tap Up sprint  |  K sneak  |  , attack  |  . heavy  |  / block  |  N jump/climb  |  Right Shift dodge  |  M shove  |  J side weapon  |  camera follows your enemy",
	"pad": "Sticks move/look  |  RT attack  |  RB heavy  |  LT block  |  LB side weapon  |  A jump/climb  |  B crouch/stand up  |  X dodge/slide  |  Y shove  |  Press left stick: run",
}


static func label(dev: String) -> String:
	if dev == "kbm":
		return "Keyboard + mouse"
	if dev == "keys":
		return "Arrow keys"
	if dev.begins_with("pad"):
		return "Controller %d" % (pad_id(dev) + 1)
	return "Computer"


static func help(dev: String) -> String:
	return HELP.get("pad" if dev.begins_with("pad") else dev, "")


static func pad_id(dev: String) -> int:
	return int(dev.substr(3))


static func _k(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)


static func _mask(bits: Array) -> int:
	var m := 0
	for i in bits.size():
		if bits[i]:
			m |= 1 << i
	return m


static func move(dev: String) -> Vector2:
	var v := Vector2.ZERO
	if dev == "kbm":
		v = Vector2(int(_k(KEY_D)) - int(_k(KEY_A)), int(_k(KEY_S)) - int(_k(KEY_W)))
	elif dev == "keys":
		v = Vector2(int(_k(KEY_RIGHT)) - int(_k(KEY_LEFT)), int(_k(KEY_DOWN)) - int(_k(KEY_UP)))
	elif dev.begins_with("pad"):
		v = _stick(dev, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	return v.limit_length(1.0)


static func look(dev: String) -> Vector2:
	if dev.begins_with("pad"):
		return _stick(dev, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	return Vector2.ZERO


static func _stick(dev: String, x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad_id(dev), x), Input.get_joy_axis(pad_id(dev), y))
	return Vector2.ZERO if v.length() < 0.18 else v


## Sneak is C and not Ctrl: on a Mac, Ctrl + click counts as a right click and
## Ctrl + arrows (the other player!) switches desktops. Sprint is a button
## only on controllers; PlayerView also adds it when it sees a double tap.
static func buttons(dev: String) -> int:
	if dev == "kbm":
		var mouse := mouse_captured
		return _mask([_k(KEY_SPACE), mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), _k(KEY_F),
			mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
			_left_shift, _k(KEY_E), false, _k(KEY_C)]) # the wheel switches weapons, see PlayerView
	if dev == "keys":
		return _mask([_k(KEY_N), _k(KEY_COMMA), _k(KEY_PERIOD), _k(KEY_SLASH), _right_shift, _k(KEY_M), _k(KEY_J), _k(KEY_K)])
	if dev.begins_with("pad"):
		var id := pad_id(dev)
		return _mask([Input.is_joy_button_pressed(id, JOY_BUTTON_A),
			_pulled(id, JOY_AXIS_TRIGGER_RIGHT, 0.3), # triggers and shoulders: the thumb stays free to aim
			Input.is_joy_button_pressed(id, JOY_BUTTON_RIGHT_SHOULDER),
			_pulled(id, JOY_AXIS_TRIGGER_LEFT, 1.0), # the guard stays up under a tired finger
			Input.is_joy_button_pressed(id, JOY_BUTTON_X),
			Input.is_joy_button_pressed(id, JOY_BUTTON_Y),
			Input.is_joy_button_pressed(id, JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP),
			Input.is_joy_button_pressed(id, JOY_BUTTON_B), # press once for these two, see PlayerView
			Input.is_joy_button_pressed(id, JOY_BUTTON_LEFT_STICK)])
	return 0


static var _pulls := {} # trigger: [down, how far it went since]

## A trigger counts early, and again after coming up just a little: fast fingers
## never let go of it all the way. slack: how far it may come up while held.
static func _pulled(id: int, axis: JoyAxis, slack: float) -> bool:
	var v := Input.get_joy_axis(id, axis)
	var p: Array = _pulls.get_or_add(id * 10 + axis, [false, 0.0])
	p[1] = maxf(p[1], v) if p[0] else minf(p[1], v)
	if p[0] and (v < 0.12 or v < p[1] - slack) or not p[0] and v > 0.2 and v > p[1] + 0.15:
		p[0] = not p[0]
		p[1] = v
	return p[0]


static func lock_pressed(dev: String) -> bool:
	if dev == "kbm":
		return _k(KEY_Q)
	if dev == "keys":
		return _k(KEY_L)
	if dev.begins_with("pad"):
		return Input.is_joy_button_pressed(pad_id(dev), JOY_BUTTON_RIGHT_STICK)
	return false


static var mouse_captured := false

# Both shift keys share a keycode, so the side has to come from the events.
static var _right_shift := false
static var _left_shift := false

static func track(e: InputEvent) -> void:
	if e is InputEventKey and (e.keycode == KEY_SHIFT or e.physical_keycode == KEY_SHIFT):
		if e.location == KEY_LOCATION_RIGHT:
			_right_shift = e.pressed
		else:
			_left_shift = e.pressed


## Menu navigation: returns [device, action] or an empty array.
static func nav(e: InputEvent) -> Array:
	if e is InputEventKey and e.pressed:
		var keys := {KEY_W: ["kbm", "up"], KEY_S: ["kbm", "down"], KEY_A: ["kbm", "left"], KEY_D: ["kbm", "right"],
			KEY_SPACE: ["kbm", "ok"], KEY_E: ["kbm", "back"], KEY_Q: ["kbm", "page"],
			KEY_UP: ["keys", "up"], KEY_DOWN: ["keys", "down"], KEY_LEFT: ["keys", "left"], KEY_RIGHT: ["keys", "right"],
			KEY_N: ["keys", "ok"], KEY_M: ["keys", "back"], KEY_L: ["keys", "page"]}
		var r: Array = keys.get(e.physical_keycode, [])
		if e.echo and not r.is_empty() and r[1] in ["ok", "back", "page"]:
			return []
		return r
	if e is InputEventJoypadButton and e.pressed:
		var btn := {JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left",
			JOY_BUTTON_DPAD_RIGHT: "right", JOY_BUTTON_A: "ok", JOY_BUTTON_B: "back", JOY_BUTTON_START: "start",
			JOY_BUTTON_LEFT_SHOULDER: "page", JOY_BUTTON_RIGHT_SHOULDER: "page"}
		if btn.has(e.button_index):
			return ["pad%d" % e.device, btn[e.button_index]]
	return []
