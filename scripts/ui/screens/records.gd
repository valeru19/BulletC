## Таблица результатов: три сценария и две сложности, сортировка по счёту.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Text := preload("res://scripts/data/text_ru.gd")

var _host: Node


## Шесть ячеек связки сценарий × сложность.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(980, UiTheme.content_width(view, user)), 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Результаты", section_px))
	var cfg := ConfigFile.new()
	cfg.load("user://records.cfg")
	var flow := get_tree().get_first_node_in_group(&"flow")
	var table: Array = []
	if flow != null and flow.has_method(&"record_table"):
		table = flow.call(&"record_table", cfg)
	var head := HBoxContainer.new()
	box.add_child(head)
	for title: String in ["Сценарий", "Сложность", "Счёт", "Время", "Прогресс"]:
		var cell := UiTheme.label(title, cap_px, UiTheme.CYAN)
		cell.custom_minimum_size = Vector2(140, 0)
		head.add_child(cell)
	for row: Dictionary in table:
		var line := HBoxContainer.new()
		box.add_child(line)
		var score := int(row.get("score", 0))
		var score_text := "Нет результатов" if score <= 0 else str(score)
		var time_text := "Нет результатов" if score <= 0 else Text.clock(int(row.get("time", 0)))
		var progress := "Нет результатов" if score <= 0 else String(row.get("progress", ""))
		if progress == "":
			progress = "Нет результатов" if score <= 0 else "—"
		for text: String in [String(row.get("name", "")), String(row.get("diff_name", "")), score_text, time_text, progress]:
			var cell := UiTheme.label(text, cap_px)
			cell.custom_minimum_size = Vector2(140, 0)
			line.add_child(cell)
	if table.is_empty():
		box.add_child(UiTheme.label("Нет результатов.", cap_px, UiTheme.MUTED))
	var back := UiTheme.button("Назад", "Esc", "primary", height)
	back.set_meta(&"nav_focus", &"back")
	back.pressed.connect(_back)
	box.add_child(back)


## Назад в меню.
func _back() -> void:
	_host.call(&"go", &"menu")
