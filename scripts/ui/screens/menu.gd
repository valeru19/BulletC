## Экран главного меню: продолжить, новая операция, результаты, досье, настройки, выход.
## Атрибут shell.gd (оболочка меню). Бой не считает. Кнопки зовут команды оболочки.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node


## Левая колонка: название и пункты без описаний.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var height := UiTheme.button_h(view.y, user)
	var scale := UiTheme.scale_of(view.y, user)
	var left_pad := UiTheme.MENU_LEFT * scale
	var wide := UiTheme.MENU_WIDTH * scale
	var hold := MarginContainer.new()
	hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.add_theme_constant_override(&"margin_left", int(round(left_pad)))
	hold.add_theme_constant_override(&"margin_top", int(round(UiTheme.PAGE_PAD * scale)))
	hold.add_theme_constant_override(
		&"margin_bottom",
		int(round(float(UiTheme.STEP) * 2.0 * scale)),
	)
	add_child(hold)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(wide, 0)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override(&"separation", UiTheme.gap)
	hold.add_child(col)
	col.add_child(UiTheme.label("ПЕРЕЗАРЯДКА", title_px))
	var flow := get_tree().get_first_node_in_group(&"flow")
	var saved := flow != null and bool(flow.call(&"has_run_file"))
	if saved:
		var resume := UiTheme.button("Продолжить операцию", "Enter", "primary", height)
		resume.set_meta(&"nav_focus", &"primary")
		resume.pressed.connect(_go.bind(&"continue"))
		col.add_child(resume)
	var fresh := UiTheme.button(
		"Новая операция",
		"" if saved else "Enter",
		"primary" if not saved else "normal",
		height,
	)
	if not saved:
		fresh.set_meta(&"nav_focus", &"primary")
	fresh.pressed.connect(_go.bind(&"new_run"))
	col.add_child(fresh)
	_menu_button(col, "Результаты", &"records", height)
	_menu_button(col, "Досье", &"codex", height)
	_menu_button(col, "Настройки", &"settings", height)
	var quit := UiTheme.button("Выход", "", "normal", height)
	quit.pressed.connect(_go.bind(&"quit"))
	col.add_child(quit)


## Кнопка списка.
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
