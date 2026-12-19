## Четыре вкладки настроек. Значение пишется сразу.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _host: Node


## Четыре вкладки. Значение пишется сразу.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var tab := int(host.get(&"settings_tab"))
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
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Настройки", section_px))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 6)
	box.add_child(tabs)
	var names: PackedStringArray = ["Видео", "Звук", "Интерфейс", "Игра"]
	for index: int in names.size():
		var kind := "primary" if index == tab else "ghost"
		var button := UiTheme.button(names[index], "", kind, height * 0.75)
		if index == 0:
			button.set_meta(&"nav_focus", &"back")
		button.pressed.connect(_tab.bind(index))
		tabs.add_child(button)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override(&"separation", 6)
	box.add_child(rows)
	if tab == 0:
		_video(rows, body_px, cap_px)
	elif tab == 1:
		_sound(rows, body_px, cap_px)
	elif tab == 2:
		_interface(rows, body_px, cap_px)
	else:
		_game(rows, body_px, cap_px)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	box.add_child(actions)
	var reset := UiTheme.button("Сбросить вкладку", "", "normal", height)
	reset.pressed.connect(_reset)
	actions.add_child(reset)
	var back := UiTheme.button("Назад", "Esc", "primary", height)
	back.pressed.connect(_back)
	actions.add_child(back)


## Экран, vsync, эффекты, тряска.
func _video(rows: VBoxContainer, body_px: int, _cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_switch(rows, "Полный экран", bool(data.get("fullscreen", true)), "fullscreen")
	_switch(rows, "V-Sync", bool(data.get("vsync", true)), "vsync")
	_switch(rows, "Счётчик FPS", bool(data.get("fps", false)), "fps")
	_choice(rows, "Эффекты", body_px, _fx_button(data))
	_choice(rows, "Жестокость", body_px, _gore_button(data))


## Громкость.
func _sound(rows: VBoxContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(rows, "Общая", "master", float(data.get("master", 0.8)), body_px, cap_px, true)
	_slider(rows, "Эффекты", "sfx", float(data.get("sfx", 0.7)), body_px, cap_px, true)
	_slider(rows, "Интерфейс", "ui", float(data.get("ui", 0.6)), body_px, cap_px, true)


## Масштаб, сторона панели ствола, подсказки.
func _interface(rows: VBoxContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(rows, "Масштаб", "ui_scale", float(data.get("ui_scale", 1.0)), body_px, cap_px, false)
	_choice(rows, "Угол панели оружия", body_px, _side_button(data))
	_slider(rows, "Прозрачность панели", "panel_alpha", float(data.get("panel_alpha", 0.7)), body_px, cap_px, true)
	_choice(rows, "Подсказки", body_px, _hints_button(data))


## Жестокость. На бой не влияет, пишет оболочка.
func _game(rows: VBoxContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(rows, "Сила тряски", "shake", float(data.get("shake", 1.0)), body_px, cap_px, true)


## Строка с выпадающим списком.
func _choice(rows: VBoxContainer, title: String, body_px: int, picker: OptionButton) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(row)
	var caption := UiTheme.label(title, body_px)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	picker.add_theme_font_size_override(&"font_size", body_px)
	picker.custom_minimum_size = Vector2(160, float(body_px + UiTheme.frame * 2))
	row.add_child(picker)


## Качество эффектов.
func _fx_button(data: Dictionary) -> OptionButton:
	var fx := OptionButton.new()
	fx.add_item("Низкие", 0)
	fx.add_item("Средние", 1)
	fx.add_item("Высокие", 2)
	fx.selected = clampi(int(data.get("fx", 1)), 0, 2)
	fx.item_selected.connect(_fx)
	UiTheme.tag(fx)
	return fx


## Жестокость.
func _gore_button(data: Dictionary) -> OptionButton:
	var gore := OptionButton.new()
	gore.add_item("Выкл", 0)
	gore.add_item("Кровь", 1)
	gore.add_item("Кровь и куски", 2)
	gore.selected = clampi(int(data.get("gore", 1)), 0, 2)
	gore.item_selected.connect(_gore)
	UiTheme.tag(gore)
	return gore


## Панель ствола слева или справа.
func _side_button(data: Dictionary) -> OptionButton:
	var side := OptionButton.new()
	side.add_item("Справа", 0)
	side.add_item("Слева", 1)
	side.selected = 1 if String(data.get("weapon_side", "right")) == "left" else 0
	side.item_selected.connect(_side)
	UiTheme.tag(side)
	return side


## Режим подсказок.
func _hints_button(data: Dictionary) -> OptionButton:
	var hints := OptionButton.new()
	hints.add_item("Первые комнаты", 0)
	hints.add_item("Всегда", 1)
	hints.add_item("Скрыты", 2)
	var mode := String(data.get("hints", "auto"))
	hints.selected = 1 if mode == "on" else 2 if mode == "off" else 0
	hints.item_selected.connect(_hints)
	UiTheme.tag(hints)
	return hints


## Переключатель да/нет.
func _switch(rows: VBoxContainer, title: String, on: bool, key: String) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(row)
	var caption := UiTheme.label(title, UiTheme.text_px)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var box := CheckButton.new()
	box.button_pressed = on
	box.focus_mode = Control.FOCUS_ALL
	UiTheme.paint_switch(box)
	box.toggled.connect(_toggle.bind(key))
	row.add_child(box)


## Ползунок громкости или масштаба.
func _slider(rows: VBoxContainer, title: String, key: String, value: float, body_px: int, cap_px: int, percent: bool) -> void:
	var row := HBoxContainer.new()
	rows.add_child(row)
	var caption := UiTheme.label(title, body_px)
	caption.custom_minimum_size = Vector2(180, 0)
	row.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = 0.3 if key == "panel_alpha" else 0.8 if key == "ui_scale" else 0.0
	slider.max_value = 1.5 if key == "ui_scale" else 1.0
	slider.step = 0.1 if key == "ui_scale" else 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(120, 28)
	UiTheme.tag(slider)
	slider.value_changed.connect(_slide.bind(key))
	row.add_child(slider)
	var shown := "%d%%" % int(round(value * 100.0)) if percent else "%.1f" % value
	row.add_child(UiTheme.label(shown, cap_px, UiTheme.CYAN))


## Пишет переключатель в настройки.
func _toggle(on: bool, key: String) -> void:
	var data: Dictionary = _host.get(&"settings")
	data[key] = on
	_host.call(&"push_settings")


## Пишет качество эффектов.
func _fx(index: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	data["fx"] = index
	_host.call(&"push_settings")


## Пишет жестокость.
func _gore(index: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	data["gore"] = index
	_host.call(&"push_settings")


## Пишет сторону панели.
func _side(index: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	data["weapon_side"] = "left" if index == 1 else "right"
	_host.call(&"push_settings")
	_host.call(&"refresh")


## Пишет режим подсказок.
func _hints(index: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	data["hints"] = "on" if index == 1 else "off" if index == 2 else "auto"
	_host.call(&"push_settings")


## Пишет значение ползунка.
func _slide(value: float, key: String) -> void:
	var data: Dictionary = _host.get(&"settings")
	data[key] = value
	_host.call(&"push_settings")


## Переключает вкладку.
func _tab(index: int) -> void:
	_host.set(&"settings_tab", index)
	_host.call(&"refresh")


## Сбрасывает вкладку к умолчанию.
func _reset() -> void:
	_host.call(&"reset_settings_tab")


## Назад: в паузу или в меню.
func _back() -> void:
	_host.call(&"back_from_settings")
