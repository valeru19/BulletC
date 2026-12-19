## Пауза и подтверждение сдачи.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")

var _host: Node


## Карточка паузы. Esc из списка продолжает бой.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var height := UiTheme.button_h(view.y, user)
	var wide := minf(420.0, maxf(280.0, view.x * 0.34))
	var confirm_wide := minf(560.0, maxf(wide, view.x * 0.46))
	var page := StringName(host.get(&"page"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	if page == &"confirm":
		center.add_child(_confirm(section_px, body_px, height, confirm_wide))
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", UiTheme.gap)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(row)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(wide, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(card)
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTheme.gap)
	card.add_child(box)
	box.add_child(UiTheme.label("Пауза", section_px))
	var resume := UiTheme.button("Продолжить", "Esc", "primary", height)
	resume.set_meta(&"nav_focus", &"continue")
	resume.pressed.connect(_resume)
	box.add_child(resume)
	var settings := UiTheme.button("Настройки", "", "normal", height)
	settings.pressed.connect(_settings)
	box.add_child(settings)
	var flow := get_tree().get_first_node_in_group(&"flow")
	var siege_on := flow != null and StringName(flow.get(&"mode")) == &"siege"
	if not siege_on:
		var save := UiTheme.button("Сохранить и выйти", "", "normal", height)
		save.pressed.connect(_save)
		box.add_child(save)
	var give := UiTheme.button("Прервать операцию", "", "danger", height)
	give.pressed.connect(_ask)
	box.add_child(give)
	row.add_child(_summary(section_px, body_px, wide))


## Вопрос «Сдаться?». Esc возвращает к списку паузы.
func _confirm(section_px: int, body_px: int, height: float, wide: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(wide, 0)
	UiTheme.panel(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTheme.gap)
	card.add_child(box)
	box.add_child(UiTheme.label("Прервать операцию?", section_px, UiTheme.DANGER))
	box.add_child(UiTheme.label("Прогресс будет потерян.", body_px, UiTheme.MUTED))
	var yes := UiTheme.button("Прервать", "", "danger", height)
	yes.pressed.connect(_surrender)
	box.add_child(yes)
	var no := UiTheme.button("Отмена", "Esc", "primary", height)
	no.set_meta(&"nav_focus", &"cancel")
	no.pressed.connect(_stay)
	box.add_child(no)
	return card


## Короткий итог текущего забега.
func _summary(section_px: int, body_px: int, wide: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(wide, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTheme.gap)
	card.add_child(box)
	box.add_child(UiTheme.label("Операция", section_px))
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		box.add_child(UiTheme.label("Нет данных", body_px, UiTheme.MUTED))
		return card
	box.add_child(UiTheme.label(str(flow.call(&"floor_title")), body_px))
	box.add_child(UiTheme.label("Уничтожено: %d" % int(flow.get(&"kills")), body_px))
	box.add_child(UiTheme.label("Время: %s" % _clock(flow), body_px))
	return card


## Время забега.
func _clock(flow: Node) -> String:
	var started := int(flow.get(&"started_msec"))
	if started <= 0:
		return "0 мин 00 с"
	var seconds := int((Time.get_ticks_msec() - started) / 1000.0)
	return preload("res://scripts/data/text_ru.gd").clock(seconds)


## Продолжить бой.
func _resume() -> void:
	_host.call(&"resume_game")


## Настройки из паузы. Esc из них тоже продолжает бой.
func _settings() -> void:
	_host.call(&"go", &"settings")


## Сохранить и выйти в меню.
func _save() -> void:
	_host.call(&"save_leave")


## Открывает вопрос о сдаче.
func _ask() -> void:
	_host.call(&"go", &"confirm")


## Остаться в паузе.
func _stay() -> void:
	_host.call(&"go", &"pause")


## Сдаться: забег стирается.
func _surrender() -> void:
	_host.call(&"surrender")
