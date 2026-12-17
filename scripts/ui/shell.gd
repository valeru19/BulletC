extends CanvasLayer

## Меню, пауза, настройки, кодекс, рекорды и конец забега.
## Esc слушает только этот слой, чтобы пауза не открывалась дважды.

const Config := preload("res://scripts/data/config.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Layout := preload("res://scripts/world/layout.gd")

var _root: Control
var _dim: ColorRect
var _panel: PanelContainer
var _title: Label
var _body: VBoxContainer
var _fps: Label
var _page: StringName = &"menu"
var _seed_box: LineEdit
var _settings: Dictionary = {}
var _refresh_queued: bool = false
var _mode: StringName = &"run"
var _start_gun: StringName = &"revolver"
var _difficulty: StringName = &"normal"
var _mutators: Array[StringName] = []


func _ready() -> void:
	add_to_group(&"shell")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = Config.UI_LAYER
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.012, 0.016, 0.022, 0.9)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.visible = false
	_root.add_child(_dim)
	_fps = _label(16)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fps.position = Vector2(16, 12)
	_fps.visible = false
	_root.add_child(_fps)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -280.0
	_panel.offset_right = 280.0
	_panel.offset_top = -280.0
	_panel.offset_bottom = 280.0
	_panel.add_theme_stylebox_override(&"panel", _panel_style())
	_root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	_panel.add_child(box)
	_title = _label(34)
	_title.add_theme_color_override(&"font_color", Color(0.97, 0.98, 1.0))
	box.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_body)
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		_settings = flow.call("load_settings")
		_push_settings()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or event.is_echo():
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var state := int(flow.get("state"))
	if _page == &"confirm":
		_page = &"pause"
		refresh()
		get_viewport().set_input_as_handled()
		return
	if (
		state == flow.State.ROOM
		or state == flow.State.CLEARED
		or state == flow.State.MAP
	) and bool(flow.call("change", flow.State.PAUSED)):
		get_viewport().set_input_as_handled()
	elif state == flow.State.PAUSED and bool(flow.call(&"resume")):
		get_viewport().set_input_as_handled()
	elif state == flow.State.MAIN_MENU and _page != &"menu":
		_page = &"menu"
		refresh()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_fps.visible = bool(_settings.get("fps", false))
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


func refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred(&"_apply_refresh")


func _apply_refresh() -> void:
	_refresh_queued = false
	if not is_inside_tree():
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var state := int(flow.get("state"))
	var show_panel: bool = state != int(flow.State.ROOM) and state != int(flow.State.CLEARED)
	_panel.visible = show_panel
	_root.mouse_filter = Control.MOUSE_FILTER_STOP if show_panel else Control.MOUSE_FILTER_IGNORE
	_dim.visible = show_panel
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.visible = not show_panel
	if not show_panel:
		_page = &"menu"
		get_viewport().gui_release_focus()
		return
	var on_map := state == int(flow.State.MAP)
	var wide := on_map or _page == &"setup" or _page == &"settings"
	_fit_panel(wide)
	for child in _body.get_children():
		_body.remove_child(child)
		child.free()
	if state == flow.State.RUN_END:
		_show_end(flow)
	elif state == flow.State.PAUSED:
		_show_pause(flow)
	elif state == flow.State.MAP:
		_show_map(flow)
	else:
		_show_menu_page(flow)
	_focus_first()


