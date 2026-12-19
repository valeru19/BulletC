## Новый забег в три шага: правила, мутаторы, набор.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Streams := preload("res://scripts/runtime/streams.gd")

var _host: Node


## Три шага нового забега: правила, мутаторы, набор.
func open(host: Node) -> void:
	_host = host
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view: Vector2 = host.call(&"view_size")
	var user := float(host.call(&"user_scale"))
	var section_px := UiTheme.font_px(view.y, user, "section")
	var body_px := UiTheme.font_px(view.y, user, "body")
	var cap_px := UiTheme.font_px(view.y, user, "caption")
	var height := UiTheme.button_h(view.y, user)
	var step := int(host.get(&"step"))
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var band := UiTheme.content_width(view, user)
	var main := VBoxContainer.new()
	main.custom_minimum_size = Vector2(band, 0)
	main.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	main.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main.add_theme_constant_override(&"separation", UiTheme.gap)
	center.add_child(main)
	main.add_child(UiTheme.label("Новый забег", section_px))
	main.add_child(_stepper(step, cap_px))
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", UiTheme.gap)
	main.add_child(body)
	if step <= 0:
		_step_rules(body, body_px, cap_px, height)
	elif step == 1:
		_step_mutators(body, body_px, cap_px, height)
	else:
		_step_start(body, body_px, cap_px, height)
	main.add_child(_summary(body_px))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", UiTheme.gap)
	main.add_child(actions)
	var back := UiTheme.button("Назад", "Esc", "ghost", height)
	back.set_meta(&"nav_focus", &"back")
	back.pressed.connect(_back)
	actions.add_child(back)
	var forward_text := "В бой" if step >= 2 else "Далее"
	var forward := UiTheme.button(forward_text, "Enter", "primary", height)
	forward.set_meta(&"nav_focus", &"next")
	forward.pressed.connect(_forward)
	actions.add_child(forward)


