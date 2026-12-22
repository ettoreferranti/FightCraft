extends Node
## Receives raw mouse input from tools/ipad_mouse.swift on iPad and replays it
## as normal Godot mouse events. Does nothing on other systems.

const GAME_PORT := 24547
const BRIDGE_PORT := 24548

var _udp := PacketPeerUDP.new()
var _buttons := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not (OS.has_feature("ios") or "mousebridge" in OS.get_cmdline_user_args()) \
			or _udp.bind(GAME_PORT, "127.0.0.1") != OK:
		set_process(false)
		return
	_udp.set_dest_address("127.0.0.1", BRIDGE_PORT)


## Use instead of Input.mouse_mode, so it works on every system.
func capture(on: bool) -> void:
	Dev.mouse_captured = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	if is_processing():
		_udp.put_packet(("1" if on else "0").to_utf8_buffer())
		if not on:
			_set_buttons(0)


func _process(_dt: float) -> void:
	while _udp.get_available_packet_count() > 0:
		var p := _udp.get_packet().get_string_from_utf8().split(",")
		if p.size() < 3 or not Dev.mouse_captured:
			continue # in menus the system already turns clicks into taps
		if p.size() == 4: # the wheel
			var w := InputEventMouseButton.new()
			w.button_index = MOUSE_BUTTON_WHEEL_UP if float(p[3]) > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
			w.pressed = true
			w.position = Vector2(-100, -100)
			Input.parse_input_event(w)
			continue
		var move := Vector2(float(p[0]), float(p[1]))
		if move != Vector2.ZERO:
			var e := InputEventMouseMotion.new()
			e.relative = move
			Input.parse_input_event(e)
		_set_buttons(int(p[2]))


func _set_buttons(now: int) -> void:
	for b in [[1, MOUSE_BUTTON_LEFT], [2, MOUSE_BUTTON_RIGHT]]:
		if (now ^ _buttons) & b[0]:
			var e := InputEventMouseButton.new()
			e.button_index = b[1]
			e.pressed = now & b[0] != 0
			e.position = Vector2(-100, -100) # away from any button
			Input.parse_input_event(e)
	_buttons = now
