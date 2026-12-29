## Подсказки: окно, капсулы клавиш, кнопка «Скрыть».
## Вызывает hud_view.gd. Ссылка на панели боя — аргумент v.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")


## Собирает окно подсказок и кнопку «Скрыть».
func build(v: Node, panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"hints")
	var box: VBoxContainer = v.column(panel)
	box.add_theme_constant_override(&"separation", 2)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 6)
	box.add_child(head)
	v.hint_chip = v.make_label(Config.UI_TEXT_PX)
	v.hint_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.hint_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(v.hint_chip)
	v.hint = v.hint_chip
	v.hint_close = Button.new()
	v.hint_close.text = "Скрыть"
	v.hint_close.focus_mode = Control.FOCUS_NONE
	v.hint_close.flat = true
	v.hint_close.mouse_filter = Control.MOUSE_FILTER_STOP
	v.hint_close.set_meta(&"hud_press", true)
	v.hint_close.custom_minimum_size = Vector2(68, 22)
	v.hint_close.pressed.connect(Callable(v, &"hide_hints"))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.1, 0.12, 0.16, 0.95)
	plate.border_color = Config.UI_NEON
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(6)
	plate.content_margin_left = 8.0
	plate.content_margin_right = 8.0
	plate.content_margin_top = 1.0
	plate.content_margin_bottom = 1.0
	v.hint_close.add_theme_stylebox_override(&"normal", plate)
	v.hint_close.add_theme_stylebox_override(&"hover", plate)
	v.hint_close.add_theme_stylebox_override(&"pressed", plate)
	v.hint_close.add_theme_color_override(&"font_color", Config.UI_NEON)
	head.add_child(v.hint_close)
	v.hint_body = VBoxContainer.new()
	v.hint_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.hint_body.add_theme_constant_override(&"separation", 1)
	box.add_child(v.hint_body)


## Строки подсказок.
func fill(v: Node) -> void:
	if v.hint_body == null:
		return
	for child: Node in v.hint_body.get_children():
		child.free()
	v.hint_chip.text = Text.action_line(&"hints", "Подсказки")
	v.hint_chip.add_theme_font_size_override(&"font_size", v.font_px)
	for group: Dictionary in Text.hint_groups():
		var rows: Array = group["rows"]
		for row: Dictionary in rows:
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_constant_override(&"separation", 4)
			v.hint_body.add_child(line)
			line.add_child(capsule(v, String(row["keys"])))
			var note: Label = v.make_label(v.hint_px)
			note.text = String(row["text"])
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(note)


## Капсула одной подсказки.
func capsule(v: Node, text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.12, 0.14, 0.18, 0.95)
	box.border_color = Config.UI_NEON
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	panel.add_theme_stylebox_override(&"panel", box)
	var label: Label = v.make_label(v.hint_px)
	label.text = text
	panel.add_child(label)
	return panel
