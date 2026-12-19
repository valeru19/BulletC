## Главный список и три карточки справа.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Modes := preload("res://scripts/data/modes.gd")

var _host: Node


## Главный список слева и три карточки справа.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var height := UiTheme.button_h(view.y, user)
	var band := UiTheme.content_width(view, user)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTheme.gap)
	row.custom_minimum_size = Vector2(band, 0)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left.add_theme_constant_override(&"separation", UiTheme.gap)
	row.add_child(left)
	var heading := UiTheme.label("ПЕРЕЗАРЯДКА", section_px)
	left.add_child(heading)
	var flow := get_tree().get_first_node_in_group(&"flow")
	var saved := flow != null and bool(flow.call(&"has_run_file"))
	if saved:
		var resume := UiTheme.button("Продолжить операцию", "Enter", "primary", height)
		resume.set_meta(&"nav_focus", &"primary")
		resume.pressed.connect(_go.bind(&"continue"))
		left.add_child(resume)
	var fresh := UiTheme.button("Новая операция", "" if saved else "Enter", "primary" if not saved else "normal", height)
	if not saved:
		fresh.set_meta(&"nav_focus", &"primary")
	fresh.pressed.connect(_go.bind(&"new_run"))
	left.add_child(fresh)
	_menu_button(left, "Досье", &"codex", height)
	_menu_button(left, "Результаты", &"records", height)
	_menu_button(left, "Настройки", &"settings", height)
	var quit := UiTheme.button("Выход", "", "danger", height)
	quit.pressed.connect(_go.bind(&"quit"))
	left.add_child(quit)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right.add_theme_constant_override(&"separation", UiTheme.gap)
	row.add_child(right)
	right.add_child(_card("Последняя операция — %s" % _last_line(), body_px))
	right.add_child(_card("Ежедневный код — %s" % _daily_line(), body_px))
	right.add_child(_card("Лучший результат — %s" % _best_line(), body_px))


## Кнопка списка: новая игра, продолжить, кодекс, рекорды, настройки, выход.
func _menu_button(parent: Node, text: String, page: StringName, height: float) -> void:
	var node := UiTheme.button(text, "", "normal", height)
	node.pressed.connect(_go.bind(page))
	parent.add_child(node)


## Открывает страницу оболочки.
func _go(page: StringName) -> void:
	if _host == null:
		return
	if page == &"continue":
		_host.call(&"continue_run")
		return
	if page == &"quit":
		_host.call(&"quit_game")
		return
	if page == &"new_run":
		_host.call(&"open_new_run")
		return
	_host.call(&"go", page)


## Карточка справа.
func _card(text: String, body_px: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(panel)
	panel.add_child(UiTheme.label(text, body_px))
	return panel


## Последний забег.
func _last_line() -> String:
	var cfg := ConfigFile.new()
	if cfg.load("user://records.cfg") != OK:
		return "Нет сохранённой операции"
	var line := String(cfg.get_value("board", "line0", ""))
	if line == "":
		return "Нет сохранённой операции"
	return _short_board(line)


## Ежедневный сид.
func _daily_line() -> String:
	var day: Dictionary = Time.get_datetime_dict_from_system()
	var stamp := "%02d.%02d.%d" % [int(day["day"]), int(day["month"]), int(day["year"])]
	var best := 0
	var cfg := ConfigFile.new()
	if cfg.load("user://records.cfg") == OK:
		var key := "daily|%d" % int(Time.get_unix_time_from_system() / 86400)
		best = int(cfg.get_value("best", key, 0))
	var score := "нет счёта" if best <= 0 else "счёт %d" % best
	return "%s, %s" % [stamp, score]


## Лучший рекорд.
func _best_line() -> String:
	var cfg := ConfigFile.new()
	if cfg.load("user://records.cfg") != OK:
		return "Нет результатов."
	var best := 0
	var label := ""
	for row: Dictionary in Modes.MODES:
		for diff: Dictionary in Modes.DIFFICULTIES:
			var key := "%s|%s" % [String(row["id"]), String(diff["id"])]
			var score := int(cfg.get_value("best", key, 0))
			if score > best:
				best = score
				label = "%s, %s" % [String(row["name"]), String(diff["name"])]
	if best <= 0:
		return "пока нет"
	return "%s, %d" % [label, best]


## Короткая строка рекорда, чтобы влезла в карточку.
func _short_board(line: String) -> String:
	var floor_n := ""
	var score := ""
	var parts := line.split(" ", false)
	for index: int in parts.size():
		if parts[index] == "объект" and index + 1 < parts.size():
			floor_n = parts[index + 1]
		elif parts[index] == "очки" and index + 1 < parts.size():
			score = parts[index + 1]
	if floor_n == "":
		return "есть запись"
	if score == "":
		return "объект %s" % floor_n
	return "объект %s, очки %s" % [floor_n, score]
