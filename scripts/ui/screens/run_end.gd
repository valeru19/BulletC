## Экран итога операции: выполнена или провалена, счёт, код операции.
## Атрибут shell.gd (оболочка меню). Счёт считает flow_store.compute_score. Бой не считает.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node


## Шесть блоков итога.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var flow := get_tree().get_first_node_in_group(&"flow")
	var won := flow != null and bool(flow.get(&"victory"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(720, UiTheme.content_width(view, user)), 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	var heading := "Операция выполнена" if won else "Операция провалена"
	var ink := UiTheme.TEXT if won else UiTheme.DANGER
	box.add_child(UiTheme.label(heading, title_px, ink))
	if not won:
		box.add_child(UiTheme.label(_reason(flow), body_px, UiTheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 8)
	box.add_child(grid)
	if flow != null:
		if StringName(flow.get(&"mode")) == &"siege":
			grid.add_child(UiTheme.label(_wave(flow), cap_px))
		else:
			grid.add_child(
				UiTheme.label("Объект: %d" % (int(flow.get(&"floor_index")) + 1), cap_px)
			)
			grid.add_child(UiTheme.label("Помещение: %s" % _room_n(flow), cap_px))
		grid.add_child(
			UiTheme.label("Уничтожено противников: %d" % int(flow.get(&"kills")), cap_px)
		)
		grid.add_child(UiTheme.label("Время: %s" % _clock(flow), cap_px))
		grid.add_child(UiTheme.label("Точность: %s" % _accuracy(flow), cap_px))
		grid.add_child(UiTheme.label("Основное оружие: %s" % _gun(), cap_px))
		var score := 0
		if flow.has_method(&"compute_score"):
			score = int(flow.call(&"compute_score"))
		var seconds := 0
		var started := int(flow.get(&"started_msec"))
		if started > 0:
			seconds = int((Time.get_ticks_msec() - started) / 1000.0)
		var progress := ""
		if flow.has_method(&"progress_line"):
			progress = String(flow.call(&"progress_line"))
		box.add_child(
			UiTheme.label(
				"Счёт: %d. Время: %s. %s" % [score, Text.clock(seconds), progress],
				body_px,
			)
		)
		if bool(flow.get(&"start_solo")):
			box.add_child(UiTheme.label("Множитель старта: ×1,25", cap_px, UiTheme.SAND))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override(&"separation", 8)
	box.add_child(seed_row)
	var seed_n := 0 if flow == null else int(flow.get(&"seed_value"))
	seed_row.add_child(UiTheme.label("Код операции: %d" % seed_n, body_px))
	var copy := UiTheme.button("Скопировать", "", "normal", height * 0.75)
	copy.custom_minimum_size = Vector2(160, height * 0.75)
	copy.size_flags_horizontal = Control.SIZE_SHRINK_END
	copy.pressed.connect(_copy)
	seed_row.add_child(copy)
	var flash := UiTheme.label(_flash_text(), cap_px, UiTheme.SAND)
	flash.autowrap_mode = TextServer.AUTOWRAP_OFF
	flash.custom_minimum_size = Vector2(140, 0)
	flash.set_meta(&"copy_flash", true)
	seed_row.add_child(flash)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 8)
	box.add_child(buttons)
	var menu := UiTheme.button("В главное меню", "", "ghost", height)
	menu.pressed.connect(_menu)
	buttons.add_child(menu)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_child(spacer)
	var again := UiTheme.button("Новая операция", "Enter", "primary", height)
	again.set_meta(&"nav_focus", &"again")
	again.custom_minimum_size = Vector2(200, height)
	again.size_flags_horizontal = Control.SIZE_SHRINK_END
	again.pressed.connect(_again)
	buttons.add_child(again)


## Причина провала. Источник скрыт, если неизвестен.
func _reason(flow: Node) -> String:
	if flow == null:
		return "Причина: потеря боеспособности."
	var object_n := int(flow.get(&"floor_index")) + 1
	var room_n := 1
	if flow.get(&"node_id") != null:
		room_n = maxi(int(flow.get(&"node_id")), 0) + 1
	var raw := String(flow.get(&"reason"))
	if raw.begins_with("Причина:"):
		return raw
	if raw != "" and raw != "Операция выполнена":
		return Text.abort_reason(
			StringName(String(flow.get(&"mode"))),
			object_n,
			room_n,
			_wave_n(flow),
		)
	return Text.fail_reason(object_n, room_n, "")


## Номер волны осады.
func _wave_n(flow: Node) -> int:
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege != null:
		return int(siege.get(&"wave"))
	if flow.get(&"wave") != null:
		return int(flow.get(&"wave"))
	return 0


## Волна осады.
func _wave(flow: Node) -> String:
	if flow.has_method(&"progress_line"):
		return String(flow.call(&"progress_line"))
	return "До первой волны"


## Номер помещения.
func _room_n(flow: Node) -> String:
	if flow.get(&"node_id") == null:
		return "—"
	return str(maxi(int(flow.get(&"node_id")), 0) + 1)


## Время операции.
func _clock(flow: Node) -> String:
	var started := int(flow.get(&"started_msec"))
	if started <= 0:
		return "0 мин 00 с"
	var seconds := int((Time.get_ticks_msec() - started) / 1000.0)
	return Text.clock(seconds)


## Доля попаданий.
func _accuracy(flow: Node) -> String:
	var shots := int(flow.get(&"shots"))
	if shots <= 0:
		return "—"
	var hits := int(flow.get(&"hits"))
	return "%d%%" % int(round(float(hits) / float(shots) * 100.0))


## Ствол в руках на момент конца.
func _gun() -> String:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null or not weapon.has_method(&"active_gun"):
		return "—"
	return Relics.gun_name(StringName(weapon.call(&"active_gun")))


## Текст после копирования, пока оболочка держит подпись.
func _flash_text() -> String:
	if bool(_host.call(&"copy_flash_on")):
		return "Скопировано"
	return ""


## Копирует код операции.
func _copy() -> void:
	_host.call(&"copy_seed")


## Новая операция: шаг 1, без запуска боя.
func _again() -> void:
	_host.call(&"open_new_run")


## В главное меню.
func _menu() -> void:
	_host.call(&"to_menu")
