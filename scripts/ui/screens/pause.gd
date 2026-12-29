## Экран паузы: продолжить, настройки, прервать, сохранить и выйти. В осаде сохранения нет.
## Атрибут shell.gd (оболочка меню). Команды зовут оболочку. Бой не считает.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node


## Карточка паузы. Пауза из списка продолжает бой. В осаде сохранения нет.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var height := UiTheme.button_h(view.y, user)
	var wide := minf(360.0, maxf(280.0, view.x * 0.32))
	var page := StringName(host.get(&"page"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)
	if page == &"confirm":
		center.add_child(_confirm(title_px, body_px, height, minf(480.0, view.x * 0.5)))
		return
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(wide, 0)
	UiTheme.panel(card)
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTheme.gap)
	card.add_child(box)
	box.add_child(UiTheme.label("Пауза", title_px))
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		box.add_child(
			UiTheme.label("Код операции: %d" % int(flow.get(&"seed_value")), body_px, UiTheme.MUTED)
		)
	var resume := UiTheme.button("Продолжить", "Esc", "primary", height)
	resume.set_meta(&"nav_focus", &"continue")
	resume.pressed.connect(_resume)
	box.add_child(resume)
	var settings := UiTheme.button("Настройки", "", "normal", height)
	settings.pressed.connect(_settings)
	box.add_child(settings)
	var give := UiTheme.button("Прервать операцию", "", "danger", height)
	give.pressed.connect(_ask)
	box.add_child(give)
	var siege_on := flow != null and StringName(flow.get(&"mode")) == &"siege"
	if not siege_on:
		var save := UiTheme.button("Сохранить и выйти", "", "normal", height)
		save.pressed.connect(_save)
		box.add_child(save)


## Вопрос о прерывании. Пауза возвращает к списку паузы.
func _confirm(title_px: int, body_px: int, height: float, wide: float) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(wide, 0)
	UiTheme.panel(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", UiTheme.gap)
	card.add_child(box)
	box.add_child(UiTheme.label("Прервать операцию?", title_px))
	box.add_child(UiTheme.label("Прогресс будет потерян.", body_px, UiTheme.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	box.add_child(row)
	var yes := UiTheme.button("Прервать", "", "danger", height)
	yes.pressed.connect(_surrender)
	row.add_child(yes)
	var no := UiTheme.button("Отмена", "Esc", "primary", height)
	no.set_meta(&"nav_focus", &"cancel")
	no.pressed.connect(_stay)
	row.add_child(no)
	return card


## Продолжить бой.
func _resume() -> void:
	_host.call(&"resume_game")


## Настройки из паузы. Закрытие возвращает в паузу.
func _settings() -> void:
	_host.call(&"go", &"settings")


## Сохранить и выйти в меню.
func _save() -> void:
	_host.call(&"save_leave")


## Открывает вопрос о прерывании.
func _ask() -> void:
	_host.call(&"go", &"confirm")


## Остаться в паузе.
func _stay() -> void:
	_host.call(&"go", &"pause")


## Прерывание: прогресс стирается.
func _surrender() -> void:
	_host.call(&"surrender")