func _show_menu_page(flow: Node) -> void:
	if _page == &"seed":
		_title.text = "Забег по сиду"
		_seed_box = LineEdit.new()
		_seed_box.placeholder_text = "Число, пусто — случайный"
		_body.add_child(_seed_box)
		_button("Начать", _start_typed_seed)
		_button("Ежедневный сид", _start_daily)
		_button("Назад", _back_menu)
		return
	if _page == &"settings":
		_title.text = "Настройки"
		_settings_controls()
		_button("Назад", _back_from_settings)
		return
	if _page == &"codex":
		_title.text = "Кодекс"
		var note := _label(18)
		var board := get_tree().get_first_node_in_group(&"loadout")
		note.text = "Пока пусто." if board == null else String(board.call(&"codex_text"))
		_body.add_child(note)
		_button("Назад", _back_menu)
		return
	if _page == &"setup":
		_show_setup()
		return
	if _page == &"records":
		_title.text = "Рекорды"
		var lines: PackedStringArray = flow.call("load_records")
		var note := _label(18)
		note.text = "Пока пусто" if lines.is_empty() else "\n".join(lines)
		_body.add_child(note)
		_button("Назад", _back_menu)
		return
	_title.text = "Перезарядка"
	_button("Новый забег", _start_random)
	if bool(flow.call("has_run_file")):
		_button("Продолжить", _continue_run)
	_button("По сиду", _open_seed)
	_button("Кодекс", _open_codex)
	_button("Рекорды", _open_records)
	_button("Настройки", _open_settings)
	_button("Выход", _quit)


func _show_setup() -> void:
	_title.text = "Новый забег"
	var intro := _label(18)
	intro.text = "%s. %s Сложность: %s." % [Modes.mode_name(_mode), Modes.mode_blurb(_mode), Modes.difficulty_name(_difficulty)]
	_body.add_child(intro)
	_section("Режим")
	for row: Dictionary in Modes.MODES:
		var id := StringName(row["id"])
		var picked := id == _mode
		var caption := String(row["name"])
		if picked:
			caption = "Выбрано · %s" % caption
		_button(caption, _choose_mode.bind(id), picked)
	var starts: Array = Modes.starts(_mode)
	if not starts.is_empty():
		_section("Стартовый ствол")
		for gun_id: StringName in starts:
			var picked_gun := gun_id == _start_gun
			var gun_caption := Relics.gun_name(gun_id)
			if picked_gun:
				gun_caption = "Выбрано · %s" % gun_caption
			_button(gun_caption, _choose_start.bind(gun_id), picked_gun)
	_section("Сложность")
	for row: Dictionary in Modes.DIFFICULTIES:
		var id := StringName(row["id"])
		var picked := id == _difficulty
		var caption := String(row["name"])
		if picked:
			caption = "Выбрано · %s" % caption
		_button(caption, _choose_difficulty.bind(id), picked)
	_section("Мутаторы")
	var hint := _label(16)
	hint.text = "Янтарная кнопка включена. Это очки к счёту, не сила героя."
	_body.add_child(hint)
	for row: Dictionary in Modes.MUTATORS:
		_mutator_button(row)
	_button("В бой", _launch)
	_button("Назад", _back_menu)


func _section(text: String) -> void:
	var label := _label(16)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_color_override(&"font_color", Config.UI_AMBER)
	_body.add_child(label)


func _mutator_button(row: Dictionary) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_pressed = _mutators.has(StringName(row["id"]))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_paint_mutator(button, row)
	var id := StringName(row["id"])
	button.toggled.connect(func(on: bool) -> void:
		if not is_inside_tree():
			return
		_ui_click()
		_toggle_mutator(on, id)
		if is_instance_valid(button):
			_paint_mutator(button, row)
	)
	_body.add_child(button)


func _paint_mutator(button: Button, row: Dictionary) -> void:
	var on := button.button_pressed
	var mark := "Вкл" if on else "Выкл"
	button.text = "%s · %s   +%d\n%s" % [mark, String(row["name"]), int(row["bonus"]), String(row["line"])]
	_dress(button, on)
	button.custom_minimum_size = Vector2(0, 62)


func _choose_mode(id: StringName) -> void:
	_mode = id
	var starts: Array = Modes.starts(id)
	if starts.is_empty():
		_start_gun = &"revolver"
	elif not starts.has(_start_gun):
		_start_gun = StringName(starts[0])
	refresh()


func _choose_start(id: StringName) -> void:
	_start_gun = id
	refresh()


func _choose_difficulty(id: StringName) -> void:
	_difficulty = id
	refresh()


func _toggle_mutator(on: bool, id: StringName) -> void:
	if on and not _mutators.has(id):
		_mutators.append(id)
	elif not on:
		_mutators.erase(id)


