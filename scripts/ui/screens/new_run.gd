## Экран новой операции: сценарий, код, сложность, карточки стартового ствола.
## Атрибут shell.gd (оболочка меню). Два шага в одной рамке. Бой не считает.
## Док: docs/IMPLEMENTED.md › Навигация
extends Control

## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## Подключает modes.gd (сценарии и сложность).
const Modes := preload("res://scripts/data/modes.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")

## Оболочка меню, которая открыла этот экран.
var _host: Node
## Красная подпись неверного кода операции.
var _seed_error: Label
## Кнопка «Далее» или «В бой».
var _go: Button


## Два шага в одной внешней рамке.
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
	var step := int(host.get(&"step"))
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override(&"separation", UiTheme.gap)
	add_child(page)
	page.add_child(UiTheme.label("Новая операция", title_px))
	page.add_child(UiTheme.label("Шаг %d из 2" % (step + 1), cap_px, UiTheme.MUTED))
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", UiTheme.gap)
	page.add_child(body)
	if step <= 0:
		_step_scenario(body, body_px, cap_px, height)
	else:
		_step_code(body, body_px, cap_px, height)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", UiTheme.gap)
	page.add_child(actions)
	var back := UiTheme.button("Назад", "Esc", "ghost", height)
	back.set_meta(&"nav_focus", &"back")
	back.pressed.connect(_back)
	actions.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(spacer)
	_go = UiTheme.button("В бой" if step >= 1 else "Далее", "Enter", "primary", height)
	_go.set_meta(&"nav_focus", &"next")
	_go.size_flags_horizontal = Control.SIZE_SHRINK_END
	_go.custom_minimum_size = Vector2(160, height)
	_go.pressed.connect(_forward)
	actions.add_child(_go)
	_apply_seed_gate()


## Три карточки сценария и панель описания.
func _step_scenario(body: VBoxContainer, body_px: int, cap_px: int, height: float) -> void:
	var mode := Modes.migrate(StringName(_host.get(&"mode")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cards.add_theme_constant_override(&"separation", 8)
	row.add_child(cards)
	for item: Dictionary in Modes.MODES:
		var id := StringName(item["id"])
		var kind := "selected" if id == mode else "normal"
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 4)
		var title := UiTheme.button(String(item["name"]), "", kind, height)
		title.pressed.connect(_mode.bind(id))
		box.add_child(title)
		var blurb := UiTheme.label(String(item["blurb"]), cap_px, UiTheme.MUTED)
		blurb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(blurb)
		cards.add_child(box)
	var pane := PanelContainer.new()
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.panel(pane)
	row.add_child(pane)
	var desc := UiTheme.label(Modes.mode_text(mode), body_px, UiTheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pane.add_child(desc)


## Код операции, сложность и стартовое оружие.
func _step_code(body: VBoxContainer, body_px: int, cap_px: int, height: float) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	body.add_child(top)
	var seed := LineEdit.new()
	seed.placeholder_text = "Код операции"
	seed.text = String(_host.get(&"seed_text"))
	seed.custom_minimum_size = Vector2(180, height)
	seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.tag(seed)
	seed.max_length = Config.SEED_DIGITS
	seed.text_changed.connect(_seed_changed)
	top.add_child(seed)
	var random := UiTheme.button("Случайный", "", "normal", height)
	random.size_flags_horizontal = Control.SIZE_SHRINK_END
	random.custom_minimum_size = Vector2(140, height)
	random.pressed.connect(_seed_random)
	top.add_child(random)
	body.add_child(
		UiTheme.label(
			"Число, из которого строится операция. "
			+ "Одинаковый код и настройки дают одинаковую операцию.",
			cap_px,
			UiTheme.MUTED,
		)
	)
	_seed_error = UiTheme.label("Код: только цифры от 1 до 2147483646", cap_px, UiTheme.DANGER)
	_seed_error.visible = false
	body.add_child(_seed_error)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override(&"separation", 8)
	body.add_child(diff_row)
	var difficulty := StringName(_host.get(&"difficulty"))
	for item: Dictionary in Modes.DIFFICULTIES:
		var id := StringName(item["id"])
		var kind := "selected" if id == difficulty else "normal"
		var button := UiTheme.button(String(item["name"]), "", kind, height)
		button.pressed.connect(_difficulty.bind(id))
		diff_row.add_child(button)
	body.add_child(UiTheme.label("Стартовое оружие", body_px))
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_meta(&"nav_scroll", true)
	body.add_child(scroll)
	var kits := Relics.KITS
	var picked := int(_host.get(&"kit_index"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	scroll.add_child(grid)
	for index: int in kits.size():
		grid.add_child(_kit_card(kits[index], index, picked, cap_px, height))
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override(&"separation", 4)
	body.add_child(foot)
	foot.add_child(UiTheme.label(_slot_line(picked), cap_px, UiTheme.MUTED))
	if (
		picked >= 0 and picked < Relics.KITS.size()
		and bool(Relics.KITS[picked].get("score_mult", false))
	):
		foot.add_child(UiTheme.label("Множитель счёта: ×1,25", cap_px, UiTheme.SAND))


## Карточка старта: силуэт, имя, роль.
func _kit_card(
	kit: Dictionary,
	index: int,
	picked: int,
	cap_px: int,
	height: float,
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.panel(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	panel.add_child(row)
	var mark := UiTheme.Mark.new()
	mark.gun = StringName(kit.get("weapon", &"revolver"))
	row.add_child(mark)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override(&"separation", 4)
	row.add_child(col)
	var kind := "selected" if index == picked else "normal"
	var title := UiTheme.button(String(kit.get("name", "Револьвер")), "", kind, height)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.clip_text = false
	title.pressed.connect(_kit.bind(index))
	col.add_child(title)
	var role := UiTheme.label(String(kit.get("role", "")), cap_px, UiTheme.MUTED)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(role)
	return panel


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
	_apply_seed_gate()


## Случайный код.
func _seed_random() -> void:
	_host.set(&"seed_text", str(Streams.resolve(0)))
	_host.call(&"refresh")


## Красная подпись и блокировка «В бой» при неверном коде.
func _apply_seed_gate() -> void:
	var ok := Config.seed_text_ok(String(_host.get(&"seed_text")))
	if _seed_error != null:
		_seed_error.visible = not ok
	if _go != null and int(_host.get(&"step")) >= 1:
		_go.disabled = not ok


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


## Следующий шаг или старт операции.
func _forward() -> void:
	var step := int(_host.get(&"step"))
	if step >= 1:
		if not Config.seed_text_ok(String(_host.get(&"seed_text"))):
			return
		_host.call(&"launch")
		return
	_host.set(&"step", step + 1)
	_host.call(&"refresh")
