extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Modes := preload("res://scripts/data/modes.gd")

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
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(980, UiTheme.content_width(view, user)), 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	box.add_child(UiTheme.label("Рекорды", section_px))
	var cfg := ConfigFile.new()
	var loaded := cfg.load("user://records.cfg") == OK
	var any := false
	var head := HBoxContainer.new()
	box.add_child(head)
	for title: String in ["Режим", "Сложность", "Очки", "Этаж", "Время", "Дата"]:
		var cell := UiTheme.label(title, cap_px, UiTheme.CYAN)
		cell.custom_minimum_size = Vector2(110, 0)
		head.add_child(cell)
	if loaded:
		for row: Dictionary in Modes.MODES:
			for diff: Dictionary in Modes.DIFFICULTIES:
				var key := "%s|%s" % [String(row["id"]), String(diff["id"])]
				var score := int(cfg.get_value("best", key, 0))
				if score <= 0:
					continue
				any = true
				var line := HBoxContainer.new()
				box.add_child(line)
				var floor_n := _floor_from(cfg, String(row["name"]))
				for text: String in [String(row["name"]), String(diff["name"]), str(score), floor_n, "—", "—"]:
					var cell := UiTheme.label(text, cap_px)
					cell.custom_minimum_size = Vector2(110, 0)
					line.add_child(cell)
	if not any:
		box.add_child(UiTheme.label("Рекордов ещё нет. Дойдите до конца забега — здесь появятся счёт, этаж и строка забега. Время и дата в сейве рекорда не пишутся.", cap_px, UiTheme.MUTED))
	else:
		box.add_child(UiTheme.label("Время и дата в сейве рекорда не пишутся, поэтому в этих столбцах прочерк.", cap_px, UiTheme.DIM))
	var recent := UiTheme.label(_recent(cfg, loaded), cap_px, UiTheme.MUTED)
	box.add_child(recent)
	var back := UiTheme.button("Назад", "Esc", "primary", height)
	back.set_meta(&"nav_focus", &"back")
	back.pressed.connect(_back)
	box.add_child(back)


func _floor_from(cfg: ConfigFile, mode_name: String) -> String:
	for index: int in 8:
		var line := String(cfg.get_value("board", "line%d" % index, ""))
		if line.contains(mode_name) and line.contains("этаж"):
			var parts := line.split("этаж", false)
			if parts.size() > 1:
				var tail := parts[1].strip_edges().split(" ", false)
				if tail.size() > 0:
					return tail[0]
	return "—"


func _recent(cfg: ConfigFile, loaded: bool) -> String:
	if not loaded:
		return ""
	var lines: PackedStringArray = []
	for index: int in 8:
		var line := String(cfg.get_value("board", "line%d" % index, ""))
		if line != "":
			lines.append(line)
	if lines.is_empty():
		return ""
	return "Последние забеги\n" + "\n".join(lines)


func _back() -> void:
	_host.call(&"go", &"menu")