func _launch() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var marks: PackedStringArray = []
	for id: StringName in _mutators:
		marks.append(String(id))
	flow.call(&"arm_rules", {
		"mode": String(_mode),
		"difficulty": String(_difficulty),
		"mutators": ",".join(marks),
		"start_gun": String(_start_gun),
	})
	if _mode == &"daily":
		flow.call(&"request_daily")
	else:
		flow.call(&"request_room", 0)


func _show_pause(flow: Node) -> void:
	if _page == &"settings":
		_title.text = "Настройки"
		_settings_controls()
		_button("Назад", _back_pause)
		return
	if _page == &"confirm":
		_title.text = "Сдаться?"
		var note := _label(18)
		note.text = "Забег сотрётся. Сохранение продолжения тоже."
		_body.add_child(note)
		_button("Сдаться", _surrender.bind(flow))
		_button("Остаться", _back_pause)
		return
	_title.text = "Пауза"
	_button("Продолжить", _resume.bind(flow))
	_button("Настройки", _open_settings)
	_button("Сохранить и выйти", _save_leave.bind(flow))
	_button("Сдаться и выйти", _ask_surrender)


func _show_end(flow: Node) -> void:
	_title.text = "Победа" if bool(flow.get("victory")) else "Поражение"
	var note := _label(20)
	note.text = str(flow.call("summary"))
	_body.add_child(note)
	_button("Новый забег", _start_random)
	_button("В меню", _to_menu.bind(flow))


func _settings_controls() -> void:
	var full := CheckButton.new()
	full.text = "Полный экран"
	full.button_pressed = bool(_settings.get("fullscreen", true))
	full.toggled.connect(func(on: bool) -> void: _settings["fullscreen"] = on)
	_style_check(full)
	_body.add_child(full)
	var vsync := CheckButton.new()
	vsync.text = "V-Sync"
	vsync.button_pressed = bool(_settings.get("vsync", true))
	vsync.toggled.connect(func(on: bool) -> void: _settings["vsync"] = on)
	_style_check(vsync)
	_body.add_child(vsync)
	var fx := OptionButton.new()
	fx.add_item("Эффекты: низкие", 0)
	fx.add_item("Эффекты: средние", 1)
	fx.add_item("Эффекты: высокие", 2)
	fx.selected = clampi(int(_settings.get("fx", 1)), 0, 2)
	fx.add_theme_font_size_override(&"font_size", 18)
	fx.add_theme_color_override(&"font_color", Color(0.96, 0.97, 0.98))
	fx.custom_minimum_size = Vector2(0, 40)
	fx.item_selected.connect(func(index: int) -> void: _settings["fx"] = index)
	_body.add_child(fx)
	var shake_label := _label(16)
	shake_label.text = "Сила тряски"
	_body.add_child(shake_label)
	var shake := HSlider.new()
	shake.min_value = 0.0
	shake.max_value = 1.0
	shake.step = 0.05
	shake.value = float(_settings.get("shake", 1.0))
	shake.value_changed.connect(func(value: float) -> void: _settings["shake"] = value)
	_body.add_child(shake)
	_volume_slider("Общая громкость", "master")
	_volume_slider("Эффекты", "sfx")
	_volume_slider("Интерфейс", "ui")
	var fps := CheckButton.new()
	var scale_label := _label(16)
	scale_label.text = "Масштаб интерфейса"
	_body.add_child(scale_label)
	var scale := HSlider.new()
	scale.min_value = 0.8
	scale.max_value = 1.5
	scale.step = 0.1
	scale.value = float(_settings.get("ui_scale", 1.0))
	scale.value_changed.connect(func(value: float) -> void: _settings["ui_scale"] = value)
	_body.add_child(scale)
	var side := OptionButton.new()
	side.add_item("Панель оружия: справа", 0)
	side.add_item("Панель оружия: слева", 1)
	side.selected = 1 if String(_settings.get("weapon_side", "right")) == "left" else 0
	side.add_theme_font_size_override(&"font_size", 18)
	side.item_selected.connect(func(index: int) -> void: _settings["weapon_side"] = "left" if index == 1 else "right")
	_body.add_child(side)
	var alpha_label := _label(16)
	alpha_label.text = "Прозрачность панели"
	_body.add_child(alpha_label)
	var alpha := HSlider.new()
	alpha.min_value = 0.3
	alpha.max_value = 1.0
	alpha.step = 0.05
	alpha.value = float(_settings.get("panel_alpha", 0.7))
	alpha.value_changed.connect(func(value: float) -> void: _settings["panel_alpha"] = value)
	_body.add_child(alpha)
	var hints := OptionButton.new()
	hints.add_item("Подсказки: первые комнаты", 0)
	hints.add_item("Подсказки: всегда", 1)
	hints.add_item("Подсказки: скрыты", 2)
	var hint_mode := String(_settings.get("hints", "auto"))
	hints.selected = 1 if hint_mode == "on" else 2 if hint_mode == "off" else 0
	hints.add_theme_font_size_override(&"font_size", 18)
	hints.item_selected.connect(func(index: int) -> void: _settings["hints"] = "on" if index == 1 else "off" if index == 2 else "auto")
	_body.add_child(hints)
	fps.text = "Счётчик FPS"
	fps.button_pressed = bool(_settings.get("fps", false))
	fps.toggled.connect(func(on: bool) -> void: _settings["fps"] = on)
	_style_check(fps)
	_body.add_child(fps)


