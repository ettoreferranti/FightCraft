class_name Strip
extends Control
## A row (or column) of pictures with names below, one of them chosen. Used in every menu.

signal picked(i: int)

const GAP := 8.0
const EDGE := 5.0
var cards: Array = [] # {icon, name, note, locked}
var at := 0
var card := Vector2(112, 116)
var upright := false
var lit := false # show as the row being changed, also without keyboard focus
var _scroll := 0.0
var _placed := false
var _box := StyleBoxFlat.new()


func setup(list: Array, chosen: int, size_of := Vector2(112, 116), column := false) -> Strip:
	card = size_of
	upright = column
	custom_minimum_size = Vector2(card.x + EDGE * 2, 0) if upright else Vector2(0, card.y + EDGE * 2)
	clip_contents = true
	_box.set_corner_radius_all(8)
	show_cards(list, chosen)
	return self


## New pictures: jumps to the chosen one instead of sliding there.
func show_cards(list: Array, chosen: int) -> void:
	cards = list
	at = chosen
	_placed = false
	queue_redraw()


func step(by: int) -> void:
	if cards:
		pick(posmod(at + by, cards.size()))


func pick(i: int) -> void:
	at = i
	queue_redraw()
	picked.emit(i)


func _long() -> float:
	return (card.y if upright else card.x) + GAP


func _room() -> float:
	return size.y if upright else size.x


## Where the first card starts. If all fit they sit in the middle, else the chosen one does.
func _start() -> float:
	var all := cards.size() * _long() - GAP
	if all <= _room():
		return EDGE if upright else (_room() - all) * 0.5
	return clampf(_room() * 0.5 - at * _long() - (_long() - GAP) * 0.5, _room() - all - EDGE, EDGE)


func _process(dt: float) -> void:
	var goal := _start()
	if not _placed or absf(goal - _scroll) > 0.5:
		_scroll = lerpf(_scroll, goal, 1.0 - exp(-dt * 14.0)) if _placed else goal
		_placed = true
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var active := lit or has_focus()
	for i in cards.size():
		var along := _scroll + i * _long()
		if along > _room() or along + _long() < 0.0:
			continue
		var r := Rect2(Vector2(EDGE, along) if upright else Vector2(along, EDGE), card)
		var c: Dictionary = cards[i]
		var chosen := i == at
		var locked: bool = c.get("locked", false)
		_box.bg_color = Color(0.36, 0.25, 0.15, 0.96) if chosen else Color(0.16, 0.125, 0.1, 0.88)
		_box.set_border_width_all(4 if chosen and active else (2 if chosen else 1))
		_box.border_color = (Color("ffd75e") if active else Color("b98f4a")) if chosen else Color(1, 1, 1, 0.12)
		draw_style_box(_box, r)
		var note: String = c.get("note", "")
		var text := 34.0 if note else 19.0
		var side := minf(r.size.x, r.size.y - text) - 4.0
		draw_texture_rect(c.icon, Rect2(r.position + Vector2((r.size.x - side) * 0.5, 3), Vector2(side, side)), false, Color(0.22, 0.22, 0.27) if locked else Color.WHITE)
		_write(font, c.name, r, r.end.y - (22.0 if note else 7.0), 15, Color("a99f93") if locked else (Color("ffe9a8") if chosen else Color.WHITE))
		if note:
			_write(font, note, r, r.end.y - 7.0, 12, Color("ff9d5c") if locked else Color("c9b79a"))
	# little arrows where there is more to see
	if cards.size() * _long() - GAP > _room():
		var mid := size * 0.5
		for d in [-1.0, 1.0]:
			if (d < 0.0 and _scroll < 0.0) or (d > 0.0 and _scroll + cards.size() * _long() - GAP > _room()):
				var tip := Vector2(mid.x, mid.y + d * (mid.y - 2)) if upright else Vector2(mid.x + d * (mid.x - 2), mid.y)
				var back := Vector2(0, -d * 11) if upright else Vector2(-d * 11, 0)
				var wide := Vector2(11, 0) if upright else Vector2(0, 11)
				draw_colored_polygon([tip, tip + back + wide, tip + back - wide], Color("ffd75e"))


func _write(font: Font, text: String, r: Rect2, base: float, size_of: int, col: Color) -> void:
	var s := size_of
	while s > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > r.size.x - 6:
		s -= 1
	draw_string(font, Vector2(r.position.x + 3, base), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 6, s, col)


func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouseButton or not e.pressed:
		return
	if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
		step(1)
	elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
		step(-1)
	elif e.button_index == MOUSE_BUTTON_LEFT:
		var i := int(floor(((e.position.y if upright else e.position.x) - _scroll) / _long()))
		if i >= 0 and i < cards.size():
			pick(i)
	accept_event()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_RESIZED]:
		queue_redraw()
