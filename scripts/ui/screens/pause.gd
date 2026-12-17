extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Nav := preload("res://scripts/ui/nav.gd")

var _host: Node


func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var page := StringName(host.get(&"page"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	if page == &"confirm":
		center.add_child(_confirm(section_px, cap_px, height))
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(row)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(minf(420, view.x * 0.4), 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(card)
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	box.add_child(UiTheme.label("Пауза", section_px))
	var resume := UiTheme.button("Продолжить", "Esc", "primary", height)
	resume.set_meta(&"nav_focus", &"continue")
	resume.pressed.connect(_resume)
	box.add_child(resume)
	var settings := UiTheme.button("Настройки", "", "normal", height)
	settings.pressed.connect(_settings)
	box.add_child(settings)
	var save := UiTheme.button("Сохранить и выйти", "", "normal", height)
	save.pressed.connect(_save)
	box.add_child(save)
	var give := UiTheme.button("Сдаться и выйти", "", "danger", height)
	give.pressed.connect(_ask)
	box.add_child(give)
	row.add_child(_summary(section_px, cap_px))


func _confirm(section_px: int, cap_px: int, height: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	UiTheme.panel(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	box.add_child(UiTheme.label("Сдаться?", section_px, UiTheme.DANGER))
	box.add_child(UiTheme.label("Забег сотрётся. Сохранение продолжения тоже.", cap_px, UiTheme.MUTED))
	var yes := UiTheme.button("Да", "", "danger", height)
	yes.pressed.connect(_surrender)
	box.add_child(yes)
	var no := UiTheme.button("Отмена", "Esc", "primary", height)
	no.set_meta(&"nav_focus", &"cancel")
	no.pressed.connect(_stay)
	box.add_child(no)
	return card


func _summary(section_px: int, cap_px: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(220, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	card.add_child(box)
	box.add_child(UiTheme.label("Забег", section_px))
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		box.add_child(UiTheme.label("Нет данных", cap_px, UiTheme.MUTED))
		return card
	var floor_n := int(flow.get(&"floor_index")) + 1
	box.add_child(UiTheme.label(str(flow.call(&"floor_title")), cap_px))
	box.add_child(UiTheme.label("Этаж %d" % floor_n, cap_px))
	box.add_child(UiTheme.label("Убийства %d" % int(flow.get(&"kills")), cap_px))
	box.add_child(UiTheme.label("Время %s" % _clock(flow), cap_px))
	box.add_child(UiTheme.label(Nav.hints(&"pause"), cap_px, UiTheme.DIM))
	return card


func _clock(flow: Node) -> String:
	var started := int(flow.get(&"started_msec"))
	if started <= 0:
		return "0:00"
	var seconds := int((Time.get_ticks_msec() - started) / 1000.0)
	return "%d:%02d" % [seconds / 60, seconds % 60]


func _resume() -> void:
	_host.call(&"resume_game")


func _settings() -> void:
	_host.call(&"go", &"settings")


func _save() -> void:
	_host.call(&"save_leave")


func _ask() -> void:
	_host.call(&"go", &"confirm")


func _stay() -> void:
	_host.call(&"go", &"pause")


func _surrender() -> void:
	_host.call(&"surrender")