func _volume_slider(title: String, key: String) -> void:
	var caption := _label(16)
	caption.text = title
	_body.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(_settings.get(key, 0.8))
	slider.value_changed.connect(func(value: float) -> void: _settings[key] = value)
	_body.add_child(slider)


func _ui_click() -> void:
	if not is_inside_tree():
		return
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"ui")


func _press(callback: Callable) -> void:
	if not is_inside_tree():
		return
	_ui_click()
	if is_inside_tree() and callback.is_valid():
		callback.call()


func _push_settings() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call("store_settings", _settings)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"apply_video"):
		scene.call("apply_video", _settings)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"apply_ui"):
		hud.call(&"apply_ui", _settings)
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"apply", _settings)


func _start_random() -> void:
	_page = &"setup"
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and int(flow.get("state")) == int(flow.State.RUN_END):
		flow.call("change", flow.State.MAIN_MENU)
		return
	refresh()


func note_hints(mode: String) -> void:
	_settings["hints"] = mode


func _toggle_hints() -> void:
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"toggle_hints"):
		hud.call(&"toggle_hints")
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and flow.has_method(&"load_settings"):
		_settings = flow.call(&"load_settings")


func _start_daily() -> void:
	_mode = &"daily"
	_launch()


func _start_typed_seed() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null or _seed_box == null:
		return
	var text := _seed_box.text.strip_edges()
	if text == "" or text == "0":
		flow.call("request_room", 0)
		return
	if not text.is_valid_int():
		_seed_box.placeholder_text = "Нужно целое число"
		return
	flow.call("request_room", int(text))


func _continue_run() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call("continue_run")


