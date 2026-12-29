## Экран досье: вкладки противник, оружие, снаряжение. Бой не меняет.
## Атрибут shell.gd (оболочка меню). Список слева, описание справа.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node


## Окно по центру. Смена вкладки не меняет размер.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var height := UiTheme.button_h(view.y, user)
	var tab := int(host.get(&"codex_tab"))
	var pick := int(host.get(&"codex_page"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = UiTheme.modal_size(UiTheme.CODEX_SIZE, view)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.set_meta(&"codex_panel", true)
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Досье", title_px))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 8)
	box.add_child(tabs)
	var names: PackedStringArray = ["Противник", "Оружие", "Снаряжение"]
	for index: int in names.size():
		var button := UiTheme.tab_button(names[index], index == tab, height * 0.75)
		button.pressed.connect(_tab.bind(index))
		tabs.add_child(button)
	var entries := _entries(tab)
	if pick < 0 or pick >= entries.size():
		pick = 0
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override(&"separation", 16)
	box.add_child(cols)
	var left := ScrollContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.4
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.set_meta(&"nav_scroll", true)
	cols.add_child(left)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 4)
	left.add_child(list)
	for index: int in entries.size():
		var entry: Dictionary = entries[index]
		var kind := "selected" if index == pick else "normal"
		var item := UiTheme.button(String(entry["name"]), "", kind, height * 0.75)
		item.pressed.connect(_page.bind(index))
		list.add_child(item)
	var right := ScrollContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.6
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.set_meta(&"nav_scroll", true)
	cols.add_child(right)
	var desc_text := "Нет данных"
	if pick >= 0 and pick < entries.size():
		desc_text = String(entries[pick]["text"])
	var desc := UiTheme.label(desc_text, body_px, UiTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(desc)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var back := UiTheme.button("Назад", "Esc", "ghost", height)
	back.set_meta(&"nav_focus", &"back")
	back.custom_minimum_size = Vector2(160, height)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_back)
	actions.add_child(back)


## Список текущей вкладки.
func _entries(tab: int) -> Array:
	if tab == 0:
		return _enemies()
	if tab == 1:
		return _guns()
	return _items()


## Противники.
func _enemies() -> Array:
	var list: Array = []
	var keys: Array = Catalog.enemies().keys()
	for key: Variant in keys:
		var id := StringName(String(key))
		list.append({ "name": Text.enemy_name(id), "text": Text.enemy_dossier(id) })
	return list


## Стволы.
func _guns() -> Array:
	var list: Array = []
	var keys: Array = Relics.GUNS.keys()
	keys.insert(0, &"rifle")
	for key: Variant in keys:
		var id := StringName(String(key))
		list.append({ "name": Relics.gun_name(id), "text": Relics.gun_name(id) })
	return list


## Каталог снаряжения сохранён в данных, в досье не показывается.
func _items() -> Array:
	return []


## Переключает вкладку.
func _tab(index: int) -> void:
	_host.set(&"codex_tab", index)
	_host.set(&"codex_page", 0)
	_host.call(&"refresh")


## Выбирает запись.
func _page(index: int) -> void:
	_host.set(&"codex_page", index)
	_host.call(&"refresh")


## Назад в меню.
func _back() -> void:
	_host.call(&"go", &"menu")
