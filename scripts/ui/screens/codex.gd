extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Relics := preload("res://scripts/data/relics.gd")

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
	box.add_child(UiTheme.label("Кодекс", section_px))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 6)
	box.add_child(tabs)
	var names: PackedStringArray = ["Враги", "Оружие", "Предметы"]
	for index: int in names.size():
		var button := UiTheme.button(names[index], "", "primary" if index == tab else "ghost", height * 0.75)
		if index == tab:
			button.set_meta(&"nav_focus", &"back")
		button.pressed.connect(_tab.bind(index))
		tabs.add_child(button)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta(&"nav_scroll", true)
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3 if view.x >= 1280 else 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	scroll.add_child(grid)
	if tab == 0:
		_enemies(grid, cap_px)
	elif tab == 1:
		_guns(grid, cap_px)
	else:
		_items(grid, cap_px)
	var need := grid.get_combined_minimum_size().y
	scroll.custom_minimum_size = Vector2(0, minf(maxf(need, 80.0), view.y * 0.5))
	var back := UiTheme.button("Назад", "Esc", "primary", height)
	back.pressed.connect(_back)
	box.add_child(back)


func _enemies(grid: GridContainer, cap_px: int) -> void:
	var known := _found("enemies")
	var keys: Array = Modes.ENEMY_NAMES.keys()
	for key: Variant in keys:
		var id := StringName(String(key))
		var open := known.has(id)
		var title := Modes.enemy_name(id) if open else "???"
		var line := "Уже встречался" if open else "Встретьте в бою"
		grid.add_child(_card(title, line, cap_px, open))


func _guns(grid: GridContainer, cap_px: int) -> void:
	var known := _found("weapons")
	var ids: Array[StringName] = [&"rifle"]
	var keys: Array = Relics.GUNS.keys()
	for key: Variant in keys:
		var id := StringName(String(key))
		if not ids.has(id):
			ids.append(id)
	for id: StringName in ids:
		var open := known.has(id)
		var title := Relics.gun_name(id) if open else "???"
		var line := "Ствол в кодексе" if open else "Подберите ствол"
		grid.add_child(_card(title, line, cap_px, open))


func _items(grid: GridContainer, cap_px: int) -> void:
	var known := _found("relics")
	var board := get_tree().get_first_node_in_group(&"loadout")
	for row: Dictionary in Relics.ITEMS:
		var id := StringName(row["id"])
		var unlocked := board == null or bool(board.call(&"relic_open", id))
		var seen := known.has(id)
		var title := "???"
		var line := "Найдите в забеге"
		if not unlocked:
			line = String(_lock_line(id))
		elif seen:
			title = String(row.get("name", id))
			line = String(row.get("text", ""))
		grid.add_child(_card(title, line, cap_px, seen and unlocked))


func _card(title: String, line: String, cap_px: int, open: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var ink := UiTheme.TEXT if open else UiTheme.DIM
	box.add_child(UiTheme.label(title, cap_px, ink))
	box.add_child(UiTheme.label(line, cap_px, UiTheme.MUTED))
	return panel


func _found(section_key: String) -> Array[StringName]:
	var list: Array[StringName] = []
	var cfg := ConfigFile.new()
	if cfg.load("user://codex.cfg") != OK:
		return list
	var raw := String(cfg.get_value("found", section_key, ""))
	for piece: String in raw.split(",", false):
		var id := StringName(piece)
		if id != &"" and not list.has(id):
			list.append(id)
	return list


func _lock_line(id: StringName) -> String:
	for row: Dictionary in Modes.LOCKS:
		if row["id"] == id:
			return String(row["line"])
	return "Найдите в забеге"


func _tab(index: int) -> void:
	_host.set(&"codex_tab", index)
	_host.call(&"refresh")


func _back() -> void:
	_host.call(&"go", &"menu")
