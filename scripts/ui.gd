class_name Ui
## Shared look for menus.

static func panel(border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.11, 0.09, 0.08, 0.94)
	s.border_color = border
	s.set_border_width_all(3)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(16)
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	for state in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color("4a3524"), "hover": Color("6b4c31"), "pressed": Color("2f2117"), "focus": Color(0, 0, 0, 0)}[state]
		s.border_color = Color("ffd75e") if state == "focus" else Color("8a6a45")
		s.set_border_width_all(3 if state == "focus" else 1)
		s.set_corner_radius_all(6)
		s.set_content_margin_all(8)
		t.set_stylebox(state, "Button", s)
	var back := StyleBoxFlat.new()
	back.bg_color = Color("2c241e")
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d09a3c")
	t.set_stylebox("background", "ProgressBar", back)
	t.set_stylebox("fill", "ProgressBar", fill)
	return t


static func label(text: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	return b
