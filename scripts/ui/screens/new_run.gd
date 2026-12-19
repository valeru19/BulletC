## Новая операция: сценарий, затем код, сложность и стартовое оружие.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Text := preload("res://scripts/data/text_ru.gd")

var _host: Node


## Два шага: сценарий, затем код и старт.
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
	main.add_child(UiTheme.label("Новая операция", section_px))
	main.add_child(_stepper(step, cap_px))
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", UiTheme.gap)
	main.add_child(body)
	if step <= 0:
		_step_scenario(body, body_px, cap_px, height)
	else:
		_step_code(body, body_px, cap_px, height)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", UiTheme.gap)
	main.add_child(actions)
	var back := UiTheme.button("Назад", "Esc", "ghost", height)
	back.set_meta(&"nav_focus", &"back")
	back.pressed.connect(_back)
	actions.add_child(back)
	var forward_text := "В бой" if step >= 1 else "Далее"
	var forward := UiTheme.button(forward_text, "Enter", "primary", height)
	forward.set_meta(&"nav_focus", &"next")
	forward.pressed.connect(_forward)
	actions.add_child(forward)


## Точки шагов.
func _stepper(step: int, size: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var names: PackedStringArray = ["1  Сценарий", "2  Код и сложность"]
	for index: int in names.size():
		var color := UiTheme.AMBER if index == step else UiTheme.DIM
		row.add_child(UiTheme.label(names[index], size, color))
	return row


## Три карточки сценария и панель описания.
func _step_scenario(body: VBoxContainer, body_px: int, cap_px: int, height: float) -> void:
	body.add_child(UiTheme.label("Сценарий", body_px, UiTheme.CYAN))
	var mode := Modes.migrate(StringName(_host.get(&"mode")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cards.add_theme_constant_override(&"separation", 4)
	row.add_child(cards)
	for item: Dictionary in Modes.MODES:
		var id := StringName(item["id"])
		var kind := "primary" if id == mode else "normal"
		var label := "%s. %s" % [String(item["name"]), String(item["blurb"])]
		var button := UiTheme.button(label, "", kind, height)
		button.pressed.connect(_mode.bind(id))
		cards.add_child(button)
	var pane := PanelContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiTheme.panel(pane)
	row.add_child(pane)
	var desc := UiTheme.label(Modes.mode_text(mode), cap_px, UiTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pane.add_child(desc)


## Код операции, сложность и стартовое оружие из C.
func _step_code(body: VBoxContainer, body_px: int, cap_px: int, height: float) -> void:
	body.add_child(UiTheme.label("Код операции", body_px, UiTheme.CYAN))
	var seed := LineEdit.new()
	seed.placeholder_text = "Пусто — случайный"
	seed.text = String(_host.get(&"seed_text"))
	seed.custom_minimum_size = Vector2(0, height * 0.75)
	UiTheme.tag(seed)
	seed.text_changed.connect(_seed_changed)
	body.add_child(seed)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override(&"separation", 8)
	body.add_child(seed_row)
	var random := UiTheme.button("Случайный", "", "normal", height * 0.85)
	random.pressed.connect(_seed_random)
	seed_row.add_child(random)
	body.add_child(UiTheme.label("Число, из которого строится операция. Одинаковый код и настройки дают одинаковую операцию.", cap_px, UiTheme.MUTED))
	body.add_child(UiTheme.label("Сложность", body_px, UiTheme.CYAN))
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override(&"separation", 8)
	body.add_child(diff_row)
	var difficulty := StringName(_host.get(&"difficulty"))
	for item: Dictionary in Modes.DIFFICULTIES:
		var id := StringName(item["id"])
		var kind := "primary" if id == difficulty else "normal"
		var button := UiTheme.button(String(item["name"]), "", kind, height * 0.85)
		button.pressed.connect(_difficulty.bind(id))
		diff_row.add_child(button)
	body.add_child(UiTheme.label("Стартовое оружие", body_px, UiTheme.CYAN))
	var kits := Relics.KITS
	var picked := int(_host.get(&"kit_index"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 4)
	body.add_child(grid)
	for index: int in kits.size():
		var kit: Dictionary = kits[index]
		var kind := "primary" if index == picked else "normal"
		var button := UiTheme.button(_kit_line(kit), "", kind, height * 0.75)
		button.pressed.connect(_kit.bind(index))
		grid.add_child(button)
	body.add_child(UiTheme.label(_slot_line(picked), cap_px, UiTheme.MUTED))


## Подпись карточки старта. Содержимое из C.
func _kit_line(kit: Dictionary) -> String:
	var title := String(kit.get("name", "Револьвер"))
	var role := String(kit.get("role", ""))
	var line := "%s. %s" % [title, role]
	if bool(kit.get("score_mult", false)):
		line += " Множитель счёта: ×1,25"
	return line


## Слоты 1 и 2 выбранного старта.
func _slot_line(index: int) -> String:
	var second := "пусто"
	if index >= 0 and index < Relics.KITS.size():
		var id := StringName(Relics.KITS[index].get("weapon", &""))
		if id != &"":
			second = Text.gun_hud(id)
	return "Слот 1: револьвер. Слот 2: %s" % second


## Выбирает сценарий.
func _mode(id: StringName) -> void:
	_host.set(&"mode", Modes.migrate(id))
	_host.call(&"refresh")


## Выбирает сложность.
func _difficulty(id: StringName) -> void:
	_host.set(&"difficulty", id)
	_host.call(&"refresh")


## Игрок вписал код.
func _seed_changed(value: String) -> void:
	_host.set(&"seed_text", value)


## Случайный код.
func _seed_random() -> void:
	_host.set(&"seed_text", "")
	_host.call(&"refresh")


## Выбирает старт.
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
	if step >= 1:
		_host.call(&"launch")
		return
	_host.set(&"step", step + 1)
	_host.call(&"refresh")