func _show_map(flow: Node) -> void:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null and not bool(board.get("kit_chosen")):
		_title.text = "Стартовый набор"
		var intro := _label(16)
		intro.text = "Один ствол и один предмет. Найденное копится в кодексе и может заменить третий набор в следующем забеге."
		_body.add_child(intro)
		var kits: Array = board.get("choices")
		for index: int in kits.size():
			var kit: Dictionary = kits[index]
			var button := Button.new()
			button.text = "%s\n%s" % [String(kit.get("name", "")), String(kit.get("blurb", ""))]
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_dress(button, false)
			button.custom_minimum_size = Vector2(0, 68)
			button.pressed.connect(_press.bind(_pick_kit.bind(index)))
			_body.add_child(button)
		return
	var floor_index := int(flow.get("floor_index"))
	_title.text = "%s из %d" % [str(flow.call(&"floor_title")), Config.MAP_FLOOR_COUNT]
	var note := _label(16)
	note.text = "Сверху вход, снизу босс. Комнаты в одном ряду — один шаг.\nСтрелка показывает, куда ведёт комната. Яркая кнопка — можно войти.\n%s" % Biomes.mood(floor_index)
	if bool(flow.call(&"last_merchant_floor")):
		note.text += "\nНа этом этаже последний торговец."
	elif not bool(flow.call(&"merchant_here")):
		note.text += "\nТорговец на этот этаж не пришёл."
	_body.add_child(note)
	var floors: Array = flow.get("run_map").get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return
	var nodes: Array = floors[floor_index]["nodes"]
	var rows: Dictionary = {}
	for index: int in nodes.size():
		var layer := int(nodes[index]["layer"])
		if not rows.has(layer):
			rows[layer] = []
		rows[layer].append(index)
	var layers: Array = rows.keys()
	layers.sort()
	for layer: int in layers:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override(&"separation", 8)
		for index: int in rows[layer]:
			row.add_child(_map_button(flow, nodes, index))
		_body.add_child(row)
	if int(flow.get("node_id")) >= 0:
		_button("Назад в комнату", _back_room)


func _map_button(flow: Node, nodes: Array, index: int) -> Button:
	var node: Dictionary = nodes[index]
	var here := index == int(flow.get("node_id"))
	var seen := bool(flow.call(&"seen", index))
	var open := bool(flow.call(&"can_travel", index))
	var title := _room_label(flow, nodes, index)
	if StringName(node["type"]) == Layout.ROOM_SHOP and bool(flow.call(&"last_merchant_floor")):
		title += " · последний"
	var text := title
	if here:
		text = "вы здесь\n%s" % title
	elif seen:
		text = "%s\nпройдено" % title
	else:
		var next_names: PackedStringArray = []
		for child: int in node["next"]:
			next_names.append(_room_label(flow, nodes, child))
		if next_names.size() > 0:
			text = "%s\n→ %s" % [title, ", ".join(next_names)]
	var tint := Config.UI_NEON
	if here:
		tint = Config.UI_AMBER
	elif seen:
		tint = Color(0.45, 0.62, 0.68)
	elif not open:
		tint = Color(0.72, 0.78, 0.82)
	var button := Button.new()
	button.text = text
	button.disabled = not open
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(150, 56)
	_dress(button, here)
	button.add_theme_color_override(&"font_color", Color(0.1, 0.06, 0.02) if here else tint)
	button.add_theme_color_override(&"font_disabled_color", tint)
	button.add_theme_font_size_override(&"font_size", 16)
	button.pressed.connect(_press.bind(_travel.bind(index)))
	return button


func _room_label(flow: Node, nodes: Array, index: int) -> String:
	var node: Dictionary = nodes[index]
	var hidden := bool(node["hidden"]) and not bool(flow.call(&"seen", index))
	return Layout.room_title(StringName(node["type"]), hidden)


func _travel(index: int) -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"travel", index)


func _back_room() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"back_to_cleared")


func _resume(flow: Node) -> void:
	flow.call(&"resume")


func _save_leave(flow: Node) -> void:
	flow.call("save_and_leave")


func _surrender(flow: Node) -> void:
	var folder := DirAccess.open("user://")
	if folder != null:
		folder.remove("run.cfg")
	flow.set("victory", false)
	flow.set("reason", "Сдача")
	flow.call("change", flow.State.RUN_END)


func _to_menu(flow: Node) -> void:
	flow.call("request_menu")


func _open_seed() -> void:
	_page = &"seed"
	refresh()


func _open_settings() -> void:
	_page = &"settings"
	refresh()


func _open_codex() -> void:
	_page = &"codex"
	refresh()


func _open_records() -> void:
	_page = &"records"
	refresh()


func _ask_surrender() -> void:
	_page = &"confirm"
	refresh()


func _back_menu() -> void:
	_page = &"menu"
	refresh()


func _back_pause() -> void:
	_page = &"pause"
	refresh()


func _back_from_settings() -> void:
	_push_settings()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and int(flow.get("state")) == flow.State.PAUSED:
		_back_pause()
	else:
		_back_menu()


