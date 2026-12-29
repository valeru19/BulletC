## Экран настроек: видео, звук, интерфейс, игра. Вкладка «Игра» — тряска и клавиши binds.gd.
## Атрибут shell.gd (оболочка меню). Пишет настройки через оболочку. Бой не считает.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node
## Действие, для которого ждут новую клавишу.
var _wait: StringName = &""
## Захват уже слушает нажатие: клик по кнопке не считается клавишей.
var _listen := false
## Действие, которому хотят отдать занятую клавишу.
var _steal_action: StringName = &""
## Событие конфликта клавиш.
var _steal_event: InputEvent = null
## Окно вопроса «заменить клавишу».
var _overlay: Control = null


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


## Полный экран, vsync, счётчик кадров, эффекты, жестокость.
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
	_slider(
		grid,
		"Общая громкость",
		"master",
		float(data.get("master", 0.8)),
		body_px,
		cap_px,
		true,
	)
	_slider(grid, "Звуковые эффекты", "sfx", float(data.get("sfx", 0.7)), body_px, cap_px, true)
	_slider(grid, "Интерфейс", "ui", float(data.get("ui", 0.6)), body_px, cap_px, true)


## Масштаб, прозрачность панели, подсказки.
func _interface(grid: GridContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(
		grid,
		"Масштаб интерфейса",
		"ui_scale",
		float(data.get("ui_scale", 1.0)),
		body_px,
		cap_px,
		false,
	)
	_slider(
		grid,
		"Прозрачность панели",
		"panel_alpha",
		float(data.get("panel_alpha", 0.7)),
		body_px,
		cap_px,
		true,
	)
	_choice(grid, "Подсказки", body_px, _hints_button(data))


## Сила тряски и список клавиш.
func _game(grid: GridContainer, body_px: int, cap_px: int) -> void:
	var data: Dictionary = _host.get(&"settings")
	_slider(grid, "Сила тряски", "shake", float(data.get("shake", 1.0)), body_px, cap_px, true)
	for row: Dictionary in Binds.LIST:
		_bind_row(grid, row, body_px, cap_px)


## Строка действия: название, клавиша, тип.
func _bind_row(grid: GridContainer, row: Dictionary, body_px: int, cap_px: int) -> void:
	var action := StringName(row[&"id"])
	var remap := bool(row[&"remap"])
	_caption(grid, Text.bind_title(action), body_px)
	var hold := Control.new()
	hold.custom_minimum_size = Vector2(160, UiTheme.ROW_H)
	hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var key := Button.new()
	key.set_anchors_preset(Control.PRESET_FULL_RECT)
	key.alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.clip_text = true
	key.autowrap_mode = TextServer.AUTOWRAP_OFF
	key.focus_mode = Control.FOCUS_ALL
	key.custom_minimum_size = Vector2(160, UiTheme.ROW_H)
	key.set_meta(&"bind_id", action)
	key.set_meta(&"bind_remap", remap)
	if _wait == action:
		key.text = "Нажмите клавишу…"
		UiTheme.paint_button(key, "selected", false)
	else:
		key.text = Text.bind_key_label(action)
		UiTheme.paint_button(key, "normal", false)
	if remap:
		UiTheme.tag(key)
		key.pressed.connect(_begin_bind.bind(action))
	else:
		key.disabled = true
		key.focus_mode = Control.FOCUS_NONE
		key.pressed.connect(_ignore_fixed.bind(action))
	hold.add_child(key)
	grid.add_child(hold)
	var kind := _value(Text.bind_kind_label(action, remap), cap_px)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kind.custom_minimum_size = Vector2(110, UiTheme.ROW_H)
	kind.set_meta(&"bind_kind", action)
	grid.add_child(kind)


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
func _slider(
	grid: GridContainer,
	title: String,
	key: String,
	value: float,
	body_px: int,
	cap_px: int,
	percent: bool,
) -> void:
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
	var shown := "%d%%" % int(round(value * 100.0)) if percent else "×%s" % (
		"%.1f" % value
	).replace(".", ",")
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


## Захват клавиши. Пауза отменяет. Колесо не назначается.
func _input(event: InputEvent) -> void:
	if _overlay != null:
		if _is_esc(event):
			deny_steal()
			get_viewport().set_input_as_handled()
		return
	if _wait == &"":
		return
	if not event.is_pressed() or event.is_echo():
		return
	if not _listen:
		return
	if _is_esc(event):
		_wait = &""
		_listen = false
		get_viewport().set_input_as_handled()
		_host.call(&"refresh")
		return
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
			get_viewport().set_input_as_handled()
			return
		if (
			button != MOUSE_BUTTON_LEFT and button != MOUSE_BUTTON_RIGHT
			and button != MOUSE_BUTTON_MIDDLE
		):
			return
	elif not event is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	feed_bind(event)


## Начинает захват. Для проверки.
func begin_bind(action: StringName) -> void:
	var row: Dictionary = { }
	for item: Dictionary in Binds.LIST:
		if StringName(item[&"id"]) == action:
			row = item
			break
	if row.is_empty() or not bool(row[&"remap"]):
		return
	_wait = action
	_listen = false
	call_deferred(&"_arm_listen")
	_paint_wait()


## Принимает событие захвата.
func feed_bind(event: InputEvent) -> void:
	if _wait == &"":
		return
	if Binds.blocked(event) or _is_esc(event):
		_wait = &""
		_listen = false
		_host.call(&"refresh")
		return
	var owner := Binds.owner_of(event, _wait)
	if owner != &"":
		_steal_action = _wait
		_steal_event = event
		_wait = &""
		_listen = false
		_conflict(owner)
		return
	Binds.assign(_wait, event, false)
	_wait = &""
	_listen = false
	_host.call(&"refresh")


## «Да» в окне конфликта.
func confirm_steal() -> void:
	if _steal_event != null:
		Binds.assign(_steal_action, _steal_event, true)
	_clear_steal()
	_host.call(&"refresh")


## «Нет» или пауза в окне конфликта.
func deny_steal() -> void:
	_clear_steal()
	_host.call(&"refresh")


## Начинает захват клавиши с кнопки строки.
func _begin_bind(action: StringName) -> void:
	begin_bind(action)


## Фиксированную клавишу не переназначают.
func _ignore_fixed(_action: StringName) -> void:
	pass


## Включает слух захвата на следующем кадре, чтобы клик не записался как клавиша.
func _arm_listen() -> void:
	_listen = true


## Событие — клавиша паузы.
func _is_esc(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey:
		return (
			(event as InputEventKey).physical_keycode == KEY_ESCAPE
			or (event as InputEventKey).keycode == KEY_ESCAPE
		)
	return false


## Окно: клавиша уже занята другим действием.
func _conflict(owner: StringName) -> void:
	if _overlay != null:
		_overlay.queue_free()
	var view: Vector2 = _host.call(&"view_size")
	var user := float(_host.call(&"user_scale"))
	var body_px := UiTheme.font_px(view.y, user, "body")
	var height := UiTheme.button_h(view.y, user)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0, 0, 0, 0.45)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.set_meta(&"bind_conflict", true)
	add_child(_overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(480.0, view.x * 0.5), 0)
	UiTheme.panel(card)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTheme.gap)
	card.add_child(box)
	var key := Text.event_mark(_steal_event)
	var line := Text.bind_steal(key, Text.bind_title(owner))
	var ask := UiTheme.label(line, body_px)
	ask.set_meta(&"bind_conflict_text", line)
	box.add_child(ask)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	box.add_child(row)
	var yes := UiTheme.button("Да", "", "normal", height)
	yes.set_meta(&"bind_yes", true)
	yes.pressed.connect(confirm_steal)
	row.add_child(yes)
	var no := UiTheme.button("Нет", "Esc", "primary", height)
	no.set_meta(&"bind_no", true)
	no.set_meta(&"nav_focus", &"cancel")
	no.pressed.connect(deny_steal)
	row.add_child(no)


## Красит кнопку, которая ждёт клавишу.
func _paint_wait() -> void:
	for node: Node in _walk(self):
		if not node.has_meta(&"bind_id"):
			continue
		if not node is Button:
			continue
		var button := node as Button
		var action := StringName(button.get_meta(&"bind_id"))
		if _wait == action:
			button.text = "Нажмите клавишу…"
			UiTheme.paint_button(button, "selected", false)
		elif not button.disabled:
			button.text = Text.bind_key_label(action)
			UiTheme.paint_button(button, "normal", false)


## Все узлы дерева экрана.
func _walk(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_walk(child))
	return out


## Снимает окно конфликта и забывает занятую клавишу.
func _clear_steal() -> void:
	_steal_action = &""
	_steal_event = null
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


## Назад: в паузу или в меню.
func _back() -> void:
	_host.call(&"back_from_settings")
