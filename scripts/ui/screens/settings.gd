## Четыре вкладки настроек. Значение пишется сразу.
## Док: docs/IMPLEMENTED.md › Навигация
## Экран. Тексты — text_ru.gd, рисует shell.gd.
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _host: Node


## Окно фиксированного размера. Вкладки не меняют внешний прямоугольник.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var tab := int(host.get(&"settings_tab"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = UiTheme.modal_size(UiTheme.SETTINGS_SIZE, view)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.set_meta(&"settings_panel", true)
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Настройки", title_px))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 8)
	box.add_child(tabs)
	var names: PackedStringArray = ["Видео", "Звук", "Интерфейс", "Игра"]
	for index: int in names.size():
		var button := UiTheme.tab_button(names[index], index == tab, height * 0.75)
		button.pressed.connect(_tab.bind(index))
		tabs.add_child(button)
	var body := Control.new()
	body.custom_minimum_size = Vector2(0, 280)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta(&"nav_scroll", true)
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	scroll.add_child(grid)
	if tab == 0:
		_video(grid, body_px)
	elif tab == 1:
		_sound(grid, body_px, cap_px)
	elif tab == 2:
		_interface(grid, body_px, cap_px)
	else:
		_game(grid, body_px, cap_px)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	box.add_child(actions)
	var reset := UiTheme.button("Сбросить раздел", "", "ghost", height)
	reset.custom_minimum_size = Vector2(200, height)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(_reset)
	actions.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(spacer)
	var back := UiTheme.button("Назад", "Esc", "normal", height)
	back.set_meta(&"nav_focus", &"back")
	back.custom_minimum_size = Vector2(160, height)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.pressed.connect(_back)
	actions.add_child(back)


## Экран, vsync, эффекты, жестокость.
func _video(grid: GridContainer, body_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_switch(grid, "Полный экран", bool(data.get("fullscreen", true)), "fullscreen", body_px)
	_switch(grid, "Вертикальная синхронизация", bool(data.get("vsync", true)), "vsync", body_px)
	_switch(grid, "Счётчик FPS", bool(data.get("fps", false)), "fps", body_px)
	_choice(grid, "Качество эффектов", body_px, _fx_button(data))
	_choice(grid, "Жестокость", body_px, _gore_button(data))


## Громкость.
func _sound(grid: GridContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(grid, "Общая громкость", "master", float(data.get("master", 0.8)), body_px, cap_px, true)
	_slider(grid, "Звуковые эффекты", "sfx", float(data.get("sfx", 0.7)), body_px, cap_px, true)
	_slider(grid, "Интерфейс", "ui", float(data.get("ui", 0.6)), body_px, cap_px, true)


## Масштаб, прозрачность панели, подсказки.
func _interface(grid: GridContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(grid, "Масштаб интерфейса", "ui_scale", float(data.get("ui_scale", 1.0)), body_px, cap_px, false)
	_slider(grid, "Прозрачность панели", "panel_alpha", float(data.get("panel_alpha", 0.7)), body_px, cap_px, true)
	_choice(grid, "Подсказки", body_px, _hints_button(data))


## Сила тряски.
func _game(grid: GridContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(grid, "Сила тряски", "shake", float(data.get("shake", 1.0)), body_px, cap_px, true)


## Строка с выпадающим списком. Значение не дублируется.
func _choice(grid: GridContainer, title: String, body_px: int, picker: OptionButton) -> void:
	_caption(grid, title, body_px)
	picker.add_theme_font_size_override(&"font_size", body_px)
	picker.custom_minimum_size = Vector2(220, UiTheme.ROW_H)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(picker)
	grid.add_child(_value("", body_px))


## Качество эффектов.
func _fx_button(data: Dictionary) -> OptionButton:
	var fx := OptionButton.new()
	fx.add_item("Низкое", 0)
	fx.add_item("Среднее", 1)
	fx.add_item("Высокое", 2)
	fx.selected = clampi(int(data.get("fx", 1)), 0, 2)
	fx.item_selected.connect(_fx)
	UiTheme.tag(fx)
	return fx


## Жестокость.
func _gore_button(data: Dictionary) -> OptionButton:
	var gore := OptionButton.new()
	gore.add_item("Без крови", 0)
	gore.add_item("Кровь", 1)
	gore.add_item("Кровь и расчленение", 2)
	gore.selected = clampi(int(data.get("gore", 1)), 0, 2)
	gore.item_selected.connect(_gore)
	UiTheme.tag(gore)
	return gore


## Режим подсказок.
func _hints_button(data: Dictionary) -> OptionButton:
	var hints := OptionButton.new()
	hints.add_item("Первые помещения", 0)
	hints.add_item("Всегда", 1)
	hints.add_item("Скрыты", 2)
	var mode := String(data.get("hints", "auto"))
	hints.selected = 1 if mode == "on" else 2 if mode == "off" else 0
	hints.item_selected.connect(_hints)
	UiTheme.tag(hints)
	return hints


## Переключатель да/нет.
func _switch(grid: GridContainer, title: String, on: bool, key: String, body_px: int) -> void:
	_caption(grid, title, body_px)
	var box := UiTheme.make_switch(on)
	box.toggled.connect(_toggle.bind(key))
	grid.add_child(box)
	grid.add_child(_value("", body_px))


## Ползунок громкости или масштаба.
func _slider(grid: GridContainer, title: String, key: String, value: float, body_px: int, cap_px: int, percent: bool) -> void:
	_caption(grid, title, body_px)
	var slider := HSlider.new()
	slider.min_value = 0.3 if key == "panel_alpha" else 0.8 if key == "ui_scale" else 0.0
	slider.max_value = 1.5 if key == "ui_scale" else 1.0
	slider.step = 0.1 if key == "ui_scale" else 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(220, UiTheme.ROW_H)
	slider.focus_mode = Control.FOCUS_ALL
	UiTheme.tag(slider)
	slider.value_changed.connect(_slide.bind(key))
	grid.add_child(slider)
	var shown := "%d%%" % int(round(value * 100.0)) if percent else "×%s" % ("%.1f" % value).replace(".", ",")
	var cell := _value(shown, cap_px)
	grid.add_child(cell)


## Название параметра.
func _caption(grid: GridContainer, title: String, body_px: int) -> void:
	var caption := UiTheme.label(title, body_px)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.clip_text = false
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.custom_minimum_size = Vector2(0, UiTheme.ROW_H)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.size_flags_stretch_ratio = 1.4
	grid.add_child(caption)


## Правая колонка значения.
func _value(text: String, size: int) -> Label:
	var node := UiTheme.label(text, size, UiTheme.MUTED)
	node.autowrap_mode = TextServer.AUTOWRAP_OFF
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.custom_minimum_size = Vector2(UiTheme.VALUE_W, UiTheme.ROW_H)
	node.size_flags_horizontal = Control.SIZE_SHRINK_END
	return node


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