func _quit() -> void:
	get_tree().quit()


func _focus_first() -> void:
	if not is_inside_tree():
		return
	var button := _first_button(_body)
	if button != null:
		call_deferred(&"_grab", button)


func _grab(button: Button) -> void:
	if is_inside_tree() and is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()


func _first_button(node: Node) -> Button:
	for child in node.get_children():
		if child is Button and not (child as Button).disabled:
			return child as Button
	for child in node.get_children():
		var nested := _first_button(child)
		if nested != null:
			return nested
	return null


func _pick_kit(index: int) -> void:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"apply_kit", index)
	refresh()


func _button(text: String, callback: Callable, picked: bool = false) -> void:
	var button := Button.new()
	button.text = text
	_dress(button, picked)
	button.pressed.connect(_press.bind(callback))
	_body.add_child(button)


func _style_check(box: CheckButton) -> void:
	box.custom_minimum_size = Vector2(0, 40)
	box.focus_mode = Control.FOCUS_ALL
	box.add_theme_font_size_override(&"font_size", 18)
	box.add_theme_color_override(&"font_color", Color(0.96, 0.97, 0.98))
	box.add_theme_color_override(&"font_hover_color", Config.UI_NEON)
	box.add_theme_color_override(&"font_pressed_color", Config.UI_AMBER)
	box.add_theme_color_override(&"font_focus_color", Color(1, 1, 1))
	box.add_theme_stylebox_override(&"normal", _button_style(Config.UI_BUTTON, Color(0.38, 0.58, 0.66), 1))
	box.add_theme_stylebox_override(&"hover", _button_style(Config.UI_BUTTON.lightened(0.08), Config.UI_NEON, 2))
	box.add_theme_stylebox_override(&"pressed", _button_style(Config.UI_AMBER.darkened(0.45), Config.UI_AMBER, 2))
	box.add_theme_stylebox_override(&"hover_pressed", _button_style(Config.UI_AMBER.darkened(0.35), Config.UI_AMBER, 2))
	box.add_theme_stylebox_override(&"focus", _button_style(Config.UI_BUTTON, Color(1, 1, 1), 3))


func _dress(button: Button, picked: bool) -> void:
	button.custom_minimum_size = Vector2(0, 44)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override(&"font_size", 20)
	var fill := Config.UI_BUTTON
	var border := Color(0.38, 0.58, 0.66)
	var font := Color(0.96, 0.97, 0.98)
	if picked:
		fill = Config.UI_AMBER
		border = Color(1.0, 0.86, 0.5)
		font = Color(0.12, 0.07, 0.02)
	button.add_theme_stylebox_override(&"normal", _button_style(fill, border, 2 if picked else 1))
	button.add_theme_stylebox_override(&"hover", _button_style(fill.lightened(0.1), Config.UI_NEON, 2))
	button.add_theme_stylebox_override(&"pressed", _button_style(fill.darkened(0.08), border, 2))
	button.add_theme_stylebox_override(&"focus", _button_style(fill, Color(1.0, 1.0, 1.0), 3))
	button.add_theme_stylebox_override(&"disabled", _button_style(Color(0.07, 0.08, 0.09), Color(0.24, 0.28, 0.3), 1))
	for key: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		button.add_theme_color_override(key, font)
	button.add_theme_color_override(&"font_disabled_color", Color(0.55, 0.58, 0.62))


func _fit_panel(wide: bool) -> void:
	var view := get_viewport().get_visible_rect().size
	var width := minf(700.0 if wide else 560.0, maxf(320.0, view.x - 40.0))
	var height := minf(maxf(320.0, view.y - 40.0), 920.0)
	_panel.offset_left = -width * 0.5
	_panel.offset_right = width * 0.5
	_panel.offset_top = -height * 0.5
	_panel.offset_bottom = height * 0.5


func _label(size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", Color(0.96, 0.97, 0.98))
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override(&"outline_size", 5)
	return label


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 1.0)
	style.border_color = Config.UI_NEON
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(18)
	return style


func _button_style(fill: Color, border: Color, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8)
	return style