## Точки шагов.
func _stepper(step: int, size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var names: PackedStringArray = ["1  Режим", "2  Мутаторы", "3  Старт"]
	for index: int in names.size():
		var color := UiTheme.AMBER if index == step else UiTheme.DIM
		row.add_child(UiTheme.label(names[index], size, color))
	return row


## Режим, сид и сложность.
func _step_rules(body: VBoxContainer, body_px: int, cap_px: int, height: float) -> void:
	body.add_child(UiTheme.label("Режим", body_px, UiTheme.CYAN))
	var mode := StringName(_host.get(&"mode"))
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override(&"separation", 6)
	body.add_child(mode_row)
	var blurb := ""
	for row: Dictionary in Modes.MODES:
		var id := StringName(row["id"])
		if id == mode:
			blurb = String(row["blurb"])
		var kind := "primary" if id == mode else "normal"
		var button := UiTheme.button(String(row["name"]), "", kind, height)
		button.pressed.connect(_mode.bind(id))
		mode_row.add_child(button)
	body.add_child(UiTheme.label(blurb, cap_px, UiTheme.MUTED))
	body.add_child(UiTheme.label("Сложность", body_px, UiTheme.CYAN))
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override(&"separation", 8)
	body.add_child(diff_row)
	var difficulty := StringName(_host.get(&"difficulty"))
	for row: Dictionary in Modes.DIFFICULTIES:
		var id := StringName(row["id"])
		var kind := "primary" if id == difficulty else "normal"
		var button := UiTheme.button(String(row["name"]), "", kind, height)
		button.pressed.connect(_difficulty.bind(id))
		diff_row.add_child(button)
	body.add_child(UiTheme.label("Сид", body_px, UiTheme.CYAN))
	var seed := LineEdit.new()
	seed.placeholder_text = "Пусто — случайный"
	seed.text = String(_host.get(&"seed_text"))
	seed.custom_minimum_size = Vector2(0, height * 0.8)
	UiTheme.tag(seed)
	seed.text_changed.connect(_seed_changed)
	body.add_child(seed)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override(&"separation", 8)
	body.add_child(seed_row)
	var random := UiTheme.button("Случайный", "", "normal", height)
	random.pressed.connect(_seed_random)
	seed_row.add_child(random)
	var daily := UiTheme.button("Ежедневный", "", "normal", height)
	daily.pressed.connect(_seed_daily)
	seed_row.add_child(daily)


## Карточки мутаторов.
func _step_mutators(body: VBoxContainer, body_px: int, _cap_px: int, height: float) -> void:
	body.add_child(UiTheme.label("Бонус к счёту: %d" % _bonus(), body_px, UiTheme.AMBER))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	var picked: Array = _host.get(&"mutators")
	for row: Dictionary in Modes.MUTATORS:
		var id := StringName(row["id"])
		var on := picked.has(id)
		var card := Button.new()
		card.toggle_mode = true
		card.button_pressed = on
		card.focus_mode = Control.FOCUS_ALL
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.clip_text = false
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size = Vector2(0, height)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.text = "%s   +%d" % [String(row["name"]), int(row["bonus"])]
		card.tooltip_text = String(row["line"])
		UiTheme.tag(card)
		UiTheme.paint_button(card, "primary" if on else "normal", false)
		card.toggled.connect(_mutator.bind(id))
		grid.add_child(card)


## Стартовый набор.
func _step_start(body: VBoxContainer, body_px: int, cap_px: int, height: float) -> void:
	var mode := StringName(_host.get(&"mode"))
	var starts: Array = Modes.starts(mode)
	if not starts.is_empty():
		body.add_child(UiTheme.label("Стартовый ствол", body_px, UiTheme.CYAN))
		var gun := StringName(_host.get(&"start_gun"))
		for id: StringName in starts:
			var kind := "primary" if id == gun else "normal"
			var button := UiTheme.button(Relics.gun_name(id), "", kind, height)
			button.pressed.connect(_gun.bind(id))
			body.add_child(button)
	body.add_child(UiTheme.label("Набор", body_px, UiTheme.CYAN))
	body.add_child(UiTheme.label("По умолчанию в руках револьвер. Выбранный набор встаёт вместо него.", cap_px, UiTheme.MUTED))
	var kits := _kits()
	var picked := int(_host.get(&"kit_index"))
	for index: int in kits.size():
		var kit: Dictionary = kits[index]
		var open := _kit_open(kit)
		var kind := "ghost"
		if open and index == picked:
			kind = "primary"
		elif open:
			kind = "normal"
		var button := UiTheme.button(_kit_line(kit, open), "", kind, height)
		button.disabled = not open
		if open:
			button.pressed.connect(_kit.bind(index))
		body.add_child(button)
	if not _codex_ready():
		var locked := UiTheme.button("Из кодекса — ???", "", "ghost", height)
		locked.disabled = true
		body.add_child(locked)


## Сводка выбранных правил.
func _summary(body_px: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", UiTheme.gap)
	grid.add_theme_constant_override(&"v_separation", UiTheme.gap)
	var seed := String(_host.get(&"seed_text")).strip_edges()
	var kit := "без набора"
	var kits := _kits()
	var index := int(_host.get(&"kit_index"))
	if index >= 0 and index < kits.size():
		kit = String(kits[index].get("name", "Набор"))
	var facts: PackedStringArray = [
		Modes.mode_name(StringName(_host.get(&"mode"))),
		Modes.difficulty_name(StringName(_host.get(&"difficulty"))),
		"сид %s" % ("случайный" if seed == "" else seed),
		Relics.gun_name(StringName(_host.get(&"start_gun"))),
		kit,
		"бонус %d" % _bonus(),
	]
	for text: String in facts:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.panel(cell)
		cell.add_child(UiTheme.label(text, body_px))
		grid.add_child(cell)
	return grid


## Список наборов.
func _kits() -> Array:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		var choices: Array = board.get(&"choices")
		if not choices.is_empty():
			return choices
	return Relics.KITS


## Набор уже открыт.
func _kit_open(kit: Dictionary) -> bool:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return true
	return bool(board.call(&"relic_open", StringName(kit.get("relic", &""))))


## Подпись набора: ствол и предмет.
func _kit_line(kit: Dictionary, open: bool) -> String:
	if not open:
		return "%s — закрыт" % String(kit.get("name", "Набор"))
	var gun := Relics.gun_name(StringName(kit.get("weapon", &"revolver")))
	var relic := String(Relics.item(StringName(kit.get("relic", &""))).get("name", "предмет"))
	return "%s — %s, %s" % [String(kit.get("name", "Набор")), gun, relic]


## В кодексе достаточно записей, чтобы открыть набор.
func _codex_ready() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load("user://codex.cfg") != OK:
		return false
	var raw := String(cfg.get_value("found", "weapons", ""))
	for piece: String in raw.split(",", false):
		var id := StringName(piece)
		if id != &"rifle" and id != &"shotgun" and id != &"smg" and id != &"":
			return true
	return false


## Бонус за мутаторы.
func _bonus() -> int:
	var total := 0
	var picked: Array = _host.get(&"mutators")
	for id: Variant in picked:
		total += Modes.mutator_bonus(StringName(String(id)))
	return total


## Выбирает режим.
func _mode(id: StringName) -> void:
	_host.set(&"mode", id)
	if Modes.starts(id).is_empty():
		_host.set(&"start_gun", &"revolver")
	_host.call(&"refresh")


## Выбирает сложность.
func _difficulty(id: StringName) -> void:
	_host.set(&"difficulty", id)
	_host.call(&"refresh")


## Игрок вписал сид.
func _seed_changed(value: String) -> void:
	_host.set(&"seed_text", value)


## Случайный сид.
func _seed_random() -> void:
	_host.set(&"seed_text", "")
	if StringName(_host.get(&"mode")) == &"daily":
		_host.set(&"mode", &"run")
	_host.call(&"refresh")


## Ежедневный сид.
func _seed_daily() -> void:
	_host.set(&"mode", &"daily")
	_host.set(&"seed_text", str(Streams.daily_seed()))
	_host.call(&"refresh")


## Включает или выключает мутатор.
func _mutator(on: bool, id: StringName) -> void:
	var picked: Array[StringName] = []
	var raw: Array = _host.get(&"mutators")
	for item: Variant in raw:
		var name := StringName(String(item))
		if name != id:
			picked.append(name)
	if on:
		picked.append(id)
	_host.set(&"mutators", picked)
	_host.call(&"refresh")


## Стартовый ствол, если набор не выбран.
func _gun(id: StringName) -> void:
	_host.set(&"start_gun", id)
	_host.call(&"refresh")


## Выбирает набор.
func _kit(index: int) -> void:
	_host.set(&"kit_index", index)
	_host.call(&"refresh")


## Предыдущий шаг или в меню.
func _back() -> void:
	var step := int(_host.get(&"step"))
	if step <= 0:
		_host.call(&"go", &"menu")
		return
	_host.set(&"step", step - 1)
	_host.call(&"refresh")


## Следующий шаг или старт забега.
func _forward() -> void:
	var step := int(_host.get(&"step"))
	if step >= 2:
		_host.call(&"launch")
		return
	_host.set(&"step", step + 1)
	_host.call(&"refresh")
