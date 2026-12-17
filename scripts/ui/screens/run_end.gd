extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Layout := preload("res://scripts/world/layout.gd")

var _host: Node


func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var title_px := UiTheme.font_px(view.y, user, "title")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var flow := get_tree().get_first_node_in_group(&"flow")
	var won := flow != null and bool(flow.get(&"victory"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta(&"nav_scroll", true)
	scroll.custom_minimum_size = Vector2(minf(880, UiTheme.content_width(view, user)), minf(view.y * 0.72, 640))
	center.add_child(scroll)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.panel(panel)
	scroll.add_child(panel)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	var heading := "Победа" if won else "Поражение"
	var ink := Color("7dffb3") if won else UiTheme.DANGER
	box.add_child(UiTheme.label(heading, title_px, ink))
	var reason := "—"
	if flow != null:
		reason = String(flow.get(&"reason"))
		if reason == "":
			reason = "Забег закончен" if won else "Герой пал"
	box.add_child(UiTheme.label(reason, body_px, UiTheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	box.add_child(grid)
	if flow != null:
		grid.add_child(_stat("Этаж", str(int(flow.get(&"floor_index")) + 1), cap_px))
		grid.add_child(_stat("Комнаты", _rooms(flow), cap_px))
		grid.add_child(_stat("Убийства", str(int(flow.get(&"kills"))), cap_px))
		grid.add_child(_stat("Время", _clock(flow), cap_px))
		grid.add_child(_stat("Точность", _accuracy(flow), cap_px))
		grid.add_child(_stat("Ствол", _gun(), cap_px))
	box.add_child(UiTheme.label("Реликвии", body_px, UiTheme.CYAN))
	box.add_child(UiTheme.label(_relics(), cap_px, UiTheme.MUTED))
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override(&"separation", 8)
	box.add_child(seed_row)
	var seed_n := 0 if flow == null else int(flow.get(&"seed_value"))
	seed_row.add_child(UiTheme.label("Сид %d" % seed_n, body_px))
	var copy := UiTheme.button("Скопировать", "", "normal", height * 0.75)
	copy.pressed.connect(_copy)
	seed_row.add_child(copy)
	var again := UiTheme.button("Новый забег", "Enter", "primary", height)
	again.set_meta(&"nav_focus", &"again")
	again.pressed.connect(_again)
	box.add_child(again)
	var menu := UiTheme.button("В меню", "", "normal", height)
	menu.pressed.connect(_menu)
	box.add_child(menu)


func _stat(title: String, value: String, cap_px: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(UiTheme.label(title, cap_px, UiTheme.CYAN))
	box.add_child(UiTheme.label(value, cap_px))
	return panel


func _rooms(flow: Node) -> String:
	var raw: Variant = flow.get(&"run_map")
	if typeof(raw) != TYPE_DICTIONARY:
		return "—"
	var run_map: Dictionary = raw
	var floors: Array = run_map.get("floors", [])
	var floor_index := int(flow.get(&"floor_index"))
	if floor_index < 0 or floor_index >= floors.size():
		return "—"
	var floor: Dictionary = floors[floor_index]
	var nodes: Array = floor.get("nodes", [])
	var seen_n := 0
	for index: int in nodes.size():
		if bool(flow.call(&"seen", index)):
			seen_n += 1
	var row: Dictionary = flow.call(&"current_node")
	var here := "—"
	if not row.is_empty():
		here = Layout.room_title(StringName(row.get("type", &"combat")), false)
	return "%d / %d, сейчас %s" % [seen_n, nodes.size(), here]


func _clock(flow: Node) -> String:
	var started := int(flow.get(&"started_msec"))
	if started <= 0:
		return "0:00"
	var seconds := int((Time.get_ticks_msec() - started) / 1000.0)
	return "%d:%02d" % [seconds / 60, seconds % 60]


func _accuracy(flow: Node) -> String:
	var shots := int(flow.get(&"shots"))
	if shots <= 0:
		return "—"
	var hits := int(flow.get(&"hits"))
	return "%d%%" % int(round(float(hits) / float(shots) * 100.0))


func _gun() -> String:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null or not weapon.has_method(&"active_gun"):
		return "—"
	return Relics.gun_name(StringName(weapon.call(&"active_gun")))


func _relics() -> String:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return "Нет"
	var raw: Variant = board.get(&"owned")
	if typeof(raw) != TYPE_ARRAY:
		return "Нет"
	var names: PackedStringArray = []
	var list: Array = raw
	for item: Variant in list:
		var row := Relics.item(StringName(String(item)))
		if not row.is_empty():
			names.append(String(row.get("name", item)))
	if names.is_empty():
		return "Нет"
	return ", ".join(names)


func _copy() -> void:
	_host.call(&"copy_seed")


func _again() -> void:
	_host.call(&"open_new_run")


func _menu() -> void:
	_host.call(&"to_menu")
