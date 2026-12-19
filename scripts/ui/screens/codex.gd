## Кодекс: враги, оружие, предметы, страницами без прокрутки.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Text := preload("res://scripts/data/text_ru.gd")

var _host: Node


## Рисует кодекс: враги, стволы, предметы.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var tab := int(host.get(&"codex_tab"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(UiTheme.content_width(view, user), 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Досье", section_px))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 6)
	box.add_child(tabs)
	var names: PackedStringArray = ["Противник", "Оружие", "Снаряжение"]
	for index: int in names.size():
		var button := UiTheme.button(names[index], "", "primary" if index == tab else "ghost", height * 0.75)
		if index == tab:
			button.set_meta(&"nav_focus", &"back")
		button.pressed.connect(_tab.bind(index))
		tabs.add_child(button)
	var cols := 3 if view.x >= 1400 else 2
	var rows := 2 if view.y < 900.0 else 3
	if view.x < 1100.0:
		rows = 2
	var page_size := cols * rows
	var entries := _entries(tab)
	var pages := maxi(1, int(ceil(float(entries.size()) / float(page_size))))
	var page := clampi(int(host.get(&"codex_page")), 0, pages - 1)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 4)
	box.add_child(grid)
	var start := page * page_size
	var stop := mini(start + page_size, entries.size())
	var inner := maxf(120.0, UiTheme.content_width(view, user) - 72.0)
	var cell_w := inner / float(cols) - 8.0
	for index: int in range(start, stop):
		var entry: Dictionary = entries[index]
		var cell := UiTheme.label(String(entry["text"]), cap_px, entry["color"])
		cell.custom_minimum_size = Vector2(cell_w, 0)
		grid.add_child(cell)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 6)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(actions)
	if pages > 1 and page > 0:
		var prev := UiTheme.button("Назад", "", "ghost", height)
		prev.pressed.connect(_page.bind(page - 1))
		actions.add_child(prev)
	if pages > 1:
		actions.add_child(UiTheme.label("%d / %d" % [page + 1, pages], cap_px, UiTheme.MUTED))
	if pages > 1 and page + 1 < pages:
		var next := UiTheme.button("Дальше", "", "ghost", height)
		next.pressed.connect(_page.bind(page + 1))
		actions.add_child(next)
	var back := UiTheme.button("Назад", "Esc", "primary", height)
	back.pressed.connect(_back)
	actions.add_child(back)


## Список текущей вкладки.
func _entries(tab: int) -> Array:
	if tab == 0:
		return _enemies()
	if tab == 1:
		return _guns()
	return _items()


## Страницы врагов.
func _enemies() -> Array:
	var list: Array = []
	var keys: Array = Modes.ENEMY_NAMES.keys()
	for key: Variant in keys:
		var id := StringName(String(key))
		list.append({"text": Text.enemy_dossier(id), "color": UiTheme.TEXT})
	return list


## Страницы стволов.
func _guns() -> Array:
	var list: Array = []
	var keys: Array = Relics.GUNS.keys()
	keys.insert(0, &"rifle")
	for key: Variant in keys:
		var id := StringName(String(key))
		var name := Relics.gun_name(id)
		list.append({"text": name, "color": UiTheme.TEXT})
	return list


## Страницы предметов.
func _items() -> Array:
	var list: Array = []
	for row: Dictionary in Relics.ITEMS:
		var title := "%s — %s" % [String(row.get("name", "")), Text.item_card(row)]
		list.append({"text": title, "color": UiTheme.TEXT})
	return list


## Переключает вкладку.
func _tab(index: int) -> void:
	_host.set(&"codex_tab", index)
	_host.set(&"codex_page", 0)
	_host.call(&"refresh")


## Листает страницу списка. Прокрутки нет.
func _page(index: int) -> void:
	_host.set(&"codex_page", index)
	_host.call(&"refresh")


## Назад в меню.
func _back() -> void:
	_host.call(&"go", &"menu")
