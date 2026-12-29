## Экран результатов: лучший счёт на связку сценарий и сложность. Журнала всех операций нет.
## Атрибут shell.gd (оболочка меню). Таблицу читает у flow.gd через records.cfg.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node


## Список связок сценарий × сложность. Пустые без счёта скрыты.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override(&"separation", UiTheme.gap)
	add_child(page)
	page.add_child(UiTheme.label("Результаты", title_px))
	var cfg := ConfigFile.new()
	cfg.load(UserFiles.file("records.cfg"))
	var flow := get_tree().get_first_node_in_group(&"flow")
	var table: Array = []
	if flow != null and flow.has_method(&"record_table"):
		table = flow.call(&"record_table", cfg)
	var shown: Array = []
	for row: Dictionary in table:
		if int(row.get("score", 0)) > 0:
			shown.append(row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta(&"nav_scroll", true)
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 8)
	scroll.add_child(list)
	list.add_child(
		_line(["Сценарий", "Сложность", "Счёт", "Время", "Прогресс"], cap_px, UiTheme.MUTED, true)
	)
	if shown.is_empty():
		var empty := UiTheme.label("Нет результатов", cap_px, UiTheme.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_OFF
		list.add_child(empty)
	for row: Dictionary in shown:
		var progress := String(row.get("progress", ""))
		if progress == "":
			progress = "—"
		var score_s := str(int(row.get("score", 0)))
		if bool(row.get("solo", false)):
			score_s += " ×1,25"
		list.add_child(
			_line(
				[
					String(row.get("name", "")),
					String(row.get("diff_name", "")),
					score_s,
					Text.clock(int(row.get("time", 0))),
					progress,
				],
				cap_px,
				UiTheme.TEXT,
				false,
			)
		)
	var actions := HBoxContainer.new()
	page.add_child(actions)
	var back := UiTheme.button("Назад", "Esc", "ghost", height)
	back.set_meta(&"nav_focus", &"back")
	back.custom_minimum_size = Vector2(160, height)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_back)
	actions.add_child(back)


## Строка таблицы. Прогресс переносится в своей колонке.
func _line(cells: PackedStringArray, cap_px: int, color: Color, _head: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 8)
	var weights := [0.22, 0.18, 0.12, 0.18, 0.30]
	for index: int in cells.size():
		var cell := UiTheme.label(cells[index], cap_px, color)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_stretch_ratio = float(weights[index]) if index < weights.size() else 1.0
		cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.clip_text = false
		row.add_child(cell)
	return row


## Назад в меню.
func _back() -> void:
	_host.call(&"go", &"menu")
